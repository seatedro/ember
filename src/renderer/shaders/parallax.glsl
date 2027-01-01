struct Parallax_Map {
    int channel; // height: 1 at the mesh surface, 0 at the bottom of the recess
    vec2 depth_uv; // recess depth divided by the world width and height of one UV repeat
    vec2 fade_range;
};

struct Parallax_Hit {
    vec2 uv;
    float depth;
    float weight;
    float lod;
};

float parallax_depth(sampler2D heights, Parallax_Map map, vec2 uv, float lod) {
#ifdef EMBER_MSL
    uv.y = 1.0 - uv.y;
#endif
    return 1.0 - textureLod(heights, uv, lod)[map.channel];
}

vec2 parallax_slope(vec3 direction) {
    const float min_cosine = 0.06;
    return direction.xy / max(direction.z, min_cosine * length(direction));
}

// to_eye is the unnormalized tangent-space vector. jitter is in [-0.5, 0.5].
Parallax_Hit parallax_hit(sampler2D heights, Parallax_Map map, vec2 uv, vec3 to_eye,
                          float lod, float jitter, float coverage) {
    float distance_to_eye = length(to_eye);
    if (distance_to_eye >= map.fade_range.y || to_eye.z <= 0.0 || coverage <= 0.0) {
        return Parallax_Hit(uv, 0.0, 0.0, lod);
    }

    float fade = smoothstep(map.fade_range.x, map.fade_range.y, distance_to_eye);
    float weight = coverage * (1.0 - fade);
    vec2 ray = -parallax_slope(to_eye) * map.depth_uv * weight;
    const int steps = 6;
    float lo = 0.0;
    float above = parallax_depth(heights, map, uv, lod);
    if (above == 0.0) return Parallax_Hit(uv, 0.0, weight, lod);

    float hi, below;
    for (int i = 1; i <= steps; ++i) {
        hi = i == steps ? 1.0 : (float(i) + jitter) / float(steps);
        below = hi - parallax_depth(heights, map, uv + ray * hi, lod);
        if (below >= 0.0) break;
        lo = hi;
        above = -below;
    }

    float depth = mix(lo, hi, above / (above + below));
    float error = depth - parallax_depth(heights, map, uv + ray * depth, lod);
    if (error > 0.0) {
        depth = mix(lo, depth, above / (above + error));
    } else if (error < 0.0) {
        depth = mix(depth, hi, -error / (below - error));
    }
    return Parallax_Hit(uv + ray * depth, depth, weight, lod);
}

vec3 parallax_normal(sampler2D heights, Parallax_Map map, Parallax_Hit hit) {
    if (hit.weight == 0.0) return vec3(0.0, 0.0, 1.0);

    vec2 texel = exp2(hit.lod) / vec2(textureSize(heights, 0));
    vec2 dx = vec2(texel.x, 0.0);
    vec2 dy = vec2(0.0, texel.y);
    float x = parallax_depth(heights, map, hit.uv + dx, hit.lod)
            - parallax_depth(heights, map, hit.uv - dx, hit.lod);
    float y = parallax_depth(heights, map, hit.uv + dy, hit.lod)
            - parallax_depth(heights, map, hit.uv - dy, hit.lod);
    return normalize(vec3(vec2(x, y) * map.depth_uv * hit.weight / (2.0 * texel), 1.0));
}

float parallax_visibility(sampler2D heights, Parallax_Map map, Parallax_Hit hit, vec3 to_light) {
    const float bias = 0.04;
    const float penumbra = 0.15;
    if (hit.weight == 0.0 || hit.depth <= bias) return 1.0;
    if (to_light.z <= 0.0) return 1.0 - hit.weight;

    const int steps = 4;
    vec2 ray = parallax_slope(to_light) * map.depth_uv * hit.weight;
    float obstruction = 0.0;
    for (int i = 0; i < steps; ++i) {
        float rise = hit.depth * (float(i) + 0.5) / float(steps);
        float depth = parallax_depth(heights, map, hit.uv + ray * rise, hit.lod + 1.0);
        obstruction = max(obstruction, hit.depth - rise - depth);
    }
    return 1.0 - hit.weight * smoothstep(bias, bias + penumbra, obstruction);
}
