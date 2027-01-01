package deform

import m "../core/math"
import "core:math"

Particle :: struct {
	position, target: m.Vec3,
	inverse_mass:     f32,
}

Link :: struct {
	a, b:        int,
	rest_length: f32,
	contraction: f32,
}

Cell :: struct {
	nodes:        [4]int,
	rest_volume6: f32,
}

Settings :: struct {
	iterations:                  int,
	attachment, stretch, volume: f32,
}

tetrahedron :: proc(points: []Particle, nodes: [4]int) -> Cell {
	a, b, c, d := nodes[0], nodes[1], nodes[2], nodes[3]
	p := points[a].position
	u := points[b].position - p
	v := points[c].position - p
	w := points[d].position - p
	return {nodes, m.dot(u, m.cross(v, w))}
}

@(private)
project_link :: proc(points: []Particle, link: Link, stiffness, effort: f32) {
	a, b := &points[link.a], &points[link.b]
	weight := a.inverse_mass + b.inverse_mass
	if weight == 0 do return

	delta := b.position - a.position
	length := m.length(delta)
	if length == 0 do return

	rest := link.rest_length * (1 - link.contraction * effort)
	correction := delta * (stiffness * (length - rest) / (length * weight))
	a.position += correction * a.inverse_mass
	b.position -= correction * b.inverse_mass
}

@(private)
project_volume :: proc(points: []Particle, cell: Cell, stiffness: f32) {
	a := &points[cell.nodes[0]]
	b := &points[cell.nodes[1]]
	c := &points[cell.nodes[2]]
	d := &points[cell.nodes[3]]
	u := b.position - a.position
	v := c.position - a.position
	w := d.position - a.position

	gb := m.cross(v, w)
	gc := m.cross(w, u)
	gd := m.cross(u, v)
	ga := -(gb + gc + gd)
	weight :=
		a.inverse_mass * m.dot(ga, ga) +
		b.inverse_mass * m.dot(gb, gb) +
		c.inverse_mass * m.dot(gc, gc) +
		d.inverse_mass * m.dot(gd, gd)
	if weight == 0 do return

	scale := stiffness * (cell.rest_volume6 - m.dot(u, gb)) / weight
	a.position += ga * (scale * a.inverse_mass)
	b.position += gb * (scale * b.inverse_mass)
	c.position += gc * (scale * c.inverse_mass)
	d.position += gd * (scale * d.inverse_mass)
}

Section :: struct {
	center: m.Vec3,
	radius: f32,
}

offset_surface :: proc(
	surface: []m.Vec3,
	center: m.Vec3,
	ring: []Particle,
	thickness: f32,
) -> Section {
	assert(len(surface) == len(ring))
	radius: f32
	for point, i in ring {
		delta := point.position - center
		surface[i] = point.position + m.normalize_or_zero(delta) * thickness
		radius = max(radius, m.length(surface[i] - center))
	}
	return {center, radius}
}

@(private)
project_contact :: proc(points: []Particle, a, b: Section) {
	axis := b.center - a.center
	length_sq := m.dot(axis, axis)
	if length_sq == 0 do return
	projection := axis / length_sq
	for &p in points {
		if p.inverse_mass == 0 do continue
		t := clamp(m.dot(p.position - a.center, projection), 0, 1)
		center := a.center + t * axis
		radius := a.radius + t * (b.radius - a.radius)
		delta := p.position - center
		distance_sq := m.dot(delta, delta)
		if distance_sq >= radius * radius do continue

		if distance_sq == 0 {
			side: m.Vec3 = {1, 0, 0}
			if abs(axis.x) > abs(axis.y) do side = {0, 1, 0}
			p.position = center + radius * m.normalize(m.cross(axis, side))
		} else {
			p.position = center + delta * (radius / math.sqrt(distance_sq))
		}
	}
}

// Quasistatic solve. Zero inverse mass pins a particle to its target.
solve :: proc(
	points: []Particle,
	links: []Link,
	cells: []Cell,
	settings: Settings,
	effort: f32 = 0,
	contacts: []Section = nil,
) {
	assert(0 <= effort && effort <= 1)
	assert(0 <= settings.attachment && settings.attachment <= 1)
	assert(0 <= settings.stretch && settings.stretch <= 1)
	assert(0 <= settings.volume && settings.volume <= 1)
	for &p in points {
		if p.inverse_mass == 0 do p.position = p.target
	}

	for _ in 0 ..< settings.iterations {
		for &p in points {
			p.position += (p.target - p.position) * settings.attachment
		}
		for link in links do project_link(points, link, settings.stretch, effort)
		for cell in cells do project_volume(points, cell, settings.volume)

		for i in 1 ..< len(contacts) {
			project_contact(points, contacts[i - 1], contacts[i])
		}
	}
}
