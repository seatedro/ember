package bake

import "core:testing"

@(test)
tile_height_repeats_across_staggered_rows_and_negative_coordinates :: proc(t: ^testing.T) {
	tile := Tile_Profile{pitch = {.2, .1}, gap = .01, bevel = .01, crown = .1, stagger = .5}
	for uv in ([3][2]f32{{.5, .5}, {0, 1.5}, {-1, -.5}}) {
		testing.expect_value(t, tile_height(tile, uv), 1)
	}
	for uv in ([3][2]f32{{0, .5}, {.5, 1.5}, {.2, -1}}) {
		testing.expect_value(t, tile_height(tile, uv), 0)
	}
	edge := tile_height(tile, {.04, .5})
	testing.expect(t, edge > 0 && edge < tile_height(tile, {.2, .5}))
}
