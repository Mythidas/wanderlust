package graphics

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

create_texture :: proc(
	device: ^SDL.GPUDevice,
	path: cstring,
	info: TextureCreateInfo = {},
) -> ^Texture {
	// Load pixels from disk
	surface := SDL.LoadPNG(path)
	assert(surface != nil, "Failed to load surface")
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
	gpu_texture := SDL.CreateGPUTexture(device, tex_info)
	assert(gpu_texture != nil, "Failed to create GPU texture")

	// Upload via transfer buffer
	transfer_info := SDL.GPUTransferBufferCreateInfo {
		usage = .UPLOAD,
		size  = pixel_size,
	}
	transfer := SDL.CreateGPUTransferBuffer(device, transfer_info)
	defer SDL.ReleaseGPUTransferBuffer(device, transfer)

	mapped := SDL.MapGPUTransferBuffer(device, transfer, false)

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

	SDL.UnmapGPUTransferBuffer(device, transfer)

	// Record and submit copy commands
	command := SDL.AcquireGPUCommandBuffer(device)
	copy_pass := SDL.BeginGPUCopyPass(command)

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
	result := SDL.SubmitGPUCommandBuffer(command)

	// Create sampler
	sampler := SDL.CreateGPUSampler(
		device,
		SDL.GPUSamplerCreateInfo {
			min_filter = .NEAREST,
			mag_filter = .NEAREST,
			mipmap_mode = .NEAREST,
			address_mode_u = .REPEAT,
			address_mode_v = .REPEAT,
			address_mode_w = .REPEAT,
		},
	)

	texture := new(Texture)
	texture.handle = gpu_texture
	texture.sampler = sampler
	texture.width = w
	texture.height = h
	return texture
}

free_texture :: proc(device: ^SDL.GPUDevice, t: ^Texture) {
	SDL.ReleaseGPUSampler(device, t.sampler)
	SDL.ReleaseGPUTexture(device, t.handle)
	free(t)
}
