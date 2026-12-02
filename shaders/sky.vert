#version 450

struct GPUVertex {
    vec4 position;
    vec4 normal;
    vec4 texCoord;
};

struct GPUSceneData {
    mat4 viewProj;
};

layout(std430, set = 0, binding = 0) readonly buffer VertexBuffer {
    GPUVertex vertices[];
};

layout(std430, set = 0, binding = 1) readonly buffer SceneBuffer {
    GPUSceneData sceneData;
};

layout(push_constant) uniform PBRPushBlock {
    layout(offset = 0)   mat4 model;
    layout(offset = 64)  vec3 cameraPos;
    layout(offset = 76)  float albedoR;
    layout(offset = 80)  float albedoG;
    layout(offset = 84)  float albedoB;
    layout(offset = 88)  float metallic;
    layout(offset = 92)  float roughness;
    layout(offset = 96)  float ao;
    layout(offset = 100) uint textureIndex;
} push;

layout(location = 0) out vec3 fragDirection;  // object-space pos → sky direction
layout(location = 1) out vec3 fragNormal;
layout(location = 2) out vec2 fragTexCoord;

void main() {
    GPUVertex v = vertices[gl_VertexIndex];

    // Sky sphere: no model transform, just project
    // .xyww pushes z to far plane so it's always behind scene geometry
    gl_Position = (sceneData.viewProj * vec4(v.position.xyz, 1.0)).xyww;

    // Pass object-space position as direction for sky sampling
    fragDirection = v.position.xyz;
    fragNormal    = v.normal.xyz;
    fragTexCoord  = v.texCoord.xy;
}   