package renderer

import emath "../core/math"

@(private)
LIGHT_COLUMNS :: 16

@(private)
LIGHT_ROWS :: 9

@(private)
LIGHT_WORDS :: (MAX_POINT_LIGHTS + MAX_SPOT_LIGHTS) / 32

@(private)
Light_Grid :: struct {
	view_projection: emath.Mat4,
	masks:           [LIGHT_ROWS][LIGHT_COLUMNS][LIGHT_WORDS]u32,
}

#assert(MAX_POINT_LIGHTS % 32 == 0)
#assert(MAX_SPOT_LIGHTS % 32 == 0)
#assert(LIGHT_WORDS % 4 == 0)

@(private)
Grid_Plane :: struct {
	normal: emath.Vec3,
	offset: f32,
}

@(private)
grid_planes :: proc(planes: []Grid_Plane, m: emath.Mat4, axis: int) {
	for &plane, i in planes {
		// The cell boundary in clip space is x = edge * w or y = edge * w.
		edge := 2 * f32(i) / f32(len(planes) - 1) - 1
		for k in 0 ..< 3 {
			plane.normal[k] = m[axis, k] - edge * m[3, k]
		}
		plane.offset = m[axis, 3] - edge * m[3, 3]

		length := emath.length(plane.normal)
		if length > 0 {
			plane.normal /= length
			plane.offset /= length
		}
	}
}

@(private)
grid_span :: proc(planes: []Grid_Plane, center: emath.Vec3, radius: f32) -> (first, end: int) {
	end = len(planes) - 1
	for plane, i in planes {
		d := emath.dot(plane.normal, center) + plane.offset
		if d > radius {
			first = i
		} else if d < -radius {
			end = i
			break
		}
	}
	return
}

@(private)
build_light_grid :: proc(data: ^Packed_Lighting, view_projection: emath.Mat4) {
	grid := &data.grid
	grid.view_projection = view_projection
	if data.point_light_count + data.spot_light_count == 0 {
		return
	}

	columns: [LIGHT_COLUMNS + 1]Grid_Plane
	rows: [LIGHT_ROWS + 1]Grid_Plane
	grid_planes(columns[:], view_projection, 0)
	grid_planes(rows[:], view_projection, 1)

	mark :: proc(grid: ^Light_Grid, columns, rows: []Grid_Plane, index: int, sphere: [4]f32) {
		center := emath.Vec3(sphere.xyz)
		radius := sphere.w
		left, right := grid_span(columns, center, radius)
		bottom, top := grid_span(rows, center, radius)
		bit := u32(1) << uint(index % 32)
		for y in bottom ..< top {
			for x in left ..< right {
				grid.masks[y][x][index / 32] |= bit
			}
		}
	}

	for light, i in data.point_lights[:data.point_light_count] {
		mark(grid, columns[:], rows[:], i, light.position_range)
	}
	for light, i in data.spot_lights[:data.spot_light_count] {
		mark(grid, columns[:], rows[:], MAX_POINT_LIGHTS + i, light.position_range)
	}
}
