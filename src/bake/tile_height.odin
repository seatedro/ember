package bake

import "core:math"

Tile_Profile :: struct {
	pitch:   [2]f32, // centre spacing in metres
	gap:     f32,    // joint width in metres
	bevel:   f32,    // edge radius in metres
	crown:   f32,    // fraction of the rise above the bevel
	stagger: f32,    // offset of odd rows in tiles
}

// Coordinates are in tiles. A staggered pattern repeats every two rows.
tile_height :: proc(profile: Tile_Profile, uv: [2]f32) -> f32 {
	row := math.floor(uv.y)
	x := uv.x + (profile.stagger if int(row) % 2 != 0 else 0)
	local := [2]f32{abs(x - math.floor(x) - .5), abs(uv.y - row - .5)}
	edge := (.5 - local) * profile.pitch - profile.gap * .5
	if min(edge.x, edge.y) <= 0 do return 0

	radius := profile.bevel
	bevel := f32(1)
	if radius > 0 {
		dx := max(radius - edge.x, 0)
		dy := max(radius - edge.y, 0)
		bevel = math.sqrt(max(0, 1 - (dx * dx + dy * dy) / (radius * radius)))
	}
	crown := (1 - 4 * local.x * local.x) * (1 - 4 * local.y * local.y)
	return bevel * math.lerp(f32(1), crown, profile.crown)
}
