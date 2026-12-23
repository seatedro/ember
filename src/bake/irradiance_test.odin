package bake

import "core:testing"
import m "../core/math"

@(test)
test_sky_and_atlas_layout :: proc(t: ^testing.T) {
	scene := create_scene(nil)
	defer destroy_scene(&scene)
	grid := Grid{step = 2, count = {2, 3, 4}}
	w, h := atlas_size(grid)
	testing.expect_value(t, w, 12)
	testing.expect_value(t, h, 12)
	pixels: [144][4]f16
	bake_irradiance(&scene, {sky = {1, 2, 3}}, grid, 64, pixels[:])
	for y in 0 ..< h {
		for x in 0 ..< 2 {
			testing.expect_value(t, pixels[w*y + 4 + x], [4]f16{1, 2, 3, 1})
			testing.expect_value(t, pixels[w*y + 6 + x], [4]f16{0, 0, 0, 1})
		}
	}
}

@(test)
test_bounce_and_occlusion :: proc(t: ^testing.T) {
	floor := Triangle{a = {-4, 0, -4}, b = {4, 0, -4}, c = {0, 0, 4}, albedo = {1, 0, 0}}
	wall := Triangle{a = {1, 0, -4}, b = {1, 0, 4}, c = {1, 4, 0}}
	light := Light{position = {2, 2, 0}, intensity = {20, 20, 20}, range = 8}
	lighting := Lighting{lights = {light}}
	p := m.Vec3{0, 1, 0}
	ray := m.Vec3{0, -1, 0}

	lit := create_scene({floor})
	defer destroy_scene(&lit)
	c := incoming(&lit, lighting, p, ray, {})
	testing.expect(t, c.x > 0 && c.y == 0 && c.z == 0)

	shaded := create_scene({floor, wall})
	defer destroy_scene(&shaded)
	testing.expect_value(t, incoming(&shaded, lighting, p, ray, {}), m.Vec3{})
}

@(test)
test_nearest_emitter :: proc(t: ^testing.T) {
	faces: [16]Triangle
	for &face, i in faces {
		y := f32(16 - i)
		face = {a = {0, y, -1}, b = {1, y, 0}, c = {0, y, 1}, emission = {y, 2, 3}}
	}
	scene := create_scene(faces[:])
	defer destroy_scene(&scene)
	c := incoming(&scene, {}, {}, {0, 1, 0}, {})
	testing.expect_value(t, c, m.Vec3{1, 2, 3})
	testing.expect_value(t, faces[0].a.y, 16)
	outside, _ := trace(&scene, {-1, 0, 0}, {0, 1, 0}, 4)
	testing.expect(t, outside == nil)
	short, _ := trace(&scene, {}, {0, 1, 0}, 0.75)
	testing.expect(t, short == nil)
}

@(test)
test_spot_bounce :: proc(t: ^testing.T) {
	floor := Triangle{a = {-1, 0, -1}, b = {1, 0, -1}, c = {0, 0, 1}, albedo = {1, 1, 1}}
	scene := create_scene({floor})
	defer destroy_scene(&scene)
	light := Light{
		position = {0, 1, 0}, intensity = {2, 2, 2}, range = 4,
		direction = {0, 1, 0}, inner_cos = 0.9, outer_cos = 0.6,
	}
	p := m.Vec3{0, 2, 0}
	ray := m.Vec3{0, -1, 0}
	c := incoming(&scene, {lights = {light}}, p, ray, {})
	testing.expect_value(t, c, m.Vec3{})
	light.direction = ray
	c = incoming(&scene, {lights = {light}}, p, ray, {})
	testing.expect(t, c.x > 0)
}
