#version 440
// Sasy flame aura: blue fire rising around a round medallion. Drawn by the graphics card, so it is smooth.
// The fire is made of repeating noise that moves outward a whole number of periods per loop (t: 0..1), so the
// animation repeats without a jump. Compile: /usr/lib/qt6/bin/qsb --qt6 -o aura.frag.qsb aura.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;        // 0..1, loops
    float power;    // 0..1.4: how big the fire is (grows with the charge)
    float rim;      // the medallion's radius, in this item's -1..1 space
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pnoise(vec2 p, vec2 per) {            // value noise that repeats every "per"
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(mod(i, per)), b = hash(mod(i + vec2(1.0, 0.0), per));
    float c = hash(mod(i + vec2(0.0, 1.0), per)), d = hash(mod(i + vec2(1.0, 1.0), per));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p, vec2 per) {
    float v = 0.0, amp = 0.5;
    for (int k = 0; k < 4; k++) { v += amp * pnoise(p, per); p *= 2.0; per *= 2.0; amp *= 0.5; }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0 * 2.0 - 1.0;                 // -1..1, y down
    float r = length(uv);
    float ang = atan(uv.x, -uv.y) / 6.2831853 + 0.5;    // 0..1 around, 0.5 = straight up
    float d = r - rim;                                  // distance outside the medallion
    float up = 0.34 + 0.66 * smoothstep(-0.9, 1.0, -uv.y / max(r, 0.001));   // fire rises: taller flames at the top
    // two layers of fire: big slow tongues and small fast flicker; both move outward one period per loop
    float big = fbm(vec2(ang * 12.0, d * 4.0 - t * 8.0), vec2(12.0, 4.0));
    float small = fbm(vec2(ang * 28.0 + 5.0, d * 9.0 - t * 16.0), vec2(28.0, 8.0));
    float reach = (0.05 + 0.28 * big + 1.35 * big * big * big) * up * power;   // how far each tongue goes (some long, some short)
    float body = pow(smoothstep(reach, 0.0, d), 1.4) * smoothstep(-0.075, 0.01, d);   // fades outward; hidden inside the medallion
    float v = clamp(body * (0.45 + 0.75 * small), 0.0, 1.0);
    v *= smoothstep(1.0, 0.86, r);                                           // never touch the item's edge
    vec3 deep = vec3(0.02, 0.07, 0.42), mid = vec3(0.10, 0.36, 1.0), hot = vec3(0.70, 0.88, 1.0);
    vec3 col = mix(deep, mid, smoothstep(0.05, 0.55, v));
    col = mix(col, hot, smoothstep(0.72, 1.0, v));
    float alpha = smoothstep(0.0, 0.35, v);
    fragColor = vec4(col * alpha, alpha) * qt_Opacity;                       // premultiplied
}
