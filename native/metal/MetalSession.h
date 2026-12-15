#pragma once
#include <atomic>
#include <cstdint>

// A bounded single-producer queue. A frame number is never reused.
// The MATLAB thread owns inputs. Each drawable publishes only its own result.
constexpr int capacity = 8191;
constexpr int width=3440, height=1440, stride=width*4, bytes=stride*height;
constexpr int maxLive=200000;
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
    // External display clock, independent of the bounded diagnostic log.
    std::atomic<int64_t> outputNs{0}, periodNs{0};
    bool live;
    bool lockPhase=true;
    int requested[maxLive];
    int version[maxImages]{};
    Frame frames[maxLive];
    // The live mapping includes maxImages BGRA composites after the header.
    unsigned char *pixels(int i) {return reinterpret_cast<unsigned char*>(this+1)+i*bytes;}
};
static_assert(std::atomic<int>::is_always_lock_free && std::atomic<bool>::is_always_lock_free);
