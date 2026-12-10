#version 440
// The word filled with a warm grainy gradient (after his reference picture): dark top-left, deep red-orange,
// an amber glow low in the middle, teal at the bottom-right; heavy film grain; the colours drift slowly.
// A thin warm rim keeps the letters crisp.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float t; float breath;
    float x0; float x1; float wTop; float wBot;   // the word's box in uv
    vec2 px;
    vec4 cDark; vec4 cRed; vec4 cOrange; vec4 cAmber; vec4 cTeal;
};
layout(binding = 1) uniform sampler2D word;
layout(binding = 2) uniform sampler2D soft;
layout(binding = 3) uniform sampler2D tight;   // the letters blurred by ~1.5 px: a clean inner edge
float hash(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
void main() {
    vec2 uv = qt_TexCoord0;
    float a = texture(word, uv).a;
    if (a < 0.002) { fragColor = vec4(0.0); return; }
    // position inside the word box (0..1), the box made a bit squarer so the blobs stay round
    vec2 q = vec2((uv.x - x0) / (x1 - x0), (uv.y - wTop) / (wBot - wTop));
    vec2 s = vec2(q.x * 2.2, q.y);
    float dr = 0.06 * sin(t * 0.32), dr2 = 0.05 * sin(t * 0.21 + 1.3);
    vec3 c = cRed.rgb;
    c = mix(c, cOrange.rgb, smoothstep(0.0, 1.0, q.y * 0.9 + q.x * 0.25));                  // warmer downwards
    float amber = exp(-dot(s - vec2(1.25 + dr, 0.95 + dr2), s - vec2(1.25 + dr, 0.95 + dr2)) / 0.28);
    c = mix(c, cAmber.rgb, clamp(amber * 0.95, 0.0, 1.0));                                   // the glow
    float teal = smoothstep(0.95, 0.25, length((s - vec2(2.3 - dr2, 1.2)) * vec2(0.8, 1.0)));
    c = mix(c, cTeal.rgb, clamp(teal, 0.0, 1.0));                                            // teal corner
    float dark = smoothstep(0.95, 0.0, length((s - vec2(-0.05 + dr, -0.2)) * vec2(0.7, 1.0)));
    c = mix(c, cDark.rgb, dark * 0.95);                                                      // dark top-left
    // film grain: coarse, a touch of colour, moving
    vec2 g = floor(uv / px);
    float n = hash(g) - 0.5;                 // still grain, like film texture (not moving)
    float nc = hash(g * 1.7 + 11.0) - 0.5;
    float inside = smoothstep(0.65, 1.0, a);                       // no grain on the anti-aliased edge
    c += (n * 0.085 + vec3(nc, -nc * 0.5, -nc) * 0.03) * inside;
    // a thin warm rim for crisp edges
    // a very thin, clean lighter line just inside the edge (polished, not a glow)
    float ht = texture(tight, uv).a;
    float edge = smoothstep(0.55, 0.95, a) * (1.0 - smoothstep(0.55, 0.92, ht));
    c = mix(c, c * 1.18 + vec3(0.05, 0.04, 0.03), edge * 0.8);
    c *= 1.0 + 0.18 * breath;
    fragColor = vec4(max(c, 0.0) * a, a) * qt_Opacity;
}
