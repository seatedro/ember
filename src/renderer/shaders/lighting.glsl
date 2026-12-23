struct Point_Light {
    vec4 position_range;
    vec4 color_intensity;
};

struct Spot_Light {
    vec4 position_range;
    vec4 direction_outer_cos;
    vec4 radiance_inner_cos;
};

struct Directional_Light {
    vec4 direction;
    vec4 color_intensity;
};

const uint point_words = 192u / 32u;
const uint cell_words = point_words + 320u / 32u;

layout(std140, binding = 3) uniform Lighting_Uniforms {
    vec4 ambient;
    uint point_light_count;
    uint directional_light_count;
    uint spot_light_count;
    uint spot_shadow_count;
    Point_Light point_lights[192];
    Directional_Light directional_lights[4];
    mat4 shadow_matrix;
    vec4 shadow_bias;
    uint shadow_light_index;
    uint shadow_enabled;
    mat4 grid_projection;
    uvec4 light_masks[16u * 9u * cell_words / 4u];
    vec4 environment;
    uvec4 spot_shadow_indices;
    mat4 spot_shadow_matrices[4];
};

layout(std140, binding = 4) uniform Spot_Uniforms {
    Spot_Light spot_lights[320];
};

#ifdef EMBER_SHADOWS
#include "shadow.glsl"
#else
float spot_visibility(uint index, vec3 position, vec3 normal) {
    return 1.0;
}
#endif

uint light_cell(vec3 position) {
    vec4 clip = grid_projection * vec4(position, 1.0);
    vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
    ivec2 cell = clamp(ivec2(uv * vec2(16, 9)), ivec2(0), ivec2(15, 8));
    return uint(cell.y * 16 + cell.x);
}

struct Light_List {
    uint base;
    uint word;
    uint end_word;
    uint bits;
};

Light_List points_in_cell(uint cell) {
    return Light_List(cell * cell_words, 0u, (point_light_count + 31u) / 32u, 0u);
}

Light_List spots_in_cell(uint cell) {
    return Light_List(cell * cell_words + point_words, 0u, (spot_light_count + 31u) / 32u, 0u);
}

bool next_light(inout Light_List list, out uint index) {
    while (list.bits == 0u) {
        if (list.word == list.end_word) return false;
        uint address = list.base + list.word++;
        list.bits = light_masks[address / 4u][address % 4u];
    }
    index = (list.word - 1u) * 32u + uint(findLSB(list.bits));
    list.bits &= list.bits - 1u;
    return true;
}

float spot_attenuation(Spot_Light light, vec3 position, out vec3 direction) {
    vec3 offset = light.position_range.xyz - position;
    float distance_squared = dot(offset, offset);
    direction = offset * inversesqrt(max(distance_squared, 0.000001));

    float cosine = dot(light.direction_outer_cos.xyz, -direction);
    float cone = smoothstep(light.direction_outer_cos.w, light.radiance_inner_cos.w, cosine);
    float radius = light.position_range.w;
    float fade = max(1.0 - distance_squared / (radius * radius), 0.0);
    return cone * fade * fade / (1.0 + distance_squared);
}

vec3 diffuse_lighting(vec3 position, vec3 normal, float shadow_visibility) {
    normal = normalize(normal);
    vec3 illumination = ambient.rgb;
    uint cell = light_cell(position);
    Light_List points = points_in_cell(cell);
    uint i;
    while (next_light(points, i)) {
        Point_Light light = point_lights[i];
        vec3 to_light = light.position_range.xyz - position;
        float distance_squared = dot(to_light, to_light);
        float radius = light.position_range.w;
        float attenuation = max(1.0 - distance_squared / (radius * radius), 0.0);
        attenuation *= attenuation;
        // Keep the direction finite when a light sits exactly on the surface.
        vec3 direction = to_light * inversesqrt(max(distance_squared, 0.000001));
        float diffuse = max(dot(normal, direction), 0.0);
        illumination += light.color_intensity.rgb * light.color_intensity.w * attenuation * diffuse;
    }

    Light_List spots = spots_in_cell(cell);
    while (next_light(spots, i)) {
        Spot_Light light = spot_lights[i];
        vec3 direction;
        float attenuation = spot_attenuation(light, position, direction);
        if (attenuation == 0.0) continue;
        attenuation *= spot_visibility(i, position, normal);
        illumination += light.radiance_inner_cos.rgb * attenuation * max(dot(normal, direction), 0.0);
    }

    for (uint i = 0u; i < directional_light_count; ++i) {
        Directional_Light light = directional_lights[i];
        float diffuse = max(dot(normal, light.direction.xyz), 0.0);
        float visibility = i == shadow_light_index ? shadow_visibility : 1.0;
        illumination += light.color_intensity.rgb * light.color_intensity.w * diffuse * visibility;
    }

    return illumination;
}

vec3 diffuse_lighting(vec3 position, vec3 normal) {
    return diffuse_lighting(position, normal, 1.0);
}
