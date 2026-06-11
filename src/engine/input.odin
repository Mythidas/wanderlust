package engine

import SDL "vendor:sdl3"

KEY_CODE_COUNT :: len(SDL.Scancode)
KeyCode :: SDL.Scancode

@(private = "file")
state: struct {
	keys:            [KEY_CODE_COUNT]bool,
	keys_last_frame: [KEY_CODE_COUNT]bool,
}

is_key_up :: proc(code: KeyCode) -> bool {
	return state.keys[code] == false
}

is_key_down :: proc(code: KeyCode) -> bool {
	return state.keys[code] == true
}

is_key_pressed :: proc(code: KeyCode) -> bool {
	return state.keys[code] == true && state.keys_last_frame[code] == false
}

poll_input :: proc() {
	state.keys_last_frame = state.keys
}

on_key_event :: proc(code: KeyCode, pressed: bool) {
	state.keys[code] = pressed
}
