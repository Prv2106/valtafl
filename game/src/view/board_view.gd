class_name BoardView
extends Node3D
## Renders a ChessPosition and turns clicks into move requests through an explicit FSM.
## Legality is always decided by core: the view only offers moves from legal_moves().

signal position_changed(chess: ChessPosition)
signal promotion_requested(color: int)
signal state_changed(new_state: State)
signal highlights_toggled(enabled: bool)

enum State { IDLE, PIECE_SELECTED, PROMOTION_PICK, ANIMATING, ENGINE_THINKING, CAMERA_FLIPPING, GAME_OVER }

const LIFT_HEIGHT: float = 0.35
const LIFT_TIME: float = 0.09
const SLIDE_TIME: float = 0.3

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
		if key.keycode == KEY_H:
			toggle_highlights()
		elif key.keycode == KEY_ESCAPE and state == State.PIECE_SELECTED:
			_transition(State.IDLE)


## Loads a position and resets the selection. Returns false if the FEN is invalid.
func load_fen(fen: String) -> bool:
	if not chess.load_fen(fen):
		return false
	_last_move = null
	if is_inside_tree():
		_sync_pieces()
		_transition(_resting_state())
	position_changed.emit(chess)
	return true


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
	highlights_enabled = not highlights_enabled
	_refresh_highlights()
	highlights_toggled.emit(highlights_enabled)


# --- FSM ----------------------------------------------------------------------

## The only place state changes. Entry actions per state live here.
func _transition(to: State) -> void:
	if OS.is_debug_build():
		print_verbose("[board fsm] %s -> %s" % [State.keys()[state], State.keys()[to]])
	state = to
	match to:
		State.IDLE, State.ANIMATING, State.GAME_OVER:
			_selected = -1
			_targets.clear()
			_pending_promotions.clear()
		State.PROMOTION_PICK:
			promotion_requested.emit(chess.side)
	_refresh_highlights()
	state_changed.emit(to)


func _resting_state() -> State:
	return State.IDLE if chess.outcome() == ChessPosition.Outcome.ONGOING else State.GAME_OVER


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
	var captured_sq: int = move.to_sq
	if (move.flags & ChessMove.EN_PASSANT) != 0:
		captured_sq = move.to_sq - 8 if chess.side == ChessPosition.WHITE else move.to_sq + 8
	var victim: MeshInstance3D = _pieces.get(captured_sq) if move.is_capture() else null
	if not chess.play(move):
		_transition(State.IDLE)
		return
	_last_move = move
	if not animate or mover == null:
		_on_move_finished()
		return
	_transition(State.ANIMATING)
	# shortcut: the castling rook and promotion swap snap into place at the end; animate them in the polish slice.
	var target: Vector3 = BoardGeometry.square_to_world(move.to_sq)
	var tween: Tween = create_tween()
	tween.tween_property(mover, "position:y", LIFT_HEIGHT, LIFT_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(mover, "position", target + Vector3(0, LIFT_HEIGHT, 0), SLIDE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if victim != null:
		tween.parallel().tween_property(victim, "scale", Vector3.ONE * 0.01, SLIDE_TIME).set_ease(Tween.EASE_IN)
	tween.tween_property(mover, "position:y", 0.0, LIFT_TIME).set_ease(Tween.EASE_IN)
	tween.finished.connect(_on_move_finished)


func _on_move_finished() -> void:
	_sync_pieces()
	position_changed.emit(chess)
	_transition(_resting_state())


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
