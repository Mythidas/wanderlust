#version 460
layout (location = 0) in vec3 aPos;
layout (location = 1) in vec4 aColor;
layout (location = 2) in vec2 aTexCoord;
layout (location = 3) in float aTexIndex;

layout (location = 0) out vec4 vColor;
layout (location = 1) out vec2 vTexCoord;
layout (location = 2) out float vTexIndex;

layout (set = 1, binding = 0) uniform Camera {
    mat4 uViewProj;
};

void main() {
    gl_Position = uViewProj * vec4(aPos, 1.0);
    vColor = aColor;
    vTexCoord = aTexCoord;
    vTexIndex = aTexIndex;
}
