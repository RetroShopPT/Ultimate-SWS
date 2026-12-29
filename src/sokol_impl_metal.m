/*
 * sokol_impl_metal.m -- sokol_gfx's implementation for the Metal backend (macOS, iOS), and the GPU
 * presenter's native interface for it (src/gpu_native.h; docs/RENDERING.md). Objective-C with
 * ARC, as sokol's Metal backend wants; OpenGL compiles sokol in src/sokol_impl.c, Direct3D 11 in
 * src/sokol_impl_d3d11.c.
 *
 *   Init                the device, and SDL's Metal view and layer on the window (BGRA8; vsync
 *                       is the layer's displaySyncEnabled on macOS -- iOS always syncs)
 *   FrameBegin/End      an autorelease pool around a frame (the drawable and sokol's encoders are
 *                       autoreleased objects); sokol presents the drawable at the screen pass's end
 *                       and commits at sg_commit
 *   Swapchain           the layer's next drawable, for the screen pass
 *   Read*               a capture: the drawable copied into a buffer on the frame's own command
 *                       buffer before its pass ends (and presents it), read when the frame is done
 *   GenerateMipmaps     a blit encoder's generateMipmaps on the frame's command buffer
 */
#include "sokol_config.h"

#if defined(SWOS_SDL_BUILD) && SWOS_GPU && defined(SOKOL_METAL)

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#include <SDL.h>
#include <SDL_metal.h>

#define SOKOL_IMPL
#include "../third_party/sokol/sokol_gfx.h"

#define SOKOL_SHDC_IMPL
#include "shaders/present.glsl.h"

#include "gpu_native.h"

extern void *objc_autoreleasePoolPush(void);
extern void  objc_autoreleasePoolPop(void *pool);

static SDL_Window           *s_window;
static SDL_MetalView         s_view;
static CAMetalLayer         *s_layer;
static id<MTLDevice>         s_device;
static id<CAMetalDrawable>   s_drawable;
static void                 *s_pool;
static id<MTLBuffer>         s_readBuf;
static id<MTLCommandBuffer>  s_readCb;
static int                   s_readW, s_readH;

#if !TARGET_OS_IPHONE
#include "metal_pacing.h"
static SwosSamples stats;
static int sample_enabled, native_stats;
static uint64_t acquire_ticks;
static int last_hz, last_depth, last_sync;
static __weak CAMetalLayer *tracked_layer;
static NSUInteger original_depth;

void SwosMetal_Configure(SDL_Renderer *renderer, int hz, int sync, int init)
{
    if (init) {
        sample_enabled = 0;
        tracked_layer = nil;
    }
    CAMetalLayer *layer = s_layer;
    if (renderer) {
        SDL_RendererInfo info;
        if (SDL_GetRendererInfo(renderer, &info) || !info.name || strcmp(info.name, "metal")) return;
        layer = (__bridge CAMetalLayer *)SDL_RenderGetMetalLayer(renderer);
    }
    if (!layer) {
        sample_enabled = 0;
        tracked_layer = nil;
        return;
    }
    if (tracked_layer != layer) {
        tracked_layer = layer;
        native_stats = renderer == NULL;
        original_depth = layer.maximumDrawableCount;
        last_hz = last_depth = -1;
        const char *trace = getenv("SWOS_METAL_STATS");
        sample_enabled = trace && !strcmp(trace, "1");
        acquire_ticks = 0;
    }
    int depth = swos_drawables(getenv("SWOS_METAL_QUEUE"), hz, sync);
    if (!depth) depth = (int)original_depth;
    if (hz == last_hz && sync == last_sync && depth == last_depth &&
        layer.maximumDrawableCount == (NSUInteger)depth) return;
    if ((depth == 2 || depth == 3) && layer.maximumDrawableCount != (NSUInteger)depth)
        layer.maximumDrawableCount = depth;
    last_hz = hz;
    last_sync = sync;
    last_depth = depth;
    swos_restart(&stats);
    fprintf(stderr, "[metal] path=%s display=%dHz sync=%d drawables=%lu\n",
            renderer ? "SDL" : "native", hz, sync, (unsigned long)layer.maximumDrawableCount);
}

void SwosMetal_Restart(void)
{
    swos_restart(&stats);
    acquire_ticks = 0;
}

void SwosMetal_Sample(void)
{
    if (!sample_enabled || !swos_sample(&stats, SDL_GetPerformanceCounter(), acquire_ticks)) return;
    qsort(stats.intervals, SWOS_SAMPLE_COUNT, sizeof(uint64_t), swos_compare);
    if (native_stats) qsort(stats.acquired, SWOS_SAMPLE_COUNT, sizeof(uint64_t), swos_compare);
    const double ms = 1000.0 / SDL_GetPerformanceFrequency();
    fprintf(stderr, "[metal] n=%d submit_interval_ms p50=%.3f p95=%.3f p99=%.3f max=%.3f",
        SWOS_SAMPLE_COUNT, ump_median_sorted(stats.intervals, SWOS_SAMPLE_COUNT)*ms, swos_percentile(stats.intervals,95)*ms,
        swos_percentile(stats.intervals,99)*ms, swos_percentile(stats.intervals,100)*ms);
    if (native_stats) fprintf(stderr, " nextDrawable_p99_ms=%.3f", swos_percentile(stats.acquired,99)*ms);
    fputc('\n', stderr);
}
#endif

int32_t GpuNative_Init(SDL_Window *window, int32_t vsync, int32_t *vsyncOut, sg_environment *env)
{
    s_window = window;
    s_device = MTLCreateSystemDefaultDevice();
    if (!s_device)
        return -1;
    s_view = SDL_Metal_CreateView(window);
    if (!s_view) {
        s_device = nil;
        return -1;
    }
    s_layer = (__bridge CAMetalLayer *)SDL_Metal_GetLayer(s_view);
    s_layer.device = s_device;
    s_layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    s_layer.framebufferOnly = NO;           /* (a capture reads the drawable back) */
#if !TARGET_OS_IPHONE
    s_layer.displaySyncEnabled = vsync ? YES : NO;
    *vsyncOut = vsync != 0;
#else
    (void)vsync;
    *vsyncOut = 1;
#endif
    env->metal.device = (__bridge const void *)s_device;
    return 0;
}

const char *GpuNative_Renderer(void)
{
    return s_device ? s_device.name.UTF8String : "";
}

sg_pixel_format GpuNative_SwapFormat(void) { return SG_PIXELFORMAT_BGRA8; }

void GpuNative_DrawableSize(int *w, int *h)
{
    SDL_Metal_GetDrawableSize(s_window, w, h);
}

void GpuNative_Shutdown(void)
{
    s_drawable = nil;
    s_readBuf = nil;
    s_readCb = nil;
    s_layer = nil;
    if (s_view)
        SDL_Metal_DestroyView(s_view);
    s_view = NULL;
    s_device = nil;
}

void GpuNative_FrameBegin(void)
{
    s_pool = objc_autoreleasePoolPush();
}

void GpuNative_Swapchain(sg_swapchain *sc)
{
#if !TARGET_OS_IPHONE
    const Uint64 t = sample_enabled ? SDL_GetPerformanceCounter() : 0;
#endif
    s_drawable = [s_layer nextDrawable];
#if !TARGET_OS_IPHONE
    if (sample_enabled) acquire_ticks = SDL_GetPerformanceCounter() - t;
#endif
    sc->metal.current_drawable = (__bridge const void *)s_drawable;
}

void GpuNative_FrameEnd(void)
{
    s_drawable = nil;
    if (s_pool)
        objc_autoreleasePoolPop(s_pool);
    s_pool = NULL;
}

/* Before the screen pass ends: its encoder closed here (sokol's end_pass then only presents),
 * and the drawable copied into a buffer the CPU can read. 0 when there is nothing to read. */
int32_t GpuNative_ReadBeforeEndPass(int w, int h)
{
    id<MTLBlitCommandEncoder> blit;
    if (!s_drawable || !_sg.mtl.cmd_buffer || !_sg.mtl.render_cmd_encoder ||
        (int)s_drawable.texture.width != w || (int)s_drawable.texture.height != h)
        return 0;
    [_sg.mtl.render_cmd_encoder endEncoding];
    _sg.mtl.render_cmd_encoder = nil;
    if (!s_readBuf || s_readW != w || s_readH != h) {
        s_readBuf = [s_device newBufferWithLength:(NSUInteger)w * (NSUInteger)h * 4u options:MTLResourceStorageModeShared];
        s_readW = w;
        s_readH = h;
    }
    blit = [_sg.mtl.cmd_buffer blitCommandEncoder];
    [blit copyFromTexture:s_drawable.texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0)
               sourceSize:MTLSizeMake((NSUInteger)w, (NSUInteger)h, 1) toBuffer:s_readBuf destinationOffset:0
      destinationBytesPerRow:(NSUInteger)w * 4u destinationBytesPerImage:(NSUInteger)w * (NSUInteger)h * 4u];
    [blit endEncoding];
    s_readCb = _sg.mtl.cmd_buffer;
    return 1;
}

/* After sg_commit: the frame done, its pixels as RGBA, top row first. */
void GpuNative_ReadAfterCommit(uint8_t *rgba)
{
    const uint8_t *src;
    if (!s_readCb || !s_readBuf)
        return;
    [s_readCb waitUntilCompleted];
    src = (const uint8_t *)s_readBuf.contents;
    for (int i = 0; i < s_readW * s_readH; i++) {      /* BGRA to RGBA */
        rgba[i * 4 + 0] = src[i * 4 + 2];
        rgba[i * 4 + 1] = src[i * 4 + 1];
        rgba[i * 4 + 2] = src[i * 4 + 0];
        rgba[i * 4 + 3] = src[i * 4 + 3];
    }
    s_readCb = nil;
}

/* Between passes: the frame's command buffer has no encoder open (sokol's end_pass closed it). */
void GpuNative_GenerateMipmaps(sg_image img)
{
    const sg_mtl_image_info info = sg_mtl_query_image_info(img);
    id<MTLTexture> tex = (__bridge id<MTLTexture>)info.tex[info.active_slot];
    id<MTLBlitCommandEncoder> blit;
    if (!tex || tex.mipmapLevelCount < 2 || !_sg.mtl.cmd_buffer || _sg.mtl.render_cmd_encoder)
        return;
    blit = [_sg.mtl.cmd_buffer blitCommandEncoder];
    [blit generateMipmapsForTexture:tex];
    [blit endEncoding];
}

#endif
