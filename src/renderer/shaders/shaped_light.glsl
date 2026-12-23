struct Shaped_Light {
    vec4 center_range;
    vec4 axis_length;
    vec4 across_width;
    vec4 emission_area;
};

float beam_profile(vec2 slope, vec2 inner, vec2 outer) {
    vec2 weight = 1.0 - smoothstep(inner, outer, abs(slope));
    return weight.x * weight.y;
}

float shape_sample(vec3 delta, vec3 normal, vec3 facing, float area) {
    float distance_squared = max(dot(delta, delta), 0.00001);
    vec3 direction = delta * inversesqrt(distance_squared);
    float projected = abs(dot(facing, direction));
    float cosine = max(dot(normal, direction), 0.0);
    return cosine * projected / (3.14159265 * distance_squared + area);
}

vec3 diffuse_shape(Shaped_Light light, vec3 position, vec3 normal) {
    vec3 delta = light.center_range.xyz - position;
    float radius = light.center_range.w;
    float fade = 1.0 - dot(delta, delta) / (radius * radius);
    if (fade <= 0.0) return vec3(0.0);

    vec3 axis = light.axis_length.xyz;
    vec3 across = light.across_width.xyz;
    vec3 u = axis * (0.57735027 * light.axis_length.w);
    float area = light.emission_area.w;
    float weight;
    if (dot(across, across) == 0.0) {
        vec3 lateral = delta - dot(delta, axis) * axis;
        vec3 facing = lateral * inversesqrt(max(dot(lateral, lateral), 0.00001));
        weight = 0.5 * (shape_sample(delta - u, normal, facing, area)
                      + shape_sample(delta + u, normal, facing, area));
    } else {
        vec3 facing = cross(axis, across);
        vec3 v = across * (0.57735027 * light.across_width.w);
        weight = 0.25 * (shape_sample(delta - u - v, normal, facing, area)
                       + shape_sample(delta - u + v, normal, facing, area)
                       + shape_sample(delta + u - v, normal, facing, area)
                       + shape_sample(delta + u + v, normal, facing, area));
    }

    return light.emission_area.rgb * (area * weight * fade * fade);
}
