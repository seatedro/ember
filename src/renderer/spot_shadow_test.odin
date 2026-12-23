package renderer

import "core:math"
import "core:testing"
import emath "../core/math"

@(test)
test_spot_projection :: proc(t: ^testing.T) {
	light := Spot_Light{direction = {0, -2, 0}, range = 20, outer_angle = math.PI / 4}
	m, err := spot_projection(light, 0.25)
	testing.expect_value(t, err, Error.None)
	near := m * emath.Vec4{0, -0.25, 0, 1}
	far := m * emath.Vec4{0, -20, 0, 1}
	edge := m * emath.Vec4{5, -5, 0, 1}
	testing.expect(t, abs(near.z / near.w - 1) < 1e-5)
	testing.expect(t, abs(far.z / far.w) < 1e-5)
	testing.expect(t, abs(abs(edge.x / edge.w) - 1) < 1e-5)

	_, err = spot_projection(light, light.range)
	testing.expect_value(t, err, Error.Invalid_Size)
	light.outer_angle = math.PI / 2
	_, err = spot_projection(light, 0.25)
	testing.expect_value(t, err, Error.Invalid_Size)
}

@(test)
test_spot_shadow_binding :: proc(t: ^testing.T) {
	light := Spot_Light{
		origin = {1e12, 0, 0}, position = {2, 5, 1},
		direction = {0, 0, -1}, range = 30, outer_angle = 0.4,
	}
	projection, projection_error := spot_projection(light, 0.25)
	testing.expect_value(t, projection_error, Error.None)
	shadow := Shadow_Map{ready = true, spot_count = 1}
	shadow.spots[0] = {1, light, projection}
	lights := [2]Spot_Light{light, light}
	lighting := Lighting{spot_lights = lights[:], shadow = &shadow}
	data, err := pack_lighting(lighting, {1e12 + 1, 0, 0})
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, data.spot_shadow_count, 1)
	testing.expect_value(t, data.spot_shadow_indices[0], 1)
	testing.expect_value(t, data.spot_lights[1].position_range, [4]f32{1, 5, 1, 30})
	testing.expect(t, data.spot_shadow_matrices[0] == projection)

	lights[1].position.x += 1
	_, err = pack_lighting(lighting, {})
	testing.expect_value(t, err, Error.Invalid_Usage)
	shadow.spots[0].index = 2
	_, err = pack_lighting(lighting, {})
	testing.expect_value(t, err, Error.Invalid_Usage)
}

@(test)
test_invalid_spot_atlas :: proc(t: ^testing.T) {
	shadow := Shadow_Map{target = {width = 1024, height = 1024}, ready = true}
	lights := [1]Spot_Light{{direction = {0, -1, 0}, range = 20, outer_angle = 1}}
	for indices in ([][]u32{{1}, {0, 0}}) {
		err := draw_spot_shadows(nil, &shadow, nil, lights[:], indices, 0.25)
		testing.expect_value(t, err, Error.Invalid_Usage)
		testing.expect(t, !shadow.ready)
	}

	shadow.target.width = 1023
	err := draw_spot_shadows(nil, &shadow, nil, lights[:], {0}, 0.25)
	testing.expect_value(t, err, Error.Invalid_Size)
}
