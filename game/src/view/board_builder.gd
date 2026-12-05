class_name BoardBuilder
extends RefCounted
## Builds the board: two merged square meshes, a carved wooden frame and file/rank labels.
## Square tops sit exactly on y = 0 so plane picking matches what you see.

const SQUARE_HEIGHT: float = 0.08
const FRAME_SIZE: float = 9.6
const LABEL_OFFSET: float = 4.32

const LIGHT_COLOR: Color = Color(0.78, 0.68, 0.52)
const DARK_COLOR: Color = Color(0.33, 0.22, 0.15)
const FRAME_COLOR: Color = Color(0.2, 0.13, 0.09)
const LABEL_COLOR: Color = Color(0.86, 0.72, 0.45)


const LABEL_GROUP: StringName = &"board_labels"


static func build() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Board"
	var size: float = BoardGeometry.SQUARE_SIZE
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(size, SQUARE_HEIGHT, size)
	var light: SurfaceTool = SurfaceTool.new()
	var dark: SurfaceTool = SurfaceTool.new()
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sq: int in 64:
		var xform: Transform3D = Transform3D(Basis(), BoardGeometry.square_to_world(sq) + Vector3(0, -SQUARE_HEIGHT / 2.0, 0))
		var is_dark: bool = ((sq & 7) + (sq >> 3)) % 2 == 0 # a1 is dark
		(dark if is_dark else light).append_from(box, 0, xform)
	root.add_child(_instance("LightSquares", light.commit(), _material(LIGHT_COLOR, 0.6)))
	root.add_child(_instance("DarkSquares", dark.commit(), _material(DARK_COLOR, 0.55)))

	var frame_mesh: BoxMesh = BoxMesh.new()
	frame_mesh.size = Vector3(FRAME_SIZE, 0.3, FRAME_SIZE)
	var frame: MeshInstance3D = _instance("Frame", frame_mesh, _material(FRAME_COLOR, 0.7))
	frame.position.y = -0.16 # top at -0.01, just under the squares
	root.add_child(frame)
	var inlay_mesh: BoxMesh = BoxMesh.new()
	inlay_mesh.size = Vector3(8.0 * size + 0.12, 0.02, 8.0 * size + 0.12)
	var inlay: MeshInstance3D = _instance("Inlay", inlay_mesh, _material(LABEL_COLOR.darkened(0.35), 0.4))
	inlay.position.y = -0.012
	root.add_child(inlay)

	# shortcut: Latin labels via Label3D; carve runic glyph meshes when the art pass happens.
	for i: int in 8:
		var x: float = (i - 3.5) * size
		for z: float in [LABEL_OFFSET, -LABEL_OFFSET]:
			root.add_child(_label("abcdefgh"[i], Vector3(x, -0.005, z)))
			root.add_child(_label(str(i + 1), Vector3(z, -0.005, (3.5 - i) * size)))
	return root


static func _instance(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = material
	return mi


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


static func _label(text: String, pos: Vector3) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.position = pos
	label.rotation_degrees = Vector3(-90, 0, 0) # lie flat, readable from White's side; rotation.y turns it for Black
	label.font_size = 56
	label.pixel_size = 0.004
	label.modulate = LABEL_COLOR
	label.outline_size = 0
	label.add_to_group(LABEL_GROUP)
	return label
