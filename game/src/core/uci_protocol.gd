class_name UciProtocol
extends RefCounted
## Text side of the UCI protocol: builds commands and parses engine replies. No processes here.


## "position fen <start> moves ..." for the game so far, so the engine sees repetitions.
static func position_command(pos: ChessPosition) -> String:
	var cmd: String = "position fen " + pos.start_fen
	var history: Array[ChessMove] = pos.move_history()
	if not history.is_empty():
		var moves: PackedStringArray = PackedStringArray()
		for move: ChessMove in history:
			moves.append(move.to_uci())
		cmd += " moves " + " ".join(moves)
	return cmd


## The move in a "bestmove e2e4 ponder e7e5" line; "" for any other line or "(none)".
static func parse_bestmove(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.size() < 2 or parts[0] != "bestmove" or parts[1] == "(none)":
		return ""
	return parts[1]
