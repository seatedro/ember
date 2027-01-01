package deform

import m "../core/math"
import "core:math"
import "core:testing"

@(test)
quarter_turn_supports_preserve_radius_across_a_hinge :: proc(t: ^testing.T) {
	rotations: [5]m.Quaternion
	turn := m.quaternion_angle_axis(math.PI / 2, {0, 0, 1})
	rotation_chain(rotations[:], 1, -turn)
	for i in 0 ..= 8 {
		f := f32(i) / 8
		p := rotate_offset(rotations[:], {1, 0, 0}, f)
		theta := f * math.PI / 2
		expected := m.Vec3{math.cos(theta), math.sin(theta), 0}
		testing.expect(t, m.length(m.normalize(p) - expected) < 1e-5)
		testing.expect(t, m.length(p) > .98)
	}
}

@(test)
graded_twist_excludes_swing_in_a_rotated_frame :: proc(t: ^testing.T) {
	base := m.quaternion_angle_axis(.45, {0, 1, 0})
	swing := m.quaternion_angle_axis(-.61, {1, 0, 0})
	axis := m.Vec3{0, 0, 1}
	roll := m.quaternion_angle_axis(1.3, axis)
	local := twist(base, -base * swing * roll, axis)

	rotations: [5]m.Quaternion
	rotation_chain(rotations[:], base, base * local)
	for q, i in rotations {
		expected := base * m.quaternion_angle_axis(1.3 * f32(i) / 4, axis)
		testing.expect(t, abs(real(conj(q) * expected)) > .99999)
	}
	testing.expect(t, twist(1, swing, {}) == 1)
}

@(test)
moving_an_attachment_and_contracting_a_link_displace_volume :: proc(t: ^testing.T) {
	points := []Particle {
		{},
		{position = {1, 0, 0}, target = {1, 0, 0}, inverse_mass = 1},
		{position = {0, 1, 0}, target = {0, 1, 0}},
		{position = {0, 0, 1}, target = {0, 0, 1}, inverse_mass = 1},
	}
	links := []Link{{0, 1, 1, .25}}
	cells := []Cell{tetrahedron(points, {0, 1, 2, 3})}
	settings := Settings {
		iterations = 32,
		stretch    = 1,
		volume     = 1,
	}
	solve(points, links, cells, settings)
	testing.expect_value(t, points[3].position.z, 1)

	points[2].target.y = .9
	solve(points, links, cells, settings, effort = 1)
	testing.expect_value(t, points[2].position, points[2].target)
	testing.expect(t, abs(points[1].position.x - .75) < 1e-3)
	testing.expect(t, points[3].position.z > 1.45)
	testing.expect(t, abs(tetrahedron(points, cells[0].nodes).rest_volume6 - 1) < 1e-5)
}

@(test)
surface_follows_the_solve_and_pushes_a_connected_sheet :: proc(t: ^testing.T) {
	ring := []Particle{{position = {1, 0, 0}}}
	surface: [1]m.Vec3
	a := offset_surface(surface[:], {}, ring, .1)
	ring[0].position = {1.2, 0, 1}
	b := offset_surface(surface[:], {0, 0, 1}, ring, .1)
	testing.expect(t, abs(surface[0].x - 1.3) < 1e-5)

	points := []Particle {
		{position = {1, 0, .5}, inverse_mass = 1},
		{position = {2, 0, .5}, inverse_mass = 1},
		{position = {0, 0, .5}, inverse_mass = 1},
	}
	links := []Link{{0, 1, 1, 0}}
	solve(points, links, nil, {iterations = 12, stretch = 1}, contacts = []Section{a, b})
	testing.expect(t, abs(points[0].position.x - 1.2) < 1e-5)
	testing.expect(t, abs(points[1].position.x - 2.2) < 1e-3)
	testing.expect(t, abs(m.length(points[2].position - {0, 0, .5}) - 1.2) < 1e-5)
}
