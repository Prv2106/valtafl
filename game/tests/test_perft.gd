extends GutTest
## Perft node counts from https://www.chessprogramming.org/Perft_Results

const KIWIPETE: String = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
const POSITION_3: String = "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"
const POSITION_4: String = "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1"
const POSITION_5: String = "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8"


func _assert_perft(fen: String, expected: Array[int]) -> void:
	var pos: ChessPosition = ChessPosition.new()
	assert_true(pos.load_fen(fen), "loads " + fen)
	for i: int in expected.size():
		assert_eq(pos.perft(i + 1), expected[i], "%s depth %d" % [fen, i + 1])
	assert_eq(pos.to_fen(), fen, "perft leaves the position unchanged")


func test_start_position() -> void:
	_assert_perft(ChessPosition.START_FEN, [20, 400, 8902, 197281])


func test_kiwipete() -> void:
	_assert_perft(KIWIPETE, [48, 2039, 97862])


func test_position_3() -> void:
	_assert_perft(POSITION_3, [14, 191, 2812, 43238])


func test_position_4() -> void:
	_assert_perft(POSITION_4, [6, 264, 9467])


func test_position_5() -> void:
	_assert_perft(POSITION_5, [44, 1486, 62379])
