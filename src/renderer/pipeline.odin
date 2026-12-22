package renderer

import "../core/pool"
import "../rhi"
import "../shaders"

Pipeline :: struct {
	shadows:     bool,
	environment: bool,
	skinned:     bool,
	shader:      shaders.Shader,
	handle:      rhi.Pipeline_Handle,
}

Pipeline_Settings :: rhi.Pipeline_Settings
Texture_Binding_Desc :: rhi.Texture_Binding_Desc

create_pipeline :: proc(
	renderer: ^Renderer,
	shader: shaders.Shader,
	settings: Pipeline_Settings,
	textures: []Texture_Binding_Desc = nil,
	lighting: bool = false,
	shadows: bool = false,
	material_uniforms := true,
	environment := false,
	skinned := false,
) -> (
	pipeline: Pipeline,
	err: Error,
) {
	mesh_settings := settings
	if settings.instance_layout != (Vertex_Layout{}) &&
	   settings.instance_layout != INSTANCE_LAYOUT {
		return {}, .Invalid_Vertex_Layout
	}

	mesh_settings.instance_layout = INSTANCE_LAYOUT
	blocks: [5]rhi.Uniform_Block_Desc
	blocks[0] = {name = "Per_View", binding = VIEW_BINDING}
	block_count := 1
	if material_uniforms {
		blocks[block_count] = {name = "Material", binding = MATERIAL_BINDING}
		block_count += 1
	} else if lighting || shadows || skinned {
		return {}, .Invalid_Usage
	}
	if lighting {
		blocks[block_count] = {name = "Lighting_Uniforms", binding = LIGHTING_BINDING}
		blocks[block_count + 1] = {name = "Spot_Uniforms", binding = SPOT_BINDING}
		block_count += 2
	}
	if skinned {
		blocks[block_count] = {name = "Skin", binding = SKIN_BINDING}
		block_count += 1
	}

	texture_bindings: [rhi.MAX_TEXTURE_BINDINGS]Texture_Binding_Desc
	count := len(textures)
	if count + (1 if shadows else 0) + (3 if environment else 0) > len(texture_bindings) ||
	   ((shadows || environment) && !lighting) {
		return {}, .Invalid_Usage
	}
	copy(texture_bindings[:], textures)
	if environment {
		for name, i in ([3]string {
				"environment_diffuse",
				"environment_specular",
				"environment_brdf",
			}) {
			texture_bindings[count] = {
				name    = name,
				binding = u32(4 + i),
			}
			count += 1
		}
	}
	if shadows {
		texture_bindings[count] = {
			name    = "shadow_texture",
			binding = SHADOW_TEXTURE_BINDING,
		}
		count += 1
	}
	bindings := texture_bindings[:count]

	pipeline.handle, err = rhi.create_pipeline(
		renderer.device,
		{
			vertex_shader = shader.vertex,
			fragment_shader = shader.fragment,
			settings = mesh_settings,
			uniform_blocks = blocks[:block_count],
			textures = bindings,
			label = "mesh draw",
		},
	)
	if err != .None {
		return
	}

	slot := pool.get(&renderer.device.pipelines, pipeline.handle)
	if slot.requirements.uniform_sizes[VIEW_BINDING] > size_of(Per_View) ||
	   slot.requirements.uniform_sizes[LIGHTING_BINDING] > size_of(Lighting_Uniforms) ||
	   slot.requirements.uniform_sizes[SPOT_BINDING] > MAX_SPOT_LIGHTS * size_of(Spot_Light_Uniform) ||
	   slot.requirements.uniform_sizes[SKIN_BINDING] > size_of(Joint_Uniforms) {
		destroy_pipeline(renderer, &pipeline)
		return pipeline, .Invalid_Size
	}

	pipeline.shader = shader
	pipeline.shadows = shadows
	pipeline.environment = environment
	pipeline.skinned = skinned

	return
}

destroy_pipeline :: proc(renderer: ^Renderer, pipeline: ^Pipeline) -> Error {
	if pipeline.handle.generation != 0 {
		if err := rhi.destroy_pipeline(renderer.device, pipeline.handle); err != .None {
			return err
		}
	}

	pipeline^ = {}

	return .None
}

@(private)
validate_draw :: proc(
	device: ^rhi.Device,
	pipeline: ^Pipeline,
	mesh: ^Mesh,
	material: ^Material,
) -> Error {
	slot := pool.get(&device.pipelines, pipeline.handle)
	if slot == nil {
		return .Invalid_Handle
	}

	if slot.settings.layout != mesh.layout {
		return .Invalid_Vertex_Layout
	}

	if pipeline.shader != material.shader {
		return .Invalid_Pipeline_State
	}

	parameters := pool.get(&device.buffers, material.parameters)
	if parameters == nil {
		return .Invalid_Handle
	}

	if .Uniform not_in parameters.usage {
		return .Invalid_Buffer_Binding
	}

	if slot.requirements.uniform_sizes[MATERIAL_BINDING] > parameters.size {
		return .Invalid_Size
	}

	for required, binding in slot.requirements.texture_bindings {
		if !required ||
		   (pipeline.shadows && binding == SHADOW_TEXTURE_BINDING) ||
		   (pipeline.environment && binding >= 4 && binding <= 6) {
			continue
		}

		if pool.get(&device.textures, material.textures[binding]) == nil {
			return .Invalid_Handle
		}
	}

	return .None
}
