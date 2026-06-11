package graphics

import "core:math"
import "core:math/linalg"

CameraMode :: enum {
	PERSPECTIVE,
	ORTHOGRAPHIC,
}

Camera :: struct {
	mode:        CameraMode,
	clear_color: [4]f32,
	near_clip:   f32,
	far_clip:    f32,
	fovy:        f32,
	zoom:        f32,
}

calculate_camera_matrix :: proc(
	camera: ^Camera,
	position: [3]f32,
	rotation: [3]f32,
	size: [2]f32,
) -> [16]f32 {


	switch camera.mode {
	case .PERSPECTIVE:
		{
			proj := linalg.matrix4_perspective_f32(
				math.to_radians(camera.fovy),
				size.x / size.y,
				camera.near_clip,
				camera.far_clip,
			)

			yaw := math.to_radians(rotation.y)
			pitch := math.to_radians(rotation.x)
			forward := linalg.Vector3f32 {
				math.sin(yaw) * math.cos(pitch),
				math.sin(pitch),
				math.cos(yaw) * math.cos(pitch),
			}
			f := linalg.normalize(forward)
			r := linalg.normalize(linalg.cross(linalg.Vector3f32{0, 1, 0}, f))
			u := linalg.cross(f, r)
			view := linalg.Matrix4x4f32 {
				r.x,
				r.y,
				r.z,
				-linalg.dot(r, position),
				u.x,
				u.y,
				u.z,
				-linalg.dot(u, position),
				-f.x,
				-f.y,
				-f.z,
				linalg.dot(f, position),
				0,
				0,
				0,
				1,
			}
			return linalg.matrix_flatten(proj * view)
		}
	case .ORTHOGRAPHIC:
		{
			aspect := size.x / size.y
			half_h := camera.zoom
			half_w := half_h * aspect

			yaw := math.to_radians(rotation.y)
			pitch := math.to_radians(rotation.x)
			forward := linalg.Vector3f32 {
				math.sin(yaw) * math.cos(pitch),
				math.sin(pitch),
				math.cos(yaw) * math.cos(pitch),
			}
			f := linalg.normalize(forward)
			r := linalg.normalize(linalg.cross(linalg.Vector3f32{0, 1, 0}, f))
			u := linalg.cross(f, r)
			view := linalg.Matrix4x4f32 {
				r.x,
				r.y,
				r.z,
				-linalg.dot(r, position),
				u.x,
				u.y,
				u.z,
				-linalg.dot(u, position),
				f.x,
				f.y,
				f.z,
				-linalg.dot(f, position),
				0,
				0,
				0,
				1,
			}

			n, far := camera.near_clip, camera.far_clip
			proj := linalg.Matrix4x4f32 {
				1 / half_w,
				0,
				0,
				0,
				0,
				1 / half_h,
				0,
				0,
				0,
				0,
				1 / (far - n),
				-n / (far - n),
				0,
				0,
				0,
				1,
			}

			return linalg.matrix_flatten(proj * view)
		}
	}

	return linalg.matrix_flatten(linalg.identity(linalg.Matrix4x4f32))
}
