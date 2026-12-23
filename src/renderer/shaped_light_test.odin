package renderer

import "core:testing"
import m "../core/math"

@(test)
test_shaped_lights :: proc(t: ^testing.T) {
	rect, err := rectangle_light({1, 2, 3}, {0, 0, 2}, {0, 1, 0}, {1, 2, 4}, 8)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, rect.center_range, [4]f32{1, 2, 3, 8})
	testing.expect_value(t, rect.axis_length, [4]f32{0, 0, 1, 2})
	testing.expect_value(t, rect.across_width, [4]f32{0, 1, 0, 1})
	testing.expect_value(t, rect.emission_area, [4]f32{1, 2, 4, 8})

	tube, tube_err := tube_light({1, 3, 1}, {5, 3, 1}, 0.125, {4, 2, 1}, 10)
	testing.expect_value(t, tube_err, Error.None)
	testing.expect_value(t, tube.center_range, [4]f32{3, 3, 1, 10})
	testing.expect_value(t, tube.axis_length, [4]f32{1, 0, 0, 2})
	testing.expect_value(t, tube.across_width, [4]f32{0, 0, 0, 0.125})
	testing.expect_value(t, tube.emission_area.w, 1)
}

@(test)
test_invalid_shaped_lights :: proc(t: ^testing.T) {
	x := m.Vec3{1, 0, 0}
	_, err := rectangle_light({}, x, x, {}, 8)
	testing.expect_value(t, err, Error.Invalid_Usage)
	_, err = tube_light({}, {}, 1, {}, 3)
	testing.expect_value(t, err, Error.Invalid_Size)
	_, err = tube_light({}, x, 1, {}, 0)
	testing.expect_value(t, err, Error.Invalid_Size)
	_, err = tube_light({}, x, 1, -x, 1)
	testing.expect_value(t, err, Error.Invalid_Usage)
}
