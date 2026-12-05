class_name StockfishEngine
extends Node
## Runs the Stockfish binary as a child process and talks UCI over its pipes.
## A reader thread blocks on stdout; replies reach the main thread through call_deferred.

signal best_move(request_id: int, uci: String) ## only for the latest request

enum Difficulty { EASY, MEDIUM, HARD }

## Difficulty -> [Skill Level 0..20, move time in ms].
const PRESETS: Dictionary[Difficulty, Array] = {
	Difficulty.EASY: [2, 150],
	Difficulty.MEDIUM: [8, 400],
	Difficulty.HARD: [20, 1000],
}

var _pipe: FileAccess
var _pid: int = -1
var _thread: Thread
var _latest_id: int = 0
var _in_flight: Array[int] = [] ## ids of sent "go" commands, oldest first; one bestmove each


## The bundled binary for this OS: next to the executable in exports, under ../bin/<os>/ in the editor.
static func default_path() -> String:
	var os_dir: String = {"macOS": "macos", "Windows": "windows"}.get(OS.get_name(), "linux")
	var exe: String = "stockfish.exe" if os_dir == "windows" else "stockfish"
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("../bin").path_join(os_dir).path_join(exe).simplify_path()
	# shortcut: export layout is settled in Slice 5; for now expect the binary beside the executable.
	return OS.get_executable_path().get_base_dir().path_join(exe)


## Starts the engine. Returns false (and stays stopped) if the binary is missing or will not run.
func start(path: String = default_path()) -> bool:
	if is_running():
		return true
	if not FileAccess.file_exists(path):
		return false
	var info: Dictionary = OS.execute_with_pipe(path, PackedStringArray())
	if info.is_empty():
		return false
	_pipe = info["stdio"]
	_pid = info["pid"]
	_thread = Thread.new()
	_thread.start(_read_loop)
	_send("uci")
	_send("isready")
	return true


func is_running() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


## Asks for a move in `pos`. Any earlier search is stopped and its answer dropped.
func request_move(pos: ChessPosition, difficulty: Difficulty) -> int:
	if not is_running():
		return -1
	if not _in_flight.is_empty():
		_send("stop")
	var preset: Array = PRESETS[difficulty]
	_latest_id += 1
	_in_flight.append(_latest_id)
	_send("setoption name Skill Level value %d" % (preset[0] as int))
	_send(UciProtocol.position_command(pos))
	_send("go movetime %d" % (preset[1] as int))
	return _latest_id


## Drops the answer of any search in progress (new game, rewind, replay...).
func cancel() -> void:
	if not _in_flight.is_empty():
		_latest_id += 1 # no in-flight id matches any more
		_send("stop")


func stop() -> void:
	if _pid <= 0:
		return
	_send("quit")
	if _thread != null:
		_thread.wait_to_finish() # the pipe hits EOF once the process exits
		_thread = null
	if OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	_pipe = null
	_in_flight.clear()


func _exit_tree() -> void:
	stop()


func _send(line: String) -> void:
	if _pipe != null:
		_pipe.store_string(line + "\n")
		_pipe.flush()


func _read_loop() -> void:
	while true:
		var line: String = _pipe.get_line()
		if _pipe.get_error() != OK and line.is_empty():
			return
		var uci: String = UciProtocol.parse_bestmove(line)
		if not uci.is_empty() or line.begins_with("bestmove"):
			_on_bestmove.call_deferred(uci)


func _on_bestmove(uci: String) -> void:
	if _in_flight.is_empty():
		return
	var id: int = _in_flight.pop_front()
	if id == _latest_id and not uci.is_empty():
		best_move.emit(id, uci)
