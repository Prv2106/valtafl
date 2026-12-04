extends GutTest


func _pos(fen: String) -> ChessPosition:
	var pos: ChessPosition = ChessPosition.new()
	assert_true(pos.load_fen(fen), "loads " + fen)
	return pos


func _ucis(pos: ChessPosition) -> Array[String]:
	var result: Array[String] = []
	for move: ChessMove in pos.legal_moves():
		result.append(move.to_uci())
	return result


func _play(pos: ChessPosition, ucis: Array[String]) -> void:
	for uci: String in ucis:
		var move: ChessMove = ChessNotation.uci_to_move(pos, uci)
		assert_not_null(move, "legal: " + uci)
		if move != null:
			pos.make_move(move)


func test_castling_both_sides() -> void:
	var moves: Array[String] = _ucis(_pos("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"))
	assert_has(moves, "e1g1")
	assert_has(moves, "e1c1")


func test_cannot_castle_through_attack() -> void:
	var moves: Array[String] = _ucis(_pos("4kr2/8/8/8/8/8/8/R3K2R w KQ - 0 1"))
	assert_does_not_have(moves, "e1g1")
	assert_has(moves, "e1c1")


func test_cannot_castle_out_of_check() -> void:
	var moves: Array[String] = _ucis(_pos("4r1k1/8/8/8/8/8/8/R3K2R w KQ - 0 1"))
	assert_does_not_have(moves, "e1g1")
	assert_does_not_have(moves, "e1c1")


func test_castling_moves_rook_and_undo_restores() -> void:
	var pos: ChessPosition = _pos("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	_play(pos, ["e1c1"])
	assert_eq(pos.to_fen(), "r3k2r/8/8/8/8/8/8/2KR3R b kq - 1 1")
	pos.unmake_move()
	assert_eq(pos.to_fen(), "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")


func test_rook_capture_removes_rights() -> void:
	var pos: ChessPosition = _pos("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	_play(pos, ["a1a8"])
	assert_eq(pos.castling, ChessPosition.CASTLE_WK | ChessPosition.CASTLE_BK)


func test_en_passant() -> void:
	var pos: ChessPosition = _pos("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
	_play(pos, ["e5d6"])
	assert_eq(pos.to_fen(), "4k3/8/3P4/8/8/8/8/4K3 b - - 0 1")
	pos.unmake_move()
	assert_eq(pos.to_fen(), "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")


func test_en_passant_horizontal_pin() -> void:
	assert_does_not_have(_ucis(_pos("8/8/8/K2pP2r/8/8/8/4k3 w - d6 0 1")), "e5d6")


func test_en_passant_expires() -> void:
	var pos: ChessPosition = _pos("4k3/3p4/8/4P3/8/8/8/4K3 b - - 0 1")
	_play(pos, ["d7d5"])
	assert_has(_ucis(pos), "e5d6")
	_play(pos, ["e1d1", "e8d8"])
	assert_does_not_have(_ucis(pos), "e5d6")


func test_promotion_generates_four_pieces() -> void:
	var pos: ChessPosition = _pos("8/P7/8/8/8/8/8/k6K w - - 0 1")
	var moves: Array[String] = _ucis(pos)
	for uci: String in ["a7a8q", "a7a8r", "a7a8b", "a7a8n"]:
		assert_has(moves, uci)
	assert_does_not_have(moves, "a7a8")
	_play(pos, ["a7a8n"])
	assert_eq(pos.board[56], ChessPosition.KNIGHT)
	pos.unmake_move()
	assert_eq(pos.board[48], ChessPosition.PAWN)


func test_play_rejects_illegal() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_false(pos.play(ChessMove.new(12, 36))) # e2e5
	assert_true(pos.play(ChessMove.new(12, 28))) # e2e4
	assert_eq(pos.ep_square, 20)


func test_undo_restores_every_move() -> void:
	var pos: ChessPosition = _pos("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
	var fen: String = pos.to_fen()
	for move: ChessMove in pos.legal_moves():
		pos.make_move(move)
		pos.unmake_move()
		assert_eq(pos.to_fen(), fen, "undo " + move.to_uci())
	assert_null(ChessPosition.new().unmake_move(), "nothing to undo")


func test_checkmate() -> void:
	var pos: ChessPosition = ChessPosition.new()
	_play(pos, ["f2f3", "e7e5", "g2g4", "d8h4"])
	assert_true(pos.in_check())
	assert_eq(pos.outcome(), ChessPosition.Outcome.CHECKMATE)
	assert_eq(pos.result(), "0-1")


func test_stalemate() -> void:
	var pos: ChessPosition = _pos("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
	assert_eq(pos.outcome(), ChessPosition.Outcome.STALEMATE)
	assert_eq(pos.result(), "1/2-1/2")


func test_fifty_move_rule() -> void:
	var pos: ChessPosition = _pos("4k3/8/8/8/8/8/8/R3K3 w - - 98 60")
	_play(pos, ["a1a2"])
	assert_eq(pos.outcome(), ChessPosition.Outcome.ONGOING)
	_play(pos, ["e8d8"])
	assert_eq(pos.outcome(), ChessPosition.Outcome.FIFTY_MOVE)


func test_threefold_repetition() -> void:
	var pos: ChessPosition = ChessPosition.new()
	var shuffle: Array[String] = ["g1f3", "g8f6", "f3g1", "f6g8"]
	_play(pos, shuffle)
	assert_false(pos.is_threefold_repetition())
	_play(pos, shuffle)
	assert_true(pos.is_threefold_repetition())
	assert_eq(pos.outcome(), ChessPosition.Outcome.THREEFOLD)
	assert_eq(pos.move_history().size(), 8, "the repetition check leaves the history intact")


func test_insufficient_material() -> void:
	var drawn: Array[String] = [
		"4k3/8/8/8/8/8/8/4K3 w - - 0 1",
		"4k3/8/8/8/8/8/8/2B1K3 w - - 0 1",
		"4k3/8/8/8/8/8/8/1N2K3 w - - 0 1",
		"2b1k3/8/8/8/8/8/8/3BK3 w - - 0 1", # bishops on same-colored squares
	]
	for fen: String in drawn:
		assert_true(_pos(fen).is_insufficient_material(), fen)
	var playable: Array[String] = [
		"3bk3/8/8/8/8/8/8/3BK3 w - - 0 1", # opposite-colored bishops
		"4k3/8/8/8/8/8/8/1NN1K3 w - - 0 1",
		"4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
	]
	for fen: String in playable:
		assert_false(_pos(fen).is_insufficient_material(), fen)
