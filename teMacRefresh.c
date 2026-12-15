// Optional macOS refresh predictor. Never change display modes. Only the
// MATLAB thread calls the MEX API. One display link owns the sample buffer.
#include "mex.h"
#include <CoreVideo/CoreVideo.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdatomic.h>
#include <string.h>
#include <math.h>

static CVDisplayLinkRef linkRef;
static double *samples;
static size_t capacity;
static atomic_size_t count;
static double frequency;

static CVReturn sample(CVDisplayLinkRef link, const CVTimeStamp *now,
    const CVTimeStamp *out, CVOptionFlags in, CVOptionFlags *flags, void *ctx) {
    if (!(out->flags & kCVTimeStampHostTimeValid)) return kCVReturnSuccess;
    size_t i = atomic_load(&count);
    if (i < capacity) {
        samples[3*i] = CVGetCurrentHostTime()/frequency;
        samples[3*i+1] = now->hostTime/frequency;
        samples[3*i+2] = out->hostTime/frequency;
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
    free(samples);
    samples = NULL;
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
        capacity=2000000; // Over four hours at 120 Hz. Report overflow explicitly.
        samples=malloc(3*capacity*sizeof(double));
        require(samples!=NULL,"Could not allocate refresh buffer.");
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
    size_t total=atomic_load(&count), n=total<capacity ? total : capacity;
    if (nlhs) {
        lhs[0]=mxCreateDoubleMatrix(3,n,mxREAL);
        memcpy(mxGetPr(lhs[0]),samples,3*n*sizeof(double));
        lhs[1]=mxCreateDoubleScalar(total-n);
    }
    if (stopping) { cleanup(); mexUnlock(); }
}
