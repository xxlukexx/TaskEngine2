// Optional macOS refresh predictor. Never change display modes. Only the
// MATLAB thread calls the MEX API. One display link owns the sample buffer.
#include "mex.h"
#include <CoreVideo/CoreVideo.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdatomic.h>
#include <string.h>
#include "native/metal/RefreshSamples.h"
#include <math.h>

static CVDisplayLinkRef linkRef;
static RefreshSamples samples;
static atomic_size_t lost;
static atomic_size_t count;
static double frequency;

static CVReturn sample(CVDisplayLinkRef link, const CVTimeStamp *now,
    const CVTimeStamp *out, CVOptionFlags in, CVOptionFlags *flags, void *ctx) {
    if (!(out->flags & kCVTimeStampHostTimeValid)) return kCVReturnSuccess;
    size_t i = atomic_load(&count);
    if (atomic_load(&lost) || !recordSample(&samples,i,CVGetCurrentHostTime()/frequency,
                                           now->hostTime/frequency,out->hostTime/frequency)) {
        atomic_fetch_add(&lost,1);
        return kCVReturnSuccess;
    }
    atomic_store(&count, i+1);
    return kCVReturnSuccess;
}

static void stop(void) {
    if (linkRef) {
        CVDisplayLinkStop(linkRef);
        CVDisplayLinkRelease(linkRef);
        linkRef = NULL;
    }
}

static void cleanup(void) {
    stop();
    freeSamples(&samples);
}

static void require(int ok, const char *message) {
    if (!ok) mexErrMsgIdAndTxt("teMacRefresh:Usage", "%s", message);
}

void mexFunction(int nlhs, mxArray **lhs, int nrhs, const mxArray **rhs) {
    char action[16];
    require(nrhs >= 1 && mxIsChar(rhs[0]) && !mxGetString(rhs[0],action,sizeof action),
            "Expected list, start, read or stop.");
    if (!strcmp(action,"list")) {
        CGDirectDisplayID ids[32];
        uint32_t n=0;
        require(nrhs==1 && nlhs==1 && !CGGetActiveDisplayList(32,ids,&n),
                "Use displays = teMacRefresh('list').");
        lhs[0] = mxCreateDoubleMatrix(n,5,mxREAL);
        double *a=mxGetPr(lhs[0]);
        for (int i=0; i<n; i++) {
            CGDirectDisplayID id=ids[i];
            CGDisplayModeRef mode=CGDisplayCopyDisplayMode(id);
            a[i]=id; a[i+n]=CGDisplayIsBuiltin(id);
            a[i+2*n]=CGDisplayPixelsWide(id); a[i+3*n]=CGDisplayPixelsHigh(id);
            a[i+4*n]=mode ? CGDisplayModeGetRefreshRate(mode) : 0;
            if (mode) CGDisplayModeRelease(mode);
        }
        return;
    }
    if (!strcmp(action,"start")) {
        require(!linkRef && nrhs==2 && !nlhs && mxIsDouble(rhs[1]) &&
                mxGetNumberOfElements(rhs[1])==1, "Expected one display ID and an idle recorder.");
        double id=mxGetScalar(rhs[1]);
        require(id>0 && id<=UINT32_MAX && id==floor(id) && CGDisplayIsActive(id),
                "Select an active Core Graphics display ID.");
        require(allocateSamples(&samples,0),"Could not allocate refresh buffer.");
        atomic_store(&lost,0);
        atomic_store(&count,0);
        frequency=CVGetHostClockFrequency();
        if (CVDisplayLinkCreateWithCGDisplay(id,&linkRef) ||
            CVDisplayLinkSetOutputCallback(linkRef,sample,NULL) ||
            CVDisplayLinkStart(linkRef)) {
            cleanup();
            mexErrMsgIdAndTxt("teMacRefresh:Unavailable","Could not start display link.");
        }
        mexAtExit(cleanup);
        mexLock();
        return;
    }
    int stopping=!strcmp(action,"stop");
    require(linkRef && nrhs==1 && (stopping || !strcmp(action,"read")) &&
            (nlhs==2 || (stopping && !nlhs)), "Use [samples,lost] = teMacRefresh('read' or 'stop').");
    if (stopping) stop();
    size_t n=atomic_load(&count);
    if (nlhs) {
        lhs[0]=mxCreateDoubleMatrix(3,n,mxREAL);
        _Static_assert(sizeof(RefreshSample)==3*sizeof(double),"Unexpected sample padding");
        for(size_t i=0;i<n;i+=TE_BLOCK_SIZE) {
            size_t rows=n-i<TE_BLOCK_SIZE ? n-i : TE_BLOCK_SIZE;
            memcpy(mxGetPr(lhs[0])+3*i,samples.block[i/TE_BLOCK_SIZE],rows*sizeof(RefreshSample));
        }
        lhs[1]=mxCreateDoubleScalar(atomic_load(&lost));
    }
    if (stopping) { cleanup(); mexUnlock(); }
}
