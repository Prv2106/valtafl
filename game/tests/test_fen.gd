extends GutTest


func test_start_round_trip() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_eq(pos.to_fen(), ChessPosition.START_FEN)
	assert_eq(pos.side, ChessPosition.WHITE)
	assert_eq(pos.board[4], ChessPosition.KING)
	assert_eq(pos.board[60], ChessPosition.KING | ChessPosition.BLACK)


func test_round_trips() -> void:
	var fens: Array[String] = [
		"r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
		"rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3",
		"8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 b - - 12 40",
	]
	var pos: ChessPosition = ChessPosition.new()
	for fen: String in fens:
		assert_true(pos.load_fen(fen), fen)
		assert_eq(pos.to_fen(), fen)


func test_rejects_invalid() -> void:
	var bad: Array[String] = [
		"",
		"8/8/8/8/8/8/8/8 w - - 0 1", # no kings
		"4k3/8/8/8/8/8/4K3 w - - 0 1", # 7 ranks
		"4k3/8/8/8/8/8/8/4K3 x - - 0 1", # bad side
		"4k3/8/8/8/8/8/8/P3K3 w - - 0 1", # pawn on first rank
		"4k3/8/8/8/8/8/8/4K2K w - - 0 1", # two white kings
		"4k3/8/8/8/8/8/8/4K3 w X - 0 1", # bad castling
		"4k3/9/8/8/8/8/8/4K3 w - - 0 1", # bad digit
		"4k3/8/8/8/8/8/8/4K3 w - e4 0 1", # ep on wrong rank
	]
	var pos: ChessPosition = ChessPosition.new()
	for fen: String in bad:
		assert_false(pos.load_fen(fen), "rejects '%s'" % fen)
	assert_eq(pos.to_fen(), ChessPosition.START_FEN, "a failed load leaves the position unchanged")


func test_castling_rights_follow_placement() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_true(pos.load_fen("4k3/8/8/8/8/8/8/4K2R w KQkq - 0 1"))
	assert_eq(pos.to_fen(), "4k3/8/8/8/8/8/8/4K2R w K - 0 1")


func test_meaningless_ep_square_is_dropped() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_true(pos.load_fen("4k3/8/8/8/8/8/8/4K3 w - d6 0 1"))
	assert_eq(pos.ep_square, -1)
