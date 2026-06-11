package resources

import "app:graphics"
import "core:log"
import "core:strings"

@(private = "file")
state: struct {
	textures: map[string]^graphics.Texture,
}

init_resources :: proc() -> (ok: bool) {
	state.textures = make(map[string]^graphics.Texture)

	log.info("Resources initialized")
	ok = true
	return
}

shutdown_resources :: proc() {
	for key, &value in state.textures {
		graphics.free_texture(value)
	}

	delete(state.textures)

	log.info("Resources shutdown")
}

load_texture :: proc(path: string, info: graphics.TextureCreateInfo = {}) -> ^graphics.Texture {
	existing := state.textures[path]
	if existing != nil do return existing

	c_str, err := strings.clone_to_cstring(path)
	defer delete(c_str)

	if err != nil {
		log.error("Failed to load texture: ", err)
		return nil
	}

	texture := graphics.create_texture(c_str, info)
	if texture == nil {
		log.error("Failed to load texture: ", path)
		return nil
	}
	state.textures[path] = texture
	return texture
}
