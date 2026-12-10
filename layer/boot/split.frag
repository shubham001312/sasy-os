#version 440
// Sasy strike: the picture split along a line through the middle; the two halves slide apart (along the line's
// normal) and fade, showing what is behind. Premultiplied output.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float shift;     // how far each half has moved, in pixels
    float fade;      // 0..1 how faded the halves are
    float angle;     // the cut's angle in radians
    float w;
    float h;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 px = qt_TexCoord0 * vec2(w, h);
    vec2 c = vec2(w, h) * 0.5;
    vec2 n = vec2(-sin(angle), cos(angle));            // the cut's normal
    vec4 col = vec4(0.0);
    vec2 a = px - n * shift;                           // the half on the + side moved by +shift
    if (dot(a - c, n) > 0.0 && a.x >= 0.0 && a.y >= 0.0 && a.x < w && a.y < h) col = texture(source, a / vec2(w, h));
    vec2 b = px + n * shift;                           // the half on the - side moved by -shift
    if (dot(b - c, n) < 0.0 && b.x >= 0.0 && b.y >= 0.0 && b.x < w && b.y < h) col = texture(source, b / vec2(w, h));
    fragColor = col * (1.0 - fade) * qt_Opacity;
}
