package renderer

import m "../core/math"

Shaped_Light :: struct {
	center_range:  [4]f32,
	axis_length:   [4]f32,
	across_width:  [4]f32,
	emission_area: [4]f32,
}

#assert(size_of(Shaped_Light) == 64)

rectangle_light :: proc(
	center, half_u, half_v, emission: m.Vec3,
	range: f32,
) -> (Shaped_Light, Error) {
	u, v := m.length(half_u), m.length(half_v)
	if !(u > 0 && v > 0) || abs(m.dot(half_u, half_v)) > 0.001 * u * v {
		return {}, .Invalid_Usage
	}

	return shaped_light(center, half_u / u, half_v / v, u, v, emission, range)
}

tube_light :: proc(
	start, end: m.Vec3,
	radius: f32,
	emission: m.Vec3,
	range: f32,
) -> (Shaped_Light, Error) {
	axis := end - start
	length := m.length(axis)
	if !(length > 0 && radius > 0) {
		return {}, .Invalid_Size
	}

	return shaped_light((start + end) * 0.5, axis / length, {}, length * 0.5, radius, emission, range)
}

@(private)
shaped_light :: proc(
	center, axis, across: m.Vec3,
	u, v: f32,
	emission: m.Vec3,
	range: f32,
) -> (Shaped_Light, Error) {
	area := 4 * u * v
	if !(range > 0 && area > 0) || !m.finite(area) || !m.finite(range) {
		return {}, .Invalid_Size
	}
	for i in 0 ..< 3 {
		if !m.finite(center[i]) || !m.finite(emission[i]) || emission[i] < 0 {
			return {}, .Invalid_Usage
		}
	}

	return {
		center_range  = {center.x, center.y, center.z, range},
		axis_length   = {axis.x, axis.y, axis.z, u},
		across_width  = {across.x, across.y, across.z, v},
		emission_area = {emission.x, emission.y, emission.z, area},
	}, .None
}
