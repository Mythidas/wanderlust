package graphics

import "core:log"
import "core:mem"
import SDL "vendor:sdl3"

Texture :: struct {
	handle:        ^SDL.GPUTexture,
	sampler:       ^SDL.GPUSampler,
	width, height: u32,
}

TextureCreateInfo :: struct {
	flip_y: bool,
}

create_texture :: proc(path: cstring, info: TextureCreateInfo = {}) -> ^Texture {
	ok := false
	gpu_device := get_device()

	// Load pixels from disk
	surface := SDL.LoadPNG(path)
	if surface == nil {
		log.error("Failed to create texture surface: ", SDL.GetError())
		return nil
	}
	defer SDL.DestroySurface(surface)

	w := u32(surface.w)
	h := u32(surface.h)
	pixel_size := w * h * 4 // assuming RGBA8

	// Create GPU texture
	tex_info := SDL.GPUTextureCreateInfo {
		type                 = .D2,
		format               = .R8G8B8A8_UNORM,
		usage                = {.SAMPLER},
		width                = w,
		height               = h,
		layer_count_or_depth = 1,
		num_levels           = 1,
	}
	gpu_texture := SDL.CreateGPUTexture(gpu_device, tex_info)
	if gpu_texture == nil {
		log.error("Failed to create Texture on GPU: ", SDL.GetError())
		return nil
	}
	defer if !ok {SDL.ReleaseGPUTexture(gpu_device, gpu_texture)}

	// Upload via transfer buffer
	transfer_info := SDL.GPUTransferBufferCreateInfo {
		usage = .UPLOAD,
		size  = pixel_size,
	}
	transfer := SDL.CreateGPUTransferBuffer(gpu_device, transfer_info)
	if transfer == nil {
		log.error("Failed to create GPU Transfer Buffer: ", SDL.GetError())
		return nil
	}
	defer SDL.ReleaseGPUTransferBuffer(gpu_device, transfer)

	mapped := SDL.MapGPUTransferBuffer(gpu_device, transfer, false)

	if info.flip_y {
		row_size := w * 4
		src := cast([^]u8)surface.pixels
		dst := cast([^]u8)mapped

		for y in 0 ..< h {
			src_row := src[y * row_size:]
			dst_row := dst[(h - 1 - y) * row_size:]
			mem.copy(dst_row, src_row, int(row_size))
		}
	} else {
		mem.copy(mapped, surface.pixels, int(pixel_size))
	}

	SDL.UnmapGPUTransferBuffer(gpu_device, transfer)

	// Record and submit copy commands
	command := SDL.AcquireGPUCommandBuffer(gpu_device)
	if command == nil {
		log.error("Failed to acquire Command Buffer: ", SDL.GetError())
		return nil
	}

	copy_pass := SDL.BeginGPUCopyPass(command)
	if copy_pass == nil {
		log.error("Failed to create Copy Pass: ", SDL.GetError())
		return nil
	}

	SDL.UploadToGPUTexture(
		copy_pass,
		SDL.GPUTextureTransferInfo {
			transfer_buffer = transfer,
			offset = 0,
			pixels_per_row = w,
			rows_per_layer = h,
		},
		SDL.GPUTextureRegion{texture = gpu_texture, w = w, h = h, d = 1},
		false,
	)

	SDL.EndGPUCopyPass(copy_pass)
	if !SDL.SubmitGPUCommandBuffer(command) {
		log.error("Failed to upload texture: ", SDL.GetError())
		return nil
	}

	// Create sampler
	sampler := SDL.CreateGPUSampler(
		gpu_device,
		SDL.GPUSamplerCreateInfo {
			min_filter = .NEAREST,
			mag_filter = .NEAREST,
			mipmap_mode = .NEAREST,
			address_mode_u = .REPEAT,
			address_mode_v = .REPEAT,
			address_mode_w = .REPEAT,
		},
	)
	if sampler == nil {
		log.error("Failed to create GPU Sampler of texture: ", SDL.GetError())
		return nil
	}

	texture := new(Texture)
	texture^ = {
		handle  = gpu_texture,
		sampler = sampler,
		width   = w,
		height  = h,
	}

	log.debug("Created Texture: ", path)
	ok = true
	return texture
}

free_texture :: proc(t: ^Texture) {
	gpu_device := get_device()

	SDL.ReleaseGPUSampler(gpu_device, t.sampler)
	SDL.ReleaseGPUTexture(gpu_device, t.handle)
	free(t)
}
