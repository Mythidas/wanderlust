package graphics

import "core:log"
import SDL "vendor:sdl3"

create_shader :: proc(
	device: ^SDL.GPUDevice,
	path: cstring,
	info: SDL.GPUShaderCreateInfo,
) -> ^SDL.GPUShader {
	v_shader_size: uint
	v_shader_code := SDL.LoadFile(path, &v_shader_size)
	defer SDL.free(v_shader_code)

	shader_info := info
	shader_info.code = cast(^u8)v_shader_code
	shader_info.code_size = v_shader_size

	v_shader := SDL.CreateGPUShader(device, shader_info)
	if v_shader == nil {
		log.error("SDL_CreateGPUShader failed: ", SDL.GetError())
		return nil
	}
	log.debug("Created Shader: ", path)

	return v_shader
}

create_quad_graphics_pipeline :: proc(
	device: ^SDL.GPUDevice,
	window: ^SDL.Window,
) -> ^SDL.GPUGraphicsPipeline {
	v_shader := create_shader(
		device,
		"assets/shaders/quad.vert.spv",
		{
			entrypoint = "main",
			format = {.SPIRV},
			stage = .VERTEX,
			num_samplers = 0,
			num_storage_buffers = 0,
			num_storage_textures = 0,
			num_uniform_buffers = 0,
		},
	)
	if v_shader == nil {
		log.error("Failed to create Quad Vert shader")
		return nil
	}
	defer SDL.ReleaseGPUShader(device, v_shader)
	log.debug("Created Vertex Shader")

	f_shader := create_shader(
		device,
		"assets/shaders/quad.frag.spv",
		{
			entrypoint = "main",
			format = {.SPIRV},
			stage = .FRAGMENT,
			num_samplers = 8,
			num_storage_buffers = 0,
			num_storage_textures = 0,
			num_uniform_buffers = 0,
		},
	)
	if f_shader == nil {
		log.error("Failed to create Quad Frag shader")
		return nil
	}
	defer SDL.ReleaseGPUShader(device, f_shader)
	log.debug("Created Fragment Shader")

	vertex_buffer_desc: [1]SDL.GPUVertexBufferDescription = {
		{slot = 0, input_rate = .VERTEX, instance_step_rate = 0, pitch = size_of(Vertex)},
	}
	vertex_attributes: [4]SDL.GPUVertexAttribute = {
		{buffer_slot = 0, location = 0, format = .FLOAT3, offset = 0},
		{buffer_slot = 0, location = 1, format = .FLOAT4, offset = size_of(f32) * 3},
		{buffer_slot = 0, location = 2, format = .FLOAT2, offset = size_of(f32) * 7},
		{buffer_slot = 0, location = 3, format = .FLOAT, offset = size_of(f32) * 9},
	}
	color_target_desc := [?]SDL.GPUColorTargetDescription {
		0 = {
			format = SDL.GetGPUSwapchainTextureFormat(device, window),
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
			num_vertex_attributes = 4,
			vertex_attributes = raw_data(vertex_attributes[:]),
		},
		target_info = {
			num_color_targets = 1,
			color_target_descriptions = raw_data(color_target_desc[:]),
		},
	}

	pipeline := SDL.CreateGPUGraphicsPipeline(device, pipeline_info)
	if pipeline == nil {
		log.error("SDL_CreateGPUGraphicsPipeline failed: ", SDL.GetError())
		return nil
	}

	return pipeline
}
