#include "metal_pacing.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    for (int h=-1; h<=360; ++h) for (int v=0; v<=1; ++v) {
        assert(swos_drawables(NULL,h,v)==(h<=0?0:(v && h>=90?3:2)));
        assert(swos_drawables("auto",h,v)==swos_drawables("",h,v));
        assert(swos_drawables("2",h,v)==2 && swos_drawables("3",h,v)==3);
        assert(swos_drawables("system",h,v)==0 && swos_drawables("0",h,v)==0);
    }
    SwosSamples s={0};
    uint64_t now=100;
    assert(!swos_sample(&s,now,0));
    for (int i=1;i<=SWOS_SAMPLE_COUNT;++i) {
        now+=241-i;
        assert(swos_sample(&s,now,i)==(i==240));
    }
    qsort(s.intervals,240,sizeof(uint64_t),swos_compare);
    assert(swos_percentile(s.intervals, 0)==0);
    assert(swos_percentile(s.intervals, 101)==0);
    assert(swos_percentile(NULL, 95)==0);
    assert(swos_percentile(s.intervals,50)==120);
    assert(ump_median_sorted(s.intervals, SWOS_SAMPLE_COUNT)==120.5);
    assert(swos_percentile(s.intervals,95)==228);
    assert(swos_percentile(s.intervals,99)==238);
    assert(swos_percentile(s.intervals,100)==240);
    assert(!swos_sample(&s,now+1,3) && s.count==1);
    assert(!swos_sample(&s,now,1) && s.count==0);
    assert(!swos_sample(&s, 1, 0) && !s.count);
    swos_restart(&s);
    assert(!swos_sample(&s, 0, 0));
    assert(!swos_sample(&s, 1, 0) && s.count == 1);
    swos_restart(&s);
    assert(!swos_sample(&s, 1000000, 0) && !s.count);
    for (unsigned i = 1; i <= 2 * SWOS_SAMPLE_COUNT; ++i) {
        assert(swos_sample(&s, 1000000 + 2*i, i) == (i % SWOS_SAMPLE_COUNT == 0));
    }
    assert(s.intervals[0] == 2 && s.acquired[0] == 241 && s.acquired[239] == 480);
    puts("PASS 724 display/sync pairs, overrides, reset and interval percentiles");
}
