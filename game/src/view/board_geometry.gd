class_name BoardGeometry
extends RefCounted
## Square <-> world mapping. The board lies on y = 0, centred on the origin; White sits at +Z.

const SQUARE_SIZE: float = 1.0


static func square_to_world(sq: int) -> Vector3:
	return Vector3(((sq & 7) - 3.5) * SQUARE_SIZE, 0.0, (3.5 - (sq >> 3)) * SQUARE_SIZE)


## Returns 0..63, or -1 when `point` is outside the 8x8 area.
static func world_to_square(point: Vector3) -> int:
	var file: int = floori(point.x / SQUARE_SIZE + 4.0)
	var rank: int = floori(4.0 - point.z / SQUARE_SIZE)
	if file < 0 or file > 7 or rank < 0 or rank > 7:
		return -1
	return rank * 8 + file


## Square under the mouse, by intersecting the camera ray with the y = 0 plane (no physics).
static func pick_square(camera: Camera3D, mouse: Vector2) -> int:
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var dir: Vector3 = camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return -1
	return world_to_square(hit as Vector3)
