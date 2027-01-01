package renderer

import "../assets"
import "core:testing"

@(test)
clamped_step_animation_includes_the_final_key :: proc(t: ^testing.T) {
	model := Model {
		skeleton = {
			nodes = []assets.Node{{}},
			animations = []assets.Animation{{duration = 2, channel_count = 1}},
			channels = []assets.Channel {
				{path = .Translation, interpolation = .Step, key_count = 2},
			},
			key_times = []f32{0, 2},
			key_values = []f32{1, 0, 0, 3, 0, 0},
		},
	}
	pose := Model_Pose {
		locals = []Node_Transform{{}},
	}
	sample_animation(&model, &pose, 0, 2)
	testing.expect_value(t, pose.locals[0].translation.x, 1)
	sample_animation(&model, &pose, 0, 2, .Clamp)
	testing.expect_value(t, pose.locals[0].translation.x, 3)
	sample_animation(&model, &pose, 0, 4, .Clamp)
	testing.expect_value(t, pose.locals[0].translation.x, 3)
}
