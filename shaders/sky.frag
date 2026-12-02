#version 450
#extension GL_EXT_nonuniform_qualifier : require

// Inputs from Vertex Shader (sky sphere variant)
layout(location = 0) in vec3 fragDirection;  // object-space position → sky direction
layout(location = 1) in vec3 fragNormal;
layout(location = 2) in vec2 fragTexCoord;

layout(location = 0) out vec4 outColor;

// Set 1: Bindless Texture Array (same as before)
layout(set = 1, binding = 0) uniform sampler2D bindlessTextures[];

// Push Constants (same 104-byte block, only textureIndex matters here)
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

const float PI = 3.14159265359;

void main() {
    // Convert direction → equirectangular UV
    vec3 dir = normalize(fragDirection);
    float u = atan(dir.z, dir.x) / (2.0 * PI) + 0.5;   // → [0, 1]   
    float v = acos(clamp(dir.y, -1.0, 1.0)) / PI;

    // Sample the bindless texture (equirectangular skybox)
    vec3 color = texture(bindlessTextures[nonuniformEXT(push.textureIndex)], vec2(u, v)).rgb;

    // Optional: tint with push albedo (set to 1,1,1 for no tint)
    color *= vec3(push.albedoR, push.albedoG, push.albedoB);

    // Tone Mapping & Gamma (same as original)
    color = color / (color + vec3(1.0));
    color = pow(color, vec3(1.0 / 2.2));

    outColor = vec4(color, 1.0);
}   