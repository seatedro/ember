package bake

import "core:math"

Paver_Pattern :: struct {
	cells:   [2]f32, // columns and rows per repeat
	pitch:   [2]f32, // centre spacing in metres
	gap:     f32,    // joint width in metres
	bevel:   f32,    // edge radius in metres
	crown:   f32,    // fraction of the rise above the bevel
	stagger: f32,    // offset of odd rows as a fraction of the pitch
}

paver_height :: proc(profile: Paver_Pattern, uv: [2]f32) -> f32 {
	cell := uv * profile.cells
	row := math.floor(cell.y)
	x := cell.x + (profile.stagger if int(row) % 2 != 0 else 0)
	local := [2]f32{abs(x - math.floor(x) - .5), abs(cell.y - row - .5)}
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
