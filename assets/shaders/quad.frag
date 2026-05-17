#version 460

layout (location = 0) in vec4 vColor;
layout (location = 1) in vec2 vTexCoord;

layout (location = 0) out vec4 FragColor;

layout (set = 2, binding = 0) uniform sampler2D uTexture1;

void main() {
    FragColor = texture(uTexture1, vTexCoord) * vColor;
}
