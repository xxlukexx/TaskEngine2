#pragma once
// Mac test backend. A dedicated writer observes the host's release of each
// drawable result. It never calls MATLAB, touches PTB, or waits on a preview.
#include <termios.h>
#include <unistd.h>
#include <fcntl.h>
#include <cstdio>
#include <thread>
#include <vector>
#include <time.h>
#include <sys/ioctl.h>

struct MarkerWrite {
    int code = 0;
    double before = 0, complete = 0;
};
struct SerialMarkers {
    int fd = -1, baud = 0;
    termios original{};
    std::thread worker;
    std::atomic<bool> stop{false}, fault{false};
    std::atomic<int> processed{0};
    struct Slot {
        int first = 0;
        std::vector<MarkerWrite> events;
    };
    // Never move a slot while the serial thread is waiting on its drawable.
    std::vector<Slot> plan[TE_MAX_BLOCKS];
    Slot &slot(int i) { return plan[i/blockSize][i%blockSize]; }
    bool reserveBlock(int b) {
        if(fd<0) return true;
        try { plan[b].resize(blockSize); }
        catch (...) { return false; }
        return true;
    }
    double lowUntil = 0;
    static double now() { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)*1e-9; }

    bool send(MarkerWrite &m) {
        // Raw Nijmegen byte, Ghent Axxx, or GEN2020 byte/zero pulse.
        if (fd<0 || fault) return false;
        char bytes[5]={char(m.code)};
        int size=1;
        if (baud==9600) size=snprintf(bytes,sizeof bytes,"A%03d",m.code);
        while (now()<lowUntil) usleep(50);
        m.before=now();
        if (write(fd,bytes,size)!=size || tcdrain(fd)) return false;
        m.complete=now();
        if (baud==57600) {
            usleep(1000);
            if (write(fd,"\0",1)!=1 || tcdrain(fd)) return false;
            lowUntil=now()+.001;
        }
        return true;
    }
    void watch(Session *s, FrameStore *records, int i) {
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE,0);
        while (!stop && !s->stop) {
            int end=s->written.load();
            if (i>=end) { usleep(100); continue; }
            int start=i, previous=0;
            for (;i<end && !stop && !s->stop;i++) {
                auto &r=(*records)[i];
                while (!r.ready.load() && !stop && !s->stop) usleep(50);
                if (stop || s->stop) return;
                if (!(r.presented>0) || r.slot<1) { fault=true; return; }
                {
                    int effective=r.slot<end-start ? r.slot : end-start;
                    int group=slot(start+effective-1).first;
                    if (group && group!=previous) {
                        for(auto &m:slot(start+group-1).events) {
                            if(stop || s->stop) return;
                            if(!send(m)) { fault=true; return; }
                        }
                    }
                    previous=group;
                }
                processed=i+1;
            }
        }
    }
    void shutdown() {
        stop=true;
        if(worker.joinable()) worker.join();
        if(fd>=0) {
            tcsetattr(fd,TCSANOW,&original);
            close(fd);
            fd=-1;
        }
        for(auto &block:plan) std::vector<Slot>().swap(block);
    }
    bool attach(const char *path,int rate,Session *s,FrameStore *records,int start) {
        int port=open(path,O_RDWR|O_NOCTTY|O_NONBLOCK|O_CLOEXEC);
        if(port<0) return false;
        if(tcgetattr(port,&original) || ioctl(port,TIOCEXCL)<0) { close(port); return false; }
        termios settings=original;
        cfmakeraw(&settings);
        settings.c_cflag &= ~(CSTOPB|CRTSCTS);
        settings.c_cflag |= CLOCAL|CREAD;
        if(cfsetspeed(&settings,rate) || tcsetattr(port,TCSANOW,&settings)) {
            close(port); return false;
        }
        fd=port; baud=rate; stop=false; fault=false; processed=start;
        if (baud==57600 && (write(fd,"\0",1)!=1 || tcdrain(fd))) { shutdown(); return false; }
        lowUntil=now()+.001;
        for(int b=start/blockSize;b<records->blocks;b++) {
            if(!reserveBlock(b)) { shutdown(); return false; }
        }
        try {
            worker=std::thread(&SerialMarkers::watch,this,s,records,start);
        } catch (...) { shutdown(); return false; }
        return true;
    }
    bool done(int index) const { return fd<0 || processed.load()>index; }
};
static SerialMarkers serial;
