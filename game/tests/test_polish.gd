extends GutTest
## Settings persistence, synthesised sounds and the board's polish hooks.

const PATH: String = "user://gut-test-settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_settings_round_trip_and_defaults() -> void:
	var fresh: SettingsStore = SettingsStore.load_from(PATH)
	assert_true(fresh.highlights and fresh.flip)
	assert_eq(fresh.opponent, -1)
	var s: SettingsStore = SettingsStore.new()
	s.highlights = false
	s.opponent = StockfishEngine.Difficulty.HARD
	s.human_color = ChessPosition.BLACK
	s.volume = 0.25
	assert_true(s.save(PATH))
	var back: SettingsStore = SettingsStore.load_from(PATH)
	assert_false(back.highlights)
	assert_eq(back.opponent, StockfishEngine.Difficulty.HARD)
	assert_eq(back.human_color, ChessPosition.BLACK)
	assert_almost_eq(back.volume, 0.25, 0.001)


func test_settings_clamp_bad_values() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("game", "opponent", 42)
	cfg.set_value("game", "human_color", 3)
	cfg.set_value("audio", "volume", 9.0)
	cfg.save(PATH)
	var s: SettingsStore = SettingsStore.load_from(PATH)
	assert_eq(s.opponent, StockfishEngine.Difficulty.HARD)
	assert_eq(s.human_color, ChessPosition.WHITE)
	assert_eq(s.volume, 1.0)


func test_synth_length_and_range() -> void:
	var wav: AudioStreamWAV = Sfx.synth(0.1, [[200.0, 1.0, 10.0]], 0.5)
	assert_eq(wav.data.size(), int(0.1 * Sfx.RATE) * 2)
	assert_almost_eq(wav.get_length(), 0.1, 0.001)
	var peak: int = 0
	for i: int in range(0, wav.data.size(), 2):
		peak = maxi(peak, absi(wav.data.decode_s16(i)))
	assert_between(peak, 1000, 32000, "audible and not clipped")


func test_move_landed_and_rewind_restores_capture() -> void:
	var view: BoardView = BoardView.new()
	view.animate = false
	view.flip_enabled = false
	add_child_autofree(view)
	view.load_fen("rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2")
	watch_signals(view)
	view.click_square(28) # e4
	view.click_square(35) # xd5
	assert_signal_emitted(view, "move_landed")
	var landed: ChessMove = get_signal_parameters(view, "move_landed")[0]
	assert_true(landed.is_capture())
	view.rewind()
	assert_true(view._pieces.has(35), "captured pawn is back on d5")
	assert_eq(view._pieces.size(), 32)


func test_castling_moves_rook_node() -> void:
	var view: BoardView = BoardView.new()
	view.animate = false
	add_child_autofree(view)
	view.load_fen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	view.click_square(4)
	view.click_square(6)
	assert_true(view._pieces.has(5) and not view._pieces.has(7), "rook on f1")
