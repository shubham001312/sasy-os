#version 440
// Pass 2: the light streams. Each stream starts at its own letter's bottom (from the 1-pixel map of pass 1),
// fades in softly there (no straight line), fans out and flows down; how far it reaches = loading.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float t;        // seconds
    float p;        // loading 0..1
    float on;       // 0..1 fade-in
    float wordTop;  // uv y where the ink map starts, and its height
    float range;
    float base;     // uv y of the baseline (the fan's origin line)
    float aspect;
    float breath;   // 0..1 one slow breath of light when loading is done
    float glow;     // 0..1 the light behind the glass letters
    float grainAmt; // background grain (0 for the start-up pictures)
    float flowOn;   // 0 = no streams (his choice, 9 Dec: only the glass word and the light behind it)
    vec4 c1; vec4 c2; vec4 c3; vec4 depth;
};
layout(binding = 1) uniform sampler2D emap;
float hash(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y); }
vec2 em(float x) { return texture(emap, vec2(x, 0.5)).rg; }
void main() {
    vec2 uv = qt_TexCoord0;
    // depth: a very deep indigo around the word instead of flat black
    vec2 cc = (uv - vec2(0.5, base)) * vec2(aspect, 1.0);
    vec3 o = depth.rgb * exp(-dot(cc, cc) / 0.22) * on;
    // the light behind the glass word (seen through the letters, and as a soft glow around them)
    vec2 bl = (uv - vec2(0.5, base - 0.05)) * vec2(aspect, 1.0) / vec2(0.42, 0.065);
    o += mix(c2.rgb, c3.rgb, 0.35) * exp(-dot(bl, bl)) * 0.38 * glow * mix(0.7, 1.15, p);   // grows with loading
    float d0 = uv.y - base;
    if (d0 > -0.06) {
        float s0 = max(d0, 0.0);
        float spread = 1.0 + 9.0 * s0 * s0 + 1.2 * s0;          // streams fan out towards the bottom
        float xs = 0.5 + (uv.x - 0.5) / spread;                  // the column it came from
        float bw = 0.0016 + 0.011 * s0;                          // softer further down
        vec2 m0 = em(xs);
        float e = em(xs - 2.0 * bw).r * 0.12 + em(xs - bw).r * 0.22 + m0.r * 0.32 + em(xs + bw).r * 0.22 + em(xs + 2.0 * bw).r * 0.12;
        // fill the dark lanes under the gaps between letters a little (one curtain of light, not four bars)
        float gw = 0.004 + 0.02 * s0;
        float eW = (em(xs - 2.0 * gw).r + em(xs - gw).r + em(xs + gw).r + em(xs + 2.0 * gw).r) * 0.25;
        e = max(e, eW * smoothstep(0.0, 0.18, s0) * 0.9);
        float bottom = wordTop + range * m0.g;                   // this letter's own bottom
        float dd = uv.y - bottom;
        float start = smoothstep(-0.004, 0.03, dd);              // light eases out of the letter: no hard line
        dd = max(dd, 0.0);
        float fil = noise(vec2(xs * 260.0, dd * 4.0 - t * 0.9));  // thin bright filaments, flowing down
        float flow = 0.35 + 0.65 * fil * fil + 0.35 * noise(vec2(xs * 90.0, dd * 10.0 - t * 1.8));
        flow *= 0.7 + 0.3 * noise(vec2(xs * 30.0 + 3.0, dd * 2.5 - t * 0.6));
        float reach = mix(0.02, 1.0 - base + 0.08, p);           // the soft front moves down with loading
        float front = 1.0 - smoothstep(reach - 0.10, reach + 0.02, s0);   // measured from the baseline for every column
        float fade = mix(1.0, 0.55, clamp(s0 / 0.5, 0.0, 1.0));
        float a = e * flow * front * fade * on * start;
        float edge = clamp(abs(uv.x - 0.5) * 2.0 * (1.0 + dd), 0.0, 1.0);
        float hue = noise(vec2(xs * 22.0, 0.3));                 // each strand its own colour
        vec3 strand = hue < 0.5 ? mix(vec3(0.24, 0.42, 1.0), c2.rgb, hue * 2.0) : mix(c2.rgb, vec3(0.85, 0.36, 1.0), hue * 2.0 - 1.0);
        vec3 col = mix(strand, c1.rgb, smoothstep(0.3, 1.0, edge));
        col = mix(col, c3.rgb, clamp(smoothstep(0.55, 1.0, e * flow) * (1.0 - smoothstep(0.0, 0.3, dd)), 0.0, 1.0));
        col = mix(col, c3.rgb, pow(fil, 6.0) * 0.55 * e);                   // pink-white cores in the strands
        o += col * a * 1.7 * flowOn;
        // soft bloom around the streams (a wide, faint copy)
        float eS = (em(xs - 7.0 * bw).r + em(xs - 3.5 * bw).r + em(xs).r + em(xs + 3.5 * bw).r + em(xs + 7.0 * bw).r) / 5.0;
        o += mix(c1.rgb, c2.rgb, 0.5) * eS * front * fade * on * start * 0.38 * flowOn;
        // a glint riding the front of the light while it flows
        float g = exp(-pow((s0 - (reach - 0.06)) / 0.03, 2.0)) * (1.0 - smoothstep(0.85, 1.0, p));
        o += c3.rgb * e * flow * g * on * 0.55 * flowOn;
        o += c3.rgb * e * on * mix(1.0, front, flowOn) * start * exp(-dd / mix(0.018, 0.03, flowOn)) * mix(0.45, 0.8, flowOn);   // soft light right under each letter          // heat right under each letter
        o += c1.rgb * 0.10 * smoothstep(0.5, 0.0, abs(uv.x - 0.5) / (0.18 + s0)) * front * on * smoothstep(0.0, 0.10, d0) * flowOn;
    }
    o *= 1.0 + 0.35 * breath;
    o += (hash(uv * vec2(1920.0, 1080.0)) - 0.5) * 0.032 * grainAmt;   // fine grain
    fragColor = vec4(max(o, 0.0), 1.0) * qt_Opacity;
}
