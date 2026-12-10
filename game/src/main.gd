extends Node3D
## Composition root: builds the environment and wires the lobby, view, camera, engine, sound and UI.
## Owns the current game record and autosaves it to the league after every change.

const LOBBY_CAMERA_SHIFT: float = -4.9 ## world units: puts the board right of the lobby panels

var _rig: CameraRig
var _board: BoardView
var _hud: Hud
var _game_over: GameOverPanel
var _menu: SettingsPanel
var _lobby: Lobby
var _sfx: Sfx
var _music: Music
var _music_fade: Tween

var _file_dialog: FileDialog
var _engine: StockfishEngine
var _engine_ok: bool = false
var _engine_level: int = -1 ## StockfishEngine.Difficulty of the engine side in the current game
var _settings: SettingsStore
var _league: LeagueStore
var _game: Dictionary = {} ## the league record being played; empty while browsing replays
var _viewing_history: bool = false ## the replay on the board came from the lobby's History tab
var _labels_flipped: bool = false


func _ready() -> void:
	_settings = SettingsStore.load_from()
	_league = LeagueStore.load_from()
	_build_environment()
	_rig = CameraRig.new()
	_rig.reduce_motion = UiMotion.reduced()
	add_child(_rig)
	_board = BoardView.new()
	add_child(_board)
	_hud = Hud.new()
	add_child(_hud)
	var picker: PromotionPicker = PromotionPicker.new()
	add_child(picker)
	_game_over = GameOverPanel.new()
	add_child(_game_over)
	_lobby = Lobby.new()
	add_child(_lobby)
	_menu = SettingsPanel.new()
	add_child(_menu)
	_sfx = Sfx.new()
	add_child(_sfx)
	_music = Music.new()
	add_child(_music)
	_build_file_dialog()
	var theme: Theme = ValtaflTheme.build()
	for layer: CanvasLayer in [_hud, picker, _game_over, _lobby, _menu]:
		for child: Node in layer.get_children():
			if child is Control:
				(child as Control).theme = theme
	_engine = StockfishEngine.new()
	add_child(_engine)
	_engine_ok = _engine.start()

	_board.position_changed.connect(_on_position_changed)
	_board.highlights_toggled.connect(_hud.show_highlights)
	_board.flip_toggled.connect(_hud.show_flip)
	_board.replay_changed.connect(_on_replay_changed)
	_board.state_changed.connect(_on_board_state)
	_board.move_landed.connect(_on_move_landed)
	_board.promotion_requested.connect(func(_color: int) -> void: picker.open())
	_board.flip_requested.connect(func() -> void: _rig.flip_to(_board.chess.side))
	_rig.flip_finished.connect(_board.flip_done)
	_board.engine_move_requested.connect(func() -> void:
		_engine.request_move(_board.chess, maxi(_engine_level, 0) as StockfishEngine.Difficulty))
	_engine.best_move.connect(func(_id: int, uci: String) -> void: _board.apply_engine_move(uci))
	picker.picked.connect(_board.choose_promotion)
	picker.cancelled.connect(_board.cancel_promotion)
	for source: Object in [_hud, _game_over]:
		source.connect("new_game_pressed", _rematch)
		source.connect("rewind_pressed", _board.rewind)
		source.connect("save_pressed", _save_replay)
	_hud.load_pressed.connect(_file_dialog.popup_centered_ratio.bind(0.6))
	_hud.flip_pressed.connect(_board.toggle_flip)
	_hud.forward_pressed.connect(_board.forward)
	_hud.music_pressed.connect(_toggle_music)
	_hud.menu_pressed.connect(func() -> void: _menu.open(_settings, true))
	_board.highlights_toggled.connect(func(on: bool) -> void: _remember(func() -> void: _settings.highlights = on))
	_board.flip_toggled.connect(func(on: bool) -> void: _remember(func() -> void: _settings.flip = on))
	_menu.changed.connect(_apply_settings)
	_menu.lobby_pressed.connect(_show_lobby)
	_lobby.start_requested.connect(_start_game)
	_lobby.resume_requested.connect(_resume_game)
	_lobby.replay_requested.connect(_watch_game)
	_lobby.settings_requested.connect(func() -> void: _menu.open(_settings, false))
	_lobby.music_toggled.connect(_toggle_music)
	_lobby.quit_requested.connect(func() -> void: get_tree().quit())
	for panel: CanvasLayer in [_menu, _lobby]:
		panel.visibility_changed.connect(_update_input)

	_apply_settings()
	_show_lobby()
	var splash: Splash = Splash.new()
	splash.landing.connect(func() -> void:
		splash.target = _lobby.logo_rect()
		_lobby.reveal()
		_rig.settle_in())
	add_child(splash)


func _process(_delta: float) -> void:
	# Flat file/rank labels turn to face whichever side the camera is on.
	var flipped: bool = cos(_rig.yaw) < 0.0
	if flipped != _labels_flipped:
		_labels_flipped = flipped
		for label: Node in get_tree().get_nodes_in_group(BoardBuilder.LABEL_GROUP):
			(label as Node3D).rotation.y = PI if flipped else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if _menu.visible or _lobby.visible or not event is InputEventKey:
		return
	var key: InputEventKey = event
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_N:
			_rematch()
		KEY_S:
			_save_replay()
		KEY_L:
			_file_dialog.popup_centered_ratio(0.6)
		KEY_M:
			_menu.open(_settings, true)


# --- Games and the lobby ---------------------------------------------------------

func _show_lobby() -> void:
	_leave_game()
	_game_over.hide()
	var was_open: bool = _lobby.visible
	_lobby.open(_league, _engine_ok)
	if not was_open:
		UiMotion.fade_layer(_lobby, true)
		_frame_board(true)


func _start_game(white: String, black: String) -> void:
	_leave_game()
	_game = _league.new_game(white, black)
	_league.save()
	_enter_game(ChessPosition.new())


func _resume_game(id: int) -> void:
	var record: Dictionary = _league.find_game(id)
	var pos: ChessPosition = LeagueStore.to_position(record) if not record.is_empty() else null
	if pos == null:
		_lobby.show_error("That game could not be restored.")
		return
	if not _engine_ok and _engine_side(record) >= 0:
		_lobby.show_error("Stockfish is missing, so games against it cannot be resumed.")
		return
	_leave_game()
	_game = record
	_enter_game(pos)


## Same players again, or back to the lobby when no game is being played.
func _rematch() -> void:
	if _game.is_empty():
		_show_lobby()
		return
	_start_game(_game["white"] as String, _game["black"] as String)


func _watch_game(id: int) -> void:
	var pos: ChessPosition = LeagueStore.to_position(_league.find_game(id))
	if pos == null:
		_lobby.show_error("That game could not be replayed.")
		return
	_leave_game()
	UiMotion.fade_layer(_lobby, false)
	_frame_board(false)
	_viewing_history = true
	_board.engine_color = -1
	_board.start_replay(pos)
	_rig.face_side(ChessPosition.WHITE)


func _enter_game(pos: ChessPosition) -> void:
	var from_lobby: bool = _lobby.visible
	UiMotion.fade_layer(_lobby, false)
	_frame_board(false)
	_game_over.hide()
	_engine.cancel()
	var engine_side: int = _engine_side(_game)
	_engine_level = LeagueStore.engine_level(_game["white" if engine_side == ChessPosition.WHITE else "black"] as String)
	_board.engine_color = engine_side # before loading, so the engine only starts on its own turn
	_board.load_game(pos)
	var view_side: int = pos.side if _board.flip_enabled else ChessPosition.WHITE
	if engine_side >= 0:
		view_side = ChessPosition.BLACK if engine_side == ChessPosition.WHITE else ChessPosition.WHITE
	_rig.face_side(view_side)
	if from_lobby:
		_rig.settle_in()
	_on_board_state(_board.state)


## Behind the lobby the board slides to the free space right of the menu; in a game it is centred.
func _frame_board(for_lobby: bool) -> void:
	var offset: float = LOBBY_CAMERA_SHIFT if for_lobby else 0.0
	if UiMotion.reduced() or not is_node_ready():
		_rig.camera.h_offset = offset
		return
	create_tween().tween_property(_rig.camera, "h_offset", offset, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)


## Closes the current record; a game abandoned before its first move is dropped.
func _leave_game() -> void:
	_engine.cancel()
	_viewing_history = false
	if not _game.is_empty() and (_game["moves"] as Array).is_empty() and _game["result"] == "*":
		_league.remove_game(_game["id"] as int)
		_league.save()
	_game = {}


func _engine_side(record: Dictionary) -> int:
	if LeagueStore.engine_level(record["white"] as String) >= 0:
		return ChessPosition.WHITE
	if LeagueStore.engine_level(record["black"] as String) >= 0:
		return ChessPosition.BLACK
	return -1


func _on_position_changed(chess: ChessPosition) -> void:
	_hud.show_position(chess, _board.has_redo())
	if not _game.is_empty() and _board.state != BoardView.State.REPLAY:
		LeagueStore.record_position(_game, chess, Hud.status_text(chess))
		_league.save()


func _on_replay_changed(index: int, total: int) -> void:
	_hud.show_replay(index, total)
	if index < 0 and _viewing_history:
		_show_lobby() # leaving a History replay goes back to the lobby


# --- Settings, input and sound -----------------------------------------------------

func _apply_settings() -> void:
	_board.set_highlights_enabled(_settings.highlights)
	_board.set_flip_enabled(_settings.flip)
	_sfx.volume = _settings.volume
	_set_music_volume(0.0 if _music_fade == null else _music_volume())
	if _music_fade == null and not UiMotion.reduced(): # first start: the piano fades in instead of starting at full volume
		_music_fade = create_tween()
		_music_fade.tween_method(_set_music_volume, 0.0, _music_volume(), 4.0).set_delay(1.0)
	elif _music_fade == null:
		_set_music_volume(_music_volume())
	elif _music_fade.is_running():
		_music_fade.kill()
		_set_music_volume(_music_volume())
	_hud.show_music(_settings.music_on)
	_lobby.show_music(_settings.music_on)
	_settings.save()


## The slider is linear; squaring it follows loudness better and keeps the default quiet.
func _music_volume() -> float:
	return _settings.music * _settings.music if _settings.music_on else 0.0


func _set_music_volume(v: float) -> void:
	_music.volume = v


func _toggle_music() -> void:
	_settings.music_on = not _settings.music_on
	_apply_settings()


func _remember(change: Callable) -> void:
	change.call()
	_settings.save()


## Board, camera and shortcuts pause while the lobby or the settings are open.
func _update_input() -> void:
	var enabled: bool = not (_menu.visible or _lobby.visible)
	_board.set_process_unhandled_input(enabled)
	_rig.set_process_unhandled_input(enabled)
	_hud.visible = not _lobby.visible


func _on_move_landed(move: ChessMove) -> void:
	if _board.chess.outcome() != ChessPosition.Outcome.ONGOING:
		_sfx.play("end")
	elif _board.chess.in_check():
		_sfx.play("check")
	else:
		_sfx.play("capture" if move.is_capture() else "move")


func _save_replay() -> void:
	var paths: PackedStringArray = ReplayStore.save(_board.chess)
	_hud.show_message("Saved %s, with a .json copy" % paths[0].get_file() if not paths.is_empty() else "The replay could not be saved. Check that the disk is writable.")


func _load_replay(path: String) -> void:
	var game: ChessPosition = ReplayStore.load_json(path)
	if game == null:
		_hud.show_message("%s is not a Valtafl replay." % path.get_file())
		return
	_leave_game()
	_game_over.hide()
	_board.engine_color = -1
	_board.start_replay(game)
	_rig.face_side(ChessPosition.WHITE)


func _on_board_state(state: BoardView.State) -> void:
	if state == BoardView.State.ENGINE_THINKING:
		_hud.show_message("Stockfish is thinking…")
	elif state != BoardView.State.REPLAY:
		_hud.show_message("" if _game.is_empty() else "%s (White)  vs  %s (Black)" % [_game["white"], _game["black"]])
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
	env.background_color = ValtaflTheme.BG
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
