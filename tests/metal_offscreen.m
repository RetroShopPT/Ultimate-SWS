/* Compile and exercise the real layer policy and GPU without a window or game data.
 * This verifies texture integrity and queue settings, not physical scanout. */
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#include "../shared/metal_pacing/ump.h"
#include <stdio.h>

#define CHECK(test) do { if (!(test)) { fprintf(stderr, "Failed at line %d: %s\n", __LINE__, #test); return 1; } } while (0)

int main(void)
{
    @autoreleasepool {
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        CHECK(device);
        CAMetalLayer *layer = [CAMetalLayer layer];
        layer.device = device;
        id<MTLCommandQueue> queue = [device newCommandQueue];
        CHECK(queue);
        MTLTextureDescriptor *desc = [MTLTextureDescriptor
            texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
            width:64 height:32 mipmapped:NO];
        desc.usage = MTLTextureUsageRenderTarget;
        desc.storageMode = MTLStorageModeShared;
        id<MTLTexture> tex = [device newTextureWithDescriptor:desc];
        CHECK(tex);
        unsigned cases = 0;
        const double rates[] = {0, 50, 59.94, 60, 89.99, 90, 119.88, 120};
        for (unsigned i = 0; i < 8; ++i) for (unsigned j = 0; j < 8; ++j) {
            for (unsigned flags = 0; flags < 4; ++flags) {
                @autoreleasepool {
                    const NSUInteger prior = layer.maximumDrawableCount;
                    const int target = ump_drawable_depth(rates[i], rates[j], flags & 1, flags & 2);
                    if (target && prior != (NSUInteger)target) layer.maximumDrawableCount = target;
                    CHECK(layer.maximumDrawableCount == (target ? (NSUInteger)target : prior));
                    const uint8_t r = (uint8_t)cases, g = (uint8_t)(255u - cases);
                    const uint8_t b = (uint8_t)layer.maximumDrawableCount;
                    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
                    pass.colorAttachments[0].texture = tex;
                    pass.colorAttachments[0].loadAction = MTLLoadActionClear;
                    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
                    pass.colorAttachments[0].clearColor =
                        MTLClearColorMake(r/255.0, g/255.0, b/255.0, 1.0);
                    id<MTLCommandBuffer> cb = [queue commandBuffer];
                    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:pass];
                    CHECK(enc);
                    [enc endEncoding];
                    [cb commit];
                    [cb waitUntilCompleted];
                    CHECK(cb.status == MTLCommandBufferStatusCompleted);
                    uint8_t pixels[64*32*4];
                    [tex getBytes:pixels bytesPerRow:64*4 fromRegion:MTLRegionMake2D(0,0,64,32) mipmapLevel:0];
                    for (unsigned k = 0; k < sizeof pixels; k += 4) {
                        CHECK(pixels[k] == r && pixels[k+1] == g &&
                              pixels[k+2] == b && pixels[k+3] == 255);
                    }
                    ++cases;
                }
            }
        }
        printf("PASS %u layer cases, %u offscreen pixels, %s\n",
               cases, cases*64*32, device.name.UTF8String);
    }
    return 0;
}
