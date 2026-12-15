#pragma once
#include <atomic>
#include <cstdint>
#include <new>
#include <sys/mman.h>
#include <unistd.h>
#include "RefreshSamples.h"

// A single-producer queue. A frame number is never reused.
// The MATLAB thread owns inputs. Each drawable publishes only its own result.
constexpr int capacity = 8191;
constexpr int width=3440, height=1440, stride=width*4, bytes=stride*height;
constexpr int blockSize=TE_BLOCK_SIZE;
constexpr int maxLive=TE_MAX_BLOCKS*blockSize;
constexpr int maxImages=8;
struct Frame {
    int slot;
    int code;
    double start, acquired, commit, presented, notified;
    std::atomic<bool> ready{false};
    bool ahead=false;
    std::atomic<bool> prefetched{false};
    double estimate=0;
#ifdef TE_GAZE_PROFILE
    // All stamps are in host seconds. The GPU completion callback is
    // independent of the later drawable presentation callback.
    double readStart, readEnd, published, received, uploaded;
    double gpuStart, gpuEnd;
    std::atomic<bool> gpuDone{false};
#endif
};
struct Session {
    int count, images, cover;
    std::atomic<int> written{0}, state{0};
    std::atomic<bool> stop{false};
    // External display clock, independent of the diagnostic log.
    std::atomic<int64_t> outputNs{0}, periodNs{0};
    bool live;
    bool lockPhase=true;
    std::atomic<int> requestedBlocks{0}, mappedBlocks{0}, saveProgress{0};
    int version[maxImages]{};
    Frame diagnostic[capacity]; // The fixed-length standalone test.
    // The live mapping includes maxImages BGRA composites after the header.
    unsigned char *pixels(int i) {return reinterpret_cast<unsigned char*>(this+1)+i*bytes;}
};

// Append mappings to the same unlinked file. Both processes keep their own
// pointers. A drawable callback can safely finish in an earlier block.
struct FrameBlock {
    Frame frames[blockSize];
    int requested[blockSize];
};
static constexpr size_t pageAligned(size_t n) { return (n+16383) & ~size_t(16383); }
constexpr size_t liveHeader=pageAligned(sizeof(Session)+maxImages*bytes);
constexpr size_t blockBytes=pageAligned(sizeof(FrameBlock));
struct FrameStore {
    int fd=-1, blocks=0;
    FrameBlock *block[TE_MAX_BLOCKS]{};
    Frame *diagnostic=nullptr;

    bool append(bool creator) {
        if(blocks>=TE_MAX_BLOCKS) return false;
        off_t offset=liveHeader+blocks*blockBytes;
        if(creator && ftruncate(fd,offset+blockBytes)) return false;
        void *mem=mmap(nullptr,blockBytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,offset);
        if(mem==MAP_FAILED) return false;
        // New file extents are zero-filled. Construct the atomics only once.
        block[blocks++]=creator ? new(mem) FrameBlock : static_cast<FrameBlock*>(mem);
        return true;
    }
    Frame &operator[](int i) {
        return diagnostic ? diagnostic[i] : block[i/blockSize]->frames[i%blockSize];
    }
    int &requested(int i) { return block[i/blockSize]->requested[i%blockSize]; }
    void clear() {
        while(blocks) munmap(block[--blocks],blockBytes);
        if(fd>=0) close(fd);
        fd=-1;
        diagnostic=nullptr;
    }
};
static_assert(std::atomic<int>::is_always_lock_free && std::atomic<bool>::is_always_lock_free);
