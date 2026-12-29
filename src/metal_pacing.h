#ifndef SWOS_METAL_PACING_H
#define SWOS_METAL_PACING_H
#include "../shared/metal_pacing/ump.h"
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

/* Zero leaves Core Animation in charge. Unknown refresh is not a slow display. */
static inline int swos_drawables(const char *setting, int hz, int sync) {
    if (setting && *setting && strcmp(setting, "auto")) {
        if (!strcmp(setting, "2")) return 2;
        if (!strcmp(setting, "3")) return 3;
        return 0;
    }
    return ump_drawable_depth(hz, hz, sync, 0);
}
enum { SWOS_SAMPLE_COUNT = 240 };
typedef struct {
    uint64_t intervals[SWOS_SAMPLE_COUNT], acquired[SWOS_SAMPLE_COUNT];
    uint64_t previous;
    unsigned count;
    int started;
} SwosSamples;

/* Discard a partial window without clearing the arrays on the hot path.
 * Every slot is overwritten before the next report. */
static inline void swos_restart(SwosSamples *s) {
    s->started = 0;
    s->count = 0;
}
static inline int swos_sample(SwosSamples *s, uint64_t now, uint64_t wait) {
    uint64_t prev = s->previous;
    s->previous = now;
    if (!s->started || now <= prev) {
        s->started = 1;
        s->count = 0;
        return 0;
    }
    s->intervals[s->count] = now - prev;
    s->acquired[s->count] = wait;
    if (++s->count < SWOS_SAMPLE_COUNT) return 0;
    s->count = 0;
    return 1;
}
static inline int swos_compare(const void *a, const void *b) {
    uint64_t x=*(const uint64_t*)a,y=*(const uint64_t*)b;
    return (x>y)-(x<y);
}
static inline uint64_t swos_percentile(const uint64_t *sorted, unsigned pct) {
    if (!sorted || !pct || pct > 100) return 0;
    return sorted[ump_percentile_index(SWOS_SAMPLE_COUNT, pct)];
}
#endif
