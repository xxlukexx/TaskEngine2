#pragma once
#include <stdlib.h>
#include <string.h>

// The display link can keep ticking while no frames are submitted. Each
// recorder therefore grows independently, with one writer per display link.
#ifdef TE_METAL_GROWTH_TEST
#define TE_BLOCK_SIZE 8
#else
#define TE_BLOCK_SIZE 2000000
#endif
#define TE_MAX_BLOCKS 1073  // Whole production blocks within signed frame IDs.

typedef struct { double callback, now, output; } RefreshSample;
typedef struct { RefreshSample *block[TE_MAX_BLOCKS]; } RefreshSamples;

static inline int allocateSamples(RefreshSamples *s, size_t b) {
    if (b >= TE_MAX_BLOCKS) return 0;
    s->block[b] = (RefreshSample *)malloc(sizeof(RefreshSample)*TE_BLOCK_SIZE);
    return s->block[b] != NULL;
}

static inline int recordSample(RefreshSamples *s, size_t i, double callback,
                               double now, double output) {
    size_t b = i / TE_BLOCK_SIZE;
    if (b >= TE_MAX_BLOCKS) return 0;
    if (!s->block[b] && !allocateSamples(s,b)) return 0;
    RefreshSample tick = {callback,now,output};
    s->block[b][i % TE_BLOCK_SIZE] = tick;
    return 1;
}

static inline void freeSamples(RefreshSamples *s) {
    for (size_t b=0; b<TE_MAX_BLOCKS && s->block[b]; ++b) {
        free(s->block[b]);
        s->block[b] = NULL;
    }
}
