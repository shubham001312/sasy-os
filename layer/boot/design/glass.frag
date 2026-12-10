#version 440
// Glass letters: frosted body (the light behind, blurred and bent by the letter's curve), a crisp rim catching
// light from the top-left, a soft pink rim at the bottom (lit by the streams), a faint sheen on the upper part.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float base; float em; float lit; float breath;
    vec2 px;                     // one pixel in uv
    vec4 lilac; vec4 heat;
};
layout(binding = 1) uniform sampler2D word;    // sharp letters (alpha)
layout(binding = 2) uniform sampler2D soft;    // blurred letters: the glass "height"
layout(binding = 3) uniform sampler2D frost;   // the scene behind, blurred
void main() {
    vec2 uv = qt_TexCoord0;
    float a = texture(word, uv).a;
    if (a < 0.002) { fragColor = vec4(0.0); return; }
    float h = texture(soft, uv).a;
    float r = 2.5;
    float dx = texture(soft, uv + vec2(px.x * r, 0.0)).a - texture(soft, uv - vec2(px.x * r, 0.0)).a;
    float dy = texture(soft, uv + vec2(0.0, px.y * r)).a - texture(soft, uv - vec2(0.0, px.y * r)).a;
    vec3 n = normalize(vec3(-dx * 3.0, -dy * 3.0, 1.0));
    vec3 L = normalize(vec3(-0.55, -0.75, 0.55));                       // light from the top-left, in front
    // frosted body: what is behind, bent by the curve, a little brighter and cooler than outside
    vec3 body = texture(frost, uv + n.xy * 0.005).rgb * 1.45;
    body += lilac.rgb * 0.10 + vec3(0.06);
    // the glass gets thicker towards the middle of a stroke: slightly denser there
    body = mix(body, body * 0.85 + lilac.rgb * 0.06, smoothstep(0.6, 1.0, h));
    float k = smoothstep(base - 0.62 * em, base + 0.02, uv.y);           // 0 top .. 1 bottom of the letters
    // sheen on the upper part
    body += vec3(1.0) * 0.16 * (1.0 - k) * smoothstep(0.4, 0.9, h);
    // rims: where the glass curves at the edge of each stroke
    float rim = clamp(1.0 - smoothstep(0.45, 0.92, h), 0.0, 1.0);
    float facing = clamp(dot(normalize(vec2(-n.x, -n.y) + 1e-5), normalize(-L.xy)), -1.0, 1.0);
    vec3 c = body;
    c += vec3(1.0) * rim * (0.30 + 0.70 * max(facing, 0.0)) * 0.95;        // crisp highlight on the lit side
    c += heat.rgb * rim * smoothstep(0.55, 1.0, k) * 0.75 * lit;          // pink from the light below
    float spec = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 28.0);
    c += vec3(1.0) * spec * 0.45;
    c *= 1.0 + 0.15 * breath;
    fragColor = vec4(c * a, a) * qt_Opacity;
}
