package renderer

import emath "../core/math"
import "core:math"

MAX_POINT_LIGHTS :: 192
MAX_SPOT_LIGHTS :: 320
MAX_DIRECTIONAL_LIGHTS :: 4

Point_Light :: struct {
	position:  emath.Vec3,
	origin:    emath.Vec3d,
	color:     emath.Vec3,
	intensity: f32,
	range:     f32,
}

Spot_Light :: struct {
	position:  emath.Vec3,
	origin:    emath.Vec3d,
	color:     emath.Vec3,
	intensity: f32,
	range:     f32,

	// Points away from the lamp. Angles are measured from this axis in radians.
	direction:                emath.Vec3,
	inner_angle, outer_angle: f32,
}

Directional_Light :: struct {
	// Points toward the light. Normalized on upload.
	direction: emath.Vec3,
	color:     emath.Vec3,
	intensity: f32,
}

Lighting :: struct {
	environment:                                 ^Environment,
	environment_intensity, environment_rotation: f32,
	shadow:                                      ^Shadow_Map,
	shadow_settings:                             Shadow_Settings,
	ambient:                                     emath.Vec3,
	point_lights:                                []Point_Light,
	spot_lights:                                 []Spot_Light,
	directional_lights:                          []Directional_Light,
}

@(private)
Point_Light_Uniform :: struct {
	position_range:  [4]f32,
	color_intensity: [4]f32,
}

@(private)
Spot_Light_Uniform :: struct {
	position_range:      [4]f32,
	direction_outer_cos: [4]f32,
	radiance_inner_cos:  [4]f32,
}

@(private)
Directional_Light_Uniform :: struct {
	direction:       [4]f32,
	color_intensity: [4]f32,
}

@(private)
Lighting_Uniforms :: struct {
	ambient:                            [4]f32,
	point_light_count:                  u32,
	directional_light_count:            u32,
	spot_light_count:                   u32,
	spot_shadow_count:                  u32,
	point_lights:                       [MAX_POINT_LIGHTS]Point_Light_Uniform,
	directional_lights:                 [MAX_DIRECTIONAL_LIGHTS]Directional_Light_Uniform,
	shadow_matrix:                      emath.Mat4,
	shadow_bias:                        [4]f32,
	shadow_light_index, shadow_enabled: u32,
	_shadow_padding:                    [2]u32,
	grid:                               Light_Grid,
	environment:                        [4]f32,
	spot_shadow_indices:                [MAX_SPOT_SHADOWS]u32,
	spot_shadow_matrices:               [MAX_SPOT_SHADOWS]emath.Mat4,
}

@(private)
Packed_Lighting :: struct {
	using uniforms: Lighting_Uniforms,
	spot_lights:    [MAX_SPOT_LIGHTS]Spot_Light_Uniform,
}

#assert(size_of(Lighting_Uniforms) <= 16 * 1024)
#assert(size_of(Spot_Light_Uniform) * MAX_SPOT_LIGHTS <= 16 * 1024)
#assert(size_of(Point_Light_Uniform) == 32)
#assert(size_of(Spot_Light_Uniform) == 48)
#assert(size_of(Directional_Light_Uniform) == 32)
#assert(offset_of(Lighting_Uniforms, point_lights) == 32)
#assert(offset_of(Lighting_Uniforms, directional_lights) == 32 + MAX_POINT_LIGHTS * 32)
#assert(
	offset_of(Lighting_Uniforms, shadow_matrix) ==
	32 + (MAX_POINT_LIGHTS + MAX_DIRECTIONAL_LIGHTS) * 32,
)
#assert(offset_of(Lighting_Uniforms, grid) == offset_of(Lighting_Uniforms, shadow_matrix) + 96)
#assert(offset_of(Lighting_Uniforms, environment) == offset_of(Lighting_Uniforms, grid) + 64 + 9 * 1024)
#assert(offset_of(Lighting_Uniforms, spot_shadow_matrices) == offset_of(Lighting_Uniforms, environment) + 32)

@(private)
light_direction :: proc(direction: emath.Vec3) -> (emath.Vec3, Error) {
	if !emath.finite_vector(direction) {
		return {}, .Invalid_Usage
	}

	scale := max(abs(direction.x), abs(direction.y), abs(direction.z))
	if scale == 0 {
		return {}, .Invalid_Usage
	}
	return emath.normalize(direction / scale), .None
}

@(private)
position_range :: proc(
	light: $T,
	view_origin: emath.Vec3d,
) -> ([4]f32, Error) where T == Point_Light || T == Spot_Light {
	if !(light.range > 0) || math.is_inf(light.range) {
		return {}, .Invalid_Size
	}
	for value in ([4]f32{light.color.x, light.color.y, light.color.z, light.intensity}) {
		if !(value >= 0) || math.is_inf(value) {
			return {}, .Invalid_Usage
		}
	}

	offset := light.origin - view_origin
	p := emath.to_vec3(offset + emath.to_vec3d(light.position))
	if !emath.finite_vector(p) {
		return {}, .Invalid_Usage
	}
	return {p.x, p.y, p.z, light.range}, .None
}

@(private)
pack_lighting :: proc(
	lighting: Lighting,
	view_origin: emath.Vec3d,
) -> (
	data: Packed_Lighting,
	err: Error,
) {
	if len(lighting.point_lights) > MAX_POINT_LIGHTS ||
	   len(lighting.spot_lights) > MAX_SPOT_LIGHTS ||
	   len(lighting.directional_lights) > MAX_DIRECTIONAL_LIGHTS {
		return {}, .Invalid_Capacity
	}

	for value in lighting.ambient {
		if !(value >= 0) || math.is_inf(value) {
			return {}, .Invalid_Usage
		}
	}

	if lighting.environment != nil {
		if !lighting.environment.ready ||
		   !(lighting.environment_intensity >= 0) ||
		   math.is_inf(lighting.environment_intensity) ||
		   math.is_nan(lighting.environment_rotation) ||
		   math.is_inf(lighting.environment_rotation) {
			return {}, .Invalid_Usage
		}
		data.environment = {
			lighting.environment_intensity,
			lighting.environment_rotation,
			f32(lighting.environment.levels - 1),
			0,
		}
	}

	data.ambient = {lighting.ambient.x, lighting.ambient.y, lighting.ambient.z, 0}
	data.point_light_count = u32(len(lighting.point_lights))
	for light, i in lighting.point_lights {
		data.point_lights[i] = {
			position_range  = position_range(light, view_origin) or_return,
			color_intensity = {light.color.x, light.color.y, light.color.z, light.intensity},
		}
	}

	data.spot_light_count = u32(len(lighting.spot_lights))
	for light, i in lighting.spot_lights {
		if !(0 <= light.inner_angle && light.inner_angle < light.outer_angle &&
		     light.outer_angle <= math.PI / 2) {
			return {}, .Invalid_Usage
		}

		inner := math.cos(light.inner_angle)
		outer := math.cos(light.outer_angle)
		axis := light_direction(light.direction) or_return
		rgb := light.color * light.intensity
		if inner <= outer || !emath.finite_vector(rgb) {
			return {}, .Invalid_Usage
		}

		data.spot_lights[i] = {
			position_range      = position_range(light, view_origin) or_return,
			direction_outer_cos = {axis.x, axis.y, axis.z, outer},
			radiance_inner_cos  = {rgb.x, rgb.y, rgb.z, inner},
		}
	}

	data.directional_light_count = u32(len(lighting.directional_lights))
	for light, i in lighting.directional_lights {
		for value in ([4]f32{light.color.x, light.color.y, light.color.z, light.intensity}) {
			if !(value >= 0) || math.is_inf(value) {
				return {}, .Invalid_Usage
			}
		}

		direction := light_direction(light.direction) or_return
		data.directional_lights[i] = {
			direction       = {direction.x, direction.y, direction.z, 0},
			color_intensity = {light.color.x, light.color.y, light.color.z, light.intensity},
		}
	}

	if shadow := lighting.shadow; shadow != nil && shadow.spot_count > 0 {
		if !shadow.ready || shadow.spot_count > MAX_SPOT_SHADOWS || lighting.shadow_settings.enabled {
			return {}, .Invalid_Usage
		}
		for spot, i in shadow.spots[:shadow.spot_count] {
			if spot.index >= data.spot_light_count || lighting.spot_lights[spot.index] != spot.light {
				return {}, .Invalid_Usage
			}
			data.spot_shadow_indices[i] = spot.index
			data.spot_shadow_matrices[i] = spot.view_projection
		}
		data.spot_shadow_count = u32(shadow.spot_count)
	}

	if lighting.shadow_settings.enabled {
		if lighting.shadow == nil ||
		   !lighting.shadow.ready ||
		   lighting.shadow_settings.light_index >= data.directional_light_count {
			return {}, .Invalid_Usage
		}
		for value in ([2]f32{lighting.shadow_settings.bias, lighting.shadow_settings.slope_bias}) {
			if !(value >= 0) || math.is_inf(value) {
				return {}, .Invalid_Usage
			}
		}
		data.shadow_matrix =
			lighting.shadow.view_projection *
			emath.translation(emath.to_vec3(view_origin - lighting.shadow.origin))
		data.shadow_bias = {
			lighting.shadow_settings.bias,
			lighting.shadow_settings.slope_bias,
			0,
			0,
		}
		data.shadow_light_index = lighting.shadow_settings.light_index
		data.shadow_enabled = 1
	}

	return
}
