extends GutTest
## Drives BoardView's input FSM through click_square(), with animation off.

const A7: int = 48
const A8: int = 56


func _view(fen: String = ChessPosition.START_FEN, flip: bool = false) -> BoardView:
	var view: BoardView = BoardView.new()
	view.animate = false
	view.flip_enabled = flip
	add_child_autofree(view)
	assert_true(view.load_fen(fen))
	return view


func test_starts_idle_with_all_pieces() -> void:
	var view: BoardView = _view()
	assert_eq(view.state, BoardView.State.IDLE)
	assert_eq(view._pieces.size(), 32)


func test_select_and_move() -> void:
	var view: BoardView = _view()
	watch_signals(view)
	view.click_square(12) # e2
	assert_eq(view.state, BoardView.State.PIECE_SELECTED)
	view.click_square(28) # e4
	assert_eq(view.chess.board[28], ChessPosition.PAWN)
	assert_eq(view.chess.side, ChessPosition.BLACK)
	assert_eq(view.state, BoardView.State.IDLE)
	assert_signal_emitted(view, "position_changed")
	assert_true(view._pieces.has(28) and not view._pieces.has(12), "piece nodes follow the board")


func test_illegal_target_deselects_without_moving() -> void:
	var view: BoardView = _view()
	view.click_square(12)
	view.click_square(36) # e5: not reachable
	assert_eq(view.state, BoardView.State.IDLE)
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN)


func test_cannot_select_opponent_empty_or_off_board() -> void:
	var view: BoardView = _view()
	for sq: int in [52, 27, -1]:
		view.click_square(sq)
		assert_eq(view.state, BoardView.State.IDLE, "square %d" % sq)


func test_reselect_own_piece() -> void:
	var view: BoardView = _view()
	view.click_square(12) # e2 pawn
	view.click_square(6) # g1 knight
	assert_eq(view.state, BoardView.State.PIECE_SELECTED)
	view.click_square(21) # f3
	assert_eq(view.chess.board[21], ChessPosition.KNIGHT)


func test_promotion_pick_and_cancel() -> void:
	var view: BoardView = _view("8/P7/8/8/8/7R/8/k6K w - - 0 1") # rook keeps the game alive after a8=N
	watch_signals(view)
	view.click_square(A7)
	view.click_square(A8)
	assert_eq(view.state, BoardView.State.PROMOTION_PICK)
	assert_signal_emitted_with_parameters(view, "promotion_requested", [ChessPosition.WHITE])
	view.click_square(A7)
	assert_eq(view.state, BoardView.State.PROMOTION_PICK, "board clicks are ignored while picking")
	view.cancel_promotion()
	assert_eq(view.state, BoardView.State.PIECE_SELECTED)
	view.click_square(A8)
	view.choose_promotion(ChessPosition.KNIGHT)
	assert_eq(view.chess.board[A8], ChessPosition.KNIGHT)
	assert_eq(view.state, BoardView.State.IDLE)


func test_game_over_ignores_clicks() -> void:
	var view: BoardView = _view()
	for pair: Array[int] in [[13, 21], [52, 36], [14, 30], [59, 31]] as Array[Array]:
		view.click_square(pair[0])
		view.click_square(pair[1])
	assert_eq(view.state, BoardView.State.GAME_OVER)
	view.click_square(12)
	assert_eq(view.state, BoardView.State.GAME_OVER)


func test_highlight_toggle() -> void:
	var view: BoardView = _view()
	watch_signals(view)
	view.click_square(12)
	var visible_on: int = _visible_highlights(view)
	assert_eq(visible_on, 3, "selected square + two targets")
	view.toggle_highlights()
	assert_false(view.highlights_enabled)
	assert_eq(_visible_highlights(view), 1, "only the selection stays")
	assert_signal_emitted_with_parameters(view, "highlights_toggled", [false])


func test_piece_meshes_build() -> void:
	for type: int in range(ChessPosition.PAWN, ChessPosition.KING + 1):
		var mesh: ArrayMesh = PieceMeshes.get_mesh(type)
		assert_gt(mesh.get_surface_count(), 0, "type %d" % type)
		assert_same(mesh, PieceMeshes.get_mesh(type), "cached")


func _play_clicks(view: BoardView, pairs: Array[Array]) -> void:
	for pair: Array in pairs:
		view.click_square(pair[0] as int)
		view.click_square(pair[1] as int)
		view.flip_done() # no camera in tests: finish any flip at once


func test_pass_and_play_flip() -> void:
	var view: BoardView = _view(ChessPosition.START_FEN, true)
	watch_signals(view)
	view.click_square(12)
	view.click_square(28)
	assert_eq(view.state, BoardView.State.CAMERA_FLIPPING)
	assert_signal_emitted(view, "flip_requested")
	view.click_square(52)
	assert_eq(view.state, BoardView.State.CAMERA_FLIPPING, "clicks wait for the flip")
	view.flip_done()
	assert_eq(view.state, BoardView.State.IDLE)
	view.toggle_flip()
	view.click_square(52)
	view.click_square(36)
	assert_eq(view.state, BoardView.State.IDLE, "flip off: no camera turn")


func test_rewind_one_ply_and_forward() -> void:
	var view: BoardView = _view()
	_play_clicks(view, [[12, 28], [52, 36], [6, 21]])
	var after_nf3: String = view.chess.to_fen()
	view.rewind()
	assert_eq(view.chess.move_history().size(), 2, "only Nf3 taken back")
	assert_true(view.has_redo())
	view.rewind()
	view.rewind()
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN)
	assert_false(view.can_rewind())
	for i: int in 3:
		view.forward()
	assert_eq(view.chess.to_fen(), after_nf3, "redo replays the same plies")
	assert_eq(view._last_move.to_uci(), "g1f3")
	assert_false(view.can_forward())
	view.rewind()
	_play_clicks(view, [[1, 18]]) # Nc3 instead
	assert_false(view.has_redo(), "a new move ends the redo line")


func test_rewind_single_ply_flips_back() -> void:
	var view: BoardView = _view(ChessPosition.START_FEN, true)
	_play_clicks(view, [[12, 28]])
	watch_signals(view)
	view.rewind()
	assert_eq(view.state, BoardView.State.CAMERA_FLIPPING, "White to move again: turn back")
	assert_signal_emitted(view, "flip_requested")


func test_rewind_out_of_game_over() -> void:
	var view: BoardView = _view()
	_play_clicks(view, [[13, 21], [52, 36], [14, 30], [59, 31]])
	assert_eq(view.state, BoardView.State.GAME_OVER)
	view.rewind()
	assert_eq(view.state, BoardView.State.IDLE)
	assert_eq(view.chess.move_history().size(), 3)
	view.forward()
	assert_eq(view.state, BoardView.State.GAME_OVER, "redo the mate")


func test_replay_steps_and_play_on() -> void:
	var game: ChessPosition = ChessPosition.new()
	for uci: String in ["e2e4", "e7e5", "g1f3"]:
		game.make_move(ChessNotation.uci_to_move(game, uci))
	var view: BoardView = _view()
	watch_signals(view)
	view.start_replay(game)
	assert_eq(view.state, BoardView.State.REPLAY)
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN)
	view.click_square(12)
	assert_eq(view.state, BoardView.State.REPLAY, "board clicks ignored in replay")
	view.replay_step(-1)
	assert_eq(view.chess.to_fen(), ChessPosition.START_FEN, "cannot step before the start")
	for i: int in 5:
		view.replay_step(1)
	assert_eq(view.chess.to_fen(), game.to_fen(), "stops at the last move")
	assert_signal_emitted_with_parameters(view, "replay_changed", [3, 3])
	view.replay_step(-1)
	assert_eq(view.chess.move_history().size(), 2)
	view.exit_replay()
	assert_eq(view.state, BoardView.State.IDLE)
	view.click_square(6)
	view.click_square(21)
	assert_eq(view.chess.board[21], ChessPosition.KNIGHT, "play continues from the replayed position")


func _visible_highlights(view: BoardView) -> int:
	var count: int = 0
	for mi: MeshInstance3D in view._highlight_pool:
		if mi.visible:
			count += 1
	return count
