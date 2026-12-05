extends Node3D
## Composition root: builds the environment and wires the view, camera, sound and UI together.

var _rig: CameraRig
var _board: BoardView
var _hud: Hud
var _game_over: GameOverPanel
var _menu: SettingsPanel
var _sfx: Sfx
var _file_dialog: FileDialog
var _engine: StockfishEngine
var _engine_ok: bool = false
var _settings: SettingsStore
var _labels_flipped: bool = false
var _game_started: bool = false ## the engine waits for the first New game


func _ready() -> void:
	_settings = SettingsStore.load_from()
	_build_environment()
	_rig = CameraRig.new()
	add_child(_rig)
	_board = BoardView.new()
	add_child(_board)
	_hud = Hud.new()
	add_child(_hud)
	var picker: PromotionPicker = PromotionPicker.new()
	add_child(picker)
	_game_over = GameOverPanel.new()
	add_child(_game_over)
	_menu = SettingsPanel.new()
	add_child(_menu)
	_sfx = Sfx.new()
	add_child(_sfx)
	_build_file_dialog()
	_engine = StockfishEngine.new()
	add_child(_engine)
	_engine_ok = _engine.start()
	if not _engine_ok:
		_settings.opponent = -1

	_board.position_changed.connect(func(chess: ChessPosition) -> void: _hud.show_position(chess, _board.has_redo()))
	_board.highlights_toggled.connect(_hud.show_highlights)
	_board.flip_toggled.connect(_hud.show_flip)
	_board.replay_changed.connect(_hud.show_replay)
	_board.state_changed.connect(_on_board_state)
	_board.move_landed.connect(_on_move_landed)
	_board.promotion_requested.connect(func(_color: int) -> void: picker.open())
	_board.flip_requested.connect(func() -> void: _rig.flip_to(_board.chess.side))
	_rig.flip_finished.connect(_board.flip_done)
	_board.engine_move_requested.connect(func() -> void:
		_engine.request_move(_board.chess, _settings.opponent as StockfishEngine.Difficulty))
	_engine.best_move.connect(func(_id: int, uci: String) -> void: _board.apply_engine_move(uci))
	picker.picked.connect(_board.choose_promotion)
	picker.cancelled.connect(_board.cancel_promotion)
	for source: Object in [_hud, _game_over]:
		source.connect("new_game_pressed", _new_game)
		source.connect("rewind_pressed", _board.rewind)
		source.connect("save_pressed", _save_replay)
	_hud.load_pressed.connect(_file_dialog.popup_centered_ratio.bind(0.6))
	_hud.flip_pressed.connect(_board.toggle_flip)
	_hud.forward_pressed.connect(_board.forward)
	_hud.menu_pressed.connect(_open_menu)
	_board.highlights_toggled.connect(func(on: bool) -> void: _remember(func() -> void: _settings.highlights = on))
	_board.flip_toggled.connect(func(on: bool) -> void: _remember(func() -> void: _settings.flip = on))
	_menu.changed.connect(_apply_settings)
	_menu.new_game_pressed.connect(_new_game)
	_menu.visibility_changed.connect(func() -> void: _set_game_input(not _menu.visible))

	_apply_settings()
	_hud.show_position(_board.chess)
	_menu.open(_settings, _engine_ok, false) # start menu


func _process(_delta: float) -> void:
	# Flat file/rank labels turn to face whichever side the camera is on.
	var flipped: bool = cos(_rig.yaw) < 0.0
	if flipped != _labels_flipped:
		_labels_flipped = flipped
		for label: Node in get_tree().get_nodes_in_group(BoardBuilder.LABEL_GROUP):
			(label as Node3D).rotation.y = PI if flipped else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if _menu.visible or not event is InputEventKey:
		return
	var key: InputEventKey = event
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_N:
			_new_game()
		KEY_S:
			_save_replay()
		KEY_L:
			_file_dialog.popup_centered_ratio(0.6)
		KEY_M:
			_open_menu()


func _new_game() -> void:
	_menu.close()
	_game_over.hide()
	_engine.cancel()
	_game_started = true
	_board.load_fen(ChessPosition.START_FEN)
	_board.set_engine_color(_engine_color())
	_rig.face_side(_settings.human_color if _settings.opponent >= 0 else ChessPosition.WHITE)
	_hud.show_message("")


func _open_menu() -> void:
	_menu.open(_settings, _engine_ok)


## Applies the live settings. A new opponent joins the current game, taking the side the human does not play.
func _apply_settings() -> void:
	_board.set_highlights_enabled(_settings.highlights)
	_board.set_flip_enabled(_settings.flip)
	_sfx.volume = _settings.volume
	if _game_started and _board.engine_color != _engine_color():
		_engine.cancel()
		_board.set_engine_color(_engine_color())
		if _settings.opponent >= 0:
			_rig.flip_to(_settings.human_color)
	_settings.save()


func _engine_color() -> int:
	if _settings.opponent < 0:
		return -1
	return ChessPosition.BLACK if _settings.human_color == ChessPosition.WHITE else ChessPosition.WHITE


func _remember(change: Callable) -> void:
	change.call()
	_settings.save()


## Board, camera and shortcuts pause while the menu is open.
func _set_game_input(enabled: bool) -> void:
	_board.set_process_unhandled_input(enabled)
	_rig.set_process_unhandled_input(enabled)


func _on_move_landed(move: ChessMove) -> void:
	if _board.chess.outcome() != ChessPosition.Outcome.ONGOING:
		_sfx.play("end")
	elif _board.chess.in_check():
		_sfx.play("check")
	else:
		_sfx.play("capture" if move.is_capture() else "move")


func _save_replay() -> void:
	var paths: PackedStringArray = ReplayStore.save(_board.chess)
	_hud.show_message("Saved %s and .json" % paths[0] if not paths.is_empty() else "Could not save the replay")


func _load_replay(path: String) -> void:
	var game: ChessPosition = ReplayStore.load_json(path)
	if game == null:
		_hud.show_message("Not a valid Valtafl replay: " + path.get_file())
		return
	_game_over.hide()
	_engine.cancel()
	_board.start_replay(game)
	_rig.face_side(ChessPosition.WHITE)


func _on_board_state(state: BoardView.State) -> void:
	_hud.show_message("Stockfish is thinking..." if state == BoardView.State.ENGINE_THINKING else "")
	if state == BoardView.State.GAME_OVER:
		_game_over.open(Hud.status_text(_board.chess))
	else:
		_game_over.hide()


func _build_file_dialog() -> void:
	DirAccess.make_dir_recursive_absolute(ReplayStore.DIR)
	_file_dialog = FileDialog.new()
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.filters = PackedStringArray(["*.json ; Valtafl replay"])
	_file_dialog.current_dir = ProjectSettings.globalize_path(ReplayStore.DIR)
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(_load_replay)
	add_child(_file_dialog)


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
