package bake

import "core:testing"

@(test)
height_map_samples_a_ramp_without_changing_other_channels :: proc(t: ^testing.T) {
	ramp :: proc(slope: f32, uv: [2]f32) -> f32 {
		return slope * uv.x
	}

	pixels := [8]u8{1, 0, 2, 0, 3, 0, 4, 0}
	bake_height_map(pixels[1:], {2, 2}, f32(1), ramp, stride = 2)
	testing.expect_value(t, pixels, [8]u8{1, 64, 2, 191, 3, 64, 4, 191})
}

@(test)
paver_height_repeats_across_staggered_rows_and_negative_coordinates :: proc(t: ^testing.T) {
	pavers := Paver_Pattern{cells = {1, 2}, pitch = {.2, .1}, gap = .01, bevel = .01, crown = .1, stagger = .5}
	for uv in ([3][2]f32{{.5, .25}, {0, .75}, {-1, -.25}}) {
		testing.expect_value(t, paver_height(pavers, uv), 1)
	}
	for uv in ([3][2]f32{{0, .25}, {.5, .75}, {.2, -.5}}) {
		testing.expect_value(t, paver_height(pavers, uv), 0)
	}
	edge := paver_height(pavers, {.04, .25})
	testing.expect(t, edge > 0 && edge < paver_height(pavers, {.2, .25}))
}
