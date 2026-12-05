class_name BoardView
extends Node3D
## Renders a ChessPosition and turns clicks into move requests through an explicit FSM.
## Legality is always decided by core: the view only offers moves from legal_moves().

signal position_changed(chess: ChessPosition)
signal promotion_requested(color: int)
signal state_changed(new_state: State)
signal highlights_toggled(enabled: bool)
signal flip_requested ## the camera should turn to the side to move, then call flip_done()
signal flip_toggled(enabled: bool)
signal replay_changed(index: int, total: int)
signal move_landed(move: ChessMove) ## a played move finished animating (for sound)
signal engine_move_requested ## the engine should answer with apply_engine_move()

enum State { IDLE, PIECE_SELECTED, PROMOTION_PICK, ANIMATING, ENGINE_THINKING, CAMERA_FLIPPING, GAME_OVER, REPLAY }

const _REWIND_STATES: Array[State] = [State.IDLE, State.PIECE_SELECTED, State.GAME_OVER]

const LIFT_HEIGHT: float = 0.35
const LIFT_TIME: float = 0.09
const SLIDE_TIME: float = 0.3
const SELECT_LIFT: float = 0.14

const WHITE_COLOR: Color = Color(0.88, 0.82, 0.7) # bleached birch / bone
const BLACK_COLOR: Color = Color(0.16, 0.12, 0.1) # charred oak

## Highlight kind -> [height above the board, colour]. Heights stagger to avoid z-fighting.
const _HIGHLIGHT_STYLE: Dictionary = {
	"last": [0.003, Color(0.95, 0.75, 0.35, 0.28)],
	"selected": [0.004, Color(1.0, 0.8, 0.3, 0.55)],
	"check": [0.005, Color(0.9, 0.15, 0.1, 0.6)],
	"target": [0.006, Color(0.95, 0.9, 0.72, 0.65)],
	"capture": [0.006, Color(0.95, 0.35, 0.25, 0.85)],
}

var chess: ChessPosition = ChessPosition.new()
var state: State = State.IDLE
var highlights_enabled: bool = true
var animate: bool = true ## false applies moves instantly (tests, replays)
var flip_enabled: bool = true ## Pass & Play: turn the view to the side to move after each ply
var engine_color: int = -1 ## side played by the engine; -1 = Pass & Play

var _replay_moves: Array[ChessMove] = []
var _replay_index: int = 0
var _redo: Array[ChessMove] = [] ## undone plies, the next one to replay last

var _pieces: Dictionary[int, MeshInstance3D] = {}
var _selected: int = -1
var _targets: Array[ChessMove] = []
var _pending_promotions: Array[ChessMove] = []
var _last_move: ChessMove = null

var _piece_materials: Dictionary[int, StandardMaterial3D] = {}
var _highlight_meshes: Dictionary[String, Mesh] = {}
var _highlight_materials: Dictionary[String, StandardMaterial3D] = {}
var _highlight_pool: Array[MeshInstance3D] = []
var _pieces_root: Node3D
var _highlights_root: Node3D


func _ready() -> void:
	add_child(BoardBuilder.build())
	_pieces_root = Node3D.new()
	_pieces_root.name = "Pieces"
	add_child(_pieces_root)
	_highlights_root = Node3D.new()
	_highlights_root.name = "Highlights"
	add_child(_highlights_root)
	_build_materials()
	_sync_pieces()
	_transition(_resting_state())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cam: Camera3D = get_viewport().get_camera_3d()
			if cam != null:
				click_square(BoardGeometry.pick_square(cam, mb.position))
	elif event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_H:
				toggle_highlights()
			KEY_F:
				toggle_flip()
			KEY_U, KEY_BACKSPACE:
				rewind()
			KEY_R:
				forward()
			KEY_LEFT:
				if state == State.REPLAY:
					replay_step(-1)
				else:
					rewind()
			KEY_RIGHT:
				if state == State.REPLAY:
					replay_step(1)
				else:
					forward()
			KEY_ESCAPE:
				if state == State.PIECE_SELECTED:
					_transition(State.IDLE)
				elif state == State.REPLAY:
					exit_replay()


## Loads a position and resets the selection. Returns false if the FEN is invalid.
func load_fen(fen: String) -> bool:
	if not chess.load_fen(fen):
		return false
	_last_move = null
	_redo.clear()
	if state == State.REPLAY:
		_replay_moves.clear()
		replay_changed.emit(-1, 0)
	if is_inside_tree():
		_sync_pieces()
		_transition(_resting_state())
	position_changed.emit(chess)
	return true


## Continues a game in progress, keeping its history (undo works back to its start).
func load_game(game: ChessPosition) -> void:
	chess = game
	_last_move = _history_tail()
	_redo.clear()
	if state == State.REPLAY:
		_replay_moves.clear()
		replay_changed.emit(-1, 0)
	if is_inside_tree():
		_sync_pieces()
		_transition(_resting_state())
	position_changed.emit(chess)


## Handles a click on `sq` (-1 = off the board) according to the current state.
func click_square(sq: int) -> void:
	match state:
		State.IDLE:
			_try_select(sq)
		State.PIECE_SELECTED:
			var choices: Array[ChessMove] = []
			for move: ChessMove in _targets:
				if move.to_sq == sq:
					choices.append(move)
			if choices.size() > 1:
				_pending_promotions = choices
				_transition(State.PROMOTION_PICK)
			elif choices.size() == 1:
				_commit(choices[0])
			elif not _try_select(sq):
				_transition(State.IDLE)
		_:
			pass # ANIMATING, PROMOTION_PICK, GAME_OVER... ignore board clicks


func choose_promotion(piece_type: int) -> void:
	if state != State.PROMOTION_PICK:
		return
	for move: ChessMove in _pending_promotions:
		if move.promotion == piece_type:
			_commit(move)
			return


func cancel_promotion() -> void:
	if state == State.PROMOTION_PICK:
		_transition(State.PIECE_SELECTED)


func toggle_highlights() -> void:
	set_highlights_enabled(not highlights_enabled)


func set_highlights_enabled(on: bool) -> void:
	highlights_enabled = on
	_refresh_highlights()
	highlights_toggled.emit(highlights_enabled)


func set_flip_enabled(on: bool) -> void:
	flip_enabled = on
	flip_toggled.emit(flip_enabled)


func toggle_flip() -> void:
	set_flip_enabled(not flip_enabled)


## Hands `color` to the engine (-1: none). Starts thinking at once if it is the engine's turn.
func set_engine_color(color: int) -> void:
	engine_color = color
	if state in [State.IDLE, State.PIECE_SELECTED, State.ENGINE_THINKING]:
		_transition(_resting_state())


## Plays the engine's answer, given in UCI. Ignored unless the board is waiting for it.
func apply_engine_move(uci: String) -> void:
	if state != State.ENGINE_THINKING:
		return
	var move: ChessMove = ChessNotation.uci_to_move(chess, uci)
	if move == null:
		push_warning("engine sent an illegal move: " + uci)
		return
	_commit(move)


## Called by whoever turned the camera once the flip animation ends.
func flip_done() -> void:
	if state == State.CAMERA_FLIPPING:
		_transition(_resting_state())


func can_rewind() -> bool:
	return state in _REWIND_STATES and chess.can_undo()


func can_forward() -> bool:
	return state in [State.IDLE, State.PIECE_SELECTED] and not _redo.is_empty()


func has_redo() -> bool:
	return not _redo.is_empty()


## Takes back the last ply. Against the engine it goes back to the human's turn (its reply too).
## Undone plies can be replayed with forward() until a new move is played.
func rewind() -> void:
	if not can_rewind():
		return
	var undone: Array[ChessMove] = []
	var restored: PackedInt32Array = PackedInt32Array() ## squares whose captured piece comes back
	while chess.can_undo() and (undone.is_empty() or chess.side == engine_color):
		var move: ChessMove = chess.unmake_move()
		undone.append(move)
		_redo.append(move)
		if move.is_capture():
			restored.append(_captured_square(move, chess.side))
	_last_move = _history_tail()
	_animate_plies(undone, false, restored)


## Replays the last undone ply (against the engine, up to the human's turn again).
func forward() -> void:
	if not can_forward():
		return
	var done: Array[ChessMove] = []
	while not _redo.is_empty() and (done.is_empty() or chess.side == engine_color):
		var move: ChessMove = _redo.pop_back()
		chess.make_move(move)
		done.append(move)
	_last_move = _history_tail()
	_animate_plies(done, true, PackedInt32Array())


## Slides the movers of `moves` (in order) to their new squares, then rebuilds the pieces.
## Backward slides go to_sq -> from_sq and `restored` captures grow back; forward victims shrink.
func _animate_plies(moves: Array[ChessMove], forward_dir: bool, restored: PackedInt32Array) -> void:
	if not animate:
		_finish_rewind(moves.size(), restored)
		return
	_transition(State.ANIMATING)
	var nodes: Dictionary[int, MeshInstance3D] = _pieces.duplicate()
	var tween: Tween = create_tween()
	var scheduled: int = 0
	for move: ChessMove in moves:
		var src: int = move.from_sq if forward_dir else move.to_sq
		var dst: int = move.to_sq if forward_dir else move.from_sq
		var node: MeshInstance3D = nodes.get(src)
		if node == null:
			continue
		var victim: MeshInstance3D = nodes.get(dst) if forward_dir else null
		nodes.erase(src)
		nodes[dst] = node
		tween.tween_property(node, "position", BoardGeometry.square_to_world(dst), SLIDE_TIME) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if victim != null:
			tween.parallel().tween_property(victim, "scale", Vector3.ONE * 0.01, SLIDE_TIME).set_ease(Tween.EASE_IN)
		scheduled += 1
	if scheduled == 0:
		tween.kill()
		_finish_rewind(moves.size(), restored)
		return
	tween.finished.connect(_finish_rewind.bind(moves.size(), restored))


## Shows `game` from its start position; step with replay_step(), leave with exit_replay().
func start_replay(game: ChessPosition) -> void:
	_replay_moves = game.move_history()
	_redo.clear()
	chess.load_fen(game.start_fen)
	_replay_index = 0
	_last_move = null
	_sync_pieces()
	_transition(State.REPLAY)
	position_changed.emit(chess)
	replay_changed.emit(_replay_index, _replay_moves.size())


# shortcut: replay steps snap instead of animating; reuse the move tween when replays get autoplay.
func replay_step(delta: int) -> void:
	if state != State.REPLAY:
		return
	if delta > 0 and _replay_index < _replay_moves.size():
		chess.make_move(_replay_moves[_replay_index])
		_replay_index += 1
	elif delta < 0 and _replay_index > 0:
		chess.unmake_move()
		_replay_index -= 1
	else:
		return
	_last_move = _history_tail()
	_sync_pieces()
	_refresh_highlights()
	position_changed.emit(chess)
	replay_changed.emit(_replay_index, _replay_moves.size())


## Leaves the replay and continues playing from the position on the board.
func exit_replay() -> void:
	if state == State.REPLAY:
		_replay_moves.clear()
		_transition(_resting_state())
		replay_changed.emit(-1, 0)


# --- FSM ----------------------------------------------------------------------

## The only place state changes. Entry actions per state live here.
func _transition(to: State) -> void:
	if OS.is_debug_build():
		print_verbose("[board fsm] %s -> %s" % [State.keys()[state], State.keys()[to]])
	state = to
	match to:
		State.IDLE, State.ANIMATING, State.GAME_OVER, State.REPLAY, State.CAMERA_FLIPPING:
			_selected = -1
			_targets.clear()
			_pending_promotions.clear()
		State.PROMOTION_PICK:
			promotion_requested.emit(chess.side)
		State.ENGINE_THINKING:
			_selected = -1
			_targets.clear()
			engine_move_requested.emit()
	_refresh_highlights()
	state_changed.emit(to)


func _resting_state() -> State:
	if chess.outcome() != ChessPosition.Outcome.ONGOING:
		return State.GAME_OVER
	return State.ENGINE_THINKING if chess.side == engine_color else State.IDLE


func _try_select(sq: int) -> bool:
	if sq < 0 or chess.board[sq] == ChessPosition.EMPTY or ChessPosition.piece_color(chess.board[sq]) != chess.side:
		return false
	var moves: Array[ChessMove] = []
	for move: ChessMove in chess.legal_moves():
		if move.from_sq == sq:
			moves.append(move)
	if moves.is_empty():
		return false
	_selected = sq
	_targets = moves
	_transition(State.PIECE_SELECTED)
	return true


func _commit(move: ChessMove) -> void:
	var mover: MeshInstance3D = _pieces.get(move.from_sq)
	var victim: MeshInstance3D = _pieces.get(_captured_square(move, chess.side)) if move.is_capture() else null
	if not chess.play(move):
		_transition(State.IDLE)
		return
	_redo.clear() # a new move ends the redo line
	_last_move = move
	if not animate or mover == null:
		_on_move_finished()
		return
	_transition(State.ANIMATING)
	# shortcut: a promotion swaps the pawn for the new piece when it lands; no morph animation.
	var target: Vector3 = BoardGeometry.square_to_world(move.to_sq)
	var tween: Tween = create_tween()
	tween.tween_property(mover, "position:y", LIFT_HEIGHT, LIFT_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(mover, "position", target + Vector3(0, LIFT_HEIGHT, 0), SLIDE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if victim != null:
		tween.parallel().tween_property(victim, "scale", Vector3.ONE * 0.01, SLIDE_TIME).set_ease(Tween.EASE_IN)
	if (move.flags & ChessMove.CASTLE) != 0:
		var kingside: bool = move.to_sq % 8 == 6
		var rook: MeshInstance3D = _pieces.get(move.to_sq + 1 if kingside else move.to_sq - 2)
		if rook != null:
			tween.parallel().tween_property(rook, "position", BoardGeometry.square_to_world(move.to_sq - 1 if kingside else move.to_sq + 1), SLIDE_TIME) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(mover, "position:y", 0.0, LIFT_TIME).set_ease(Tween.EASE_IN)
	tween.finished.connect(_on_move_finished)


func _on_move_finished() -> void:
	_sync_pieces()
	position_changed.emit(chess)
	move_landed.emit(_last_move)
	_after_plies(1)


func _finish_rewind(plies: int, restored: PackedInt32Array = PackedInt32Array()) -> void:
	_sync_pieces()
	if animate:
		for sq: int in restored:
			var node: MeshInstance3D = _pieces.get(sq)
			if node != null:
				node.scale = Vector3.ONE * 0.01
				create_tween().tween_property(node, "scale", Vector3.ONE, SLIDE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	position_changed.emit(chess)
	_after_plies(plies)


## Where `move`'s victim stood; `mover` is the side that played it (en passant takes behind the target).
static func _captured_square(move: ChessMove, mover: int) -> int:
	if (move.flags & ChessMove.EN_PASSANT) == 0:
		return move.to_sq
	return move.to_sq - 8 if mover == ChessPosition.WHITE else move.to_sq + 8


## An odd number of plies hands the board to the other player: flip the view if enabled.
func _after_plies(plies: int) -> void:
	if flip_enabled and engine_color < 0 and plies % 2 == 1 and chess.outcome() == ChessPosition.Outcome.ONGOING:
		_transition(State.CAMERA_FLIPPING)
		flip_requested.emit()
	else:
		_transition(_resting_state())


func _history_tail() -> ChessMove:
	var history: Array[ChessMove] = chess.move_history()
	return null if history.is_empty() else history.back()


# --- Rendering ------------------------------------------------------------------

func _sync_pieces() -> void:
	for node: MeshInstance3D in _pieces.values():
		_pieces_root.remove_child(node)
		node.queue_free()
	_pieces.clear()
	for sq: int in 64:
		var piece: int = chess.board[sq]
		if piece == ChessPosition.EMPTY:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = PieceMeshes.get_mesh(ChessPosition.piece_type(piece))
		var color: int = ChessPosition.piece_color(piece)
		mi.material_override = _piece_materials[color]
		mi.position = BoardGeometry.square_to_world(sq)
		mi.rotation.y = PI if color == ChessPosition.BLACK else 0.0 # knights face the opponent
		_pieces_root.add_child(mi)
		_pieces[sq] = mi


func _refresh_highlights() -> void:
	if _highlights_root == null:
		return
	if state in [State.IDLE, State.PIECE_SELECTED, State.PROMOTION_PICK]:
		for sq: int in _pieces:
			var node: MeshInstance3D = _pieces[sq]
			var y: float = SELECT_LIFT if sq == _selected else 0.0
			if not is_equal_approx(node.position.y, y):
				if animate:
					create_tween().tween_property(node, "position:y", y, LIFT_TIME).set_ease(Tween.EASE_OUT)
				else:
					node.position.y = y
	var squares: PackedInt32Array = PackedInt32Array()
	var kinds: Array[String] = []
	if _selected >= 0:
		squares.append(_selected)
		kinds.append("selected")
	if highlights_enabled:
		if _last_move != null:
			squares.append_array([_last_move.from_sq, _last_move.to_sq])
			kinds.append_array(["last", "last"])
		if chess.in_check():
			squares.append(chess.king_square(chess.side))
			kinds.append("check")
		for move: ChessMove in _targets:
			if move.promotion != 0 and move.promotion != ChessPosition.QUEEN:
				continue # one marker per promotion square
			squares.append(move.to_sq)
			kinds.append("capture" if move.is_capture() else "target")
	while _highlight_pool.size() < squares.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_highlights_root.add_child(mi)
		_highlight_pool.append(mi)
	for i: int in _highlight_pool.size():
		var mi: MeshInstance3D = _highlight_pool[i]
		mi.visible = i < squares.size()
		if not mi.visible:
			continue
		var kind: String = kinds[i]
		var style: Array = _HIGHLIGHT_STYLE[kind]
		mi.mesh = _highlight_meshes[kind]
		mi.material_override = _highlight_materials[kind]
		mi.position = BoardGeometry.square_to_world(squares[i]) + Vector3(0, style[0] as float, 0)


func _build_materials() -> void:
	for color: int in [ChessPosition.WHITE, ChessPosition.BLACK]:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = WHITE_COLOR if color == ChessPosition.WHITE else BLACK_COLOR
		mat.roughness = 0.5 if color == ChessPosition.WHITE else 0.6
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_piece_materials[color] = mat
	var square: PlaneMesh = PlaneMesh.new()
	square.size = Vector2(0.96, 0.96)
	var dot: CylinderMesh = CylinderMesh.new()
	dot.top_radius = 0.13
	dot.bottom_radius = 0.13
	dot.height = 0.004
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.38
	ring.outer_radius = 0.46
	_highlight_meshes = {"last": square, "selected": square, "check": square, "target": dot, "capture": ring}
	for kind: String in _HIGHLIGHT_STYLE:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = (_HIGHLIGHT_STYLE[kind] as Array)[1]
		_highlight_materials[kind] = mat
