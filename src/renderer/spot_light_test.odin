package renderer

import "core:math"
import "core:testing"

@(test)
test_spot_light :: proc(t: ^testing.T) {
	light := Spot_Light {
		origin      = {1e10, 0, 0},
		position    = {0.25, 6, 1},
		direction   = {0, -2, 0},
		range       = 20,
		color       = {1, 0.5, 0.25},
		intensity   = 4,
		inner_angle = 0.4,
		outer_angle = 0.8,
	}

	data, err := pack_lighting({spot_lights = {light}}, {1e10 + 1, 0, 0})
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, data.spot_light_count, 1)
	spot := data.spot_lights[0]
	testing.expect_value(t, spot.position_range, [4]f32{-0.75, 6, 1, 20})
	testing.expect_value(t, spot.direction_outer_cos, [4]f32{0, -1, 0, math.cos(light.outer_angle)})
	testing.expect_value(t, spot.radiance_inner_cos, [4]f32{4, 2, 1, math.cos(light.inner_angle)})
}

@(test)
test_invalid_spot_lights :: proc(t: ^testing.T) {
	too_many: [MAX_SPOT_LIGHTS + 1]Spot_Light
	_, err := pack_lighting({spot_lights = too_many[:]}, {})
	testing.expect_value(t, err, Error.Invalid_Capacity)

	light := Spot_Light{range = 10, outer_angle = 1}
	_, err = pack_lighting({spot_lights = {light}}, {})
	testing.expect_value(t, err, Error.Invalid_Usage)

	light.direction = {1, 0, 0}
	for angles in ([][2]f32{{-1, 1}, {1, 1}, {1, 0.5}, {0, 2}, {0, 1e-8}}) {
		light.inner_angle, light.outer_angle = angles.x, angles.y
		_, err = pack_lighting({spot_lights = {light}}, {})
		testing.expect_value(t, err, Error.Invalid_Usage)
	}
}
