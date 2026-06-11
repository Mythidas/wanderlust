package graphics

import "app:engine"

Sprite :: struct {
	texture:        ^Texture,
	color:          Color,
	rect:           engine.Rect,
	flip_x, flip_y: bool,
}

Animator :: struct {
	frames:           []engine.Rect,
	current_frame:    uint,
	frame_duration:   f32,
	elapsed_duration: f32,
}
