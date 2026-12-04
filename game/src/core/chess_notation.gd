class_name ChessNotation
extends RefCounted
## SAN, UCI, PGN and JSON-replay conversion. Stateless helpers.

const _SAN_PIECES: String = ".PNBRQK"
const _RESULTS: Array[String] = ["1-0", "0-1", "1/2-1/2", "*"]
const JSON_VERSION: int = 1


## SAN for `move` in `pos` (the position before the move). `move` must be legal.
static func move_to_san(pos: ChessPosition, move: ChessMove) -> String:
	var san: String
	if (move.flags & ChessMove.CASTLE) != 0:
		san = "O-O" if (move.to_sq & 7) == 6 else "O-O-O"
	else:
		var piece: int = pos.board[move.from_sq] & ChessPosition.TYPE_MASK
		var dest: String = ChessMove.square_name(move.to_sq)
		if piece == ChessPosition.PAWN:
			san = (ChessMove.square_name(move.from_sq)[0] + "x" + dest) if move.is_capture() else dest
			if move.promotion != 0:
				san += "=" + _SAN_PIECES[move.promotion]
		else:
			san = _SAN_PIECES[piece] + _disambiguation(pos, move, piece) \
					+ ("x" if move.is_capture() else "") + dest
	pos.make_move(move)
	if pos.in_check():
		san += "#" if pos.legal_moves().is_empty() else "+"
	pos.unmake_move()
	return san


## The legal move in `pos` written as `san`, or null. Accepts 0-0 and annotations (+ # ! ?).
static func san_to_move(pos: ChessPosition, san: String) -> ChessMove:
	var clean: String = san.strip_edges().replace("0-0-0", "O-O-O").replace("0-0", "O-O")
	clean = clean.rstrip("+#!?")
	for move: ChessMove in pos.legal_moves():
		if move_to_san(pos, move).rstrip("+#") == clean:
			return move
	return null


## The legal move in `pos` written as UCI (e.g. "e7e8q"), or null.
static func uci_to_move(pos: ChessPosition, uci: String) -> ChessMove:
	for move: ChessMove in pos.legal_moves():
		if move.to_uci() == uci:
			return move
	return null


## PGN of the game `pos` has played since its start FEN. `tags` override the defaults.
static func to_pgn(pos: ChessPosition, tags: Dictionary = {}) -> String:
	var result: String = pos.result()
	var header: Dictionary = {
		"Event": "Valtafl game",
		"Site": "Valtafl",
		"Date": Time.get_date_string_from_system().replace("-", "."),
		"Round": "-",
		"White": "White",
		"Black": "Black",
		"Result": result,
	}
	header.merge(tags, true)
	if pos.start_fen != ChessPosition.START_FEN:
		header["SetUp"] = "1"
		header["FEN"] = pos.start_fen
	var lines: PackedStringArray = PackedStringArray()
	for key: String in header:
		var value: String = str(header[key]).replace("\\", "\\\\").replace("\"", "\\\"")
		lines.append("[%s \"%s\"]" % [key, value])

	var replay: ChessPosition = ChessPosition.new()
	replay.load_fen(pos.start_fen)
	var tokens: PackedStringArray = PackedStringArray()
	for move: ChessMove in pos.move_history():
		if replay.side == ChessPosition.WHITE:
			tokens.append("%d." % replay.fullmove)
		elif tokens.is_empty():
			tokens.append("%d..." % replay.fullmove)
		tokens.append(move_to_san(replay, move))
		replay.make_move(move)
	tokens.append(result)

	var movetext: PackedStringArray = PackedStringArray()
	var line: String = ""
	for token: String in tokens:
		if line != "" and line.length() + 1 + token.length() > 80:
			movetext.append(line)
			line = ""
		line = token if line == "" else line + " " + token
	movetext.append(line)
	return "\n".join(lines) + "\n\n" + "\n".join(movetext) + "\n"


## Parses the first game of a PGN. Returns the position after its moves, or null.
## Comments, variations and NAGs are skipped.
# shortcut: tags other than FEN are dropped; return them too when a UI needs player names.
static func from_pgn(text: String) -> ChessPosition:
	var tag_re: RegEx = RegEx.create_from_string("\\[(\\w+)\\s+\"((?:[^\"\\\\]|\\\\.)*)\"\\]")
	var tags: Dictionary = {}
	for m: RegExMatch in tag_re.search_all(text):
		tags[m.get_string(1)] = m.get_string(2).replace("\\\"", "\"").replace("\\\\", "\\")
	var body: String = tag_re.sub(text, " ", true)
	body = RegEx.create_from_string("\\{[^}]*\\}|;[^\\n]*|\\$\\d+").sub(body, " ", true)
	body = _strip_variations(body)

	var pos: ChessPosition = ChessPosition.new()
	if tags.has("FEN") and not pos.load_fen(str(tags["FEN"])):
		return null
	var number_re: RegEx = RegEx.create_from_string("^\\d+\\.+")
	for raw: String in body.split(" ", false):
		var token: String = number_re.sub(raw.strip_edges(), "")
		if token == "" or token in _RESULTS:
			continue
		var move: ChessMove = san_to_move(pos, token)
		if move == null:
			return null
		pos.make_move(move)
	return pos


static func to_json(pos: ChessPosition) -> String:
	var moves: Array[String] = []
	for move: ChessMove in pos.move_history():
		moves.append(move.to_uci())
	return JSON.stringify({
		"version": JSON_VERSION,
		"start_fen": pos.start_fen,
		"moves": moves,
		"result": pos.result(),
	}, "  ")


## Rebuilds a game from a JSON replay. Returns null if malformed or a move is illegal.
static func from_json(text: String) -> ChessPosition:
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return null
	var data: Variant = parser.data
	if not data is Dictionary:
		return null
	var dict: Dictionary = data
	if int(dict.get("version", 0)) != JSON_VERSION:
		return null
	var pos: ChessPosition = ChessPosition.new()
	if not pos.load_fen(str(dict.get("start_fen", ChessPosition.START_FEN))):
		return null
	var moves: Variant = dict.get("moves", [])
	if not moves is Array:
		return null
	for uci: Variant in moves as Array:
		if not uci is String:
			return null
		var move: ChessMove = uci_to_move(pos, uci as String)
		if move == null:
			return null
		pos.make_move(move)
	return pos


static func _disambiguation(pos: ChessPosition, move: ChessMove, piece: int) -> String:
	var ambiguous: bool = false
	var same_file: bool = false
	var same_rank: bool = false
	for other: ChessMove in pos.legal_moves():
		if other.to_sq != move.to_sq or other.from_sq == move.from_sq:
			continue
		if (pos.board[other.from_sq] & ChessPosition.TYPE_MASK) != piece:
			continue
		ambiguous = true
		same_file = same_file or (other.from_sq & 7) == (move.from_sq & 7)
		same_rank = same_rank or (other.from_sq >> 3) == (move.from_sq >> 3)
	if not ambiguous:
		return ""
	var from_name: String = ChessMove.square_name(move.from_sq)
	if not same_file:
		return from_name[0]
	if not same_rank:
		return from_name[1]
	return from_name


static func _strip_variations(text: String) -> String:
	var out: String = ""
	var depth: int = 0
	for ch: String in text:
		if ch == "(":
			depth += 1
		elif ch == ")":
			depth = maxi(0, depth - 1)
		elif depth == 0:
			out += ch
	return out.replace("\n", " ").replace("\r", " ").replace("\t", " ")
