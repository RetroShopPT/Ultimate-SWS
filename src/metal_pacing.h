#ifndef SWOS_METAL_PACING_H
#define SWOS_METAL_PACING_H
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
    if (hz <= 0) return 0;
    return sync && hz >= 90 ? 3 : 2;
}
enum { SWOS_SAMPLE_COUNT = 240 };
typedef struct {
    uint64_t intervals[SWOS_SAMPLE_COUNT], acquired[SWOS_SAMPLE_COUNT];
    uint64_t previous;
    unsigned count;
} SwosSamples;

static inline int swos_sample(SwosSamples *s, uint64_t now, uint64_t wait) {
    uint64_t prev = s->previous;
    s->previous = now;
    if (prev == 0 || now <= prev) { s->count = 0; return 0; }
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
    return sorted[(SWOS_SAMPLE_COUNT * pct + 99) / 100 - 1];
}
#endif
