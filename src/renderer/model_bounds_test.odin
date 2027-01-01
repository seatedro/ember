package renderer

import "../assets"
import m "../core/math"
import "../geometry"
import "core:testing"

@(test)
rest_bounds_use_only_referenced_vertices_in_world_space :: proc(t: ^testing.T) {
	source := assets.Model {
		nodes     = {{mesh = 0, skin = assets.NO_INDEX}},
		meshes    = {{submesh_count = 1}},
		submeshes = {{index_count = 3}},
		vertices  = []geometry.Vertex {
			{position = {-2, -1, 0}},
			{position = {2, -1, 0}},
			{position = {0, 1, 0}},
			{position = {100, 100, 100}},
		},
		indices   = []u16{0, 1, 2},
	}
	world := m.identity()
	world[0, 3] = 12
	bounds, err := rest_extents(source, {world})
	testing.expect(t, err == nil)
	testing.expect_value(t, bounds, Model_Bounds{{12, 0, 0}, {2, 1, 0}})
}

@(test)
skinned_bounds_use_the_joint_palette_instead_of_the_mesh_transform :: proc(t: ^testing.T) {
	source := assets.Model {
		nodes         = {{mesh = 0, skin = 0}, {mesh = assets.NO_INDEX}},
		meshes        = {{submesh_count = 1}},
		submeshes     = {{index_count = 3}},
		vertices      = {{position = {1, 0, 0}}},
		indices       = []u32{0, 0, 0},
		skins         = {{joint_count = 1}},
		skin_joints   = {{node = 1, inverse_bind = m.identity()}},
		skin_vertices = {{weights = {1, 0, 0, 0}}},
	}
	joint := m.identity()
	joint[1, 3] = 2
	bounds, err := rest_extents(source, {m.identity(), joint})
	testing.expect(t, err == nil)
	testing.expect_value(t, bounds.center, m.Vec3{1, 2, 0})
}

@(test)
rest_bounds_blend_joints_from_the_selected_skin :: proc(t: ^testing.T) {
	bind := m.identity()
	bind[0, 3] = -1
	source := assets.Model {
		nodes         = {{mesh = 0, skin = 1}, {mesh = assets.NO_INDEX}, {mesh = assets.NO_INDEX}},
		meshes        = {{submesh_count = 1}},
		submeshes     = {{index_count = 3}},
		vertices      = {{position = {1, 0, 0}}},
		indices       = []u16{0, 0, 0},
		skins         = {{joint_count = 1}, {first_joint = 1, joint_count = 2}},
		skin_joints   = {
			{node = 0, inverse_bind = m.identity()},
			{node = 1, inverse_bind = bind},
			{node = 2, inverse_bind = bind},
		},
		skin_vertices = {{joints = {0, 1, 0, 0}, weights = {.25, .75, 0, 0}}},
	}
	left, right := m.identity(), m.identity()
	left[0, 3], right[0, 3] = -4, 4
	bounds, err := rest_extents(source, {m.identity(), left, right})
	testing.expect(t, err == nil)
	testing.expect_value(t, bounds.center, m.Vec3{2, 0, 0})

	source.nodes[0].skin = 0
	_, err = rest_extents(source, {m.identity(), left, right})
	testing.expect(t, err == assets.File_Error.Invalid_Reference)
}
