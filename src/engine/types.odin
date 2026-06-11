package engine

Vec2 :: [2]f32
Vec3 :: [3]f32
Vec4 :: [4]f32

Transform :: struct {
	position: Vec3,
	rotation: Vec3,
	scale:    Vec3,
}

Rect :: struct {
	x, y, w, h: f32,
}
