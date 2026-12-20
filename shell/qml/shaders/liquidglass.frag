#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float blurRadius;
    float distortion;
    float time;
    float cornerRadius;
};

void main()
{
    vec2 size = max(resolution, vec2(1.0));
    vec2 texel = 1.0 / size;
    vec2 uv = qt_TexCoord0;

    vec2 pixel = (uv - vec2(0.5)) * size;
    vec2 halfBox = size * 0.5 - vec2(cornerRadius);
    vec2 q = abs(pixel) - halfBox;
    float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - cornerRadius;
    float mask = 1.0 - smoothstep(-1.0, 1.0, sd);

    vec2 radial = uv - vec2(0.5);
    float edge = 1.0 - smoothstep(0.18, 0.52, length(radial));
    vec2 wave = vec2(
        sin(uv.y * 7.0 + time * 0.85),
        cos(uv.x * 6.0 - time * 0.72)
    );
    vec2 lens = normalize(radial + vec2(0.0001)) * edge;
    vec2 refracted = uv + (lens * 0.55 + wave * 0.16) * texel * distortion;
    vec2 stepSize = texel * blurRadius;

    vec4 color = texture(source, refracted) * 0.20;
    color += texture(source, refracted + vec2( stepSize.x, 0.0)) * 0.12;
    color += texture(source, refracted + vec2(-stepSize.x, 0.0)) * 0.12;
    color += texture(source, refracted + vec2(0.0,  stepSize.y)) * 0.12;
    color += texture(source, refracted + vec2(0.0, -stepSize.y)) * 0.12;
    color += texture(source, refracted + stepSize) * 0.07;
    color += texture(source, refracted - stepSize) * 0.07;
    color += texture(source, refracted + vec2(stepSize.x, -stepSize.y)) * 0.07;
    color += texture(source, refracted + vec2(-stepSize.x, stepSize.y)) * 0.07;
    color += texture(source, refracted + vec2( stepSize.x * 2.0, 0.0)) * 0.01;
    color += texture(source, refracted + vec2(-stepSize.x * 2.0, 0.0)) * 0.01;
    color += texture(source, refracted + vec2(0.0,  stepSize.y * 2.0)) * 0.01;
    color += texture(source, refracted + vec2(0.0, -stepSize.y * 2.0)) * 0.01;

    float luminance = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    color.rgb = mix(vec3(luminance), color.rgb, 1.12);
    fragColor = vec4(color.rgb * mask, mask) * qt_Opacity;
}
