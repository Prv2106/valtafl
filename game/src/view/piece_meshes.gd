class_name PieceMeshes
extends RefCounted
## Procedural Nordic totem pieces: a lathed silhouette plus carved primitives.
## One cached ArrayMesh per piece type, shared by every instance.
## Units: SQUARE_SIZE = 1. Pieces stand on y = 0; the knight looks toward -Z.

const SEGMENTS: int = 40
const _CREASE_DOT: float = 0.75 # neighbouring faces sharper than ~40 degrees keep a hard edge

static var _cache: Dictionary[int, ArrayMesh] = {}


static func get_mesh(type: int) -> ArrayMesh:
	if not _cache.has(type):
		_cache[type] = _build(type)
	return _cache[type]


static func _build(type: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: PackedVector2Array = _base()
	match type:
		ChessPosition.PAWN:
			profile.append_array([Vector2(0.17, 0.2), Vector2(0.13, 0.36), Vector2(0.18, 0.4), Vector2(0.18, 0.43), Vector2(0.11, 0.45)])
			profile.append_array(_arc(0.55, 0.13, -50.0, 90.0, 10))
			_lathe(st, profile)
		ChessPosition.ROOK:
			profile.append_array([Vector2(0.24, 0.18), Vector2(0.22, 0.56), Vector2(0.28, 0.61), Vector2(0.28, 0.72), Vector2(0.2, 0.72), Vector2(0.2, 0.68), Vector2(0.0, 0.68)])
			_lathe(st, profile)
			_ring(st, 0.36, 0.23)
			for i: int in 4:
				var angle: float = PI / 4.0 + i * PI / 2.0
				_box(st, Vector3(0.11, 0.1, 0.11), Vector3(cos(angle) * 0.22, 0.77, sin(angle) * 0.22), Vector3(0, -angle, 0))
		ChessPosition.KNIGHT:
			profile.append_array([Vector2(0.23, 0.2), Vector2(0.18, 0.42), Vector2(0.2, 0.44), Vector2(0.0, 0.44)])
			_lathe(st, profile)
			_box(st, Vector3(0.2, 0.36, 0.24), Vector3(0, 0.58, 0.02), Vector3(deg_to_rad(-12), 0, 0)) # neck
			_box(st, Vector3(0.18, 0.16, 0.36), Vector3(0, 0.74, -0.08), Vector3(deg_to_rad(18), 0, 0)) # head and snout
			_box(st, Vector3(0.05, 0.3, 0.05), Vector3(0, 0.66, 0.15), Vector3(deg_to_rad(-12), 0, 0)) # carved mane
			for x: float in [-0.055, 0.055]:
				_cone(st, 0.035, 0.11, Vector3(x, 0.86, 0.02), Vector3.ZERO) # ears
		ChessPosition.BISHOP:
			profile.append_array([Vector2(0.21, 0.2), Vector2(0.13, 0.5), Vector2(0.18, 0.53), Vector2(0.18, 0.56), Vector2(0.11, 0.58),
				Vector2(0.16, 0.66), Vector2(0.15, 0.74), Vector2(0.1, 0.82), Vector2(0.04, 0.88), Vector2(0.0, 0.9)])
			_lathe(st, profile)
			_sphere(st, 0.04, Vector3(0, 0.92, 0))
			_box(st, Vector3(0.03, 0.1, 0.3), Vector3(0.0, 0.74, 0.0), Vector3(0, 0, deg_to_rad(-25))) # hood slit
		ChessPosition.QUEEN:
			profile.append_array([Vector2(0.23, 0.2), Vector2(0.14, 0.56), Vector2(0.2, 0.6), Vector2(0.2, 0.63), Vector2(0.14, 0.66),
				Vector2(0.19, 0.8), Vector2(0.16, 0.82), Vector2(0.0, 0.82)])
			_lathe(st, profile)
			for i: int in 8:
				var angle: float = i * TAU / 8.0
				_cone(st, 0.03, 0.1, Vector3(cos(angle) * 0.17, 0.87, sin(angle) * 0.17), Vector3.ZERO)
			_sphere(st, 0.065, Vector3(0, 0.88, 0))
		ChessPosition.KING:
			profile.append_array([Vector2(0.25, 0.2), Vector2(0.15, 0.6), Vector2(0.21, 0.65), Vector2(0.21, 0.68), Vector2(0.16, 0.7)])
			profile.append_array(_arc(0.76, 0.17, 0.0, 90.0, 8)) # horned helmet dome
			_lathe(st, profile)
			for side: float in [-1.0, 1.0]:
				_cone(st, 0.045, 0.26, Vector3(side * 0.2, 0.88, 0), Vector3(0, 0, deg_to_rad(-side * 50.0)))
			_box(st, Vector3(0.045, 0.17, 0.045), Vector3(0, 1.0, 0), Vector3.ZERO)
			_box(st, Vector3(0.13, 0.045, 0.045), Vector3(0, 1.02, 0), Vector3.ZERO)
	return st.commit()


## Shared foot of every piece, bottom-centre outward, as (radius, height).
static func _base() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.38, 0.06), Vector2(0.33, 0.09), Vector2(0.33, 0.12), Vector2(0.28, 0.14)])


static func _arc(center_y: float, radius: float, from_deg: float, to_deg: float, steps: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in steps + 1:
		var a: float = deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		points.append(Vector2(maxf(0.0, radius * cos(a)), center_y + radius * sin(a)))
	return points


## Revolves `profile` (radius, height) around Y with analytic normals.
static func _lathe(st: SurfaceTool, profile: PackedVector2Array) -> void:
	var seg_normals: Array[Vector2] = []
	for j: int in profile.size() - 1:
		var t: Vector2 = profile[j + 1] - profile[j]
		seg_normals.append(Vector2(t.y, -t.x).normalized() if t.length_squared() > 0.0 else Vector2.ZERO)
	for j: int in seg_normals.size():
		if seg_normals[j] == Vector2.ZERO:
			continue
		var na: Vector2 = _point_normal(seg_normals, j, j - 1)
		var nb: Vector2 = _point_normal(seg_normals, j, j + 1)
		for s: int in SEGMENTS:
			var a0: float = TAU * s / SEGMENTS
			var a1: float = TAU * (s + 1) / SEGMENTS
			var quad: Array[Array] = [[profile[j], na, a0], [profile[j], na, a1], [profile[j + 1], nb, a1], [profile[j + 1], nb, a0]]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = quad[idx][0]
				var n: Vector2 = quad[idx][1]
				var a: float = quad[idx][2]
				st.set_normal(Vector3(n.x * cos(a), n.y, n.x * sin(a)))
				st.set_uv(Vector2(a / TAU, p.y))
				st.add_vertex(Vector3(p.x * cos(a), p.y, p.x * sin(a)))


## Normal of segment `j` at the end shared with segment `other`: smoothed unless it is a crease.
static func _point_normal(seg_normals: Array[Vector2], j: int, other: int) -> Vector2:
	if other < 0 or other >= seg_normals.size() or seg_normals[other] == Vector2.ZERO:
		return seg_normals[j]
	if seg_normals[j].dot(seg_normals[other]) < _CREASE_DOT:
		return seg_normals[j]
	return (seg_normals[j] + seg_normals[other]).normalized()


static func _append(st: SurfaceTool, mesh: PrimitiveMesh, pos: Vector3, euler: Vector3) -> void:
	# Primitives are indexed; the lathe is not. Mixing them drops the unindexed lathe triangles.
	var flat: SurfaceTool = SurfaceTool.new()
	flat.create_from(mesh, 0)
	flat.deindex()
	st.append_from(flat.commit(), 0, Transform3D(Basis.from_euler(euler), pos))


static func _box(st: SurfaceTool, size: Vector3, pos: Vector3, euler: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_append(st, box, pos, euler)


static func _cone(st: SurfaceTool, radius: float, height: float, pos: Vector3, euler: Vector3) -> void:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 16
	_append(st, cone, pos, euler)


static func _sphere(st: SurfaceTool, radius: float, pos: Vector3) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	_append(st, sphere, pos, Vector3.ZERO)


## A carved band around the body at height `y`.
static func _ring(st: SurfaceTool, y: float, radius: float) -> void:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = radius - 0.02
	torus.outer_radius = radius + 0.02
	_append(st, torus, Vector3(0, y, 0), Vector3.ZERO)
