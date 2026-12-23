layout(binding = 7) uniform sampler2D shadow_texture;

float spot_visibility(uint index, vec3 position, vec3 normal) {
    for (uint i = 0u; i < spot_shadow_count; ++i) {
        if (spot_shadow_indices[i] != index) continue;

        Spot_Light light = spot_lights[index];
        vec3 delta = position - light.position_range.xyz;
        float distance = dot(delta, light.direction_outer_cos.xyz);
        float cosine = light.direction_outer_cos.w;
        int size = textureSize(shadow_texture, 0).x / 2;
        float texel = 2.0 * distance * sqrt(1.0 - cosine * cosine) / (float(size) * cosine);
        float slope = 1.0 - max(0.0, dot(normal, normalize(-delta)));
        vec3 receiver = delta + normal * texel * (0.3 + 1.5 * slope);
        vec4 clip = spot_shadow_matrices[i] * vec4(receiver, 1.0);
        if (clip.w <= 0.0 || clip.z >= clip.w) return 1.0;

        vec2 pixel = (clip.xy / clip.w * 0.5 + 0.5) * float(size) - 0.5;
        ivec2 tile = ivec2(i % 2u, i / 2u) * size;
        vec2 f = fract(pixel);
        float visibility = 0.0;
        for (int y = 0; y < 2; ++y) {
            for (int x = 0; x < 2; ++x) {
                ivec2 tap = ivec2(floor(pixel)) + ivec2(x, y);
                float depth = fetch_texture(shadow_texture, tile + clamp(tap, 0, size - 1)).r;
                vec2 weight = mix(1.0 - f, f, vec2(x, y));
                visibility += weight.x * weight.y * step(depth, clip.z / clip.w);
            }
        }
        return visibility;
    }
    return 1.0;
}

float directional_visibility(vec3 position, vec3 normal) {
    if (shadow_enabled == 0u) {
        return 1.0;
    }
    vec4 clip = shadow_matrix * vec4(position, 1.0);
    vec3 projected = vec3(clip.xy / clip.w * 0.5 + 0.5, clip.z / clip.w);
    if (any(lessThan(projected, vec3(0.0))) || any(greaterThan(projected, vec3(1.0)))) {
        return 1.0;
    }
    vec3 direction = directional_lights[shadow_light_index].direction.xyz;
    float bias = shadow_bias.x + shadow_bias.y * (1.0 - max(dot(normalize(normal), direction), 0.0));
    float depth = sample_texture(shadow_texture, projected.xy).r;
    return projected.z + bias >= depth ? 1.0 : 0.0;
}
