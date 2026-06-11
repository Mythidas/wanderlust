package main

import "core:fmt"
import "core:log"

import SDL "vendor:sdl3"

import "app:engine"
import "app:graphics"
import "app:resources"

player: struct {
	transform:        engine.Transform,
	move_speed:       f32,

	// Camera
	camera:           graphics.Camera,
	camera_transform: engine.Transform,
}

textures: struct {
	smiles: ^graphics.Texture,
}

update_player :: proc(dt: f32) {
	dir := [2]f32 {
		f32(int(engine.is_key_down(.D)) - int(engine.is_key_down(.A))),
		f32(int(engine.is_key_down(.W)) - int(engine.is_key_down(.S))),
	}

	player.transform.position.xy += dir.xy * dt * player.move_speed
	player.camera_transform.position.xy = player.transform.position.xy
}

draw_game :: proc() {
	graphics.draw_quad(
		player.transform.position,
		player.transform.rotation,
		player.transform.scale,
		{1, 1, 1, 1},
		textures.smiles,
	)

	graphics.draw_quad({0, 0, 0.0})
}

main :: proc() {
	// Initialize
	context.logger = log.create_console_logger(
		lowest = .Debug,
		opt = {.Level, .Short_File_Path, .Line, .Procedure, .Terminal_Color},
	)
	defer log.destroy_console_logger(context.logger)

	if !SDL.Init({.VIDEO}) {
		fmt.eprintln("SDL_Init failed: ", SDL.GetError())
		return
	}
	defer SDL.Quit()

	if !graphics.init_renderer() {
		log.fatal("Renderer initialization failed, exiting")
		return
	}
	defer graphics.shutdown_renderer()

	if !resources.init_resources() {
		log.fatal("Resources initialization failed, exiting")
		return
	}
	defer resources.shutdown_resources()

	log.info("Application Setup")

	// Runtime
	textures = {
		smiles = resources.load_texture("assets/textures/smiles.png", {flip_y = true}),
	}

	player = {
		transform = {scale = {1, 1, 1}},
		move_speed = 2.0,
		camera = {
			mode = .ORTHOGRAPHIC,
			clear_color = {0.6, 0.4, 0.6, 1.0},
			fovy = 90.0,
			near_clip = 0.01,
			far_clip = 1000.0,
			zoom = 5.0,
		},
		camera_transform = {position = {0.0, 0.0, -5.0}},
	}

	running := true
	for running {
		engine.poll_input()
		engine.poll_time()
		dt := engine.get_delta_time()

		ev: SDL.Event
		for SDL.PollEvent(&ev) {
			#partial switch ev.type {
			case .QUIT:
				running = false
			case .KEY_DOWN:
				engine.on_key_event(ev.key.scancode, true)
			case .KEY_UP:
				engine.on_key_event(ev.key.scancode, false)
			}
		}

		// Temp Runtime

		update_player(dt)

		graphics.begin_frame(
			&player.camera,
			player.camera_transform.position,
			player.camera_transform.rotation,
		)

		draw_game()

		graphics.end_frame()
	}
}
