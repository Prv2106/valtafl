class_name ChessPosition
extends RefCounted
## Headless chess position: board state, FEN, legal move generation,
## make/unmake history and game-end rules. Squares: a1 = 0 ... h8 = 63.

const START_FEN: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

const EMPTY: int = 0
const PAWN: int = 1
const KNIGHT: int = 2
const BISHOP: int = 3
const ROOK: int = 4
const QUEEN: int = 5
const KING: int = 6
const WHITE: int = 0
const BLACK: int = 8
const TYPE_MASK: int = 7

const CASTLE_WK: int = 1
const CASTLE_WQ: int = 2
const CASTLE_BK: int = 4
const CASTLE_BQ: int = 8

## 50-move rule and threefold repetition end the game automatically:
## in pass-and-play nobody is there to "claim" a draw.
enum Outcome { ONGOING, CHECKMATE, STALEMATE, INSUFFICIENT_MATERIAL, FIFTY_MOVE, THREEFOLD }

const _PIECE_CHARS: String = ".pnbrqk"
# Orthogonal directions first (0..3), then diagonals (4..7).
const _DIRS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]
const _KNIGHT_JUMPS: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2),
	Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2),
]
const _PROMOTIONS: Array[int] = [QUEEN, ROOK, BISHOP, KNIGHT]

static var _knight_targets: Array[PackedInt32Array] = []
static var _king_targets: Array[PackedInt32Array] = []
static var _rays: Array[PackedInt32Array] = [] # index: dir * 64 + sq

var board: PackedInt32Array = PackedInt32Array()
var side: int = WHITE
var castling: int = 0
var ep_square: int = -1
var halfmove: int = 0
var fullmove: int = 1
var start_fen: String = START_FEN

var _king_sq: PackedInt32Array = PackedInt32Array([4, 60])
var _history: Array[Dictionary] = []


func _init() -> void:
	_build_tables()
	load_fen(START_FEN)


static func piece_type(piece: int) -> int:
	return piece & TYPE_MASK


static func piece_color(piece: int) -> int:
	return piece & BLACK


# --- FEN -------------------------------------------------------------------

## Loads `fen` and clears the history. Returns false (position unchanged) if invalid.
func load_fen(fen: String) -> bool:
	var parts: PackedStringArray = fen.strip_edges().split(" ", false)
	if parts.size() < 4:
		return false
	var rows: PackedStringArray = parts[0].split("/")
	if rows.size() != 8:
		return false
	var new_board: PackedInt32Array = PackedInt32Array()
	new_board.resize(64)
	new_board.fill(EMPTY)
	var kings: PackedInt32Array = PackedInt32Array([-1, -1])
	for i: int in 8:
		var rank: int = 7 - i
		var file: int = 0
		for ch: String in rows[i]:
			if ch >= "1" and ch <= "8":
				file += ch.to_int()
			else:
				var type: int = _PIECE_CHARS.find(ch.to_lower())
				if type <= 0 or file > 7:
					return false
				if type == PAWN and (rank == 0 or rank == 7):
					return false
				var color: int = WHITE if ch == ch.to_upper() else BLACK
				var sq: int = rank * 8 + file
				new_board[sq] = type | color
				if type == KING:
					if kings[color >> 3] != -1:
						return false
					kings[color >> 3] = sq
				file += 1
			if file > 8:
				return false
		if file != 8:
			return false
	if kings[0] == -1 or kings[1] == -1:
		return false

	var new_side: int
	match parts[1]:
		"w":
			new_side = WHITE
		"b":
			new_side = BLACK
		_:
			return false

	var new_castling: int = 0
	if parts[2] != "-":
		for ch: String in parts[2]:
			var bit: int = "KQkq".find(ch)
			if bit < 0:
				return false
			new_castling |= 1 << bit

	var new_ep: int = -1
	if parts[3] != "-":
		new_ep = ChessMove.parse_square(parts[3])
		if new_ep < 0 or (new_ep >> 3) != (5 if new_side == WHITE else 2):
			return false
		# Ignore an ep square with no double-pushed pawn in front of it.
		var pushed: int = new_ep - 8 if new_side == WHITE else new_ep + 8
		if new_board[pushed] != (PAWN | (new_side ^ BLACK)):
			new_ep = -1

	var new_halfmove: int = 0
	var new_fullmove: int = 1
	if parts.size() > 4:
		if not parts[4].is_valid_int():
			return false
		new_halfmove = maxi(0, parts[4].to_int())
	if parts.size() > 5:
		if not parts[5].is_valid_int():
			return false
		new_fullmove = maxi(1, parts[5].to_int())

	board = new_board
	side = new_side
	ep_square = new_ep
	halfmove = new_halfmove
	fullmove = new_fullmove
	_king_sq = kings
	castling = new_castling & _castling_possible()
	_history.clear()
	start_fen = to_fen()
	return true


func to_fen() -> String:
	var rows: PackedStringArray = PackedStringArray()
	for rank: int in range(7, -1, -1):
		var row: String = ""
		var empty: int = 0
		for file: int in 8:
			var piece: int = board[rank * 8 + file]
			if piece == EMPTY:
				empty += 1
				continue
			if empty > 0:
				row += str(empty)
				empty = 0
			var ch: String = _PIECE_CHARS[piece & TYPE_MASK]
			row += ch if (piece & BLACK) != 0 else ch.to_upper()
		if empty > 0:
			row += str(empty)
		rows.append(row)
	var rights: String = ""
	for bit: int in 4:
		if (castling & (1 << bit)) != 0:
			rights += "KQkq"[bit]
	return "%s %s %s %s %d %d" % [
		"/".join(rows),
		"w" if side == WHITE else "b",
		rights if rights != "" else "-",
		ChessMove.square_name(ep_square) if ep_square >= 0 else "-",
		halfmove,
		fullmove,
	]


# --- Attacks and move generation ------------------------------------------

func is_square_attacked(sq: int, by: int) -> bool:
	var file: int = sq & 7
	if by == WHITE:
		if file > 0 and sq >= 9 and board[sq - 9] == PAWN:
			return true
		if file < 7 and sq >= 7 and board[sq - 7] == PAWN:
			return true
	else:
		var black_pawn: int = PAWN | BLACK
		if file > 0 and sq + 7 < 64 and board[sq + 7] == black_pawn:
			return true
		if file < 7 and sq + 9 < 64 and board[sq + 9] == black_pawn:
			return true
	var knight: int = KNIGHT | by
	for t: int in _knight_targets[sq]:
		if board[t] == knight:
			return true
	var king: int = KING | by
	for t: int in _king_targets[sq]:
		if board[t] == king:
			return true
	var queen: int = QUEEN | by
	for d: int in 8:
		var slider: int = (ROOK if d < 4 else BISHOP) | by
		for t: int in _rays[d * 64 + sq]:
			var piece: int = board[t]
			if piece == EMPTY:
				continue
			if piece == queen or piece == slider:
				return true
			break
	return false


func king_square(color: int) -> int:
	return _king_sq[color >> 3]


func in_check() -> bool:
	return is_square_attacked(_king_sq[side >> 3], side ^ BLACK)


func legal_moves() -> Array[ChessMove]:
	var result: Array[ChessMove] = []
	var us: int = side
	for move: ChessMove in _pseudo_moves():
		make_move(move)
		if not is_square_attacked(_king_sq[us >> 3], side):
			result.append(move)
		unmake_move()
	return result


## Plays `move` only if it is legal. Returns false (nothing changes) otherwise.
func play(move: ChessMove) -> bool:
	for legal: ChessMove in legal_moves():
		if legal.equals(move):
			make_move(legal)
			return true
	return false


## Applies a move without checking legality. Use play() for untrusted input.
func make_move(move: ChessMove) -> void:
	var piece: int = board[move.from_sq]
	var captured: int = board[move.to_sq]
	if (move.flags & ChessMove.EN_PASSANT) != 0:
		var cap_sq: int = move.to_sq - 8 if side == WHITE else move.to_sq + 8
		captured = board[cap_sq]
		board[cap_sq] = EMPTY
	_history.append({
		"move": move,
		"captured": captured,
		"castling": castling,
		"ep": ep_square,
		"halfmove": halfmove,
		"fullmove": fullmove,
	})
	board[move.to_sq] = piece if move.promotion == 0 else (move.promotion | side)
	board[move.from_sq] = EMPTY
	if (move.flags & ChessMove.CASTLE) != 0:
		var rook: Vector2i = _castle_rook(move.to_sq)
		board[rook.y] = board[rook.x]
		board[rook.x] = EMPTY
	if (piece & TYPE_MASK) == KING:
		_king_sq[side >> 3] = move.to_sq
	castling &= ~(_rights_lost(move.from_sq) | _rights_lost(move.to_sq))
	ep_square = (move.from_sq + move.to_sq) >> 1 if (move.flags & ChessMove.DOUBLE_PUSH) != 0 else -1
	halfmove = 0 if (piece & TYPE_MASK) == PAWN or captured != EMPTY else halfmove + 1
	if side == BLACK:
		fullmove += 1
	side ^= BLACK


## Takes back the last move. Returns it, or null if there is nothing to undo.
func unmake_move() -> ChessMove:
	if _history.is_empty():
		return null
	var record: Dictionary = _history.pop_back()
	var move: ChessMove = record["move"]
	var captured: int = record["captured"]
	side ^= BLACK
	var piece: int = board[move.to_sq] if move.promotion == 0 else (PAWN | side)
	board[move.from_sq] = piece
	board[move.to_sq] = EMPTY
	if (move.flags & ChessMove.EN_PASSANT) != 0:
		board[move.to_sq - 8 if side == WHITE else move.to_sq + 8] = captured
	else:
		board[move.to_sq] = captured
	if (move.flags & ChessMove.CASTLE) != 0:
		var rook: Vector2i = _castle_rook(move.to_sq)
		board[rook.x] = board[rook.y]
		board[rook.y] = EMPTY
	if (piece & TYPE_MASK) == KING:
		_king_sq[side >> 3] = move.from_sq
	castling = record["castling"]
	ep_square = record["ep"]
	halfmove = record["halfmove"]
	fullmove = record["fullmove"]
	return move


func can_undo() -> bool:
	return not _history.is_empty()


func move_history() -> Array[ChessMove]:
	var moves: Array[ChessMove] = []
	for record: Dictionary in _history:
		moves.append(record["move"] as ChessMove)
	return moves


func perft(depth: int) -> int:
	if depth <= 0:
		return 1
	var moves: Array[ChessMove] = legal_moves()
	if depth == 1:
		return moves.size()
	var nodes: int = 0
	for move: ChessMove in moves:
		make_move(move)
		nodes += perft(depth - 1)
		unmake_move()
	return nodes


# --- Game end ---------------------------------------------------------------

func outcome() -> Outcome:
	if legal_moves().is_empty():
		return Outcome.CHECKMATE if in_check() else Outcome.STALEMATE
	if is_insufficient_material():
		return Outcome.INSUFFICIENT_MATERIAL
	if halfmove >= 100:
		return Outcome.FIFTY_MOVE
	if is_threefold_repetition():
		return Outcome.THREEFOLD
	return Outcome.ONGOING


## PGN result token: "1-0", "0-1", "1/2-1/2" or "*".
func result() -> String:
	match outcome():
		Outcome.ONGOING:
			return "*"
		Outcome.CHECKMATE:
			return "0-1" if side == WHITE else "1-0"
	return "1/2-1/2"


func is_insufficient_material() -> bool:
	var minors: int = 0
	var knights: int = 0
	var bishop_colors: int = 0 # bit 0: dark squares, bit 1: light squares
	for sq: int in 64:
		match board[sq] & TYPE_MASK:
			PAWN, ROOK, QUEEN:
				return false
			KNIGHT:
				knights += 1
				minors += 1
			BISHOP:
				minors += 1
				bishop_colors |= 1 << (((sq >> 3) + (sq & 7)) & 1)
	if minors <= 1:
		return true
	return knights == 0 and bishop_colors != 3


## Same placement, side to move, castling rights and legal en passant.
func repetition_key() -> String:
	var ep: int = -1
	if ep_square >= 0:
		for move: ChessMove in legal_moves():
			if (move.flags & ChessMove.EN_PASSANT) != 0:
				ep = ep_square
				break
	return "%s %d %d %d" % [to_fen().get_slice(" ", 0), side, castling, ep]


func is_threefold_repetition() -> bool:
	# Only plies since the last pawn move or capture can repeat; walk back through them.
	var plies: int = mini(halfmove, _history.size())
	var target: String = repetition_key()
	var count: int = 1
	var undone: Array[ChessMove] = []
	for i: int in plies:
		undone.append(unmake_move())
		if i % 2 == 1 and repetition_key() == target:
			count += 1
	for j: int in range(undone.size() - 1, -1, -1):
		make_move(undone[j])
	return count >= 3


# --- Internals --------------------------------------------------------------

func _pseudo_moves() -> Array[ChessMove]:
	var moves: Array[ChessMove] = []
	for sq: int in 64:
		var piece: int = board[sq]
		if piece == EMPTY or (piece & BLACK) != side:
			continue
		match piece & TYPE_MASK:
			PAWN:
				_pawn_moves(sq, moves)
			KNIGHT:
				_jump_moves(sq, _knight_targets[sq], moves)
			BISHOP:
				_slide_moves(sq, 4, 8, moves)
			ROOK:
				_slide_moves(sq, 0, 4, moves)
			QUEEN:
				_slide_moves(sq, 0, 8, moves)
			KING:
				_jump_moves(sq, _king_targets[sq], moves)
				_castle_moves(moves)
	return moves


func _pawn_moves(sq: int, moves: Array[ChessMove]) -> void:
	var dir: int = 8 if side == WHITE else -8
	var start_rank: int = 1 if side == WHITE else 6
	var one: int = sq + dir
	if board[one] == EMPTY:
		_add_pawn_move(sq, one, ChessMove.QUIET, moves)
		if (sq >> 3) == start_rank and board[one + dir] == EMPTY:
			moves.append(ChessMove.new(sq, one + dir, 0, ChessMove.DOUBLE_PUSH))
	var file: int = sq & 7
	for df: int in [-1, 1]:
		if file + df < 0 or file + df > 7:
			continue
		var target_sq: int = one + df
		var target: int = board[target_sq]
		if target != EMPTY and (target & BLACK) != side:
			_add_pawn_move(sq, target_sq, ChessMove.CAPTURE, moves)
		elif target_sq == ep_square:
			moves.append(ChessMove.new(sq, target_sq, 0, ChessMove.CAPTURE | ChessMove.EN_PASSANT))


func _add_pawn_move(from: int, to: int, move_flags: int, moves: Array[ChessMove]) -> void:
	if (to >> 3) == 0 or (to >> 3) == 7:
		for promo: int in _PROMOTIONS:
			moves.append(ChessMove.new(from, to, promo, move_flags))
	else:
		moves.append(ChessMove.new(from, to, 0, move_flags))


func _jump_moves(sq: int, targets: PackedInt32Array, moves: Array[ChessMove]) -> void:
	for t: int in targets:
		var target: int = board[t]
		if target == EMPTY:
			moves.append(ChessMove.new(sq, t))
		elif (target & BLACK) != side:
			moves.append(ChessMove.new(sq, t, 0, ChessMove.CAPTURE))


func _slide_moves(sq: int, first_dir: int, end_dir: int, moves: Array[ChessMove]) -> void:
	for d: int in range(first_dir, end_dir):
		for t: int in _rays[d * 64 + sq]:
			var target: int = board[t]
			if target == EMPTY:
				moves.append(ChessMove.new(sq, t))
				continue
			if (target & BLACK) != side:
				moves.append(ChessMove.new(sq, t, 0, ChessMove.CAPTURE))
			break


# Rights are kept consistent with piece placement, so only emptiness and attacks
# need checking here; the landing square is checked by legal_moves().
func _castle_moves(moves: Array[ChessMove]) -> void:
	var them: int = side ^ BLACK
	var king: int = 4 if side == WHITE else 60
	var short_right: int = CASTLE_WK if side == WHITE else CASTLE_BK
	var long_right: int = CASTLE_WQ if side == WHITE else CASTLE_BQ
	if (castling & (short_right | long_right)) == 0 or is_square_attacked(king, them):
		return
	if (castling & short_right) != 0 and board[king + 1] == EMPTY and board[king + 2] == EMPTY \
			and not is_square_attacked(king + 1, them):
		moves.append(ChessMove.new(king, king + 2, 0, ChessMove.CASTLE))
	if (castling & long_right) != 0 and board[king - 1] == EMPTY and board[king - 2] == EMPTY \
			and board[king - 3] == EMPTY and not is_square_attacked(king - 1, them):
		moves.append(ChessMove.new(king, king - 2, 0, ChessMove.CASTLE))


## Rook (from, to) for a castling move landing the king on `king_to`.
static func _castle_rook(king_to: int) -> Vector2i:
	match king_to:
		6:
			return Vector2i(7, 5)
		2:
			return Vector2i(0, 3)
		62:
			return Vector2i(63, 61)
	return Vector2i(56, 59)


static func _rights_lost(sq: int) -> int:
	match sq:
		0:
			return CASTLE_WQ
		7:
			return CASTLE_WK
		4:
			return CASTLE_WK | CASTLE_WQ
		56:
			return CASTLE_BQ
		63:
			return CASTLE_BK
		60:
			return CASTLE_BK | CASTLE_BQ
	return 0


## Castling rights that piece placement still allows (king and rook at home).
func _castling_possible() -> int:
	var rights: int = 0
	if board[4] == KING:
		if board[7] == ROOK:
			rights |= CASTLE_WK
		if board[0] == ROOK:
			rights |= CASTLE_WQ
	if board[60] == (KING | BLACK):
		if board[63] == (ROOK | BLACK):
			rights |= CASTLE_BK
		if board[56] == (ROOK | BLACK):
			rights |= CASTLE_BQ
	return rights


static func _build_tables() -> void:
	if not _rays.is_empty():
		return
	_rays.resize(8 * 64)
	for sq: int in 64:
		var origin: Vector2i = Vector2i(sq & 7, sq >> 3)
		_knight_targets.append(_offsets_on_board(origin, _KNIGHT_JUMPS))
		_king_targets.append(_offsets_on_board(origin, _DIRS))
		for d: int in 8:
			var ray: PackedInt32Array = PackedInt32Array()
			var p: Vector2i = origin + _DIRS[d]
			while _on_board(p):
				ray.append(p.y * 8 + p.x)
				p += _DIRS[d]
			_rays[d * 64 + sq] = ray


static func _offsets_on_board(origin: Vector2i, offsets: Array[Vector2i]) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for offset: Vector2i in offsets:
		var p: Vector2i = origin + offset
		if _on_board(p):
			result.append(p.y * 8 + p.x)
	return result


static func _on_board(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < 8 and p.y >= 0 and p.y < 8
