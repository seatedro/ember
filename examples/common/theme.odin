package common

import "ember:ui"

Theme :: struct {
	body, header, numbers: string,
	style:                 ui.Style,
}

study_theme :: proc() -> Theme {
	style := ui.compact_style()
	style.radius = 3
	style.popup_radius = 5
	style.header = .Fill
	style.frames[.Button] = .Fill
	style.frames[.Dropdown] = .Fill

	style.window = rgb(0x0C0D0E)
	style.panel = rgb(0x1A1B1D)
	style.tab_strip = rgb(0x131416)
	style.toolbar = rgb(0x1E2022)
	style.section = rgb(0x212326)
	style.popup = rgb(0x25272A)
	style.field = rgb(0x101113)
	style.background = rgb(0x2C2E32)
	style.hover = rgb(0x373A3F)
	style.active = rgb(0x232528)
	style.row_hover = rgb(0x222427)
	style.line = rgb(0x0C0D0E)
	style.border = rgb(0x323539)
	style.thumb = rgb(0xE4E5E7)
	style.text = rgb(0xD6D8DB)
	style.muted = rgb(0x9DA1A7)
	style.property = rgb(0xB4B7BC)
	style.disabled = rgb(0x5D6167)
	style.focus = rgb(0xE2A75A)
	style.selected = rgb(0x45361F)
	style.selected_border = rgb(0x6D5430)
	style.on_accent = rgb(0x17110A)
	style.unfocused = rgb(0x2D3034)
	style.axis = {rgb(0xD0564F), rgb(0x7BA544), rgb(0x4B86D4)}
	style.error = rgb(0xDF6353)
	style.warning = rgb(0xD8B545)
	style.success = rgb(0x6DAF77)

	return {
		body = "assets/fonts/inter-regular",
		header = "assets/fonts/inter-semibold",
		style = style,
	}
}

@(private)
rgb :: proc(hex: u32) -> [4]f32 {
	return {f32(hex >> 16) / 255, f32(hex >> 8 & 255) / 255, f32(hex & 255) / 255, 1}
}
