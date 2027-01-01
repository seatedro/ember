package ui

import "../draw2d"

Frame_Kind :: enum {
	Field,
	Button,
	Dropdown,
	Checkbox,
	Checked,
	Panel,
	Popup,
}

Frame_Style :: enum {
	Border,
	Fill,
}

Header_Style :: enum {
	Fill,
	Plain,
	Rule,
}

Header_Index :: enum {
	None,
	Ordinal,
}

Style :: struct {
	font, header_font, number_font:        ^draw2d.Font,
	font_size, caption_size, title_size:   f32,
	caption_height:                        f32,
	row_height, control_height:            f32,
	header_height, toolbar_height:         f32,
	padding:                               [2]f32,
	panel_padding, spacing:                f32,
	radius, popup_radius, panel_radius:    f32,
	thumb_width:                           f32,
	track_height, value_width:             f32,
	label_fraction:                        f32,
	border_width:                          f32, // physical pixels
	frames:                                [Frame_Kind]Frame_Style,
	header:                                Header_Style,
	header_index:                          Header_Index,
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

compact_style :: proc(font: ^draw2d.Font = nil) -> Style {
	return {
		font = font,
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
		thumb_width = 10,
		track_height = 2,
		value_width = 44,
		label_fraction = 0.4,
		border_width = 1,
	}
}
