#version 440
// Pass 1 (runs once per font, on a 1-pixel-high strip): for every column, where the letter's ink ENDS
// (so the light leaves each letter at its own bottom: the tail of the "y" lower than the "s") and how much
// light leaves there. r = strength, g = bottom (0..1 over [wordTop, wordTop + range]).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float wordTop; float range;
};
layout(binding = 1) uniform sampler2D word;
void main() {
    float x = qt_TexCoord0.x;
    float bottom = -1.0;
    for (int i = 0; i < 48; i++) {
        float y = wordTop + range * float(i) / 47.0;
        if (texture(word, vec2(x, y)).a > 0.35) bottom = float(i) / 47.0;
    }
    float s = 0.0;
    if (bottom >= 0.0) {
        for (int i = 0; i < 8; i++) {
            float y = wordTop + range * bottom - 0.035 * float(i) / 7.0;
            s += texture(word, vec2(x, y)).a;
        }
        s /= 8.0;
    }
    fragColor = vec4(s, max(bottom, 0.0), 0.0, 1.0);
}
