extends GutTest


func _pos(fen: String) -> ChessPosition:
	var pos: ChessPosition = ChessPosition.new()
	assert_true(pos.load_fen(fen), "loads " + fen)
	return pos


func _san(pos: ChessPosition, uci: String) -> String:
	var move: ChessMove = ChessNotation.uci_to_move(pos, uci)
	assert_not_null(move, "legal: " + uci)
	return ChessNotation.move_to_san(pos, move) if move != null else ""


func test_basic_san() -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_eq(_san(pos, "e2e4"), "e4")
	assert_eq(_san(pos, "g1f3"), "Nf3")
	assert_eq(_san(_pos("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"), "e1g1"), "O-O")
	assert_eq(_san(_pos("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"), "e1c1"), "O-O-O")
	assert_eq(_san(_pos("4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1"), "e4d5"), "exd5")


func test_disambiguation() -> void:
	assert_eq(_san(_pos("4k3/8/8/8/8/8/8/R4RK1 w - - 0 1"), "a1d1"), "Rad1")
	assert_eq(_san(_pos("4k3/8/8/R7/8/8/8/R5K1 w - - 0 1"), "a1a3"), "R1a3")
	assert_eq(_san(_pos("4k3/8/8/8/8/Q7/8/Q1Q3K1 w - - 0 1"), "a1b2"), "Qa1b2")


func test_check_mate_and_promotion_suffixes() -> void:
	assert_eq(_san(_pos("8/P7/8/8/8/8/8/k6K w - - 0 1"), "a7a8q"), "a8=Q+")
	assert_eq(_san(_pos("8/P7/8/8/8/8/8/k6K w - - 0 1"), "a7a8n"), "a8=N")
	var pos: ChessPosition = ChessPosition.new()
	for uci: String in ["f2f3", "e7e5", "g2g4"]:
		pos.make_move(ChessNotation.uci_to_move(pos, uci))
	assert_eq(_san(pos, "d8h4"), "Qh4#")


func test_san_round_trip() -> void:
	var pos: ChessPosition = _pos("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
	for move: ChessMove in pos.legal_moves():
		var san: String = ChessNotation.move_to_san(pos, move)
		assert_true(move.equals(ChessNotation.san_to_move(pos, san)), san)
	assert_null(ChessNotation.san_to_move(pos, "Ke4"))


func _sample_game() -> ChessPosition:
	var pos: ChessPosition = ChessPosition.new()
	for uci: String in ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "g8f6", "e1g1", "f8c5"]:
		pos.make_move(ChessNotation.uci_to_move(pos, uci))
	return pos


func test_pgn_round_trip() -> void:
	var game: ChessPosition = _sample_game()
	var pgn: String = ChessNotation.to_pgn(game, {"Date": "2026.12.05", "White": "Ann \"A\""})
	assert_string_contains(pgn, "[Date \"2026.12.05\"]")
	assert_string_contains(pgn, "[White \"Ann \\\"A\\\"\"]")
	assert_string_contains(pgn, "1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. O-O Bc5 *")
	var loaded: ChessPosition = ChessNotation.from_pgn(pgn)
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.to_fen(), game.to_fen())
		assert_eq(loaded.move_history().size(), 8)


func test_pgn_skips_comments_variations_and_nags() -> void:
	var pgn: String = "[Event \"x\"]\n\n1. e4 {best by test} e5 (1... c5 2. Nf3 (2. c3)) 2. Nf3 $1 Nc6!? ; note\n3. Bb5 1-0"
	var pos: ChessPosition = ChessNotation.from_pgn(pgn)
	assert_not_null(pos)
	if pos != null:
		assert_eq(pos.move_history().size(), 5)
	assert_null(ChessNotation.from_pgn("1. e4 e5 2. Ke3"), "illegal move fails")


func test_pgn_from_custom_start() -> void:
	var pos: ChessPosition = _pos("4k3/8/8/8/8/8/4P3/4K3 b - - 0 30")
	pos.make_move(ChessNotation.uci_to_move(pos, "e8d7"))
	var pgn: String = ChessNotation.to_pgn(pos)
	assert_string_contains(pgn, "[SetUp \"1\"]")
	assert_string_contains(pgn, "[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 0 30\"]")
	assert_string_contains(pgn, "30... Kd7 *")
	var loaded: ChessPosition = ChessNotation.from_pgn(pgn)
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.to_fen(), pos.to_fen())


func test_json_round_trip() -> void:
	var game: ChessPosition = _sample_game()
	var json: String = ChessNotation.to_json(game)
	var loaded: ChessPosition = ChessNotation.from_json(json)
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.to_fen(), game.to_fen())
		assert_eq(loaded.start_fen, ChessPosition.START_FEN)


func test_json_rejects_bad_input() -> void:
	assert_null(ChessNotation.from_json("not json"))
	assert_null(ChessNotation.from_json("{\"version\": 2, \"moves\": []}"))
	assert_null(ChessNotation.from_json("{\"version\": 1, \"moves\": [\"e2e5\"]}"))
	assert_null(ChessNotation.from_json("{\"version\": 1, \"moves\": [42]}"))
