package graphics

import "core:log"
import "core:math"
import "core:math/linalg"
import "core:mem"
import SDL "vendor:sdl3"

@(private)
Vertex :: struct {
	position:  [3]f32,
	color:     [4]f32,
	uv:        [2]f32,
	tex_index: f32,
}

@(private = "file")
RendererStats :: struct {
	quads:   uint,
	flushes: uint,
}

@(private = "file")
state: struct {
	window:           ^SDL.Window,
	device:           ^SDL.GPUDevice,
	frame_clean:      bool,

	// Pipeline
	command:          ^SDL.GPUCommandBuffer,
	pass:             ^SDL.GPURenderPass,
	vbo:              ^SDL.GPUBuffer,
	ibo:              ^SDL.GPUBuffer,
	pipeline:         ^SDL.GPUGraphicsPipeline,
	color_target:     SDL.GPUColorTargetInfo,
	textures:         []^Texture,
	fallback_texture: ^Texture,
	view_proj:        [16]f32,

	// Batching
	vertex_buffer:    []Vertex,
	vertex_count:     u32,
	stats:            RendererStats,
}

@(private = "file")
MAX_QUADS :: 1000
@(private = "file")
MAX_VERTICES :: MAX_QUADS * 4
@(private = "file")
MAX_INDICES :: MAX_QUADS * 6
@(private = "file")
MAX_TEXTURES :: 7

get_renderer_stats :: proc() -> RendererStats {
	return state.stats
}

@(private)
get_device :: proc() -> ^SDL.GPUDevice {
	return state.device
}

init_renderer :: proc() -> (ok: bool) {
	state.window = SDL.CreateWindow("Example", 800, 600, {.RESIZABLE})
	if state.window == nil {
		log.error("SDL_CreateWindow failed: ", SDL.GetError())
		return
	}
	defer if !ok {SDL.DestroyWindow(state.window)}
	log.debug("Created Window")

	state.device = SDL.CreateGPUDevice({.SPIRV}, false, nil)
	if state.device == nil {
		log.error("SDL_CreateGPUDevice failed: ", SDL.GetError())
		return
	}
	defer if !ok {SDL.DestroyGPUDevice(state.device)}
	log.debug("Created GPU Device")

	if !SDL.ClaimWindowForGPUDevice(state.device, state.window) {
		log.error("SDL_ClaimWindowForGPUDevice failed: ", SDL.GetError())
		return
	}
	log.debug("Claimed Window with Device")

	state.pipeline = create_quad_graphics_pipeline(state.device, state.window)
	if state.pipeline == nil {
		log.error("Failed to create Quad Graphics Pipeline")
		return
	}
	defer if !ok {SDL.ReleaseGPUGraphicsPipeline(state.device, state.pipeline)}
	log.debug("Created Graphics Pipeline")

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
	defer if !ok {SDL.ReleaseGPUBuffer(state.device, state.vbo)}
	log.debug("Created Vertex Buffer")

	state.vertex_buffer = make([]Vertex, MAX_VERTICES)
	if state.vertex_buffer == nil {
		log.error("Failed to create Vertex Buffer on heap")
		return
	}
	defer if !ok {delete(state.vertex_buffer)}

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
	defer if !ok {SDL.ReleaseGPUBuffer(state.device, state.ibo)}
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
	SDL.EndGPUCopyPass(copy_pass)
	if !SDL.SubmitGPUCommandBuffer(command) {
		log.error("Failed to submit command buffer: ", SDL.GetError())
		return
	}

	// Default Texture

	state.textures = make([]^Texture, MAX_TEXTURES)
	state.fallback_texture = create_texture("assets/textures/Missing.png")
	if state.textures == nil || state.fallback_texture == nil {
		log.error("Failed to create fallback texture")
		return
	}

	log.info("Renderer Initialized")
	ok = true
	return
}

shutdown_renderer :: proc() {
	free_texture(state.fallback_texture)

	delete(state.vertex_buffer)
	delete(state.textures)

	SDL.ReleaseGPUGraphicsPipeline(state.device, state.pipeline)
	SDL.ReleaseGPUBuffer(state.device, state.vbo)
	SDL.ReleaseGPUBuffer(state.device, state.ibo)
	SDL.ReleaseWindowFromGPUDevice(state.device, state.window)
	SDL.DestroyGPUDevice(state.device)
	SDL.DestroyWindow(state.window)

	log.info("Renderer shutdown")
}

begin_frame :: proc(camera: ^Camera, position: [3]f32, rotation: [3]f32) {
	state.frame_clean = false

	state.command = SDL.AcquireGPUCommandBuffer(state.device)
	if state.command == nil do return

	sc_texture: ^SDL.GPUTexture
	sc_width, sc_height: u32
	if !SDL.WaitAndAcquireGPUSwapchainTexture(
		state.command,
		state.window,
		&sc_texture,
		&sc_width,
		&sc_height,
	) {
		log.error("Failed to get swapchain")
		return
	}

	if sc_texture == nil {
		if !SDL.SubmitGPUCommandBuffer(state.command) {
			log.error("Failed to submit command buffer: ", SDL.GetError())
		}
		return
	}

	state.view_proj = calculate_camera_matrix(
		camera,
		position,
		rotation,
		{f32(sc_width), f32(sc_height)},
	)

	state.color_target = {
		clear_color = camera != nil ? {camera.clear_color[0], camera.clear_color[1], camera.clear_color[2], camera.clear_color[3]} : {0.32, 0.32, 0.6, 1.0},
		load_op     = .CLEAR,
		store_op    = .STORE,
		texture     = sc_texture,
	}

	state.vertex_count = 0
	state.stats.flushes = 0
	state.stats.quads = 0
	state.frame_clean = true
}

end_frame :: proc() {
	if !state.frame_clean {
		log.warn("Renderer invalid frame!")
		return
	}
	if state.command == nil do return

	flush()

	if !SDL.SubmitGPUCommandBuffer(state.command) {
		log.error("Failed to submit command buffer: ", SDL.GetError())
	}

	state.frame_clean = false
}

@(private = "file")
bind_textures :: proc() {
	bindings: [MAX_TEXTURES + 1]SDL.GPUTextureSamplerBinding
	bindings[0] = {
		texture = state.fallback_texture.handle,
		sampler = state.fallback_texture.sampler,
	}

	count: u32 = 1
	for tex, i in state.textures {
		if tex == nil do break
		count += 1

		bindings[i + 1] = {
			texture = tex.handle,
			sampler = tex.sampler,
		}
	}

	SDL.BindGPUFragmentSamplers(state.pass, 0, &bindings[0], count)
}

@(private = "file")
flush :: proc() {
	if state.vertex_count == 0 || !state.frame_clean do return

	// Vertex Transfer
	tbuff_info: SDL.GPUTransferBufferCreateInfo = {
		size  = cast(u32)(size_of(Vertex) * state.vertex_count),
		usage = .UPLOAD,
	}
	tbuff := SDL.CreateGPUTransferBuffer(state.device, tbuff_info)
	if tbuff == nil {
		log.error("Failed to create transfer buffer: ", SDL.GetError())
		if !SDL.SubmitGPUCommandBuffer(state.command) {
			log.error("Failed to submit command buffer: ", SDL.GetError())
		}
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
	bind_textures()

	bindings := [?]SDL.GPUBufferBinding {
		0 = {buffer = state.vbo, offset = 0},
	}
	SDL.BindGPUVertexBuffers(state.pass, 0, raw_data(bindings[:]), 1)
	SDL.PushGPUVertexUniformData(state.command, 0, &state.view_proj, size_of(state.view_proj))

	SDL.DrawGPUIndexedPrimitives(state.pass, (state.vertex_count / 4) * 6, 1, 0, 0, 0)
	SDL.EndGPURenderPass(state.pass)

	state.vertex_count = 0
	state.stats.flushes += 1

	for &t, i in state.textures {
		state.textures[i] = nil
	}
}

@(private = "file")
get_texture_index :: proc(texture: ^Texture) -> f32 {
	if texture == nil do return 0.0
	for &t, idx in state.textures {
		if t == texture do return cast(f32)idx + 1
	}

	for &t, idx in state.textures {
		if t == nil {
			state.textures[idx] = texture
			return cast(f32)idx + 1
		}
	}

	return -1.0
}

draw_quad :: proc(
	position: [3]f32,
	rotation: [3]f32 = {0, 0, 0},
	scale: [3]f32 = {1, 1, 1},
	color: [4]f32 = {1, 1, 1, 1},
	texture: ^Texture = nil,
) {
	if !state.frame_clean do return

	tex_index := get_texture_index(texture)
	if tex_index == -1 {
		flush()
		tex_index = get_texture_index(texture)
	}

	if state.vertex_count >= MAX_VERTICES {
		flush()
	}

	half_scale := scale * 0.5
	mat :=
		linalg.matrix4_translate_f32(position) *
		linalg.matrix4_rotate_f32(math.to_radians(rotation.x), {1, 0, 0}) *
		linalg.matrix4_rotate_f32(math.to_radians(rotation.y), {0, 1, 0}) *
		linalg.matrix4_rotate_f32(math.to_radians(rotation.z), {0, 0, 1}) *
		linalg.matrix4_scale_f32(scale)

	transform_vertex_position :: proc(m: linalg.Matrix4f32, v: [3]f32) -> [3]f32 {
		r := m * linalg.Vector4f32{v.x, v.y, v.z, 1}
		return {r.x, r.y, r.z}
	}

	state.vertex_buffer[state.vertex_count] = {
		position  = transform_vertex_position(mat, {-0.5, -0.5, 0}),
		color     = color,
		uv        = {0.0, 0.0},
		tex_index = tex_index,
	}
	state.vertex_buffer[state.vertex_count + 1] = {
		position  = transform_vertex_position(mat, {0.5, -0.5, 0}),
		color     = color,
		uv        = {1.0, 0.0},
		tex_index = tex_index,
	}
	state.vertex_buffer[state.vertex_count + 2] = {
		position  = transform_vertex_position(mat, {0.5, 0.5, 0}),
		color     = color,
		uv        = {1.0, 1.0},
		tex_index = tex_index,
	}
	state.vertex_buffer[state.vertex_count + 3] = {
		position  = transform_vertex_position(mat, {-0.5, 0.5, 0}),
		color     = color,
		uv        = {0.0, 1.0},
		tex_index = tex_index,
	}

	state.vertex_count += 4
	state.stats.quads += 1
}
