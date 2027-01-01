package renderer

import "../assets"
import m "../core/math"

Model_Bounds :: struct {
	center, half_size: m.Vec3,
}

@(private = "file")
rest_point :: proc(
	point: m.Vec4,
	influence: assets.Skin_Vertex,
	palette: []m.Mat4,
) -> (
	m.Vec4,
	Model_Error,
) {
	world: m.Vec4
	for weight, i in influence.weights {
		if weight == 0 {
			continue
		}
		joint := int(influence.joints[i])
		if joint >= len(palette) {
			return {}, assets.File_Error.Invalid_Reference
		}
		world += (palette[joint] * point) * weight
	}
	return world, nil
}

@(private)
rest_extents :: proc(
	source: assets.Model,
	worlds: []m.Mat4,
) -> (
	bounds: Model_Bounds,
	err: Model_Error,
) {
	transforms := make([]m.Mat4, len(source.skin_joints), context.temp_allocator)
	for joint, i in source.skin_joints {
		transforms[i] = worlds[joint.node] * joint.inverse_bind
	}

	low := m.Vec3{max(f32), max(f32), max(f32)}
	high := -low
	for node, i in source.nodes {
		if node.mesh == assets.NO_INDEX {
			continue
		}
		mesh := source.meshes[node.mesh]

		skinned := node.skin != assets.NO_INDEX && len(source.skin_vertices) > 0
		palette: []m.Mat4
		if skinned {
			skin := source.skins[node.skin]
			palette = transforms[skin.first_joint:][:skin.joint_count]
		}

		for part in source.submeshes[mesh.first_submesh:][:mesh.submesh_count] {
			for k in part.first_index ..< part.first_index + part.index_count {
				index: u32
				switch indices in source.indices {
				case []u16:
					index = u32(indices[k])
				case []u32:
					index = indices[k]
				}
				p := source.vertices[index].position
				point := m.Vec4{p.x, p.y, p.z, 1}
				world: m.Vec4
				if skinned {
					world = rest_point(point, source.skin_vertices[index], palette) or_return
				} else {
					world = worlds[i] * point
				}

				for axis in 0 ..< 3 {
					low[axis] = min(low[axis], world[axis])
					high[axis] = max(high[axis], world[axis])
				}
			}
		}
	}
	if low.x > high.x {
		return {}, nil
	}
	return {(low + high) * .5, (high - low) * .5}, nil
}
