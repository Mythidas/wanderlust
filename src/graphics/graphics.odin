package graphics

import "core:fmt"
import "core:log"
import "core:mem"
import SDL "vendor:sdl3"

@(private = "file")
Vertex :: struct {
	position: [3]f32,
	color:    [4]f32,
	uv:       [2]f32,
}

@(private = "file")
state: struct {
	window:   ^SDL.Window,
	device:   ^SDL.GPUDevice,

	// Pipeline
	command:  ^SDL.GPUCommandBuffer,
	pass:     ^SDL.GPURenderPass,
	vbo:      ^SDL.GPUBuffer,
	ibo:      ^SDL.GPUBuffer,
	pipeline: ^SDL.GPUGraphicsPipeline,
}

MAX_QUADS :: 1000
MAX_VERTICES :: MAX_QUADS * 4
MAX_INDICES :: MAX_QUADS * 6

@(private = "file")
create_pipeline :: proc() {
	v_shader_size: uint
	v_shader_code := SDL.LoadFile("assets/shaders/quad.vert.spv", &v_shader_size)
	defer SDL.free(v_shader_code)

	v_shader_info: SDL.GPUShaderCreateInfo = {
		code                 = cast(^u8)v_shader_code,
		code_size            = v_shader_size,
		entrypoint           = "main",
		format               = {.SPIRV},
		stage                = .VERTEX,
		num_samplers         = 0,
		num_storage_buffers  = 0,
		num_storage_textures = 0,
		num_uniform_buffers  = 0,
	}
	v_shader := SDL.CreateGPUShader(state.device, v_shader_info)
	if v_shader == nil {
		log.error("SDL_CreateGPUShader failed: ", SDL.GetError())
		return
	}
	defer SDL.ReleaseGPUShader(state.device, v_shader)
	log.debug("Created Vertex Shader")

	f_shader_size: uint
	f_shader_code := SDL.LoadFile("assets/shaders/quad.frag.spv", &f_shader_size)
	defer SDL.free(f_shader_code)

	f_shader_info: SDL.GPUShaderCreateInfo = {
		code                 = cast(^u8)f_shader_code,
		code_size            = f_shader_size,
		entrypoint           = "main",
		format               = {.SPIRV},
		stage                = .FRAGMENT,
		num_samplers         = 0,
		num_storage_buffers  = 0,
		num_storage_textures = 0,
		num_uniform_buffers  = 0,
	}
	f_shader := SDL.CreateGPUShader(state.device, f_shader_info)
	if f_shader == nil {
		log.error("SDL_CreateGPUShader failed: ", SDL.GetError())
	}
	defer SDL.ReleaseGPUShader(state.device, f_shader)
	log.debug("Created Fragment Shader")

	vertex_buffer_desc: [1]SDL.GPUVertexBufferDescription = {
		{slot = 0, input_rate = .VERTEX, instance_step_rate = 0, pitch = size_of(Vertex)},
	}
	vertex_attributes: [3]SDL.GPUVertexAttribute = {
		{buffer_slot = 0, location = 0, format = .FLOAT3, offset = 0},
		{buffer_slot = 0, location = 1, format = .FLOAT4, offset = size_of(f32) * 3},
		{buffer_slot = 0, location = 2, format = .FLOAT2, offset = size_of(f32) * 7},
	}
	color_target_desc := [?]SDL.GPUColorTargetDescription {
		0 = {
			format = SDL.GetGPUSwapchainTextureFormat(state.device, state.window),
			blend_state = {
				enable_blend = true,
				color_blend_op = .ADD,
				alpha_blend_op = .ADD,
				src_color_blendfactor = .SRC_ALPHA,
				dst_color_blendfactor = .ONE_MINUS_SRC_ALPHA,
				src_alpha_blendfactor = .SRC_ALPHA,
				dst_alpha_blendfactor = .ONE_MINUS_SRC_ALPHA,
			},
		},
	}

	pipeline_info: SDL.GPUGraphicsPipelineCreateInfo = {
		vertex_shader = v_shader,
		fragment_shader = f_shader,
		primitive_type = .TRIANGLELIST,
		vertex_input_state = {
			num_vertex_buffers = 1,
			vertex_buffer_descriptions = raw_data(vertex_buffer_desc[:]),
			num_vertex_attributes = 3,
			vertex_attributes = raw_data(vertex_attributes[:]),
		},
		target_info = {
			num_color_targets = 1,
			color_target_descriptions = raw_data(color_target_desc[:]),
		},
	}

	state.pipeline = SDL.CreateGPUGraphicsPipeline(state.device, pipeline_info)
	if state.pipeline == nil {
		log.error("SDL_CreateGPUGraphicsPipeline failed: ", SDL.GetError())
		return
	}

	log.debug("Created SDL Pipeline")
}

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

	vbuff_info: SDL.GPUBufferCreateInfo = {
		size  = size_of(Vertex) * MAX_VERTICES,
		usage = {.VERTEX},
	}
	state.vbo = SDL.CreateGPUBuffer(state.device, vbuff_info)
	if state.vbo == nil {
		log.error("SDL_CreateGPUBuffer failed: ", SDL.GetError())
		return
	}
	log.debug("Created Vertex Buffer")

	ibuff_info := SDL.GPUBufferCreateInfo {
		size  = size_of(u16) * 6,
		usage = {.INDEX},
	}
	state.ibo = SDL.CreateGPUBuffer(state.device, ibuff_info)
	if state.ibo == nil {
		log.error("SDL_CreateGPUBuffer failed: ", SDL.GetError())
		return
	}
	log.debug("Created Index Buffer")

	create_pipeline()

	log.info("Renderer Init")
}

shutdown_renderer :: proc() {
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

	color_target: SDL.GPUColorTargetInfo = {
		clear_color = {0.32, 0.32, 0.6, 1.0},
		load_op     = .CLEAR,
		store_op    = .STORE,
		texture     = sc_texture,
	}

	state.pass = SDL.BeginGPURenderPass(state.command, &color_target, 1, nil)
}

end_frame :: proc() {
	vertices: []Vertex = {
		{position = {-0.5, -0.5, 0.0}, color = {1.0, 1.0, 1.0, 1.0}, uv = {0.0, 0.0}},
		{position = {0.5, -0.5, 0.0}, color = {1.0, 1.0, 1.0, 1.0}, uv = {0.0, 0.0}},
		{position = {0.5, 0.5, 0.0}, color = {1.0, 1.0, 1.0, 1.0}, uv = {0.0, 0.0}},
		{position = {-0.5, 0.5, 0.0}, color = {1.0, 1.0, 1.0, 1.0}, uv = {0.0, 0.0}},
	}

	indices: []u16 = {0, 1, 2, 0, 2, 3}

	// Vertex Transfer
	tbuff_info: SDL.GPUTransferBufferCreateInfo = {
		size  = cast(u32)(size_of(Vertex) * len(vertices)),
		usage = .UPLOAD,
	}
	tbuff := SDL.CreateGPUTransferBuffer(state.device, tbuff_info)
	if tbuff == nil {
		fmt.eprintln("Failed to create transfer buffer")
		result := SDL.SubmitGPUCommandBuffer(state.command)
		return
	}
	defer SDL.ReleaseGPUTransferBuffer(state.device, tbuff)

	SDL.BindGPUGraphicsPipeline(state.pass, state.pipeline)

	bindings := [?]SDL.GPUBufferBinding {
		0 = {buffer = state.vbo, offset = 0},
	}
	SDL.BindGPUVertexBuffers(state.pass, 0, raw_data(bindings[:]), 1)

	mapped := SDL.MapGPUTransferBuffer(state.device, tbuff, false)
	mem.copy(mapped, raw_data(vertices), size_of(Vertex) * len(vertices))
	SDL.UnmapGPUTransferBuffer(state.device, tbuff)

	// Index Transfer
	tbuff_info_i: SDL.GPUTransferBufferCreateInfo = {
		size  = size_of(u16) * 6,
		usage = .UPLOAD,
	}
	tbuff_i := SDL.CreateGPUTransferBuffer(state.device, tbuff_info_i)
	if tbuff_i == nil {
		log.error("Failed to create transfer buffer")
		return
	}
	defer SDL.ReleaseGPUTransferBuffer(state.device, tbuff_i)

	SDL.BindGPUIndexBuffer(state.pass, {buffer = state.ibo, offset = 0}, ._16BIT)

	mapped_i := SDL.MapGPUTransferBuffer(state.device, tbuff_i, false)
	mem.copy(mapped_i, raw_data(indices), size_of(u16) * len(indices))
	SDL.UnmapGPUTransferBuffer(state.device, tbuff_i)

	copy_pass := SDL.BeginGPUCopyPass(state.command)

	location: SDL.GPUTransferBufferLocation = {
		transfer_buffer = tbuff,
		offset          = 0,
	}
	region: SDL.GPUBufferRegion = {
		buffer = state.vbo,
		size   = cast(u32)(size_of(Vertex) * len(vertices)),
		offset = 0,
	}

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
	SDL.UploadToGPUBuffer(copy_pass, location, region, true)
	SDL.EndGPUCopyPass(copy_pass)

	SDL.DrawGPUIndexedPrimitives(state.pass, 6, 1, 0, 0, 0)
	SDL.EndGPURenderPass(state.pass)
	result := SDL.SubmitGPUCommandBuffer(state.command)
}
