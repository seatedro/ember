package ui

import "../input"
import "core:testing"

@(test)
test_theme_can_mix_square_fills_with_borders_and_a_one_pixel_header_rule :: proc(t: ^testing.T) {
	ctx := create()
	defer destroy(&ctx)
	ctx.style = compact_style()
	ctx.style.frames[.Button] = .Fill
	ctx.style.background = {1, 0, 0, 1}
	ctx.style.line = {0, 0, 1, 1}
	ctx.style.header = .Rule
	testing.expect(t, begin_frame(&ctx, {}, {200, 100}, {400, 200}, {2, 2}) == .None)
	rect := Rect{{0, 0}, {100, 20}}
	testing.expect(t, control_frame(&ctx, rect, {}, .Button) == .None)
	testing.expect_value(t, len(ctx.draws.vertices), 4)
	testing.expect_value(t, ctx.draws.vertices[0].distance_range, f32(0))
	testing.expect_value(t, ctx.draws.vertices[0].color, ctx.style.background)
	testing.expect(t, header_background(&ctx, rect) == .None)
	testing.expect_value(t, ctx.draws.vertices[4].color, ctx.style.line)
	testing.expect_value(t, ctx.draws.vertices[4].position.y, f32(19.5))
	testing.expect_value(t, ctx.draws.vertices[6].position.y, f32(20))
	testing.expect(t, end(&ctx) == .None)
}

@(test)
test_property_column_tracks_style_and_the_slider_uses_its_full_row :: proc(t: ^testing.T) {
	font := control_test_font()
	defer delete(font.glyphs)
	ctx := create()
	defer destroy(&ctx)
	ctx.style = compact_style(&font)
	ctx.style.label_fraction = 0.5
	state: input.State
	input.init(&state, true, {200, 46})
	input.record_mouse_button(&state, .Left, true)

	size := [2]i32{400, 200}
	testing.expect(t, begin_frame(&ctx, state, size, size, {2, 2}) == .None)
	column, _ := layout({size = ctx.draws.size}, .Column, spacing = ctx.style.spacing)
	field, err := property_row(&ctx, &column, "Type")
	testing.expect(t, err == .None)
	testing.expect_value(t, field, Rect{{100, 0}, {100, 18}})
	row, _ := next(&column, ctx.style.control_height)
	testing.expect_value(t, row.position.y, ctx.style.row_height)
	value: f32 = 1
	changed, slider_err := slider(&ctx, id("slider"), row, "Value", &value, 0, 1)
	testing.expect(t, slider_err == .None && changed && value == 0)
	testing.expect(t, end(&ctx) == .None)
}

@(test)
test_field_border_stays_one_pixel_on_a_high_density_display :: proc(t: ^testing.T) {
	font := control_test_font()
	defer delete(font.glyphs)
	ctx := create()
	defer destroy(&ctx)
	ctx.style = compact_style(&font)
	ctx.style.border = {1, 0, 0, 1}
	ctx.style.field = {0, 0, 1, 1}
	testing.expect(t, begin_frame(&ctx, {}, {200, 100}, {400, 200}, {2, 2}) == .None)
	rect := Rect{{12, 8}, {100, 18}}
	testing.expect(t, control_frame(&ctx, rect, {}) == .None)
	testing.expect_value(t, ctx.draws.vertices[0].color, ctx.style.border)
	testing.expect_value(t, ctx.draws.vertices[4].color, ctx.style.field)
	testing.expect_value(t, ctx.draws.vertices[4].position, [2]f32{12.5, 8.5})
	testing.expect(t, end(&ctx) == .None)
}

@(test)
test_frame_maps_window_input_and_framebuffer_pixels_to_the_same_points :: proc(t: ^testing.T) {
	ctx := create()
	defer destroy(&ctx)

	for window_size in ([2][2]i32{{800, 600}, {1600, 1200}}) {
		state: input.State
		input.init(&state, true, {f64(window_size.x) / 4, f64(window_size.y) / 4})
		input.record_mouse_button(&state, .Left, true)
		input.record_cursor(&state, {f64(window_size.x) / 2, f64(window_size.y) / 2})

		err := begin_frame(&ctx, state, window_size, {1600, 1200}, {2, 2}, scale = 1.25)
		testing.expect_value(t, err, Error.None)
		testing.expect_value(t, ctx.draws.size, [2]f32{640, 480})
		testing.expect_value(t, ctx.overlays.size, ctx.draws.size)
		testing.expect_value(t, ctx.press_pointer, [2]f64{160, 120})
		testing.expect_value(t, ctx.pointer, [2]f64{320, 240})
		testing.expect_value(t, remaining_input(&ctx).mouse_position, state.mouse_position)
		testing.expect_value(t, end(&ctx), Error.None)
	}
}

@(test)
test_invalid_density_does_not_start_a_frame :: proc(t: ^testing.T) {
	ctx := create()
	defer destroy(&ctx)
	size := [2]i32{800, 600}

	testing.expect(t, begin_frame(&ctx, {}, size, size, {0, 1}) == .Invalid_Frame)
	testing.expect(t, begin_frame(&ctx, {}, size, size, {1, 1}, scale = -1) == .Invalid_Frame)
	testing.expect(t, !ctx.frame_active)
}
