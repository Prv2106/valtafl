extends Node3D
## Composition root: builds the environment and wires the view, camera and UI together.

var _rig: CameraRig
var _board: BoardView
var _hud: Hud
var _game_over: GameOverPanel
var _file_dialog: FileDialog
var _engine: StockfishEngine
var _engine_ok: bool = false
var _opponent: int = -1 ## -1 = human (Pass & Play), else a StockfishEngine.Difficulty


func _ready() -> void:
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
	_build_file_dialog()
	_engine = StockfishEngine.new()
	add_child(_engine)
	_engine_ok = _engine.start()

	_board.position_changed.connect(_hud.show_position)
	_board.highlights_toggled.connect(_hud.show_highlights)
	_board.flip_toggled.connect(_hud.show_flip)
	_board.replay_changed.connect(_hud.show_replay)
	_board.state_changed.connect(_on_board_state)
	_board.promotion_requested.connect(func(_color: int) -> void: picker.open())
	_board.flip_requested.connect(func() -> void: _rig.flip_to(_board.chess.side))
	_rig.flip_finished.connect(_board.flip_done)
	_board.engine_move_requested.connect(func() -> void: _engine.request_move(_board.chess, _opponent as StockfishEngine.Difficulty))
	_engine.best_move.connect(func(_id: int, uci: String) -> void: _board.apply_engine_move(uci))
	picker.picked.connect(_board.choose_promotion)
	picker.cancelled.connect(_board.cancel_promotion)
	for source: Object in [_hud, _game_over]:
		source.connect("new_game_pressed", _new_game)
		source.connect("rewind_pressed", _board.rewind)
		source.connect("save_pressed", _save_replay)
	_hud.load_pressed.connect(_file_dialog.popup_centered_ratio.bind(0.6))
	_hud.flip_pressed.connect(_board.toggle_flip)
	_hud.opponent_pressed.connect(_cycle_opponent)
	_hud.show_position(_board.chess)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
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
		KEY_E:
			_cycle_opponent()


func _new_game() -> void:
	_game_over.hide()
	_engine.cancel()
	_board.load_fen(ChessPosition.START_FEN)
	_rig.face_side(ChessPosition.WHITE)
	_hud.show_message("")


## Human -> Stockfish easy -> medium -> hard -> Human. The human keeps White.
# shortcut: the human always plays White against the engine; add a side choice with the Slice 5 settings.
func _cycle_opponent() -> void:
	if not _engine_ok:
		_hud.show_message("Stockfish not found at %s: vs AI is disabled" % StockfishEngine.default_path())
		return
	_opponent = _opponent + 1 if _opponent < StockfishEngine.Difficulty.HARD else -1
	_engine.cancel()
	_hud.show_opponent("Human" if _opponent < 0 else "Stockfish " + StockfishEngine.Difficulty.keys()[_opponent].to_lower())
	if _opponent >= 0:
		_rig.flip_to(ChessPosition.WHITE)
	_board.set_engine_color(-1 if _opponent < 0 else ChessPosition.BLACK)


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
