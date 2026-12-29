#ifndef SWOS_GPU_UPLOAD_H
#define SWOS_GPU_UPLOAD_H

#include <stdint.h>
#include <string.h>

/* sg_update_image consumes the bytes during the call. The normal frame
 * and HUD already have one tightly packed byte per pixel. */
static inline const uint8_t *swos_r8_source(uint8_t *stage, const uint8_t *src,
                                             int pitch, int width, int height)
{
    if (pitch == width)
        return src;
    for (int y = 0; y < height; ++y)
        memcpy(stage + (size_t)y * width, src + (size_t)y * pitch, (size_t)width);
    return stage;
}

typedef struct {
    uint32_t rgba[256];
    int valid;
} SwosPalette;

/* Compare the final RGBA after menu opacity and fades, never pointers.
 * The palette texture lives for the whole presenter, even across resizes. */
static inline int swos_refresh_palette(SwosPalette *cache, const uint32_t *rgba)
{
    if (cache->valid && !memcmp(cache->rgba, rgba, sizeof cache->rgba))
        return 0;
    memcpy(cache->rgba, rgba, sizeof cache->rgba);
    cache->valid = 1;
    return 1;
}

#endif
