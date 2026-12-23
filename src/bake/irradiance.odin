package bake

import "core:math"
import m "../core/math"

Light :: struct {
	position, intensity:  m.Vec3,
	range:                f32,
	direction:            m.Vec3,
	inner_cos, outer_cos: f32,
}

Lighting :: struct {
	sky:    m.Vec3,
	lights: []Light,
}

Grid :: struct {
	first: m.Vec3,
	step:  f32,
	count: [3]int,
}

atlas_size :: proc(grid: Grid) -> (width, height: int) {
	return 6 * grid.count.x, grid.count.y * grid.count.z
}

@(private)
sphere_direction :: proc(y, angle: f32) -> m.Vec3 {
	r := math.sqrt(max(0, 1 - y*y))
	return {r * math.cos(angle), y, r * math.sin(angle)}
}

@(private)
incoming :: proc(scene: ^Scene, lighting: Lighting, p, ray, scatter: m.Vec3) -> m.Vec3 {
	face, t := trace(scene, p, ray, max(f32))
	if face == nil {
		return lighting.sky if ray.y > 0 else {}
	}

	n := m.normalize(m.cross(face.b - face.a, face.c - face.a))
	if m.dot(ray, n) > 0 do n = -n
	point := p + ray * t + n * 0.001
	irradiance: m.Vec3
	bounce := m.normalize_or_zero(n + scatter)
	if bounce.y > 0 {
		blocker, _ := trace(scene, point, bounce, max(f32), true)
		if blocker == nil do irradiance += lighting.sky
	}

	for light in lighting.lights {
		d := light.position - point
		r2 := m.dot(d, d)
		if r2 >= light.range * light.range || r2 == 0 do continue
		distance := math.sqrt(r2)
		l := d / distance
		cosine := m.dot(n, l)
		if cosine <= 0 do continue

		cone: f32 = 1
		if light.inner_cos > light.outer_cos {
			angle := -m.dot(l, light.direction)
			x := clamp((angle - light.outer_cos) / (light.inner_cos - light.outer_cos), 0, 1)
			cone = x * x * (3 - 2*x)
			if cone == 0 do continue
		}
		blocker, _ := trace(scene, point, l, distance, true)
		if blocker != nil do continue
		fade := 1 - r2 / (light.range * light.range)
		irradiance += light.intensity * (cosine * cone * fade * fade / (math.PI * (1 + r2)))
	}
	return face.emission + face.albedo * irradiance
}

// Six cosine-weighted faces per probe, ordered +X, -X, +Y, -Y, +Z, -Z.
bake_irradiance :: proc(
	scene: ^Scene,
	lighting: Lighting,
	grid: Grid,
	samples: int,
	pixels: [][4]f16,
) {
	width, height := atlas_size(grid)
	for count in grid.count do assert(count > 0)
	assert(grid.step > 0 && samples >= 8 && len(pixels) == width * height)

	rays := make([]m.Vec3, samples)
	scatter := make([]m.Vec3, samples)
	defer delete(rays)
	defer delete(scatter)

	for i in 0 ..< samples {
		y := (f32(i) + 0.5) * 2 / f32(samples) - 1
		rays[i] = sphere_direction(y, f32(i) * 2.39996323)
		phase := (f32(i) + 0.5) * 0.41421356
		scatter[i] = sphere_direction(2 * (phase - math.floor(phase)) - 1, f32(i) * 1.32471796)
	}

	for y in 0 ..< grid.count.y {
		for z in 0 ..< grid.count.z {
			row := (y * grid.count.z + z) * width
			for x in 0 ..< grid.count.x {
				p := grid.first + m.Vec3{f32(x), f32(y), f32(z)} * grid.step
				sum: [6]m.Vec3
				weight: [6]f32

				for ray, i in rays {
					radiance := incoming(scene, lighting, p, ray, scatter[i])
					for d, axis in ray {
						face := axis * 2 + int(d < 0)
						sum[face] += radiance * abs(d)
						weight[face] += abs(d)
					}
				}

				for total, face in sum {
					c := total / weight[face]
					pixels[row + face * grid.count.x + x] = {f16(c.x), f16(c.y), f16(c.z), 1}
				}
			}
		}
	}
}
