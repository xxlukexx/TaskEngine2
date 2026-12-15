// Exercise the production boundary without waiting hours for a display.
// Map the same unlinked file twice, as the MEX and Metal host do.
#include "../../native/metal/MetalSession.h"
#include <cassert>
#include <chrono>
#include <cstdio>

int main() {
    static_assert(blockSize==2000000);
    FrameStore writer, renderer;
    char file[]="teGrowth.XXXXXX";
    writer.fd=mkstemp(file);
    assert(writer.fd>=0 && unlink(file)==0);
    renderer.fd=dup(writer.fd);
    assert(renderer.fd>=0 && writer.append(true) && renderer.append(false));
    RefreshSamples samples{};
    for(int i=0;i<blockSize;i++) {
        writer.requested(i)=1+i%maxImages;
        assert(recordSample(&samples,i,i,i+1,i+2));
        if(i==blockSize-1) break;
        renderer[i].presented=i+.5;
        renderer[i].ready=true;
    }
    // Simulate one callback pending when the next request needs space.
    Frame *pending=&renderer[blockSize-1];
    auto start=std::chrono::steady_clock::now();
    assert(writer.append(true) && renderer.append(false));
    double ms=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-start).count();
    writer.requested(blockSize)=1;
    assert(!renderer[blockSize].ready && !renderer[blockSize].prefetched);
    assert(recordSample(&samples,blockSize,blockSize,blockSize+1,blockSize+2));
    pending->presented=blockSize-.5;
    pending->ready=true;
    renderer[blockSize].presented=blockSize+.5;
    renderer[blockSize].ready=true;
    for(int i=0;i<=blockSize;i++) {
        assert(writer[i].ready && writer[i].presented==i+.5);
        assert(renderer.requested(i)==1+i%maxImages);
        assert(samples.block[i/blockSize][i%blockSize].output==i+2);
    }
    printf("Verified %d frame records and ticks. Mapping growth %.2f ms.\n",blockSize+1,ms);
    writer.clear();
    renderer.clear();
    freeSamples(&samples);
}
