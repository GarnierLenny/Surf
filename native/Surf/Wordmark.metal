#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The underwater half of the SURF wordmark (ported from 1.0's SkSL, lighter and
// clearer). Below the moving crest, every row of every letter bends on its own slow
// wave (the phase varies with x and depth), tinted from the sea's light colour near the
// surface to its water deeper down (each sea passes its own), and dissolving with depth. Above the crest it draws nothing: the white letters are
// drawn on their own. All values are in points.
[[ stitchable ]] half4 wordmark(float2 xy, SwiftUI::Layer layer,
                                float crestBase, float width, float p1, float p2,
                                float span, float drift, float amp, float t, float fade,
                                half4 topColor, half4 deepColor) {
    float crest = crestBase + sin(xy.x / width * 6.9115 + p1) * 9.0 + sin(xy.x / width * 3.4558 + p2) * 4.05;
    float d = (xy.y - crest) / span;
    if (d <= 0.0) {
        return half4(0.0);
    }
    float dc = clamp(d, 0.0, 1.0);
    float wave = sin(dc * 8.17 + xy.x * 0.012 + t) + 0.4 * sin(dc * 19.5 - xy.x * 0.007 - t * 1.7);
    float dx = drift * dc + amp * wave * min(1.0, dc * 2.2);
    half4 c = layer.sample(float2(xy.x - dx, xy.y));
    half3 top = topColor.rgb;
    half3 deep = deepColor.rgb;
    float a = c.a * (0.92 - 0.62 * dc) * fade;
    return half4(mix(top, deep, half(dc)) * half(a), half(a));
}
