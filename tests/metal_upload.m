/* Offscreen Sokol + Metal regression. No window, game data or display timing. */
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#define SOKOL_METAL
#define SOKOL_IMPL
#include "../third_party/sokol/sokol_gfx.h"
#include "../src/gpu_upload.h"
#include <stdio.h>
#include <time.h>

#define CHECK(test) do { if (!(test)) { fprintf(stderr, "Line %d: %s\n", __LINE__, #test); return 1; } } while (0)

static sg_image stream(int w, int h, sg_pixel_format fmt)
{
    sg_image_desc desc = {0};
    desc.width = w;
    desc.height = h;
    desc.pixel_format = fmt;
    desc.usage.stream_update = true;
    return sg_make_image(&desc);
}

static void upload(sg_image image, const void *ptr, size_t size)
{
    sg_image_data data = {0};
    data.mip_levels[0].ptr = ptr;
    data.mip_levels[0].size = size;
    sg_update_image(image, &data);
}

static void readback(sg_image image, void *target, int width, int height, int bpp)
{
    sg_mtl_image_info info = sg_mtl_query_image_info(image);
    id<MTLTexture> tex = (__bridge id<MTLTexture>)info.tex[info.active_slot];
    [tex getBytes:target bytesPerRow:width*bpp fromRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0];
}

/* Optional CPU-side microbenchmark. Equal texture writes except unchanged
 * palettes, stable inputs, alternating order. No game, draw call or vsync. */
static double measure(int optimized, int width, sg_image plane[2], sg_image palette)
{
    static uint8_t src[2][672*272], stage[672*272];
    uint32_t rgba[256] = {0};
    SwosPalette cache = {0};
    const int count = 500;
    const uint64_t start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    for (int f = 0; f < count; ++f) {
        if (f % 25 == 0) rgba[0]++;
        if (!optimized || swos_refresh_palette(&cache, rgba))
            upload(palette, rgba, sizeof rgba);
        for (int i = 0; i < 2; ++i) {
            src[i][0] = (uint8_t)(f + i);
            const uint8_t *bytes;
            if (optimized) {
                bytes = swos_r8_source(stage, src[i], width, width, 272);
            } else {
                for (int y = 0; y < 272; ++y)
                    memcpy(stage + y * width, src[i] + y * width, (size_t)width);
                bytes = stage;
            }
            upload(plane[i], bytes, (size_t)width * 272);
        }
        sg_commit();
    }
    return (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - start) / (1000. * count);
}

static void benchmark(int width)
{
    sg_image palette = stream(256, 1, SG_PIXELFORMAT_RGBA8);
    sg_image plane[2] = {stream(width, 272, SG_PIXELFORMAT_R8), stream(width, 272, SG_PIXELFORMAT_R8)};
    for (int i = 0; i < 8; ++i) {
        @autoreleasepool {
            double us[2];
            us[i & 1] = measure(i & 1, width, plane, palette);
            us[1 - (i & 1)] = measure(1 - (i & 1), width, plane, palette);
            if (i) printf("%dx272 us/frame old %.3f new %.3f\n", width, us[0], us[1]);
        }
    }
    sg_destroy_image(palette);
    sg_destroy_image(plane[0]);
    sg_destroy_image(plane[1]);
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        CHECK(device);
        sg_desc d = {0};
        d.environment.metal.device = (__bridge void *)device;
        d.environment.defaults.color_format = SG_PIXELFORMAT_BGRA8;
        d.environment.defaults.depth_format = SG_PIXELFORMAT_NONE;
        d.environment.defaults.sample_count = 1;
        sg_setup(&d);
        CHECK(sg_isvalid());
        const int widths[] = {320, 433, 480, 672};
        static uint8_t src[(672+11)*272], stage[672*272], actual[672*272];
        uint32_t rgba[256] = {0}, seen[256];
        unsigned updates = 0, frames = 0;
        for (int reset = 0; reset < 2; ++reset) {
            SwosPalette cache = {0};
            sg_image palette = stream(256, 1, SG_PIXELFORMAT_RGBA8);
            CHECK(sg_query_image_state(palette) == SG_RESOURCESTATE_VALID);
            for (int i = 0; i < 4; ++i) {
                const int width = widths[i], height = i & 1 ? 272 : 200;
                sg_image plane = stream(width, height, SG_PIXELFORMAT_R8);
                CHECK(sg_query_image_state(plane) == SG_RESOURCESTATE_VALID);
                for (int f = 0; f < 32; ++f) {
                    const int pitch = width + (f % 2 ? 11 : 0);
                    for (int j = 0; j < pitch * height; ++j)
                        src[j] = (uint8_t)(j * 17 + f);
                    const uint8_t *bytes = swos_r8_source(stage, src, pitch, width, height);
                    CHECK(bytes == (pitch == width ? src : stage));
                    upload(plane, bytes, (size_t)width * height);
                    readback(plane, actual, width, height, 1);
                    for (int y = 0; y < height; ++y)
                        CHECK(!memcmp(actual + y * width, src + y * pitch, width));

                    /* First frame all zero, then fades, alpha-only changes, and holds. */
                    if (f % 8 == 3) rgba[255] ^= 0x80000000u;
                    if (f % 8 == 5) rgba[0] ^= 0x00010203u;
                    if (swos_refresh_palette(&cache, rgba)) {
                        upload(palette, rgba, sizeof rgba);
                        ++updates;
                    }
                    readback(palette, seen, 256, 1, 4);
                    CHECK(!memcmp(seen, rgba, sizeof rgba));
                    sg_commit();
                    ++frames;
                }
                sg_destroy_image(plane);
            }
            sg_destroy_image(palette);
        }
        if (argc == 2 && !strcmp(argv[1], "--bench")) {
            benchmark(480);
            benchmark(672);
        }
        sg_shutdown();
        CHECK(updates == 66 && frames == 256);
        printf("PASS %u Metal R8 and RGBA readbacks each, %u palette uploads, %s\n",
               frames, updates, device.name.UTF8String);
    }
    return 0;
}
