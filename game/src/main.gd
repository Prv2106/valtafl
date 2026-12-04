extends Node3D
## Composition root: builds the environment and wires the view, camera and UI together.


func _ready() -> void:
	_build_environment()
	var rig: CameraRig = CameraRig.new()
	add_child(rig)
	var board: BoardView = BoardView.new()
	add_child(board)
	var hud: Hud = Hud.new()
	add_child(hud)
	var picker: PromotionPicker = PromotionPicker.new()
	add_child(picker)

	board.position_changed.connect(hud.show_position)
	board.highlights_toggled.connect(hud.show_highlights)
	board.promotion_requested.connect(func(_color: int) -> void: picker.open())
	picker.picked.connect(board.choose_promotion)
	picker.cancelled.connect(board.cancel_promotion)
	hud.show_position(board.chess)


func _build_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)

	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, -150, 0)
	rim.light_color = Color(0.6, 0.7, 1.0)
	rim.light_energy = 0.3
	add_child(rim)
