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
