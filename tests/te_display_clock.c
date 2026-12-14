// Log display refresh predictions independently of MATLAB. This does not
// identify which application frame was scanned out.
#include <CoreVideo/CoreVideo.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <math.h>
#include <stdatomic.h>
#include <string.h>
typedef struct { double call, now, output; long long tick; } Sample;
static Sample rows[60000];
static atomic_int count;
static CVReturn capture(CVDisplayLinkRef link, const CVTimeStamp *now,
    const CVTimeStamp *out, CVOptionFlags in, CVOptionFlags *flags, void *ctx) {
    int i=atomic_load(&count);
    if(i<60000 && (out->flags & kCVTimeStampHostTimeValid)) {
        double f=CVGetHostClockFrequency();
        rows[i]=(Sample){CVGetCurrentHostTime()/f, now->hostTime/f,
            out->hostTime/f, out->videoTime};
        atomic_store(&count,i+1);
    }
    return kCVReturnSuccess;
}
int main(int argc, char **argv) {
    CGDirectDisplayID ids[10], screen=0;
    uint32_t n=0;
    CGGetActiveDisplayList(10,ids,&n);
    for(int i=0;i<n;i++) if(!CGDisplayIsBuiltin(ids[i]) && CGDisplayPixelsWide(ids[i])==3440) {
        if(screen) return 2;
        screen=ids[i];
    }
    if(!screen) return 3;
    CGDisplayModeRef old=CGDisplayCopyDisplayMode(screen), chosen=NULL;
    CFArrayRef modes=CGDisplayCopyAllDisplayModes(screen,NULL);
    double hz=CGDisplayModeGetRefreshRate(old);
    fprintf(stderr,"External %u at %.4f Hz. Host %.6f\n",screen,hz,CVGetCurrentHostTime()/CVGetHostClockFrequency());
    for(int i=0;i<CFArrayGetCount(modes);i++){
        CGDisplayModeRef m=(CGDisplayModeRef)CFArrayGetValueAtIndex(modes,i);
        if(CGDisplayModeGetWidth(m)!=3440 || CGDisplayModeGetHeight(m)!=1440 ||
           CGDisplayModeGetPixelWidth(m)!=3440 || !CGDisplayModeIsUsableForDesktopGUI(m)) continue;
        double rate=CGDisplayModeGetRefreshRate(m);
        if(argc==1) printf("%d %.5f Hz\n",i,rate);
        if(argc==4 && fabs(rate-atof(argv[1]))<0.15) chosen=m;
    }
    if(argc==1) return 0;
    if(argc!=4 || !chosen) return 4;
    int change=fabs(hz-atof(argv[1]))>0.15;
    if(change && CGDisplaySetDisplayMode(screen,chosen,NULL)) return 5;
    sleep(2);
    CVDisplayLinkRef link=NULL;
    if(CVDisplayLinkCreateWithCGDisplay(screen,&link) ||
       CVDisplayLinkSetOutputCallback(link,capture,NULL) || CVDisplayLinkStart(link)){
        if(change) CGDisplaySetDisplayMode(screen,old,NULL);
        return 6;
    }
    FILE *file=fopen(argv[2],"wx");
    if(file) {
        fprintf(file,"CallbackSecs,NowSecs,OutputSecs,VideoTime\n");
        int written=0;
        for(int second=0;second<330;second++) {
            sleep(1);
            int end=atomic_load(&count);
            for(;written<end;written++) {
                Sample r=rows[written];
                fprintf(file,"%.9f,%.9f,%.9f,%lld\n",r.call,r.now,r.output,r.tick);
            }
            fflush(file);
            if(!access(argv[3],F_OK)) break;
        }
        fclose(file);
    }
    CVDisplayLinkStop(link);
    CVDisplayLinkRelease(link);
    if(change && CGDisplaySetDisplayMode(screen,old,NULL)) return 7;
    return file ? 0 : 8;
}
