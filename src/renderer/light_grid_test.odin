package renderer

import "core:math"
import "core:testing"
import emath "../core/math"

@(test)
test_light_grid_words :: proc(t: ^testing.T) {
	points: [MAX_POINT_LIGHTS]Point_Light
	spots:  [MAX_SPOT_LIGHTS]Spot_Light
	for &light in points {
		light = {range = 1}
	}
	for &light in spots {
		light = {range = 1, direction = {0, 0, -1}, outer_angle = 1}
	}

	data, err := pack_lighting({point_lights = points[:], spot_lights = spots[:]}, {})
	testing.expect_value(t, err, Error.None)
	build_light_grid(&data, emath.perspective_infinite(math.PI / 2, 1, 0.1))
	for row in data.grid.masks {
		for cell in row {
			for word in cell {
				testing.expect_value(t, word, u32(0xffffffff))
			}
		}
	}
}

@(test)
test_light_grid_edges :: proc(t: ^testing.T) {
	points := [4]Point_Light {
		{position = {0, 0, -10}, range = 0.2},
		{position = {0, 0, 5}, range = 1},
		{position = {11, 0, -10}, range = 0.9},
		{position = {-20, 0, -10}, range = 2},
	}
	spot := Spot_Light{position = {0, 0, -10}, range = 0.2, direction = {0, 1, 0}, outer_angle = 1}
	data, err := pack_lighting({point_lights = points[:], spot_lights = {spot}}, {})
	testing.expect_value(t, err, Error.None)
	build_light_grid(&data, emath.perspective_infinite(math.PI / 2, 1, 0.1))

	for row, y in data.grid.masks {
		for cell, x in row {
			center := y == 4 && (x == 7 || x == 8)
			expected: u32 = 1 if center else 0
			testing.expect_value(t, cell[MAX_POINT_LIGHTS / 32], expected)
			if y == 4 && x == 15 {
				expected |= 4
			}
			testing.expect_value(t, cell[0], expected)
		}
	}
}

@(test)
test_light_grid_orthographic :: proc(t: ^testing.T) {
	points := [2]Point_Light {
		{position = {-0.94, -0.88, 0}, range = 0.01},
		{position = {0.94, 0.88, 0}, range = 0.01},
	}
	data, err := pack_lighting({point_lights = points[:]}, {})
	testing.expect_value(t, err, Error.None)
	build_light_grid(&data, emath.identity())
	testing.expect_value(t, data.grid.masks[0][0][0], 1)
	testing.expect_value(t, data.grid.masks[8][15][0], 2)
	testing.expect_value(t, data.grid.masks[4][8][0], 0)
}
