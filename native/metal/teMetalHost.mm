// External display experiment. The render thread can have more than one
// request in flight. The drawable handler only records completed work.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreVideo/CoreVideo.h>
#include <atomic>
#include <cstdio>
#import <MetalKit/MetalKit.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include "MetalSession.h"
static Session *session;
static id<MTLTexture> images[33];
#include <unistd.h>
#include <mach/mach_time.h>
#include <mach/mach.h>

static const char *shader = R"MSL(
#include <metal_stdlib>
using namespace metal;
vertex float4 vertexMain(uint v [[vertex_id]]) {
    float2 xy[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    return float4(xy[v],0,1);
}
fragment float4 pixelMain(float4 p [[position]], constant int &code [[buffer(0)]],
                          texture2d<float, access::read> pic [[texture(0)]]) {
    float4 bg=float4(float3(20.0/255.0),1);
    if(code==8193) return float4(pic.read(uint2(p.x,1439-uint(p.y))).rgb,1);
    if(code==8192) return bg;
    if(code<0) {
        int2 size=int2(pic.get_width(),pic.get_height());
        int2 xy=int2(p.xy)-(int2(3440,1440)-size)/2;
        if(any(xy<0) || any(xy>=size)) return bg;
        return pic.read(uint2(xy));
    }
    uint id=uint(code);
    // Same 36 by 6 unit target as the PTB experiment. Each pair has
    // constant total luminance. Use parity for optical edge timing.
    float2 u=(p.xy-float2(352,492))/76;
    float brightness=48;
    if (all(u>=0) && all(u<float2(36,6))) {
        brightness = 240;
        if (all(u>=0.5) && all(u<float2(35.5,5.5))) brightness=12;
        if (all(u>=float2(2,1)) && all(u<float2(34,5))) {
            uint cell=uint(u.x)-2, pair=cell/2;
            uint gray=id^(id>>1);
            uint bit=(pair==0 || pair==15) ? 1 : (pair==14 ? (id&1) : ((gray>>(13-pair))&1));
            brightness=(bit^(cell&1)) ? 230 : 20;
        }
    }
    if (u.y>=7 && u.y<8 && u.x>=((id*21)%2660)/76.0 && u.x<((id*21)%2660)/76.0+1)
        return float4(80,195,225,255)/255.0;
    return float4(float3(brightness/255.0),1);
}
)MSL";

static FrameStore rows;
static RefreshSamples ticks;
static RefreshSample &tick(int i) { return ticks.block[i/blockSize][i%blockSize]; }
static std::atomic<bool> clockFull{false};
static std::atomic<int> nt{0};
static std::atomic<bool> quit{false}, done{false};
static int result=1;
static CAMetalLayer *layer;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> pipeline;
static double now() {return CACurrentMediaTime();}
static CVReturn collect(CVDisplayLinkRef, const CVTimeStamp *a, const CVTimeStamp *b,
                        CVOptionFlags, CVOptionFlags *, void *) {
    if (!(b->flags & kCVTimeStampHostTimeValid)) return kCVReturnSuccess;
    int i=nt.load();
    double freq=CVGetHostClockFrequency();
    double output=b->hostTime/freq;
    static double history[10]={};
    static unsigned index=0;
    double period=(output-history[index])/10;
    history[index]=output;
    index=(index+1)%10;
    session->periodNs.store(fabs(period-.010)<.0001 ? llround(period*1e9) : 0);
    session->outputNs.store(llround(output*1e9));
    if(!clockFull) {
        if(recordSample(&ticks,i,now(),a->hostTime/freq,output)) nt.store(i+1);
        else clockFull=true;
    }
    return kCVReturnSuccess;
}
static id<CAMetalDrawable> held;
static bool draw(int code, Frame *r) {
    @autoreleasepool {
        double start=now();
        id<CAMetalDrawable> buf=held ? held : [layer nextDrawable];
        held=nil;
        if (!buf) return false;
        double acquired=now();
        id<MTLCommandBuffer> cb=[queue commandBuffer];
        auto pass=[MTLRenderPassDescriptor renderPassDescriptor];
        pass.colorAttachments[0].texture=buf.texture;
        pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
        pass.colorAttachments[0].storeAction=MTLStoreActionStore;
        id<MTLRenderCommandEncoder> encoder=[cb renderCommandEncoderWithDescriptor:pass];
        [encoder setRenderPipelineState:pipeline];
        [encoder setFragmentTexture:images[session->live ? code : (code<0 ? -code : 0)] atIndex:0];
        if(session->live) code=code?8193:8192;
        [encoder setFragmentBytes:&code length:sizeof(code) atIndex:0];
        [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [encoder endEncoding];
        if (r) {
            r->start=start; r->acquired=acquired;
#ifdef TE_GAZE_PROFILE
            [cb addCompletedHandler:^(id<MTLCommandBuffer> command){
                r->gpuStart=command.GPUStartTime;
                r->gpuEnd=command.GPUEndTime;
                r->gpuDone.store(true);
            }];
#endif
            [buf addPresentedHandler:^(id<MTLDrawable> frame){
                r->notified=now();
                r->presented=frame.presentedTime;
                r->ready.store(true);
            }];
        }
        [cb presentDrawable:buf];
        if (r) r->commit=now();
        [cb commit];
        if(r && r->ahead) {
            held=[layer nextDrawable];
            if(!held) return false;
            r->prefetched.store(true);
        }
        // Only idle redraws have no row. Finish sampling their texture
        // before allowing the next MATLAB composite to replace it.
        if(session->live && !r && code==8193) [cb waitUntilCompleted];
        return true;
    }
}
static void mark(const char *name) {
    FILE *f=fopen(name,"w");
    if (f) {fprintf(f,"%.9f\n",now()); fclose(f);}
}
// One live call presents a new composite. A longer, explicitly preloaded
// sequence advances on the external refresh grid after a confirmed hold.
static bool runLive() {
    for(int i=0;i<50;i++) if(!draw(0,nullptr)) return false;
    int cursor=0, loaded[maxImages]={}, redraws=0;
    double last=now();
    session->state=1;
    while(!session->stop && !quit && getppid()!=1) {
        int needed=session->requestedBlocks.load();
        if(needed>rows.blocks) {
            while(rows.blocks<needed) {
                if(!rows.append(false)) { perror("Cannot map the next frame block"); return false; }
            }
            fprintf(stderr,"Frame capacity grew to %d before frame %d at %.9f s\n",
                    rows.blocks*blockSize,session->written.load()+1,now());
            session->mappedBlocks=rows.blocks;
        }
        int end=session->written.load();
        if(end==cursor){
            if(now()-last>.035) {
                if(!draw(cursor ? rows[cursor-1].code : 0,nullptr)) return false;
                last=now();
                redraws++;
            } else usleep(150);
            continue;
        }
        int first=cursor, skipped=0, confirmed=first-1;
#ifdef TE_GAZE_PROFILE
        rows[first].received=now();
#endif
        for(int j=0;j<maxImages;j++) {
            if(loaded[j]==session->version[j]) continue;
            [images[j+1] replaceRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0
                            withBytes:session->pixels(j) bytesPerRow:stride];
            loaded[j]=session->version[j];
        }
#ifdef TE_GAZE_PROFILE
        rows[first].uploaded=now();
#endif
        for(;cursor<end;cursor++){
            if(session->stop || quit || getppid()==1) return false;
            while(confirmed+1<cursor && rows[confirmed+1].ready.load()){
                ++confirmed;
                if(rows[confirmed].presented<=0) return false;
                double dt=rows[confirmed].presented-rows[first].presented;
                int lag=int(llround(dt*100))-(confirmed-first);
                if(session->lockPhase && lag>skipped) skipped=lag;
            }
            auto &r=rows[cursor];
            int slot=cursor+skipped;
            r.slot=slot-first+1;
            // Repeat the final blank when all waveform slots are exhausted.
            r.code=rows.requested(slot<end ? slot : end-1);
            if(!draw(r.code,&r)) return false;
            last=now();
        }
    }
    fprintf(stderr,"Idle redraws %d\n",redraws);
    return session->stop.load();
}
static bool run(int count) {
    const double end=now()+100;
    for(int i=0;i<50;i++) if (quit || !draw(0,nullptr)) return false;
    session->state=1;
    mark("ready");
    while(!session->written.load()) if (quit || session->stop || now()>end || !draw(0,nullptr)) return false;
    session->state=2;
    for(int i=0;i<30;i++) if (quit || !draw(0,nullptr)) return false;
    double ms=CVGetHostClockFrequency()*.001;
    thread_time_constraint_policy_data_t policy = {uint32_t(ms*10),uint32_t(ms),uint32_t(ms*3),true};
    auto kr=thread_policy_set(pthread_mach_thread_np(pthread_self()),THREAD_TIME_CONSTRAINT_POLICY,
                             (thread_policy_t)&policy,THREAD_TIME_CONSTRAINT_POLICY_COUNT);
    fprintf(stderr,"Realtime status %d\n",kr);
    int n=nt.load();
    if(n<20) return false;
    double period=(tick(n-1).output-tick(n-20).output)/19;
    if(fabs(period-.010)>.00015) return false;
    bool complete=true;
    for(int i=0;i<count;i++){
        if(session->stop || quit || session->written.load()<=i) {
            complete=false;
            fprintf(stderr,"Stopped or out of frames before %d\n",i+1);
            break;
        }
        if(!draw(rows[i].code,&rows[i])) {complete=false;break;}
    }
    thread_standard_policy_data_t ordinary{};
    thread_policy_set(pthread_mach_thread_np(pthread_self()),THREAD_STANDARD_POLICY,
                      (thread_policy_t)&ordinary,THREAD_STANDARD_POLICY_COUNT);
    // Flush the last callbacks with an unscored background.
    for(int i=0;i<50;i++) if (quit || !draw(0,nullptr)) return false;
    if(complete) mark("finished");
    return complete;
}
static bool save(int count) {
    if(clockFull) fprintf(stderr,"Core Video sample storage exhausted after %d ticks\n",nt.load());
    FILE *f=fopen("frames.csv","w");
    if (!f) return false;
    if(session->live) fprintf(f,"Slot,");
    fprintf(f,"Code,Start,Acquired,Commit,Presented,Notified,Callback\n");
    int good=0;
    for(int i=0;i<count;i++){
        if(i%8192==0) ++session->saveProgress;
        auto &r=rows[i]; bool ok=r.ready.load();
        good+=ok && r.presented>0;
        if(session->live) fprintf(f,"%d,",r.slot);
        fprintf(f,"%d,%.9f,%.9f,%.9f,%.9f,%.9f,%d\n",r.code,r.start,r.acquired,r.commit,ok?r.presented:0,ok?r.notified:0,ok);
    }
    fclose(f);
#ifdef TE_GAZE_PROFILE
    if(session->live){
        f=fopen("stages.csv","wx");
        if(!f) return false;
        fprintf(f,"Sequence,ReadStart,ReadEnd,Published,Received,Uploaded,GPUStart,GPUEnd,Completed\n");
        for(int i=0;i<count;i++){
            if(i%8192==0) ++session->saveProgress;
            auto &r=rows[i];
            bool valid=r.gpuDone.load();
            fprintf(f,"%d,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f,%d\n",i+1,
                    r.readStart,r.readEnd,r.published,r.received,r.uploaded,
                    valid?r.gpuStart:0,valid?r.gpuEnd:0,valid);
        }
        fclose(f);
    }
#endif
    if(session->live){
        f=fopen("predictions.csv","wx");
        if(!f) return false;
        fprintf(f,"FrameID,PredictedSecs,PresentedSecs\n");
        for(int i=0;i<count;i++) {
            if(i%8192==0) ++session->saveProgress;
            if(!rows[i].ahead) continue;
            double reported=rows[i].ready.load() ? rows[i].presented : 0;
            fprintf(f,"%d,%.9f,%.9f\n",i+1,rows[i].estimate,reported);
        }
        fclose(f);
    }
    f=fopen("clock.csv","w");
    if(!f) return false;
    fprintf(f,"CallbackSecs,NowSecs,OutputSecs\n");
    for(int i=0;i<nt;i++) {
        if(i%8192==0) ++session->saveProgress;
        auto &t=tick(i);
        fprintf(f,"%.9f,%.9f,%.9f\n",t.callback,t.now,t.output);
    }
    fclose(f);
    fprintf(stderr,"Positive presentation times %d / %d, CV samples %d\n",good,count,nt.load());
    return true;
}
int main(int argc,char **argv) {
 @autoreleasepool {
    if(argc!=2 || chdir(argv[1])) return 2;
    if(!freopen("host.log","w",stderr)) return 2;
    int fd=open("session.bin",O_RDWR);
    struct stat st{};
    if(fd<0 || fstat(fd,&st) || (st.st_size!=sizeof(Session) && st.st_size!=liveHeader+blockBytes)) return 2;
    size_t header=st.st_size==sizeof(Session) ? sizeof(Session) : liveHeader;
    void *mem=mmap(nullptr,header,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
    if(mem==MAP_FAILED) return 2;
    session=static_cast<Session*>(mem);
    int count=session->count;
    if(session->images<0 || session->images>32 || !allocateSamples(&ticks,0)) return 2;
    rows.fd=fd;
    if(session->live) {
        if(header!=liveHeader || count!=blockSize || !rows.append(false)) return 2;
        session->mappedBlocks=1;
    } else {
        if(header!=sizeof(Session) || count<1 || count>capacity) return 2;
        rows.diagnostic=session->diagnostic;
    }
    id activity=[NSProcessInfo.processInfo beginActivityWithOptions:NSActivityLatencyCritical|NSActivityUserInitiated reason:@"Measure external display timing"];
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    [NSApp finishLaunching];
    NSScreen *external=nil;
    for(NSScreen *screen in NSScreen.screens)
        if ([screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue]==2) external=screen;
    auto mode=CGDisplayCopyDisplayMode(2);
    if(!external || !CGDisplayIsBuiltin(CGMainDisplayID()) || CGDisplayIsBuiltin(2) || !mode || fabs(CGDisplayModeGetRefreshRate(mode)-100)>.2 ||
       CGDisplayModeGetPixelWidth(mode)!=3440 || CGDisplayModeGetPixelHeight(mode)!=1440) {
        fprintf(stderr,"Expected external screen ID 2 at 3440x1440 100 Hz\n"); return 3;
    }
    CGDisplayModeRelease(mode);
    if (CGDisplayCapture(2)!=kCGErrorSuccess) {fprintf(stderr,"Capture failed\n");return 9;}
    NSWindow *w=[[NSWindow alloc] initWithContentRect:external.frame styleMask:NSWindowStyleMaskBorderless
                         backing:NSBackingStoreBuffered defer:NO];
    w.releasedWhenClosed=NO; w.opaque=YES; w.hasShadow=NO;
    w.level=CGShieldingWindowLevel()+10;
    if(session->live) w.backgroundColor=NSColor.blackColor;
    w.ignoresMouseEvents=YES;
    w.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
    id<MTLDevice> gpu=MTLCreateSystemDefaultDevice();
    queue=[gpu newCommandQueue];
    layer=[CAMetalLayer layer];
    layer.device=gpu; layer.pixelFormat=MTLPixelFormatBGRA8Unorm;
    layer.opaque=YES; layer.displaySyncEnabled=YES; layer.maximumDrawableCount=3;
    layer.framebufferOnly=YES; layer.presentsWithTransaction=NO;
    w.contentView.layer=layer; w.contentView.wantsLayer=YES;
    layer.drawableSize=CGSizeMake(3440,1440);
    NSError *err=nil;
    auto lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:shader] options:nil error:&err];
    if(!lib){NSLog(@"%@",err);return 4;}
    auto desc=[MTLRenderPipelineDescriptor new];
    desc.vertexFunction=[lib newFunctionWithName:@"vertexMain"];
    desc.fragmentFunction=[lib newFunctionWithName:@"pixelMain"];
    desc.colorAttachments[0].pixelFormat=layer.pixelFormat;
    pipeline=[gpu newRenderPipelineStateWithDescriptor:desc error:&err];
    if(!pipeline){NSLog(@"%@",err);return 4;}
    MTLTextureDescriptor *dummy=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:1 height:1 mipmapped:NO];
    images[0]=[gpu newTextureWithDescriptor:dummy];
    MTKTextureLoader *loader=[[MTKTextureLoader alloc] initWithDevice:gpu];
    for(int k=1;k<=session->images;k++){
        NSString *name=[NSString stringWithFormat:@"img%02d.png",k];
        NSURL *url=[NSURL fileURLWithPath:name];
        images[k]=[loader newTextureWithContentsOfURL:url options:@{MTKTextureLoaderOptionSRGB:@NO} error:&err];
        if(!images[k] || images[k].width>3440 || images[k].height>1440) {
            NSLog(@"Invalid or oversized image %@ %@",name,err); return 8;
        }
    }
    if(session->live) {
        auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:width height:height mipmapped:NO];
        d.storageMode=MTLStorageModeShared;
        for(int j=1;j<=maxImages;j++){
            images[j]=[gpu newTextureWithDescriptor:d];
            if(!images[j]) return 8;
        }
    }
    NSWindow *cover=[[NSWindow alloc] initWithContentRect:NSScreen.screens.firstObject.frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    cover.releasedWhenClosed=NO; cover.backgroundColor=NSColor.blackColor; cover.opaque=YES;
    cover.level=NSMainMenuWindowLevel+1; cover.ignoresMouseEvents=YES;
    if(session->cover) [cover orderFrontRegardless];
    [w orderFrontRegardless]; [CATransaction flush];
    CVDisplayLinkRef dl=nil;
    if(CVDisplayLinkCreateWithCGDisplay(2,&dl) || CVDisplayLinkSetOutputCallback(dl,collect,NULL) ||
       CVDisplayLinkStart(dl)) return 5;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{
        @autoreleasepool {
            bool ok=session->live ? runLive() : run(count);
            CVDisplayLinkStop(dl);
            result=save(session->live ? session->written.load() : count) && ok ? 0 : 6;
            done=true;
        }
    });
    while(!done) {
        @autoreleasepool {
            NSEvent *ev=[NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:.01]
                                  inMode:NSDefaultRunLoopMode dequeue:YES];
            if (ev && ev.type==NSEventTypeKeyDown && ev.keyCode==53) quit=true;
            if (ev) [NSApp sendEvent:ev];
        }
    }
    [cover orderOut:nil]; [cover close]; [w orderOut:nil]; [w close]; CVDisplayLinkRelease(dl);
    CGDisplayRelease(2);
    [NSProcessInfo.processInfo endActivity:activity];
    session->state=result==0 ? 3 : -1;
    return result;
 }
}
