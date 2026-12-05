class_name LeagueStore
extends RefCounted
## Registered players and every game played, persisted as JSON in user://league.json.
## Ratings are never stored: standings() replays all finished games in order, so an undone
## result can never be counted twice.
##
## A game record is a Dictionary:
##   id: int, date: String, white: String, black: String  (a player name or an ENGINES name)
##   start_fen: String, moves: Array of UCI strings, result: "1-0" | "0-1" | "1/2-1/2" | "*"
##   reason: String (how it ended, empty while ongoing)

const PATH: String = "user://league.json"
const VERSION: int = 1
const START_ELO: float = 1200.0
const K_FACTOR: float = 32.0
const MAX_NAME: int = 20
## Engine name per StockfishEngine.Difficulty, with the fixed rating it plays at in the standings.
const ENGINES: Array[String] = ["Stockfish easy", "Stockfish medium", "Stockfish hard"]
const ENGINE_ELO: Array[float] = [800.0, 1400.0, 2000.0]

var players: Array[String] = []
var games: Array[Dictionary] = []


static func load_from(path: String = PATH) -> LeagueStore:
	var store: LeagueStore = LeagueStore.new()
	if not FileAccess.file_exists(path):
		return store
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("league file unreadable, starting empty: " + path)
		return store
	var data: Dictionary = json.data
	for name: Variant in data.get("players", []) as Array:
		if name is String and not (name as String).is_empty():
			store.players.append(name as String)
	for raw: Variant in data.get("games", []) as Array:
		var game: Dictionary = _sanitize(raw)
		if not game.is_empty():
			store.games.append(game)
	return store


func save(path: String = PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": VERSION, "players": players, "games": games}, "\t"))
	file.close()
	return true


## Registers `raw_name`. Returns an error message, or "" on success.
func add_player(raw_name: String) -> String:
	var name: String = raw_name.strip_edges()
	if name.is_empty():
		return "Type a name first."
	if name.length() > MAX_NAME:
		return "Names are at most %d characters." % MAX_NAME
	if name.to_lower().begins_with("stockfish"):
		return "That name is reserved for the engine."
	for existing: String in players:
		if existing.nocasecmp_to(name) == 0:
			return "%s is already registered." % existing
	players.append(name)
	return ""


## Starts a record for a new game and returns it (the caller updates its moves as play goes on).
func new_game(white: String, black: String, start_fen: String = ChessPosition.START_FEN) -> Dictionary:
	var next_id: int = 1
	for game: Dictionary in games:
		next_id = maxi(next_id, (game["id"] as int) + 1)
	var game: Dictionary = {
		"id": next_id, "date": Time.get_datetime_string_from_system(false, true),
		"white": white, "black": black, "start_fen": start_fen, "moves": [], "result": "*", "reason": "",
	}
	games.append(game)
	return game


func find_game(id: int) -> Dictionary:
	for game: Dictionary in games:
		if game["id"] == id:
			return game
	return {}


func remove_game(id: int) -> void:
	games = games.filter(func(g: Dictionary) -> bool: return g["id"] != id)


## Copies the moves and result of `pos` into `game`.
static func record_position(game: Dictionary, pos: ChessPosition, reason: String) -> void:
	var moves: Array[String] = []
	for move: ChessMove in pos.move_history():
		moves.append(move.to_uci())
	game["moves"] = moves
	game["result"] = pos.result()
	game["reason"] = reason if pos.result() != "*" else ""


## Rebuilds the position of a record, or null if its moves do not replay.
static func to_position(game: Dictionary) -> ChessPosition:
	var pos: ChessPosition = ChessPosition.new()
	if not pos.load_fen(game["start_fen"] as String):
		return null
	for uci: Variant in game["moves"] as Array:
		var move: ChessMove = ChessNotation.uci_to_move(pos, uci as String)
		if move == null:
			return null
		pos.make_move(move)
	return pos


## Games still in progress, newest first.
func unfinished() -> Array[Dictionary]:
	var out: Array[Dictionary] = games.filter(func(g: Dictionary) -> bool: return g["result"] == "*")
	out.reverse()
	return out


## Finished games, newest first.
func finished() -> Array[Dictionary]:
	var out: Array[Dictionary] = games.filter(func(g: Dictionary) -> bool: return g["result"] != "*")
	out.reverse()
	return out


## One row per registered player, best rating first:
## {name, elo (rounded int), played, wins, draws, losses}.
func standings() -> Array[Dictionary]:
	var rows: Dictionary[String, Dictionary] = {}
	for name: String in players:
		rows[name] = {"name": name, "elo": START_ELO, "played": 0, "wins": 0, "draws": 0, "losses": 0}
	for game: Dictionary in games:
		var score: float = {"1-0": 1.0, "0-1": 0.0, "1/2-1/2": 0.5}.get(game["result"], -1.0)
		if score < 0.0:
			continue
		var white: String = game["white"]
		var black: String = game["black"]
		var white_elo: float = _rating(rows, white)
		var black_elo: float = _rating(rows, black)
		_score(rows, white, score, black_elo)
		_score(rows, black, 1.0 - score, white_elo)
	var out: Array[Dictionary] = []
	for row: Dictionary in rows.values():
		row["elo"] = roundi(row["elo"] as float)
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["elo"] > b["elo"] or (a["elo"] == b["elo"] and (a["name"] as String) < (b["name"] as String)))
	return out


## Expected score of a player rated `a` against one rated `b`.
static func expected(a: float, b: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (b - a) / 400.0))


## StockfishEngine.Difficulty for an engine name, or -1 for a player.
static func engine_level(name: String) -> int:
	return ENGINES.find(name)


static func _rating(rows: Dictionary[String, Dictionary], name: String) -> float:
	if rows.has(name):
		return rows[name]["elo"]
	var level: int = engine_level(name)
	return ENGINE_ELO[level] if level >= 0 else START_ELO


static func _score(rows: Dictionary[String, Dictionary], name: String, score: float, opponent_elo: float) -> void:
	if not rows.has(name):
		return # engines and unregistered names keep their rating
	var row: Dictionary = rows[name]
	row["elo"] = (row["elo"] as float) + K_FACTOR * (score - expected(row["elo"] as float, opponent_elo))
	row["played"] = (row["played"] as int) + 1
	var key: String = "wins" if score == 1.0 else ("losses" if score == 0.0 else "draws")
	row[key] = (row[key] as int) + 1


## A well-formed copy of a loaded record, or {} if it is unusable.
static func _sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var g: Dictionary = raw
	for key: String in ["date", "white", "black", "start_fen", "result"]:
		if not g.get(key) is String:
			return {}
	if not g.get("moves") is Array or not (g.get("id") is float or g.get("id") is int):
		return {}
	var moves: Array[String] = []
	for uci: Variant in g["moves"] as Array:
		moves.append(str(uci))
	return {
		"id": int(g["id"]), "date": g["date"], "white": g["white"], "black": g["black"],
		"start_fen": g["start_fen"], "moves": moves, "result": g["result"], "reason": str(g.get("reason", "")),
	}
