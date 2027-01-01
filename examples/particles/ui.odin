package game

import "../common"

import "core:fmt"
import "core:log"
import "ember:engine"
import "ember:input"
import "ember:particles"
import "ember:ui"

build_ui :: proc(app: ^engine.Context, game: ^State) -> bool {
	ctx := &game.overlay.interface
	if input.pressed(app.input, .F1) {
		game.window.open = !game.window.open
	}

	if !common.begin_overlay(ctx, app, {&game.window}) {
		return false
	}

	buffer: [128]u8
	fps := fmt.bprintf(buffer[:], "%.0f fps", game.overlay.fps)
	body, visible, err := ui.begin_window(ctx, &game.window, "Particles", fps)
	ok := check_ui(err)
	if visible && ok {
		style := &ctx.style
		height := CONTROL_LINES * style.control_height + CONTROL_GAPS * style.spacing
		content, scroll_error := ui.begin_scroll(
			ctx,
			ui.id("particle-controls"),
			body,
			{0, height},
			&game.scroll,
		)
		ok = check_ui(scroll_error)
		if ok {
			column, layout_error := ui.layout(content, .Column, spacing = style.spacing)
			ok = check_ui(layout_error) && check_ui(controls(game, &column))
			ok = check_ui(ui.end_scroll(ctx)) && ok
		}

		ok = check_ui(ui.end_window(ctx)) && ok
	}

	return check_ui(ui.end(ctx)) && ok
}

CONTROL_LINES :: 12
CONTROL_GAPS :: 10

controls :: proc(game: ^State, column: ^ui.Layout) -> ui.Error {
	ctx := &game.overlay.interface
	height := ctx.style.control_height
	rect := ui.next(column, height) or_return
	buffer: [128]u8
	stats := fmt.bprintf(
		buffer[:],
		"Alive %d / %d    Replaced %d    Draws %d",
		game.emitter.count,
		CAPACITY,
		game.emitter.replaced,
		game.billboards.stats.draw_calls,
	)
	ui.label(ctx, rect, stats, role = .Caption) or_return

	rect = ui.property_row(ctx, column, "Emitter") or_return
	changed := ui.dropdown(
		ctx,
		ui.id("preset"),
		rect,
		{"Thruster", "Burst"},
		&game.preset,
	) or_return
	if changed {
		set_preset(game)
	}
	rect = ui.property_row(ctx, column, "Blend") or_return
	ui.dropdown(ctx, ui.id("blend"), rect, {"Alpha", "Additive"}, &game.blend) or_return

	for control in ([3]struct {
			name, label: string,
			value:       ^bool,
		} {
			{"pause", "Paused", &game.emitter.paused},
			{"emit", "Emitting", &game.emitter.emitting},
			{"bloom", "Bloom", &game.bloom_enabled},
		}) {
		rect = ui.next(column, height) or_return
		ui.checkbox(ctx, ui.id(control.name), rect, control.label, control.value) or_return
	}

	for control in ([3]struct {
			name, label: string,
			value:       ^f32,
			high:        f32,
			precision:   int,
		} {
			{"rate", "Rate / second", &game.emitter.settings.rate, 4000, 0},
			{"size", "Birth size", &game.emitter.settings.size[0], 0.5, 3},
			{"strength", "Bloom strength", &game.bloom_strength, 1, 2},
		}) {
		rect = ui.next(column, height) or_return
		ui.slider(
			ctx,
			ui.id(control.name),
			rect,
			control.label,
			control.value,
			0,
			control.high,
			step = control.high / 100,
			precision = control.precision,
		) or_return
	}

	rect = ui.next(column, height) or_return
	commands(game, rect) or_return
	rect = ui.next(column, 2 * height) or_return
	return ui.label(
		ctx,
		rect,
		"Space: Pause    R: Reset    F1: Panel\nDrag: Orbit    Wheel: Zoom",
		role = .Caption,
	)
}

commands :: proc(game: ^State, bounds: ui.Rect) -> ui.Error {
	ctx := &game.overlay.interface
	labels := [3]string{"Emit 1200", "Reset seed 42", "Reset camera"}
	row := ui.layout(bounds, .Row, spacing = ctx.style.spacing) or_return
	width := (bounds.size.x - row.spacing * (len(labels) - 1)) / len(labels)
	for label, i in labels {
		rect := ui.next(&row, min(width, bounds.size.x - row.cursor)) or_return
		clicked := ui.button(ctx, ui.id(label), rect, label) or_return

		if clicked {
			switch i {
			case 0:
				game.failed = !check_particles(particles.emit(&game.emitter, 1200))
			case 1:
				restart(game)
			case 2:
				game.orbit = INITIAL_ORBIT
			}
		}
	}
	return .None
}

check_ui :: proc(err: ui.Error) -> bool {
	if err != .None {
		log.errorf("UI: %v", err)
	}

	return err == .None
}
