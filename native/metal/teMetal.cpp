// MATLAB owns this lightweight client. Cocoa, GPU and callbacks live in
// a separate executable, so a failed presentation cannot unwind into MATLAB.
#define GL_SILENCE_DEPRECATION
#include <OpenGL/OpenGL.h>
#include <OpenGL/gl.h>
#include "mex.h"
static size_t mappedBytes;
#include "MetalSession.h"
#include "teMetalSerial.h"
#ifdef TE_GAZE_PROFILE
#include <time.h>
static double hostSeconds() {return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)*1e-9;}
static double readStart[maxImages],readEnd[maxImages];
#endif
#include <cmath>
#include <cstdio>
#include <cstring>
#include <new>
#include <fcntl.h>
#include <unistd.h>
#include <spawn.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <dlfcn.h>
#include <cerrno>
#include <signal.h>
#include <crt_externs.h>

static Session *session=nullptr;
static FrameStore records;
static pid_t pid=-1;
static int delivered=0;
static bool registered=false;
static void require(bool good,const char *msg) {
    if (!good) mexErrMsgIdAndTxt("teMetal:Invalid","%s",msg);
}
static int number(const mxArray *a,int low,int high) {
    require(mxIsDouble(a)&&!mxIsComplex(a)&&mxGetNumberOfElements(a)==1,"Expected double scalar.");
    double x=mxGetScalar(a);
    require(x>=low && x<=high && floor(x)==x,"Invalid setting.");
    return int(x);
}
static bool alive() {
    if(pid<=0) return false;
    int status=0;
    pid_t r=waitpid(pid,&status,WNOHANG);
    if (r==0 || (r<0 && errno==EINTR)) return true;
    pid=-1;
    return false;
}
// Reserve the entire command before publishing any of it. Keep the old
// mappings valid even if allocation fails or a previous frame is in flight.
static void reserveFrames(int start,size_t n) {
    require(n && n<=size_t(maxLive-start),"Empty request or frame ID range exhausted.");
    int needed=1+(start+int(n)-1)/blockSize;
    if(needed<=session->mappedBlocks.load()) return;
    while(records.blocks<needed) {
        require(serial.reserveBlock(records.blocks),"Could not grow the serial marker plan.");
        require(records.append(true),"Could not grow Metal frame storage. Check free disk space and memory.");
    }
    session->requestedBlocks=needed;
    for(int i=0;i<10000 && session->mappedBlocks<needed;i++) {
        if(i%100==0) require(alive() && session->state==1,"Metal host failed during growth. Inspect host.log.");
        usleep(500);
    }
    require(session->mappedBlocks>=needed,"Timed out growing Metal frame storage.");
}
static void closeHost() {
    if(!session) return;
    session->stop=true;
    serial.shutdown();
    // A long session can spend more than the old 2.5 s timeout writing CSV.
    int progress=session->saveProgress.load();
    for(int idle=0;idle<1000 && alive();++idle) {
        usleep(10000);
        int current=session->saveProgress.load();
        if(current!=progress) { progress=current; idle=0; }
    }
    if(alive()) {
        kill(pid,SIGTERM);
        while(waitpid(pid,nullptr,0)<0 && errno==EINTR) {}
        pid=-1;
    }
    records.clear();
    munmap(session,mappedBytes); session=nullptr; delivered=0;
}
static void openHost(const mxArray **args,bool live) {
    require(!session,"Close the previous session first.");
    char folder[2048],path[2140],exe[4096];
    require(mxIsChar(args[1]) && !mxGetString(args[1],folder,sizeof folder) && folder[0]=='/',"Supply an absolute output folder.");
    int count=live?blockSize:number(args[2],1,capacity);
    int images=live?0:number(args[3],0,32), cover=live?0:number(args[4],0,1);
    Dl_info info;
    require(dladdr((void*)&openHost,&info) && strlen(info.dli_fname)<4000,"Cannot locate MEX.");
    strcpy(exe,info.dli_fname);
    char *base=strrchr(exe,'/');
    require(base!=nullptr,"Missing MEX path.");
    strcpy(base+1,"teMetalHost");
    require(access(exe,X_OK)==0,"Build teMetalHost beside teMetal first.");
    const char *outputs[]={"frames.csv","clock.csv","host.log","ready","finished","metal.mat","stages.csv"};
    for(const char *name:outputs) {
        snprintf(path,sizeof path,"%s/%s",folder,name);
        require(access(path,F_OK)!=0,"Output files already exist. Use a fresh session folder.");
    }
    snprintf(path,sizeof path,"%s/session.bin",folder);
    int fd=open(path,O_CREAT|O_EXCL|O_RDWR|O_CLOEXEC,0600);
    require(fd>=0,"Use a new, writable session folder.");
    void *map=MAP_FAILED;
    mappedBytes=live?liveHeader:sizeof(Session);
    if(!ftruncate(fd,mappedBytes)) map=mmap(nullptr,mappedBytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
    if(map==MAP_FAILED) { close(fd); unlink(path); }
    require(map!=MAP_FAILED,"Could not map session.");
    records.fd=fd;
    session=new(map) Session{};
    session->live=live;
    session->count=count; session->images=images; session->cover=cover;
    if(live) {
        if(!records.append(true)) {
            closeHost(); unlink(path);
            mexErrMsgIdAndTxt("teMetal:Open","Could not allocate the first Metal frame block.");
        }
        session->requestedBlocks=1;
    } else records.diagnostic=session->diagnostic;
    char *argv[]={exe,folder,nullptr};
    pid_t child=-1;
    int err=posix_spawn(&child,exe,nullptr,nullptr,argv,*_NSGetEnviron());
    if(err){closeHost();mexErrMsgIdAndTxt("teMetal:Launch","%s",strerror(err));}
    pid=child;
    if(!registered){mexAtExit(closeHost);registered=true;}
    for(int i=0;i<1200 && session->state==0 && alive();i++) usleep(10000);
    if(live) unlink(path);
    if(session->state!=1){closeHost();mexErrMsgIdAndTxt("teMetal:Open","Renderer failed to arm. Check display mode, assets and host.log.");}
}
void mexFunction(int nl,mxArray **out,int nr,const mxArray **in) {
    char cmd[32];
    require(nr && mxIsChar(in[0]) && !mxGetString(in[0],cmd,sizeof cmd),"Use open, submit, poll or close.");
#ifdef TE_GAZE_PROFILE
    if(!strcmp(cmd,"profileTime")){
        require(nl==1 && nr==1,"Supply no arguments and one output.");
        out[0]=mxCreateDoubleScalar(hostSeconds());
        return;
    }
#endif
    if(!strcmp(cmd,"live")){
        require(nr==2 && !nl,"teMetal('live', folder)");
        openHost(in,true);
        return;
    }
    if(!strcmp(cmd,"open")){
        require(nr==5 && !nl,"teMetal('open', folder, count, images, cover)");
        openHost(in,false);
        return;
    }
    if(!strcmp(cmd,"close")){
        require(nr==1 && !nl,"teMetal('close')");
        closeHost(); return;
    }
    require(session,"Open a session first.");
    int state=session->state.load();
    if(state<3 && !alive()) state=session->state.load();
    require(state>=1 && (pid>0 || state==3),"Host exited or queue ran dry. Inspect session logs.");
    if(serial.fault) mexErrMsgIdAndTxt("tePresenter:EEGRelayFailure","Native serial write or display confirmation failed.");
    if(!strcmp(cmd,"serialOpen")){
        char path[1024];
        require(session->live && nr==3 && !nl && delivered==session->written &&
            serial.fd<0 && mxIsChar(in[1]) && !mxGetString(in[1],path,sizeof path),"Open one serial relay on an idle live session.");
        int baud=number(in[2],9600,115200);
        require(baud==9600 || baud==57600 || baud==115200,"Unknown trigger protocol.");
        require(serial.attach(path,baud,session,&records,delivered),"Cannot open exclusive serial port.");
        return;
    }
    if(!strcmp(cmd,"serialWrite")){
        require(nr==2 && nl==1 && delivered==session->written,"Cannot interleave immediate and scheduled hardware writes.");
        MarkerWrite entry{number(in[1],1,255)};
        if(!serial.send(entry)) {
            serial.fault=true;
            mexErrMsgIdAndTxt("tePresenter:EEGRelayFailure","Native write failed.");
        }
        out[0]=mxCreateDoubleScalar(entry.complete);
        return;
    }
    if(!strcmp(cmd,"receipt")){
        require(nr==2 && nl==1 && serial.fd>=0,"Expected a serial event slot.");
        int group=number(in[1],0,session->written);
        int k=(group ? group : delivered)-1;
        require(k>=0 && k<delivered && serial.done(k) && !serial.plan[k/blockSize].empty(),
            "Serial write has not completed.");
        auto &events=serial.slot(k).events;
        out[0]=mxCreateDoubleMatrix(3,events.size(),mxREAL);
        double *x=mxGetPr(out[0]);
        for(const auto &e:events) { *x++=e.code; *x++=e.before; *x++=e.complete; }
        return;
    }
    bool ahead=!strcmp(cmd,"ahead");
    if(session->live && (ahead || !strcmp(cmd,"capture"))){
        int pos=session->written.load();
        require(!nl && (ahead ? nr==1 && pos-delivered<=1 :
            nr==2 && delivered==pos),"Invalid capture or pending frame count.");
        // Reuse a texture only after its previous drawable has been confirmed.
        int k=ahead ? pos%3 : number(in[1],1,maxImages)-1;
        require(CGLGetCurrentContext()!=nullptr,"Enter the PTB OpenGL context first.");
        if(ahead) reserveFrames(pos,1);
        GLint v[4], pack, skip, skipRows, bound;
        glGetIntegerv(GL_VIEWPORT,v);
        glGetIntegerv(GL_PACK_ROW_LENGTH,&pack);
        glGetIntegerv(GL_PACK_SKIP_PIXELS,&skip);
        glGetIntegerv(GL_PACK_SKIP_ROWS,&skipRows);
        glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING,&bound);
        require(!bound && !skip && !skipRows && !pack && v[2]==width && v[3]==height && glGetError()==GL_NO_ERROR,
                "Unexpected OpenGL state or external display size.");
#ifdef TE_GAZE_PROFILE
        readStart[k]=hostSeconds();
#endif
        glReadPixels(0,0,width,height,GL_BGRA,GL_UNSIGNED_INT_8_8_8_8_REV,session->pixels(k));
#ifdef TE_GAZE_PROFILE
        readEnd[k]=hostSeconds();
#endif
        require(glGetError()==GL_NO_ERROR,"Failed to read PTB back buffer.");
        session->version[k]++;
        if(ahead) {
            auto &r=records[pos];
            r.ahead=true;
#ifdef TE_GAZE_PROFILE
            r.readStart=readStart[k]; r.readEnd=readEnd[k]; r.published=hostSeconds();
#endif
            records.requested(pos)=k+1;
            session->written=pos+1;
        }
        return;
    }
#ifdef TE_GAZE_PROFILE
    if(session->live && !strcmp(cmd,"select")){
        // The diagnostic may select already uploaded textures while one
        // presentation is outstanding. It never rewrites those textures.
        require(nr==2 && !nl,"Select a single preloaded image.");
        int k=number(in[1],1,maxImages);
        int pos=session->written.load();
        require(pos-delivered<=1 && delivered>0 &&
                session->version[k-1]>0,"Warm the images and drain the previous request.");
        reserveFrames(pos,1);
        records.requested(pos)=k;
        records[pos].published=hostSeconds();
        session->written=pos+1;
        return;
    }
#endif
    if(session->live && !strcmp(cmd,"play")){
        require((nr==2 || nr==5) && !nl && mxIsDouble(in[1]) && !mxIsComplex(in[1]) && !mxIsSparse(in[1]),
                "Supply a sequence of captured image numbers.");
        int start=session->written.load();
        size_t n=mxGetNumberOfElements(in[1]);
        require(start==delivered,"Drain the previous sequence.");
        reserveFrames(start,n);
        auto codes=mxGetPr(in[1]);
        for(size_t j=0;j<n;j++){
            double x=codes[j];
            require(x>=1 && x<=maxImages && floor(x)==x && session->version[int(x)-1]>0,"Image has not been captured.");
            records.requested(start+j)=int(x);
        }
#ifdef TE_GAZE_PROFILE
        require(n==1,"Profile only one synchronous frame per submission.");
        auto &f=records[start];
        int k=records.requested(start)-1;
        f.readStart=readStart[k]; f.readEnd=readEnd[k];
        f.published=hostSeconds();
#endif
        session->lockPhase=nr==2 || number(in[2],0,1);
        if(nr==5){
            require(mxIsDouble(in[3]) && !mxIsSparse(in[3]) && !mxIsComplex(in[3]) &&
                mxGetNumberOfElements(in[3])==n && mxIsDouble(in[4]) && !mxIsSparse(in[4]) &&
                !mxIsComplex(in[4]) && mxGetN(in[4])==n,"Invalid marker plan.");
            size_t rows=mxGetM(in[4]);
            require(!rows || serial.fd>=0,"Open the native serial relay first.");
            auto groups=mxGetPr(in[3]), values=mxGetPr(in[4]);
            for(size_t j=0;j<n;j++){
                double g=groups[j];
                require(g>=1 && g<=j+1 && g==floor(g) && (g==j+1 || (j && g==groups[j-1])),"Invalid event interval.");
                if(serial.fd<0) continue;
                auto &slot=serial.slot(start+int(j));
                slot.first=int(g); slot.events.clear();
                for(size_t k=0;k<rows;k++){
                    double v=values[j*rows+k];
                    if(v==0) continue;
                    require(v>=1 && v<=255 && floor(v)==v && g==j+1,"Invalid serial code or slot.");
                    slot.events.push_back({int(v)});
                }
            }
        }
        session->written=start+int(n);
        return;
    }
    if(!session->live && !strcmp(cmd,"submit")){
        require(nr==2 && !nl && state<3 && mxIsDouble(in[1]) && !mxIsSparse(in[1]) &&
                !mxIsComplex(in[1]) && (mxGetM(in[1])==1 || mxGetN(in[1])==1),"Submit a real double vector.");
        int start=session->written.load();
        size_t n=mxGetNumberOfElements(in[1]);
        require(n && n<=size_t(session->count-start),"Queue capacity exceeded or input empty.");
        auto codes=mxGetPr(in[1]);
        for(size_t i=0;i<n;i++){
            double x=codes[i];
            require(x>=-session->images && x<=8192 && floor(x)==x,"Invalid stimulus code.");
        }
        for(size_t i=0;i<n;i++) records[start+i].code=int(codes[i]);
        session->written=start+int(n);
        return;
    }
    if(session->live && !strcmp(cmd,"predict")){
        require(nr==1 && nl==2 && delivered+1==session->written &&
                records[delivered].ahead,"Confirm the preceding frame first.");
        auto &r=records[delivered];
        for(int i=0;i<10000 && !r.prefetched.load();++i){
            if(i%100==0) require(alive(),"Metal host exited during prefetch.");
            usleep(80);
        }
        require(r.prefetched.load(),"Drawable prefetch timed out.");
        double tick=session->outputNs.load()*1e-9;
        double dt=session->periodNs.load()*1e-9;
        double now=SerialMarkers::now();
        double estimate=mxGetNaN();
        // A tick describes the display, not the image. Stay at least one
        // refresh past submission on this Mac, and after the prior onset.
        // Ask MATLAB to wait on stale clocks, completed frames or serial I/O.
        if(serial.fd<0 && !r.ready.load() && dt>0 && tick>now-.002 && tick<now+.016) {
            double earliest=fmax(now,r.commit+dt);
            if(delivered) earliest=fmax(earliest,records[delivered-1].presented+.5*dt);
            estimate=tick+ceil((earliest-tick)/dt)*dt;
            r.estimate=estimate;
        }
        out[0]=mxCreateDoubleScalar(estimate);
        out[1]=mxCreateDoubleScalar(delivered+1);
        return;
    }
    if(session->live && !strcmp(cmd,"wait")){
        require(nr==1 && nl==1 && delivered<session->written,"No pending frame.");
        auto &r=records[delivered];
        for(int i=0; i<10000 && (!r.ready.load() || !serial.done(delivered)) && !serial.fault; ++i){
            if(i%100==0) require(alive(),"Metal host exited.");
            usleep(100);
        }
        if(serial.fault || !serial.done(delivered)) mexErrMsgIdAndTxt("tePresenter:EEGRelayFailure","Unconfirmed hardware marker.");
        require(r.ready.load() && r.presented>0,"No confirmed Metal presentation.");
        out[0]=mxCreateDoubleScalar(r.presented);
        ++delivered;
        return;
    }
    require(!strcmp(cmd,"poll") && nr==1 && nl==2,"[rows,state] = teMetal('poll')");
    int end=delivered;
    int published=session->written.load();
    while(end<published && records[end].ready.load() && serial.done(end)) end++;
    if(!session->live && state==3) end=session->count;
    int n=end-delivered;
    out[0]=mxCreateDoubleMatrix(n,session->live?9:8,mxREAL);
    double *data=mxGetPr(out[0]);
    for(int i=0;i<n;i++){
        auto &f=records[delivered+i];
        bool ready=f.ready.load();
        data[i]=delivered+i+1; data[i+n]=f.code; data[i+2*n]=f.start;
        data[i+3*n]=f.acquired; data[i+4*n]=f.commit;
        data[i+5*n]=ready?f.presented:0; data[i+6*n]=ready?f.notified:0;
        data[i+7*n]=ready;
        if(session->live) data[i+8*n]=f.slot;
    }
    delivered=end;
    out[1]=mxCreateDoubleScalar(state);
}
