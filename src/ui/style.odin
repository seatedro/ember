package ui

import "../draw2d"

Style :: struct {
	font, semibold:                        ^draw2d.Font,
	font_size, caption_size, title_size:   f32,
	caption_height:                        f32,
	row_height, control_height:            f32,
	header_height, toolbar_height:         f32,
	padding:                               [2]f32,
	panel_padding, spacing:                f32,
	radius, popup_radius:                  f32,
	thumb_width:                           f32,
	track_height, value_width:             f32,
	label_fraction:                        f32,
	border_width:                          f32, // physical pixels
	window, panel, tab_strip, toolbar:     [4]f32,
	section, popup, field, background:     [4]f32,
	hover, active, row_hover:              [4]f32,
	line, border, thumb:                   [4]f32,
	text, muted, property, disabled:       [4]f32,
	selected_border:                       [4]f32,
	focus, selected, on_accent, unfocused: [4]f32,
	axis:                                  [3][4]f32,
	error, warning, success:               [4]f32,
}

default_style :: proc(font: ^draw2d.Font, semibold: ^draw2d.Font = nil) -> Style {
	return {
		font = font,
		semibold = semibold,
		font_size = 11,
		caption_size = 10,
		caption_height = 14,
		title_size = 13,
		row_height = 22,
		control_height = 18,
		header_height = 26,
		toolbar_height = 32,
		padding = {6, 2},
		panel_padding = 8,
		spacing = 4,
		radius = 3,
		popup_radius = 5,
		thumb_width = 10,
		track_height = 2,
		value_width = 44,
		label_fraction = 0.4,
		border_width = 1,
		window = rgb(0x0C0D0E),
		panel = rgb(0x1A1B1D),
		tab_strip = rgb(0x131416),
		toolbar = rgb(0x1E2022),
		section = rgb(0x212326),
		popup = rgb(0x25272A),
		field = rgb(0x101113),
		background = rgb(0x2C2E32),
		hover = rgb(0x373A3F),
		active = rgb(0x232528),
		row_hover = rgb(0x222427),
		line = rgb(0x0C0D0E),
		border = rgb(0x323539),
		thumb = rgb(0xE4E5E7),
		text = rgb(0xD6D8DB),
		muted = rgb(0x9DA1A7),
		property = rgb(0xB4B7BC),
		disabled = rgb(0x5D6167),
		focus = rgb(0xE2A75A),
		selected = rgb(0x45361F),
		selected_border = rgb(0x6D5430),
		on_accent = rgb(0x17110A),
		unfocused = rgb(0x2D3034),
		axis = {rgb(0xD0564F), rgb(0x7BA544), rgb(0x4B86D4)},
		error = rgb(0xDF6353),
		warning = rgb(0xD8B545),
		success = rgb(0x6DAF77),
	}
}

@(private)
rgb :: proc(hex: u32) -> [4]f32 {
	return {f32(hex >> 16) / 255, f32(hex >> 8 & 255) / 255, f32(hex & 255) / 255, 1}
}
