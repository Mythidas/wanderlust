package main

import "core:fmt"
import "core:log"

import SDL "vendor:sdl3"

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

	log.info("Application Setup")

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

		graphics.begin_frame()
		graphics.end_frame()
	}
}
