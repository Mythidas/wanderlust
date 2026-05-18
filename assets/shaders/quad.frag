#version 460

layout (location = 0) in vec4 vColor;
layout (location = 1) in vec2 vTexCoord;
layout (location = 2) in float vTexIndex;

layout (location = 0) out vec4 FragColor;

layout (set = 2, binding = 0) uniform sampler2D uTexture1;
layout (set = 2, binding = 1) uniform sampler2D uTexture2;
layout (set = 2, binding = 2) uniform sampler2D uTexture3;
layout (set = 2, binding = 3) uniform sampler2D uTexture4;
layout (set = 2, binding = 4) uniform sampler2D uTexture5;
layout (set = 2, binding = 5) uniform sampler2D uTexture6;
layout (set = 2, binding = 6) uniform sampler2D uTexture7;
layout (set = 2, binding = 7) uniform sampler2D uTexture8;

void main() {
    int TexIndex = int(vTexIndex);
    vec4 TexColor;

    switch (TexIndex) {
        case 0: TexColor = texture(uTexture1, vTexCoord); break;
        case 1: TexColor = texture(uTexture2, vTexCoord); break;
        case 2: TexColor = texture(uTexture3, vTexCoord); break;
        case 3: TexColor = texture(uTexture4, vTexCoord); break;
        case 4: TexColor = texture(uTexture5, vTexCoord); break;
        case 5: TexColor = texture(uTexture6, vTexCoord); break;
        case 6: TexColor = texture(uTexture7, vTexCoord); break;
        case 7: TexColor = texture(uTexture8, vTexCoord); break;
        default: TexColor = vec4(1.0); break;
    }

    FragColor = TexColor * vColor;
}
