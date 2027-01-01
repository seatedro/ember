package deform

import m "../core/math"

twist :: proc(from, to: m.Quaternion, local_axis: m.Vec3) -> m.Quaternion {
	axis := m.normalize_or_zero(local_axis)
	if axis == {} do return 1

	relative := conj(from) * to
	v := axis * m.dot(axis, m.Vec3(relative.xyz))
	q := quaternion(x = v.x, y = v.y, z = v.z, w = relative.w)
	if abs(q) == 0 do return 1
	return m.quaternion_normalize(q)
}

rotation_chain :: proc(rotations: []m.Quaternion, from, to: m.Quaternion) {
	assert(len(rotations) >= 2)
	for &q, i in rotations {
		q = m.quaternion_slerp(from, to, f32(i) / f32(len(rotations) - 1))
	}
}

rotate_offset :: proc(rotations: []m.Quaternion, offset: m.Vec3, weight: f32) -> m.Vec3 {
	assert(len(rotations) >= 2)
	t := clamp(weight, 0, 1) * f32(len(rotations) - 1)
	i := min(int(t), len(rotations) - 2)
	a := m.quaternion_rotate(rotations[i], offset)
	b := m.quaternion_rotate(rotations[i + 1], offset)
	return a + (b - a) * (t - f32(i))
}
