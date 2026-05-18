package engine

import "../graphics"
import "core:log"

@(private = "file")
state: struct {
	textures: map[cstring]^graphics.Texture,
}

init_resources :: proc() {
	state.textures = make(map[cstring]^graphics.Texture)

	log.info("Resources initialized")
}

shutdown_resources :: proc() {
	for key, &value in state.textures {
		graphics.free_texture(graphics.get_device(), value)
	}

	delete(state.textures)

	log.info("Resources shutdown")
}

load_texture :: proc(path: cstring, info: graphics.TextureCreateInfo = {}) -> ^graphics.Texture {
	existing := state.textures[path]
	if existing != nil do return existing

	texture := graphics.create_texture(graphics.get_device(), path, info)
	state.textures[path] = texture
	return texture
}
