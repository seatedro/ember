package rhi

import "../core/pool"
import "../platform/graphics"
import "../platform/window"
import "core:testing"
import "types"
import gl "vendor:OpenGL"

when !graphics.METAL && #config(EMBER_GL_TESTS, false) {
	@(test)
	test_msaa_resolves_color_and_depth_across_loads :: proc(t: ^testing.T) {
		size :: 16
		win: window.Window
		if !testing.expect(t, window.create(&win, {width = size, height = size, hidden = true})) do return
		defer window.destroy(&win)

		device, err := create_device(window.device_context(&win))
		if !testing.expect(t, err == .None) do return
		defer destroy_device(&device)

		target, target_err := create_render_target(
			&device,
			{width = size, height = size, msaa = .X4},
		)
		if !testing.expect(t, target_err == .None) do return
		defer destroy_render_target(&device, target)

		if !testing.expect(t, begin_frame(&device, {size, size}) == .None) do return
		defer discard_frame(&device)
		if !testing.expect(t, begin_pass(&device, {target = target}, {1, 0, 0, 1}, 0.75) == .None) do return
		samples: i32
		gl.impl_GetIntegerv(gl.SAMPLES, &samples)
		testing.expect_value(t, samples, 4)
		if !testing.expect(t, end_pass(&device) == .None) do return

		pass := Pass_Desc {
			target     = target,
			color_load = .Load,
			depth_load = .Load,
		}
		if !testing.expect(t, begin_pass(&device, pass) == .None) do return
		if !testing.expect(t, end_pass(&device) == .None) do return
		if !testing.expect(t, end_frame(&device) == .None) do return

		slot := pool.get(&device.render_targets, target)
		color, depth: [size * size]f32
		gl.impl_BindTexture(gl.TEXTURE_2D, slot.native.color.id)
		gl.impl_GetTexImage(gl.TEXTURE_2D, 0, gl.RED, gl.FLOAT, &color)
		gl.impl_BindTexture(gl.TEXTURE_2D, slot.native.depth.id)
		gl.impl_GetTexImage(gl.TEXTURE_2D, 0, gl.DEPTH_COMPONENT, gl.FLOAT, &depth)
		for i in 0 ..< len(color) {
			testing.expect_value(t, color[i], 1)
			testing.expect_value(t, depth[i], 0.75)
		}
	}
}

@(test)
test_render_targets_default_to_one_sample :: proc(t: ^testing.T) {
	desc := Render_Target_Desc {
		width  = 32,
		height = 32,
	}
	testing.expect_value(t, desc.msaa, MSAA.Off)
	testing.expect_value(t, types.sample_count(desc.msaa), 1)
	testing.expect_value(t, types.sample_count(.X2), 2)
	testing.expect_value(t, types.sample_count(.X4), 4)
	testing.expect_value(t, types.sample_count(.X8), 8)
}

@(test)
test_msaa_requires_a_single_level_2d_target :: proc(t: ^testing.T) {
	desc := Render_Target_Desc {
		width  = 32,
		height = 32,
		msaa   = .X4,
	}
	testing.expect_value(t, validate_render_target(desc), Error.None)
	desc.mip_levels = 1
	testing.expect_value(t, validate_render_target(desc), Error.None)
	desc.mip_levels = 2
	testing.expect_value(t, validate_render_target(desc), Error.Unsupported_Usage)
	desc.msaa = .Off
	testing.expect_value(t, validate_render_target(desc), Error.None)

	desc.kind, desc.mip_levels = .Cube, 1
	testing.expect_value(t, validate_render_target(desc), Error.None)
	desc.msaa = .X4
	testing.expect_value(t, validate_render_target(desc), Error.Unsupported_Usage)
}
