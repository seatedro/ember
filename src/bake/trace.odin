package bake

import m "../core/math"

Triangle :: struct {
	a, b, c:          m.Vec3,
	albedo, emission: m.Vec3,
}

Scene :: struct {
	triangles: []Triangle,
	nodes:     [dynamic]Node,
}

@(private)
Node :: struct {
	lo, hi:     m.Vec3,
	first, end: int,
	next:       int,
}

create_scene :: proc(triangles: []Triangle) -> Scene {
	scene := Scene{triangles = make([]Triangle, len(triangles))}
	copy(scene.triangles, triangles)
	if len(triangles) != 0 {
		build_tree(&scene, 0, len(triangles))
	}
	return scene
}

destroy_scene :: proc(scene: ^Scene) {
	delete(scene.triangles)
	delete(scene.nodes)
	scene^ = {}
}

@(private)
build_tree :: proc(scene: ^Scene, first, end: int) {
	faces := scene.triangles
	lo, hi := faces[first].a, faces[first].a
	for face in faces[first:end] {
		for i in 0 ..< 3 {
			lo[i] = min(lo[i], face.a[i], face.b[i], face.c[i])
			hi[i] = max(hi[i], face.a[i], face.b[i], face.c[i])
		}
	}

	index := len(scene.nodes)
	append(&scene.nodes, Node{lo = lo, hi = hi})
	if end - first <= 6 {
		scene.nodes[index].first = first
		scene.nodes[index].end = end
	} else {
		size := hi - lo
		axis := 0
		if size.y > size[axis] do axis = 1
		if size.z > size[axis] do axis = 2
		three_times_midpoint := (lo[axis] + hi[axis]) * 1.5
		split := first
		for i in first ..< end {
			f := &faces[i]
			if f.a[axis] + f.b[axis] + f.c[axis] < three_times_midpoint {
				faces[split], faces[i] = faces[i], faces[split]
				split += 1
			}
		}
		if min(split - first, end - split) < (end - first + 7) / 8 {
			split = (first + end) / 2
		}
		build_tree(scene, first, split)
		build_tree(scene, split, end)
	}
	scene.nodes[index].next = len(scene.nodes)
}

@(private)
trace :: proc(
	scene: ^Scene,
	origin, direction: m.Vec3,
	limit: f32,
	any_hit := false,
) -> (hit: ^Triangle, distance: f32) {
	distance = limit
	inverse: m.Vec3
	for d, i in direction {
		inverse[i] = 1 / d if d != 0 else 0
	}

	for i := 0; i < len(scene.nodes); {
		node := &scene.nodes[i]
		a := (node.lo - origin) * inverse
		b := (node.hi - origin) * inverse
		for d, axis in direction {
			if d != 0 do continue
			if origin[axis] < node.lo[axis] || origin[axis] > node.hi[axis] {
				a[axis], b[axis] = -1, -1
			} else {
				a[axis], b[axis] = -max(f32), max(f32)
			}
		}
		near := max(0, min(a.x, b.x), min(a.y, b.y), min(a.z, b.z))
		far := min(distance, max(a.x, b.x), max(a.y, b.y), max(a.z, b.z))
		if near > far {
			i = node.next
			continue
		}

		for &face in scene.triangles[node.first:node.end] {
			ab := face.b - face.a
			ac := face.c - face.a
			p := m.cross(direction, ac)
			det := m.dot(ab, p)
			if abs(det) < 1e-8 do continue

			offset := origin - face.a
			u := m.dot(offset, p) / det
			if u < 0 || u > 1 do continue
			q := m.cross(offset, ab)
			v := m.dot(direction, q) / det
			if v < 0 || u + v > 1 do continue
			t := m.dot(ac, q) / det
			if t <= 0 || t >= distance do continue
			hit, distance = &face, t
			if any_hit do return
		}
		i += 1
	}
	return
}
