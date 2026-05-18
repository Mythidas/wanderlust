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

	graphics.init_renderer()
	defer graphics.shutdown_renderer()

	engine.init_resources()
	defer engine.shutdown_resources()

	log.info("Application Setup")

	smiles := engine.load_texture("assets/textures/smiles.png", {flip_y = true})

	camera := graphics.Camera {
		clear_color = {0.6, 0.4, 0.6, 1.0},
	}
	running := true

	for running {
		ev: SDL.Event
		for SDL.PollEvent(&ev) {
			#partial switch ev.type {
			case .QUIT:
				running = false
			case .KEY_DOWN:
				if ev.key.scancode == .ESCAPE do running = false
			}
		}

		engine.poll_time()
		dt := engine.get_delta_time()

		graphics.begin_frame(&camera)
		for x in 0 ..< 100 {
			for y in 0 ..< 100 {
				graphics.draw_quad(
					{cast(f32)x * 0.1 - 2.0, cast(f32)y * 0.1 - 2.0, 0.0},
					{0.1, 0.1, 1.0},
					{1.0, 1.0, 1.0, 1.0},
					{},
				)
			}
		}

		graphics.draw_quad({-1.0, 0.0, 0.0}, {0.5, 0.5, 1.0}, {1.0, 1.0, 1.0, 1.0}, smiles)
		graphics.draw_quad({0.5, 0.5, 0.0}, {0.5, 0.5, 1.0}, {1.0, 1.0, 1.0, 1.0}, smiles)
		graphics.draw_quad({0.0, 1.0, 0.0}, {0.5, 0.5, 1.0}, {1.0, 1.0, 0.2, 1.0}, smiles)
		graphics.end_frame()

		log.debug("FPS: ", 1.0 / dt)
	}
}
