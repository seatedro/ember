package bake

// Sample normalized UVs at texel centers. For interleaved data, start dst
// at the first byte of the chosen channel and set stride to bytes per pixel.
bake_height_map :: proc(
	dst: []u8, size: [2]int,
	source: $Source, $sample: proc(Source, [2]f32) -> f32,
	stride: int = 1,
) {
	assert(size.x > 0 && size.y > 0 && stride > 0)
	assert(len(dst) > (size.x * size.y - 1) * stride)

	extent := [2]f32{f32(size.x), f32(size.y)}
	for y in 0 ..< size.y {
		for x in 0 ..< size.x {
			uv := ([2]f32{f32(x), f32(y)} + .5) / extent
			height := clamp(sample(source, uv), 0, 1)
			dst[(y * size.x + x) * stride] = u8(height * 255 + .5)
		}
	}
}
