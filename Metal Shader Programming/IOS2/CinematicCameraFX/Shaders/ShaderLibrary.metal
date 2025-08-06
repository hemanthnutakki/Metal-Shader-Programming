#include <metal_stdlib>
using namespace metal;
struct VertexIn {
    float2 position [[attribute(0)]];
    float2 texCoord [[attribute(1)]];
};
struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
    float3 worldPosition;
};
struct FilterParameters {
    float intensity;
    float time;
    int filterType;
    int padding;
};
vertex VertexOut vertexWarpShader(uint vertexID [[vertex_id]],
                                 constant float3& motionData [[buffer(0)]],
                                 constant FilterParameters& params [[buffer(1)]]) {
    const float2 positions[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };
    const float2 texCoords[4] = {
        float2(0.0, 1.0),
        float2(1.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 0.0)
    };
    VertexOut out;
    float2 position = positions[vertexID];
    float2 texCoord = texCoords[vertexID];
    float waveFrequency = 2.0 + motionData.z * 2.0;
    float waveAmplitude = 0.05 * params.intensity;
    float wave = sin(position.y * waveFrequency + params.time * 3.0) * waveAmplitude;
    position.x += wave * sin(motionData.x);
    position.y += wave * sin(motionData.y) * 0.5;
    out.position = float4(position, 0.0, 1.0);
    out.texCoord = texCoord;
    out.worldPosition = float3(position, 0.0);
    return out;
}
vertex VertexOut filterVertexShader(uint vertexID [[vertex_id]]) {
    const float2 positions[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };
    const float2 texCoords[4] = {
        float2(0.0, 1.0),
        float2(1.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 0.0)
    };
    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.texCoord = texCoords[vertexID];
    out.worldPosition = float3(positions[vertexID], 0.0);
    return out;
}
fragment float4 fragmentPassthrough(VertexOut in [[stage_in]],
                                   texture2d<float> inputTexture [[texture(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    return inputTexture.sample(textureSampler, in.texCoord);
}
fragment float4 cinematicFragmentShader(VertexOut in [[stage_in]],
                                       texture2d<float> inputTexture [[texture(0)]],
                                       texture2d<float> lutTexture [[texture(1)]],
                                       constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 color = inputTexture.sample(textureSampler, in.texCoord);
    float3 rgb = color.rgb;
    rgb = pow(rgb, 0.8); // Gamma adjustment
    rgb.r *= 1.1; // Warm highlights
    rgb.b *= 0.9; // Cool shadows
    rgb = rgb * (rgb * (3.0 - 2.0 * rgb));
    if (params.filterType == 0) { // Cinematic filter
        float2 lutCoord = float2(rgb.r, rgb.g);
        float3 lutColor = lutTexture.sample(textureSampler, lutCoord).rgb;
        rgb = mix(rgb, lutColor, params.intensity * 0.5);
    }
    float2 center = in.texCoord - 0.5;
    float vignette = 1.0 - dot(center, center) * 0.8;
    rgb *= mix(1.0, vignette, params.intensity * 0.3);
    return float4(rgb, color.a);
}
fragment float4 dreamyFragmentShader(VertexOut in [[stage_in]],
                                    texture2d<float> inputTexture [[texture(0)]],
                                    constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 originalColor = inputTexture.sample(textureSampler, in.texCoord);
    float3 blurColor = float3(0.0);
    float blurRadius = params.intensity * 0.01;
    int samples = 8;
    for (int i = 0; i < samples; i++) {
        float angle = float(i) * 6.28318 / float(samples);
        float2 offset = float2(cos(angle), sin(angle)) * blurRadius;
        blurColor += inputTexture.sample(textureSampler, in.texCoord + offset).rgb;
    }
    blurColor /= float(samples);
    float3 glowColor = blurColor * 1.5;
    float3 finalColor = mix(originalColor.rgb, glowColor, params.intensity * 0.4);
    finalColor = finalColor * (finalColor * (1.2 - 0.8 * finalColor));
    finalColor.r *= 1.05;
    finalColor.g *= 1.02;
    return float4(finalColor, originalColor.a);
}
fragment float4 vintageFragmentShader(VertexOut in [[stage_in]],
                                     texture2d<float> inputTexture [[texture(0)]],
                                     texture2d<float> lutTexture [[texture(1)]],
                                     constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 color = inputTexture.sample(textureSampler, in.texCoord);
    float3 rgb = color.rgb;
    float3 sepia = float3(
        dot(rgb, float3(0.393, 0.769, 0.189)),
        dot(rgb, float3(0.349, 0.686, 0.168)),
        dot(rgb, float3(0.272, 0.534, 0.131))
    );
    rgb = mix(rgb, sepia, params.intensity * 0.7);
    float noise = fract(sin(dot(in.texCoord * params.time, float2(12.9898, 78.233))) * 43758.5453);
    rgb += (noise - 0.5) * 0.1 * params.intensity;
    float2 center = in.texCoord - 0.5;
    float vignette = 1.0 - dot(center, center) * 1.2;
    rgb *= mix(1.0, vignette, params.intensity * 0.5);
    return float4(rgb, color.a);
}
fragment float4 neonFragmentShader(VertexOut in [[stage_in]],
                                  texture2d<float> inputTexture [[texture(0)]],
                                  constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 color = inputTexture.sample(textureSampler, in.texCoord);
    float3 rgb = color.rgb;
    float2 texelSize = 1.0 / float2(textureSize(inputTexture, 0));
    float3 edges = float3(0.0);
    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            float2 offset = float2(x, y) * texelSize;
            float3 sample = inputTexture.sample(textureSampler, in.texCoord + offset).rgb;
            edges += sample * float(abs(x) + abs(y));
        }
    }
    edges = abs(edges - rgb * 8.0);
    float edgeStrength = length(edges);
    float3 neonColor = float3(0.0, 1.0, 1.0); // Cyan
    if (edgeStrength > 0.3) {
        neonColor = float3(1.0, 0.0, 1.0); // Magenta
    }
    rgb = mix(rgb, neonColor * edgeStrength * 2.0, params.intensity);
    rgb *= 1.2; // Increase brightness
    return float4(rgb, color.a);
}
fragment float4 filmGrainFragmentShader(VertexOut in [[stage_in]],
                                       texture2d<float> inputTexture [[texture(0)]],
                                       constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 color = inputTexture.sample(textureSampler, in.texCoord);
    float3 rgb = color.rgb;
    float2 coord = in.texCoord * 1000.0 + params.time * 0.1;
    float noise1 = fract(sin(dot(coord, float2(12.9898, 78.233))) * 43758.5453);
    float noise2 = fract(sin(dot(coord * 1.3, float2(93.9898, 67.233))) * 23758.5453);
    float grain = (noise1 + noise2 - 1.0) * 0.25;
    rgb += grain * params.intensity * 0.2;
    rgb = pow(abs(rgb), 0.9) * sign(rgb);
    return float4(clamp(rgb, 0.0, 1.0), color.a);
}
fragment float4 softFocusFragmentShader(VertexOut in [[stage_in]],
                                       texture2d<float> inputTexture [[texture(0)]],
                                       constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 originalColor = inputTexture.sample(textureSampler, in.texCoord);
    float3 softColor = float3(0.0);
    float radius = params.intensity * 0.008;
    int samples = 12;
    for (int i = 0; i < samples; i++) {
        float angle = float(i) * 6.28318 / float(samples);
        float2 offset = float2(cos(angle), sin(angle)) * radius;
        float weight = 1.0 - length(offset) / radius;
        softColor += inputTexture.sample(textureSampler, in.texCoord + offset).rgb * weight;
    }
    softColor /= float(samples);
    float3 finalColor = mix(originalColor.rgb, softColor, params.intensity * 0.6);
    finalColor += pow(max(finalColor - 0.7, 0.0), 2.0) * 0.5 * params.intensity;
    return float4(finalColor, originalColor.a);
}
fragment float4 fragmentToneMapping(VertexOut in [[stage_in]],
                                   texture2d<float> inputTexture [[texture(0)]],
                                   constant FilterParameters& params [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear);
    float4 color = inputTexture.sample(textureSampler, in.texCoord);
    float3 rgb = color.rgb;
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    rgb = clamp((rgb * (a * rgb + b)) / (rgb * (c * rgb + d) + e), 0.0, 1.0);
    rgb = mix(color.rgb, rgb, params.intensity);
    return float4(rgb, color.a);
}
kernel void gaussianBlurCompute(texture2d<float, access::read> inputTexture [[texture(0)]],
                               texture2d<float, access::write> outputTexture [[texture(1)]],
                               uint2 gid [[thread_position_in_grid]]) {
    if (gid.x >= inputTexture.get_width() || gid.y >= inputTexture.get_height()) {
        return;
    }
    const int radius = 5;
    const float weights[11] = {
        0.006, 0.061, 0.242, 0.383, 0.242, 0.061, 0.006,
        0.061, 0.242, 0.383, 0.242
    };
    float3 color = float3(0.0);
    float totalWeight = 0.0;
    for (int i = -radius; i <= radius; i++) {
        int x = int(gid.x) + i;
        if (x >= 0 && x < int(inputTexture.get_width())) {
            float weight = weights[i + radius];
            color += inputTexture.read(uint2(x, gid.y)).rgb * weight;
            totalWeight += weight;
        }
    }
    color /= totalWeight;
    outputTexture.write(float4(color, 1.0), gid);
}
kernel void edgeDetectionCompute(texture2d<float, access::read> inputTexture [[texture(0)]],
                                texture2d<float, access::write> outputTexture [[texture(1)]],
                                uint2 gid [[thread_position_in_grid]]) {
    if (gid.x >= inputTexture.get_width() || gid.y >= inputTexture.get_height()) {
        return;
    }
    const float3x3 sobelX = float3x3(
        -1, 0, 1,
        -2, 0, 2,
        -1, 0, 1
    );
    const float3x3 sobelY = float3x3(
        -1, -2, -1,
         0,  0,  0,
         1,  2,  1
    );
    float3 edgeX = float3(0.0);
    float3 edgeY = float3(0.0);
    for (int i = -1; i <= 1; i++) {
        for (int j = -1; j <= 1; j++) {
            int x = clamp(int(gid.x) + i, 0, int(inputTexture.get_width()) - 1);
            int y = clamp(int(gid.y) + j, 0, int(inputTexture.get_height()) - 1);
            float3 sample = inputTexture.read(uint2(x, y)).rgb;
            edgeX += sample * sobelX[i + 1][j + 1];
            edgeY += sample * sobelY[i + 1][j + 1];
        }
    }
    float3 edge = sqrt(edgeX * edgeX + edgeY * edgeY);
    float edgeStrength = (edge.r + edge.g + edge.b) / 3.0;
    outputTexture.write(float4(edge, edgeStrength), gid);
}