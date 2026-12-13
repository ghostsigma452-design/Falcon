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

// ACES Filmic Tone Mapping for natural highlight roll-off and rich sky contrast
vec3 acesFilm(vec3 x) {
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

// Sample equirectangular map without the atan() branch-cut mipmap seam
vec3 sampleEquirectangular(vec3 dir) {
    float u = atan(dir.z, dir.x) / (2.0 * PI) + 0.5;
    float v = acos(clamp(dir.y, -1.0, 1.0)) / PI;

    // Compute continuous derivatives for u across the +/-PI seam
    vec3 dDirDx = dFdx(dir);
    vec3 dDirDy = dFdy(dir);
    float xz2 = max(dir.x * dir.x + dir.z * dir.z, 1e-6);
    float dudx = (dir.x * dDirDx.z - dir.z * dDirDx.x) / (2.0 * PI * xz2);
    float dudy = (dir.x * dDirDy.z - dir.z * dDirDy.x) / (2.0 * PI * xz2);

    return textureGrad(
        bindlessTextures[nonuniformEXT(push.textureIndex)],
        vec2(u, v),
        vec2(dudx, dFdx(v)),
        vec2(dudy, dFdy(v))
    ).rgb;
}

void main() {
    vec3 dir = normalize(fragDirection);

    // 1. Sample equirectangular skybox (linearized from sRGB by VK_FORMAT_R8G8B8A8_SRGB)
    vec3 sky = sampleEquirectangular(dir);

    // 2. Expand LDR texture highlights into HDR range so bright clouds/sun don't look dull
    float lum = dot(sky, vec3(0.2126, 0.7152, 0.0722));
    float hdrBoost = 1.15 + 2.2 * pow(clamp(lum, 0.0, 1.0), 3.0);
    vec3 color = sky * hdrBoost;

    // 3. Subtle atmospheric horizon haze for infinite depth
    float horizonFactor = pow(1.0 - clamp(abs(dir.y), 0.0, 1.0), 6.0);
    vec3 horizonHaze = mix(vec3(0.55, 0.70, 0.88), sky * 1.1, 0.55);
    color = mix(color, horizonHaze, horizonFactor * 0.35);

    // Optional tint with push albedo (1,1,1 = neutral)
    color *= vec3(push.albedoR, push.albedoG, push.albedoB);

    // 4. ACES Filmic Tone Mapping & sRGB Gamma
    color = acesFilm(color);
    color = pow(color, vec3(1.0 / 2.2));

    outColor = vec4(color, 1.0);
}