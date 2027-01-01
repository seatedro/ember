package ui

import "../draw2d"
import "../input"
import "core:fmt"
import "core:math"

button :: proc(
	ctx: ^Context,
	widget: ID,
	rect: Rect,
	label: string,
	enabled := true,
) -> (
	bool,
	Error,
) {
	if err := validate_style(&ctx.style); err != .None {
		return false, err
	}

	interaction, err := interact(ctx, widget, rect, enabled)
	if err != .None {
		return false, err
	}

	if err = control_frame(ctx, rect, interaction, .Button); err != .None {
		return false, err
	}

	if err = control_text(ctx, rect, label, enabled, align = .Center); err != .None {
		return false, err
	}

	return interaction.clicked, .None
}

checkbox :: proc(
	ctx: ^Context,
	widget: ID,
	rect: Rect,
	label: string,
	value: ^bool,
	enabled := true,
) -> (
	bool,
	Error,
) {
	if value == nil {
		return false, .Invalid_Value
	}

	if err := validate_style(&ctx.style); err != .None {
		return false, err
	}

	interaction, err := interact(ctx, widget, rect, enabled)
	if err != .None {
		return false, err
	}

	checked := value^ != interaction.clicked
	side := min(rect.size.x, rect.size.y, ctx.style.font_size + ctx.style.border_width * 2)
	box := Rect{rect.position + [2]f32{0, (rect.size.y - side) / 2}, {side, side}}
	text_rect := Rect{rect.position + [2]f32{side, 0}, {rect.size.x - side, rect.size.y}}
	if ctx.style.label_fraction > 0 && label != "" {
		text_rect = rect
		text_rect.size.x = min(rect.size.x * ctx.style.label_fraction, rect.size.x - side)
		box.position.x += text_rect.size.x
	}
	kind: Frame_Kind = .Checked if checked else .Checkbox
	if err = control_frame(ctx, box, interaction, kind); err != .None {
		return false, err
	}

	if checked {
		mark := "✓" if '✓' in ctx.style.font.glyphs else "x"
		if err = control_text(ctx, box, mark, enabled, .Check, .Center); err != .None {
			return false, err
		}
	}

	if err = control_text(ctx, text_rect, label, enabled, .Property); err != .None {
		return false, err
	}

	value^ = checked
	return interaction.clicked, .None
}

slider :: proc(
	ctx: ^Context,
	widget: ID,
	rect: Rect,
	label: string,
	value: ^f32,
	low, high: f32,
	step: f32 = 0.01,
	enabled := true,
	precision: int = 2,
) -> (
	changed: bool,
	err: Error,
) {
	if value == nil ||
	   !finite(value^) ||
	   !finite(low) ||
	   !finite(high) ||
	   high <= low ||
	   !finite(step) ||
	   step <= 0 ||
	   precision < 0 ||
	   precision > 9 {
		return false, .Invalid_Value
	}

	if err := validate_style(&ctx.style); err != .None {
		return false, err
	}

	if !valid_rect(rect) {
		return false, .Invalid_Frame
	}

	label_rect, track_rect, value_rect := slider_rects(&ctx.style, rect)
	was_active := ctx.active == widget
	interaction := interact(ctx, widget, track_rect, enabled) or_return

	inner := inset_rect(track_rect, {ctx.style.border_width, ctx.style.border_width})
	thumb_width := min(ctx.style.thumb_width, inner.size.x)
	travel := inner.size.x - thumb_width
	v := f64(value^)
	if enabled {
		v = clamp(v, f64(low), f64(high))
		pointer_changed :=
			interaction.held ||
			(input.mouse_released(&ctx.raw_input, .Left) &&
					(was_active ||
							(interaction.hovered && input.mouse_pressed(&ctx.raw_input, .Left))))
		if ctx.raw_input.focused && pointer_changed && travel > 0 {
			t := clamp(
				(ctx.pointer.x - f64(inner.position.x + thumb_width / 2)) / f64(travel),
				0,
				1,
			)
			v = f64(low) + t * (f64(high) - f64(low))
			if t > 0 && t < 1 {
				v = f64(low) + math.round((v - f64(low)) / f64(step)) * f64(step)
			}
		}

		if interaction.focused {
			if key_action(ctx, .Left) || key_action(ctx, .Down) {
				v -= f64(step)
			}

			if key_action(ctx, .Right) || key_action(ctx, .Up) {
				v += f64(step)
			}

			if key_action(ctx, .Home) {
				v = f64(low)
			}

			if key_action(ctx, .End) {
				v = f64(high)
			}
		}

		v = clamp(v, f64(low), f64(high))
	}

	t := f32(clamp((v - f64(low)) / (f64(high) - f64(low)), 0, 1))
	draw_slider_track(ctx, inner, interaction, t, enabled) or_return

	buffer: [256]u8
	if value_rect.size.x > 0 {
		control_text(ctx, label_rect, label, enabled, .Property) or_return
		control_frame(ctx, value_rect, {}) or_return
		text := fmt.bprintf(buffer[:], "%.*f", precision, v)
		control_text(ctx, value_rect, text, enabled, .Number, .Right) or_return
	} else {
		text := fmt.bprintf(buffer[:], "%s %.*f", label, precision, v)
		control_text(ctx, label_rect, text, enabled) or_return
	}

	changed = value^ != f32(v)
	value^ = f32(v)
	return changed, .None
}

@(private)
slider_rects :: proc(style: ^Style, bounds: Rect) -> (label, track, value: Rect) {
	label, track = bounds, bounds
	if bounds.size.y > style.row_height || style.value_width <= 0 {
		label.size.y /= 2
		track.position.y += label.size.y
		track.size.y -= label.size.y
		return
	}

	value = bounds
	value.size.x = min(bounds.size.x, style.value_width)
	value.position.x += bounds.size.x - value.size.x
	label.size.x = min(bounds.size.x - value.size.x, bounds.size.x * style.label_fraction)
	overhang := min(label.size.x, style.thumb_width / 2 + style.border_width)
	track.position.x += label.size.x - overhang
	track.size.x = max(0, value.position.x - track.position.x - style.spacing)
	return
}

@(private)
draw_slider_track :: proc(
	ctx: ^Context,
	inner: Rect,
	interaction: Interaction,
	t: f32,
	enabled: bool,
) -> Error {
	thumb_width := min(ctx.style.thumb_width, inner.size.x)
	travel := inner.size.x - thumb_width
	track_height := min(max(ctx.style.track_height, 1), inner.size.y)
	track := Rect {
		inner.position + [2]f32{thumb_width / 2, math.floor((inner.size.y - track_height) / 2)},
		{travel, track_height},
	}
	track_color := ctx.style.border if enabled else ctx.style.disabled
	draw_error(draw2d.rectangle(&ctx.draws, track, track_color)) or_return

	thumb := Rect {
		inner.position + [2]f32{min(math.round(t * travel), travel), 0},
		{thumb_width, inner.size.y},
	}
	color := ctx.style.focus if interaction.focused || interaction.hovered else ctx.style.thumb
	if !enabled {
		color = ctx.style.disabled
	}
	thumb.size.y = min(thumb.size.y, thumb_width)
	thumb.position.y += (inner.size.y - thumb.size.y) / 2
	return draw_error(draw2d.rounded_rectangle(&ctx.draws, thumb, thumb_width / 2, color))
}

@(private)
validate_style :: proc(style: ^Style) -> Error {
	if style.font == nil ||
	   !finite(style.font.em_size) ||
	   style.font.em_size <= 0 ||
	   !finite(style.font_size) ||
	   style.font_size <= 0 ||
	   !finite(style.border_width) ||
	   style.border_width < 0 ||
	   !finite(style.thumb_width) ||
	   style.thumb_width <= 0 ||
	   !finite(style.radius) ||
	   style.radius < 0 ||
	   !(style.label_fraction >= 0 && style.label_fraction <= 1) {
		return .Invalid_Style
	}

	for padding in style.padding {
		if !finite(padding) || padding < 0 {
			return .Invalid_Style
		}
	}

	return .None
}

@(private)
inset_rect :: proc(rect: Rect, padding: [2]f32) -> Rect {
	inset := [2]f32{min(padding.x, rect.size.x / 2), min(padding.y, rect.size.y / 2)}
	return {rect.position + inset, rect.size - inset * 2}
}

@(private)
control_frame :: proc(
	ctx: ^Context,
	rect: Rect,
	interaction: Interaction,
	kind: Frame_Kind = .Field,
) -> Error {
	style := &ctx.style
	radius := style.radius
	fill := style.background
	border := style.border
	width := style.border_width / ctx.pixels_per_point
	switch kind {
	case .Field, .Checkbox:
		if style.field.a != 0 {
			fill = style.field
		}
	case .Button, .Dropdown:
	case .Checked:
		if style.selected.a != 0 {
			fill = style.selected
			border = style.selected_border
		}
	case .Panel:
		if style.panel.a != 0 {
			fill = style.panel
		}
		radius = style.panel_radius
	case .Popup:
		if style.popup.a != 0 {
			fill = style.popup
		}
		radius = style.popup_radius
	}

	if style.frames[kind] == .Fill {
		width = {}
	}
	if kind != .Checked {
		if interaction.held {
			fill = style.active
		} else if interaction.hovered {
			fill = style.hover
		}
	}
	if interaction.focused && (kind == .Field || ctx.focus_source == .Keyboard) {
		border = style.focus
		width = style.border_width / ctx.pixels_per_point
	}
	if width.x > 0 {
		draw_error(draw2d.rounded_rectangle(&ctx.draws, rect, radius, border)) or_return
	}
	inner := inset_rect(rect, width)
	return draw_error(draw2d.rounded_rectangle(&ctx.draws, inner, max(radius - width.x, 0), fill))
}

Text_Role :: enum {
	Body,
	Header,
	Caption,
	Property,
	Number,
	Detail,
	Title,
	Check,
}

Align :: enum {
	Left,
	Center,
	Right,
}

@(private)
control_text :: proc(
	ctx: ^Context,
	rect: Rect,
	label: string,
	enabled: bool,
	role: Text_Role = .Body,
	align: Align = .Left,
) -> Error {
	style := &ctx.style
	if err := draw_error(draw2d.push_clip(&ctx.draws, rect)); err != .None {
		return err
	}

	defer {
		draw2d.pop_clip(&ctx.draws)
	}
	font := style.font
	caption: draw2d.Font
	points := style.font_size
	color := style.text
	padding := style.padding.x
	switch role {
	case .Body:
	case .Number:
		if style.number_font != nil {
			font = style.number_font
		}
	case .Property:
		padding = 0
		if style.property.a != 0 {
			color = style.property
		}
	case .Detail:
		color = style.muted
	case .Header, .Title, .Check:
		padding = 0
		if style.header_font != nil {
			font = style.header_font
		}
		if role == .Title {
			points = style.title_size
		} else if role == .Check {
			color = style.focus if style.focus.a != 0 else style.text
		}
	case .Caption:
		padding = 0
		if style.caption_size > 0 {
			points = style.caption_size
			color = style.muted
		}
		if style.caption_height > 0 {
			caption = font^
			caption.line_height = style.caption_height * font.em_size / points
			caption.ascender += (caption.line_height - font.line_height) / 2
			font = &caption
		}
	}
	if !enabled {
		color = style.disabled
	}
	size, err := draw2d.measure_text(font, label, points)
	if err != .None {
		return draw_error(err)
	}
	position := rect.position
	switch align {
	case .Left:
		position.x += padding
	case .Center:
		position.x += (rect.size.x - size.x) / 2
	case .Right:
		position.x += rect.size.x - size.x - style.padding.x
	}
	position.y += (rect.size.y - size.y) / 2
	return draw_error(
		draw2d.text(&ctx.draws, font, label, position, points, color, ctx.pixels_per_point),
	)
}

@(private)
draw_error :: proc(err: draw2d.Error) -> Error {
	if err == .None {
		return .None
	}

	return .Allocation_Failed if err == .Allocation_Failed else .Draw_Failed
}
