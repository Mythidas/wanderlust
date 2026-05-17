package engine

import "core:time"

@(private = "file")
state: struct {
	last:  time.Time,
	delta: f32,
}

poll_time :: proc() {
	now := time.now()
	if state.delta == 0 {
		state.last = time.now()
	}

	state.delta = f32(time.duration_seconds(time.diff(state.last, now)))
	state.last = now
}

get_delta_time :: proc() -> f32 {return state.delta}
