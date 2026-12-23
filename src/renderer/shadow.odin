package renderer

import emath "../core/math"
import "../shaders"
import "core:math"

Shadow_View :: struct {
	center:    emath.Vec3,
	origin:    emath.Vec3d,
	half_size: [2]f32,
	depth:     f32,
}

Shadow_Settings :: struct {
	enabled:          bool,
	light_index:      u32,
	bias, slope_bias: f32,
}

MAX_SPOT_SHADOWS :: 4

@(private)
Spot_Shadow :: struct {
	index:           u32,
	light:           Spot_Light,
	view_projection: emath.Mat4,
}

Shadow_Map :: struct {
	target:          Render_Target,
	pipeline:        Pipeline,
	material:        Material,
	draws:           Draw_List,
	view_projection: emath.Mat4,
	origin:          emath.Vec3d,
	spots:           [MAX_SPOT_SHADOWS]Spot_Shadow,
	spot_count:      int,
	ready:           bool,
}

create_shadow_map :: proc(
	renderer: ^Renderer,
	library: ^shaders.Library,
	resolution: i32,
	layout := VERTEX_LAYOUT,
) -> (
	shadow: Shadow_Map,
	err: Error,
) {
	shadow.draws = create_draw_list()
	defer {
		if err != .None {
			destroy_shadow_map(renderer, &shadow)
		}
	}

	shadow.target, err = create_render_target(
		renderer,
		{width = resolution, height = resolution, depth_only = true, label = "shadow map"},
	)
	if err != .None {
		return
	}

	program, shader_error := load_builtin_shader(library, .Shadow_Depth)
	if shader_error != .None {
		err = .Backend_Failed
		return
	}

	shadow.pipeline, err = create_pipeline(
		renderer,
		program,
		{
			layout = layout,
			depth_only = true,
			depth = {test_enabled = true, write_enabled = true, compare = .Greater},
		},
		material_uniforms = false,
	)
	if err != .None {
		return
	}

	shadow.material, err = create_material(renderer, program, Tint_Parameters{})
	return
}

draw_directional_shadow :: proc(
	renderer: ^Renderer,
	shadow: ^Shadow_Map,
	list: ^Draw_List,
	light: Directional_Light,
	view: Shadow_View,
) -> (
	err: Error,
) {
	shadow.ready = false
	shadow.spot_count = 0
	for value in light.direction {
		if math.is_nan(value) || math.is_inf(value) {
			return .Invalid_Usage
		}
	}
	magnitude := max(abs(light.direction.x), abs(light.direction.y), abs(light.direction.z))
	if magnitude == 0 {
		return .Invalid_Usage
	}

	for value in ([3]f32{view.half_size.x, view.half_size.y, view.depth}) {
		if !(value > 0) || math.is_inf(value) {
			return .Invalid_Size
		}
	}
	for value in view.center {
		if math.is_nan(value) || math.is_inf(value) {
			return .Invalid_Usage
		}
	}

	direction := emath.normalize(light.direction / magnitude)
	up := emath.Vec3{0, 1, 0}
	if abs(direction.y) > 0.99 {
		up = {0, 0, 1}
	}
	light_view := emath.look_at(direction, {}, up)
	for row in 0 ..< 3 {
		light_view[row, 3] = 0
	}
	center := view.origin + emath.to_vec3d(view.center)

	projection := emath.identity()
	projection[0, 0] = 1 / view.half_size.x
	projection[1, 1] = 1 / view.half_size.y
	projection[2, 2] = 1 / view.depth
	projection[2, 3] = 0.5
	light_matrix := projection * light_view
	for value in transmute([16]f32)light_matrix {
		if math.is_nan(value) || math.is_inf(value) {
			return .Invalid_Usage
		}
	}

	shadow_casters(shadow, list) or_return
	if err = begin_pass(renderer, {target = &shadow.target}); err != .None {
		return
	}
	defer {
		end_error := end_pass(renderer)
		if err == .None {
			err = end_error
		}
		if err == .None {
			shadow.view_projection = light_matrix
			shadow.origin = center
			shadow.ready = true
		}
	}

	return draw_list(renderer, &shadow.draws, {position = center, orientation = 1}, light_matrix)
}

@(private)
shadow_casters :: proc(shadow: ^Shadow_Map, list: ^Draw_List) -> Error {
	clear_draw_list(&shadow.draws)
	for entry in list.items {
		if entry.item.order != .Opaque {
			continue
		}

		add_draw(&shadow.draws, {
			pipeline  = shadow.pipeline,
			material  = shadow.material,
			mesh      = entry.item.mesh,
			transform = entry.item.transform,
			origin    = entry.item.origin,
		}) or_return
	}
	return .None
}

@(private)
spot_projection :: proc(light: Spot_Light, near: f32) -> (result: emath.Mat4, err: Error) {
	if !(near > 0 && near < light.range) || math.is_inf(light.range) ||
	   !(light.outer_angle > 0 && light.outer_angle < math.PI / 2) {
		return {}, .Invalid_Size
	}
	position_range(light, light.origin) or_return
	axis := light_direction(light.direction) or_return
	up := emath.Vec3{0, 1, 0}
	if abs(axis.y) > 0.99 {
		up = {0, 0, 1}
	}

	projection := emath.perspective(2 * light.outer_angle, 1, near, light.range)
	result = projection * emath.look_at({}, axis, up)
	for value in transmute([16]f32)result {
		if !emath.finite(value) {
			return {}, .Invalid_Size
		}
	}
	return
}

draw_spot_shadows :: proc(
	renderer: ^Renderer,
	shadow: ^Shadow_Map,
	list: ^Draw_List,
	lights: []Spot_Light,
	indices: []u32,
	near: f32,
) -> Error {
	shadow.ready = false
	shadow.spot_count = 0
	if len(indices) == 0 || len(indices) > MAX_SPOT_SHADOWS || len(lights) > MAX_SPOT_LIGHTS {
		return .Invalid_Capacity
	}

	size := shadow.target.width / 2
	if size < 1 || shadow.target.width != 2 * size {
		return .Invalid_Size
	}

	for index, i in indices {
		if index >= u32(len(lights)) {
			return .Invalid_Usage
		}
		for previous in indices[:i] {
			if index == previous {
				return .Invalid_Usage
			}
		}

		light := lights[index]
		projection := spot_projection(light, near) or_return
		shadow.spots[i] = {index, light, projection}
	}

	shadow_casters(shadow, list) or_return
	for spot, i in shadow.spots[:len(indices)] {
		center := spot.light.origin + emath.to_vec3d(spot.light.position)
		begin_pass(renderer, {
			target     = &shadow.target,
			viewport   = {i32(i % 2) * size, i32(i / 2) * size, size, size},
			depth_load = .Clear if i == 0 else .Load,
		}) or_return

		err := draw_list(
			renderer,
			&shadow.draws,
			{position = center, orientation = 1},
			spot.view_projection,
		)
		end_pass(renderer) or_return
		if err != .None {
			return err
		}
	}

	shadow.spot_count = len(indices)
	shadow.ready = true
	return .None
}

destroy_shadow_map :: proc(renderer: ^Renderer, shadow: ^Shadow_Map) -> (result: Error) {
	destroy_draw_list(&shadow.draws)
	if err := destroy_material(renderer, &shadow.material); err != .None {
		result = err
	}
	if err := destroy_pipeline(renderer, &shadow.pipeline); err != .None {
		result = err
	}
	if err := destroy_render_target(renderer, &shadow.target); err != .None {
		result = err
	}
	shadow.ready = false
	return
}
