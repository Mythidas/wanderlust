package main

import "core:fmt"
import "core:log"

import SDL "vendor:sdl3"

import "engine"
import "graphics"

main :: proc() {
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

	if !engine.init_resources() {
		log.fatal("Resources initialization failed, exiting")
		return
	}
	defer engine.shutdown_resources()

	log.info("Application Setup")

	smiles := engine.load_texture("assets/textures/smiles.png", {flip_y = true})

	camera := graphics.Camera {
		mode        = .ORTHOGRAPHIC,
		clear_color = {0.6, 0.4, 0.6, 1.0},
		fovy        = 90.0,
		near_clip   = 0.01,
		far_clip    = 1000.0,
		zoom        = 5.0,
	}

	position := [3]f32{0.0, 0.0, -5.0}

	running := true
	for running {
		engine.poll_time()
		dt := engine.get_delta_time()

		ev: SDL.Event
		for SDL.PollEvent(&ev) {
			#partial switch ev.type {
			case .QUIT:
				running = false
			case .KEY_DOWN:
				if ev.key.scancode == .ESCAPE do running = false
				else if ev.key.scancode == .A do position.x += 2.0 * dt
				else if ev.key.scancode == .SPACE do camera.mode = camera.mode == .PERSPECTIVE ? .ORTHOGRAPHIC : .PERSPECTIVE
			}
		}

		graphics.begin_frame(&camera, position, {0.0, 0.0, 0.0})
		graphics.draw_quad(
			{-1.0, 0.0, 5.0},
			{0.0, 45.0, 0.0},
			{0.5, 0.5, 1.0},
			{1.0, 1.0, 1.0, 1.0},
			smiles,
		)
		graphics.draw_quad({0.5, 0.5, 3.0}, {45, 0, 0}, {0.5, 0.5, 1.0}, {1.0, 1.0, 1.0, 1.0})
		graphics.draw_quad(
			{0.0, 1.0, 0.0},
			{0, 0, 90},
			{0.5, 0.5, 1.0},
			{1.0, 1.0, 0.2, 1.0},
			smiles,
		)
		graphics.end_frame()
	}
}
