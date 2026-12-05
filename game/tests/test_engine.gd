extends GutTest
## UCI text helpers, the board's ENGINE_THINKING state with a fake engine, and the real binary if present.


func test_position_command() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_eq(UciProtocol.position_command(pos), "position fen " + ChessPosition.START_FEN)
	for uci: String in ["e2e4", "e7e5"]:
		pos.make_move(ChessNotation.uci_to_move(pos, uci))
	assert_eq(UciProtocol.position_command(pos), "position fen %s moves e2e4 e7e5" % ChessPosition.START_FEN)


func test_parse_bestmove() -> void:
	assert_eq(UciProtocol.parse_bestmove("bestmove e7e8q ponder a1a2"), "e7e8q")
	assert_eq(UciProtocol.parse_bestmove("bestmove g1f3\r"), "g1f3")
	assert_eq(UciProtocol.parse_bestmove("bestmove (none)"), "")
	assert_eq(UciProtocol.parse_bestmove("info depth 3 pv e2e4"), "")
	assert_eq(UciProtocol.parse_bestmove(""), "")


func _view() -> BoardView:
	var view: BoardView = BoardView.new()
	view.animate = false
	add_child_autofree(view)
	return view


func test_engine_turn_blocks_input_and_plays() -> void:
	var view: BoardView = _view()
	watch_signals(view)
	view.set_engine_color(ChessPosition.BLACK)
	assert_eq(view.state, BoardView.State.IDLE, "White (human) to move")
	view.click_square(12)
	view.click_square(28)
	assert_eq(view.state, BoardView.State.ENGINE_THINKING)
	assert_signal_emitted(view, "engine_move_requested")
	assert_signal_not_emitted(view, "flip_requested", "no camera flip against the engine")
	view.click_square(52)
	assert_eq(view.state, BoardView.State.ENGINE_THINKING, "clicks wait for the engine")
	assert_false(view.can_rewind())
	view.apply_engine_move("e2e4")
	assert_eq(view.state, BoardView.State.ENGINE_THINKING, "illegal engine move is ignored")
	view.apply_engine_move("c7c5")
	assert_eq(view.state, BoardView.State.IDLE)
	assert_eq(view.chess.board[34], ChessPosition.PAWN | ChessPosition.BLACK)
	view.rewind()
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN, "rewind takes back both sides")
	assert_eq(view.state, BoardView.State.IDLE)
	view.forward()
	assert_eq(view.chess.board[34], ChessPosition.PAWN | ChessPosition.BLACK, "redo brings back both sides")
	assert_eq(view.state, BoardView.State.IDLE, "human to move, engine not asked again")


func test_engine_starts_when_it_is_to_move() -> void:
	var view: BoardView = _view()
	view.set_engine_color(ChessPosition.WHITE)
	assert_eq(view.state, BoardView.State.ENGINE_THINKING)
	view.set_engine_color(-1)
	assert_eq(view.state, BoardView.State.IDLE, "back to Pass & Play")
	view.apply_engine_move("e2e4")
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN, "late answers are ignored")


func test_missing_binary() -> void:
	var engine: StockfishEngine = StockfishEngine.new()
	add_child_autofree(engine)
	assert_false(engine.start("/nonexistent/stockfish"))
	assert_false(engine.is_running())
	assert_eq(engine.request_move(ChessPosition.new(), StockfishEngine.Difficulty.EASY), -1)


func test_real_engine_answers_and_quits() -> void:
	if not FileAccess.file_exists(StockfishEngine.default_path()):
		pending("no Stockfish binary at " + StockfishEngine.default_path())
		return
	var engine: StockfishEngine = StockfishEngine.new()
	add_child(engine)
	assert_true(engine.start())
	var pos: ChessPosition = ChessPosition.new()
	pos.make_move(ChessNotation.uci_to_move(pos, "e2e4"))
	watch_signals(engine)
	engine.request_move(pos, StockfishEngine.Difficulty.EASY) # superseded at once
	var id: int = engine.request_move(pos, StockfishEngine.Difficulty.EASY)
	await wait_for_signal(engine.best_move, 5.0)
	assert_signal_emit_count(engine, "best_move", 1, "only the latest request answers")
	var params: Array = get_signal_parameters(engine, "best_move")
	assert_eq(params[0], id)
	assert_not_null(ChessNotation.uci_to_move(pos, params[1] as String), "a legal Black move")
	var pid: int = engine._pid
	engine.queue_free() # _exit_tree() stops the process
	await wait_physics_frames(2)
	assert_false(is_instance_valid(engine))
	assert_false(OS.is_process_running(pid), "no orphaned process")
