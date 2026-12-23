vec3 irradiance_face(sampler2D atlas, vec3 cell, vec3 count, float face) {
    vec2 size = vec2(6.0 * count.x, count.z * count.y);
    float layer = floor(cell.y);
    vec2 uv = cell.xz + 0.5 + vec2(face * count.x, layer * count.z);
    vec2 next_uv = uv + vec2(0.0, layer + 1.0 < count.y ? count.z : 0.0);
    return mix(sample_texture(atlas, uv / size).rgb,
               sample_texture(atlas, next_uv / size).rgb, fract(cell.y));
}

vec3 diffuse_irradiance(sampler2D atlas, vec3 cell, vec3 count, vec3 normal) {
    vec3 p = clamp(cell, vec3(0.0), count - 1.0);
    vec3 w = normal * normal;
    return w.x * irradiance_face(atlas, p, count, normal.x < 0.0 ? 1.0 : 0.0)
         + w.y * irradiance_face(atlas, p, count, normal.y < 0.0 ? 3.0 : 2.0)
         + w.z * irradiance_face(atlas, p, count, normal.z < 0.0 ? 5.0 : 4.0);
}
