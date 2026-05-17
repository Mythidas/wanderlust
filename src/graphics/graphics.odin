package graphics

import "core:log"
import "core:mem"
import SDL "vendor:sdl3"

@(private)
Vertex :: struct {
	position: [3]f32,
	color:    [4]f32,
	uv:       [2]f32,
}

@(private = "file")
state: struct {
	window:        ^SDL.Window,
	device:        ^SDL.GPUDevice,

	// Pipeline
	command:       ^SDL.GPUCommandBuffer,
	pass:          ^SDL.GPURenderPass,
	vbo:           ^SDL.GPUBuffer,
	ibo:           ^SDL.GPUBuffer,
	pipeline:      ^SDL.GPUGraphicsPipeline,
	color_target:  SDL.GPUColorTargetInfo,
	textures:      []^SDL.GPUTexture,
	samplers:      []^SDL.GPUSampler,

	// Batching
	vertex_buffer: []Vertex,
	vertex_count:  u32,
}

@(private = "file")
MAX_QUADS :: 1000
@(private = "file")
MAX_VERTICES :: MAX_QUADS * 4
@(private = "file")
MAX_INDICES :: MAX_QUADS * 6

init_renderer :: proc() {
	state.window = SDL.CreateWindow("Example", 800, 600, {.RESIZABLE})
	if state.window == nil {
		log.error("SDL_CreateWindow failed: ", SDL.GetError())
		return
	}
	log.debug("Created SDL Window")

	state.device = SDL.CreateGPUDevice({.SPIRV}, false, nil)
	if state.device == nil {
		log.error("SDL_CreateGPUDevice failed: ", SDL.GetError())
		return
	}
	log.debug("Created SDL Device")

	if !SDL.ClaimWindowForGPUDevice(state.device, state.window) {
		log.error("SDL_ClaimWindowForGPUDevice failed: ", SDL.GetError())
		return
	}
	log.debug("Claimed SDL Window")

	state.pipeline = create_quad_graphics_pipeline(state.device, state.window)
	if state.pipeline == nil {
		log.error("Failed to create Quad Graphics Pipeline")
		return
	}

	// Vertex Buffer
	vbuff_info: SDL.GPUBufferCreateInfo = {
		size  = size_of(Vertex) * MAX_VERTICES,
		usage = {.VERTEX},
	}
	state.vbo = SDL.CreateGPUBuffer(state.device, vbuff_info)
	if state.vbo == nil {
		log.error("SDL_CreateGPUBuffer failed: ", SDL.GetError())
		return
	}
	state.vertex_buffer = make([]Vertex, MAX_VERTICES)

	log.debug("Created Vertex Buffer")

	// Index Buffer
	ibuff_info := SDL.GPUBufferCreateInfo {
		size  = size_of(u16) * MAX_INDICES,
		usage = {.INDEX},
	}
	state.ibo = SDL.CreateGPUBuffer(state.device, ibuff_info)
	if state.ibo == nil {
		log.error("SDL_CreateGPUBuffer failed: ", SDL.GetError())
		return
	}
	log.debug("Created Index Buffer")

	indices := make([]u16, MAX_INDICES)
	defer delete(indices)

	index: u32 = 0
	for i: u32 = 0; i < MAX_INDICES; i += 6 {
		indices[i + 0] = u16(index + 0)
		indices[i + 1] = u16(index + 1)
		indices[i + 2] = u16(index + 2)

		indices[i + 3] = u16(index + 2)
		indices[i + 4] = u16(index + 3)
		indices[i + 5] = u16(index + 0)

		index += 4
	}

	command := SDL.AcquireGPUCommandBuffer(state.device)

	tbuff_info_i: SDL.GPUTransferBufferCreateInfo = {
		size  = size_of(u16) * cast(u32)len(indices),
		usage = .UPLOAD,
	}
	tbuff_i := SDL.CreateGPUTransferBuffer(state.device, tbuff_info_i)
	if tbuff_i == nil {
		log.error("Failed to create transfer buffer")
		return
	}
	defer SDL.ReleaseGPUTransferBuffer(state.device, tbuff_i)

	mapped_i := SDL.MapGPUTransferBuffer(state.device, tbuff_i, false)
	mem.copy(mapped_i, raw_data(indices), size_of(u16) * len(indices))
	SDL.UnmapGPUTransferBuffer(state.device, tbuff_i)

	copy_pass := SDL.BeginGPUCopyPass(command)

	location_i: SDL.GPUTransferBufferLocation = {
		transfer_buffer = tbuff_i,
		offset          = 0,
	}
	region_i: SDL.GPUBufferRegion = {
		buffer = state.ibo,
		size   = cast(u32)(size_of(u16) * len(indices)),
		offset = 0,
	}

	SDL.UploadToGPUBuffer(copy_pass, location_i, region_i, false)

	// Default Texture

	state.textures = make([]^SDL.GPUTexture, 8)
	state.samplers = make([]^SDL.GPUSampler, 8)

	tex_pixels: [32 * 32]u32
	for y in 0 ..< 32 {
		for x in 0 ..< 32 {
			tex_pixels[y * 32 + x] = 0xFFFFFFFF
		}
	}

	tex_info: SDL.GPUTextureCreateInfo = {
		type                 = .D2,
		format               = .R8G8B8A8_UNORM,
		usage                = {.SAMPLER},
		width                = 32,
		height               = 32,
		layer_count_or_depth = 1,
		num_levels           = 1,
	}
	state.textures[0] = SDL.CreateGPUTexture(state.device, tex_info)

	tex_transfer_info: SDL.GPUTransferBufferCreateInfo = {
		usage = .UPLOAD,
		size  = size_of(tex_pixels),
	}
	tex_transfer := SDL.CreateGPUTransferBuffer(state.device, tex_transfer_info)
	defer SDL.ReleaseGPUTransferBuffer(state.device, tex_transfer)

	mapped_t := SDL.MapGPUTransferBuffer(state.device, tex_transfer, false)
	mem.copy(mapped_t, &tex_pixels[0], size_of(tex_pixels))
	SDL.UnmapGPUTransferBuffer(state.device, tex_transfer)

	tex_t_info: SDL.GPUTextureTransferInfo = {
		transfer_buffer = tex_transfer,
		offset          = 0,
		pixels_per_row  = 32,
		rows_per_layer  = 32,
	}
	tex_t_region: SDL.GPUTextureRegion = {
		texture = state.textures[0],
		w       = 32,
		h       = 32,
		d       = 1,
	}

	SDL.UploadToGPUTexture(copy_pass, tex_t_info, tex_t_region, false)

	SDL.EndGPUCopyPass(copy_pass)
	result := SDL.SubmitGPUCommandBuffer(command)

	sampler_info: SDL.GPUSamplerCreateInfo = {
		min_filter     = .NEAREST,
		mag_filter     = .NEAREST,
		mipmap_mode    = .NEAREST,
		address_mode_u = .REPEAT,
		address_mode_v = .REPEAT,
		address_mode_w = .REPEAT,
	}
	state.samplers[0] = SDL.CreateGPUSampler(state.device, sampler_info)

	log.info("Renderer Initialized")
}

shutdown_renderer :: proc() {
	for i := 0; i < 8; i += 1 {
		SDL.ReleaseGPUSampler(state.device, state.samplers[i])
		SDL.ReleaseGPUTexture(state.device, state.textures[i])
	}

	delete(state.vertex_buffer)
	delete(state.textures)
	delete(state.samplers)

	SDL.ReleaseGPUGraphicsPipeline(state.device, state.pipeline)
	SDL.ReleaseGPUBuffer(state.device, state.vbo)
	SDL.ReleaseGPUBuffer(state.device, state.ibo)
	SDL.ReleaseWindowFromGPUDevice(state.device, state.window)
	SDL.DestroyGPUDevice(state.device)
	SDL.DestroyWindow(state.window)

	log.info("Renderer shutdown")
}

begin_frame :: proc() {
	state.command = SDL.AcquireGPUCommandBuffer(state.device)
	if state.command == nil do return

	sc_texture: ^SDL.GPUTexture
	sc_width, sc_height: u32
	result := SDL.WaitAndAcquireGPUSwapchainTexture(
		state.command,
		state.window,
		&sc_texture,
		&sc_width,
		&sc_height,
	)

	if sc_texture == nil {
		result := SDL.SubmitGPUCommandBuffer(state.command)
		return
	}

	state.color_target = {
		clear_color = {0.32, 0.32, 0.6, 1.0},
		load_op     = .CLEAR,
		store_op    = .STORE,
		texture     = sc_texture,
	}

	state.vertex_count = 0
}

end_frame :: proc() {
	flush()
}

@(private = "file")
flush :: proc() {
	if state.vertex_count == 0 {
		result := SDL.SubmitGPUCommandBuffer(state.command)
		return
	}

	// Vertex Transfer
	tbuff_info: SDL.GPUTransferBufferCreateInfo = {
		size  = cast(u32)(size_of(Vertex) * state.vertex_count),
		usage = .UPLOAD,
	}
	tbuff := SDL.CreateGPUTransferBuffer(state.device, tbuff_info)
	if tbuff == nil {
		log.error("Failed to create transfer buffer: ", SDL.GetError())
		result := SDL.SubmitGPUCommandBuffer(state.command)
		return
	}
	defer SDL.ReleaseGPUTransferBuffer(state.device, tbuff)
	mapped := SDL.MapGPUTransferBuffer(state.device, tbuff, false)
	mem.copy(
		mapped,
		raw_data(state.vertex_buffer),
		cast(int)(size_of(Vertex) * state.vertex_count),
	)
	SDL.UnmapGPUTransferBuffer(state.device, tbuff)

	copy_pass := SDL.BeginGPUCopyPass(state.command)

	location: SDL.GPUTransferBufferLocation = {
		transfer_buffer = tbuff,
		offset          = 0,
	}
	region: SDL.GPUBufferRegion = {
		buffer = state.vbo,
		size   = cast(u32)(size_of(Vertex) * state.vertex_count),
		offset = 0,
	}

	SDL.UploadToGPUBuffer(copy_pass, location, region, true)
	SDL.EndGPUCopyPass(copy_pass)

	state.pass = SDL.BeginGPURenderPass(state.command, &state.color_target, 1, nil)

	SDL.BindGPUGraphicsPipeline(state.pass, state.pipeline)
	SDL.BindGPUIndexBuffer(state.pass, {buffer = state.ibo, offset = 0}, ._16BIT)

	tex_binding: SDL.GPUTextureSamplerBinding = {
		texture = state.textures[0],
		sampler = state.samplers[0],
	}
	SDL.BindGPUFragmentSamplers(state.pass, 0, &tex_binding, 1)

	bindings := [?]SDL.GPUBufferBinding {
		0 = {buffer = state.vbo, offset = 0},
	}
	SDL.BindGPUVertexBuffers(state.pass, 0, raw_data(bindings[:]), 1)


	SDL.DrawGPUIndexedPrimitives(state.pass, (state.vertex_count / 4) * 6, 1, 0, 0, 0)
	SDL.EndGPURenderPass(state.pass)
	result := SDL.SubmitGPUCommandBuffer(state.command)

	state.vertex_count = 0
}

draw_quad :: proc(position: [3]f32, scale: [3]f32, color: [4]f32) {
	if state.vertex_count >= MAX_VERTICES {
		flush()
	}

	half_scale := scale * 0.5

	state.vertex_buffer[state.vertex_count] = {
		position = {position.x - half_scale.x, position.y - half_scale.y, position.z},
		color    = color,
		uv       = {0.0, 0.0},
	}
	state.vertex_buffer[state.vertex_count + 1] = {
		position = {position.x + half_scale.x, position.y - half_scale.y, position.z},
		color    = color,
		uv       = {1.0, 0.0},
	}
	state.vertex_buffer[state.vertex_count + 2] = {
		position = {position.x + half_scale.x, position.y + half_scale.y, position.z},
		color    = color,
		uv       = {1.0, 1.0},
	}
	state.vertex_buffer[state.vertex_count + 3] = {
		position = {position.x - half_scale.x, position.y + half_scale.y, position.z},
		color    = color,
		uv       = {0.0, 1.0},
	}

	state.vertex_count += 4
}
