#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The SURF wordmark's refraction, ported from 1.0's SkSL. Above the waterline the
// letters show at half strength. Below it, every row of every letter bends on its
// own slow wave (the phase varies with x and depth), tinted #7fe0ee -> #1f6684 and
// dissolving with depth. All values are in points.
[[ stitchable ]] half4 wordmark(float2 xy, SwiftUI::Layer layer,
                                float waterY, float span, float drift, float amp, float t, float fade) {
    float d = (xy.y - waterY) / span;
    if (d <= 0.0) {
        return layer.sample(xy) * half(0.5 * fade);
    }
    float dc = clamp(d, 0.0, 1.0);
    float wave = sin(dc * 8.17 + xy.x * 0.012 + t) + 0.4 * sin(dc * 19.5 - xy.x * 0.007 - t * 1.7);
    float dx = drift * dc + amp * wave * min(1.0, dc * 2.2);
    half4 c = layer.sample(float2(xy.x - dx, xy.y));
    half3 top = half3(0.498, 0.878, 0.933);
    half3 deep = half3(0.122, 0.400, 0.518);
    float a = c.a * (0.5 - 0.24 * dc * dc) * fade;
    return half4(mix(top, deep, half(dc)) * half(a), half(a));
}
