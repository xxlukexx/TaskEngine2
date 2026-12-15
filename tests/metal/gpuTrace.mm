// Diagnostic only. AGX AppUsage properties are specific to this machine.
// Snapshot window owners once. Never sample titles or window content.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <IOKit/IOKitLib.h>
#include <vector>
#include <cstdio>
#include <unistd.h>
#include <map>
#include <string>

struct Client {
    io_object_t entry;
    uint64_t registryID;
    int pid;
    std::string name;
    std::map<int,std::pair<uint64_t,uint64_t>> prev;
};
static double now(){return CACurrentMediaTime();}
static void windows(){
    NSArray *list=CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly,kCGNullWindowID));
    if (!list) return;
    FILE *f=fopen("windows.csv","wx");
    if(!f) return;
    fprintf(f,"Time,PID,App,Layer,X,Y,W,H\n");
    for(NSDictionary *w in list){
        CGRect r;
        if(!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds],&r)) continue;
        NSString *owner=[w[(id)kCGWindowOwnerName] stringByReplacingOccurrencesOfString:@"," withString:@" "];
        fprintf(f,"%.9f,%d,%s,%d,%.0f,%.0f,%.0f,%.0f\n",now(),[w[(id)kCGWindowOwnerPID] intValue],
            owner.UTF8String,[w[(id)kCGWindowLayer] intValue],r.origin.x,r.origin.y,r.size.width,r.size.height);
    }
    fclose(f);
}
int main(int argc,char **argv){
 @autoreleasepool{
    if(argc!=4 || chdir(argv[1])) return 1;
    double dt=atof(argv[2])*.001, limit=atof(argv[3]);
    if(dt<.002 || dt>1 || limit<.1 || limit>180) return 2;
    FILE *f=fopen("gpu.csv","wx"), *timing=fopen("sampling.csv","wx");
    if(!f||!timing) return 3;
    fprintf(f,"Sample,PID,App,Client,Slot,LastSubmit,Total,Delta,First\n");
    fprintf(timing,"Start,Finish,Slots\n");
    io_iterator_t it;
    if(IORegistryCreateIterator(kIOMainPortDefault,kIOServicePlane,kIORegistryIterateRecursively,&it)) return 4;
    std::vector<Client> clients;
    while(io_object_t service=IOIteratorNext(it)){
        io_name_t cls;
        if(IOObjectGetClass(service,cls) || strcmp(cls,"AGXDeviceUserClient")) {IOObjectRelease(service);continue;}
        NSString *info=CFBridgingRelease(IORegistryEntryCreateCFProperty(service,CFSTR("IOUserClientCreator"),NULL,0));
        uint64_t idnum=0;
        int pid=0;
        if(info && sscanf(info.UTF8String,"pid %d,",&pid)==1 && !IORegistryEntryGetRegistryEntryID(service,&idnum)){
            NSString *name=[[info componentsSeparatedByString:@", "] lastObject];
            clients.push_back({service,idnum,pid,[[name stringByReplacingOccurrencesOfString:@"," withString:@" "] UTF8String],{}});
        }else IOObjectRelease(service);
    }
    IOObjectRelease(it);
    windows();
    double start=now(),next=start;
    int n=0;
    while(now()<start+limit && (n%10 || access("finished",F_OK)!=0)){
        @autoreleasepool{
            double before=now();
            int slots=0;
            for(auto &c:clients) {
                NSArray *usage=CFBridgingRelease(IORegistryEntryCreateCFProperty(c.entry,CFSTR("AppUsage"),NULL,0));
                int index=0;
                for(NSDictionary *q in usage){
                    int k=index++;
                    if(!q[@"lastSubmittedTime"] || !q[@"accumulatedGPUTime"]) continue;
                    slots++;
                    uint64_t t=[q[@"lastSubmittedTime"] unsignedLongLongValue];
                    uint64_t g=[q[@"accumulatedGPUTime"] unsignedLongLongValue];
                    bool first=!c.prev.count(k);
                    auto &p=c.prev[k];
                    if(!first && t==p.first && g==p.second) continue;
                    fprintf(f,"%.9f,%d,%s,%llu,%d,%.9f,%llu,%lld,%d\n",now(),c.pid,c.name.c_str(),
                        c.registryID,k,t*1e-9,g,first?0:(int64_t)g-(int64_t)p.second,first);
                    p={t,g};
                }
            }
            if(n==0 && !slots) {fprintf(stderr,"No AGX counters accessible (%zu clients)\n",clients.size());return 5;}
            fprintf(timing,"%.9f,%.9f,%d\n",before,now(),slots);
            if(++n%100==0) {fflush(f);fflush(timing);}
            do {next+=dt;} while(next<=now());
            double remaining=next-now();
            if(remaining>0) usleep(remaining*1e6);
        }
    }
    for(auto &c:clients) IOObjectRelease(c.entry);
    fclose(f);fclose(timing);
    printf("Read %zu clients in %d samples\n",clients.size(),n);
    return 0;
 }
}
