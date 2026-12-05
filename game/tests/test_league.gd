extends GutTest
## Player registry, game records, resume, Elo standings and the piano score.

const PATH: String = "user://gut-test-league.json"


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func _play(pos: ChessPosition, ucis: Array[String]) -> void:
	for uci: String in ucis:
		pos.make_move(ChessNotation.uci_to_move(pos, uci))


func test_register_players() -> void:
	var league: LeagueStore = LeagueStore.new()
	assert_eq(league.add_player("  Astrid "), "")
	assert_eq(league.players, ["Astrid"] as Array[String], "trimmed")
	assert_ne(league.add_player("astrid"), "", "duplicates ignore case")
	assert_ne(league.add_player(""), "")
	assert_ne(league.add_player("Stockfish easy"), "", "engine names are reserved")
	assert_ne(league.add_player("x".repeat(LeagueStore.MAX_NAME + 1)), "")


func test_records_round_trip_and_resume() -> void:
	var league: LeagueStore = LeagueStore.new()
	league.add_player("Astrid")
	league.add_player("Bjorn")
	var game: Dictionary = league.new_game("Astrid", "Bjorn")
	var pos: ChessPosition = ChessPosition.new()
	_play(pos, ["e2e4", "e7e5", "g1f3"])
	LeagueStore.record_position(game, pos, "")
	assert_true(league.save(PATH))

	var back: LeagueStore = LeagueStore.load_from(PATH)
	assert_eq(back.players.size(), 2)
	assert_eq(back.unfinished().size(), 1)
	assert_eq(back.finished().size(), 0)
	var resumed: ChessPosition = LeagueStore.to_position(back.unfinished()[0])
	assert_eq(resumed.to_fen(), pos.to_fen())
	assert_eq(resumed.move_history().size(), 3, "history kept, so undo still works")
	assert_eq(back.new_game("Bjorn", "Astrid")["id"], 2, "ids keep counting")


func test_corrupt_file_and_bad_records() -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{\"players\": [\"Astrid\", 7], \"games\": [{\"id\": 1}, \"junk\"]}")
	file.close()
	var league: LeagueStore = LeagueStore.load_from(PATH)
	assert_eq(league.players, ["Astrid"] as Array[String])
	assert_true(league.games.is_empty(), "unusable records dropped")
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	assert_true(LeagueStore.load_from(PATH).players.is_empty())


func test_standings_follow_results() -> void:
	var league: LeagueStore = LeagueStore.new()
	league.add_player("Astrid")
	league.add_player("Bjorn")
	var mate: ChessPosition = ChessPosition.new()
	_play(mate, ["f2f3", "e7e5", "g2g4", "d8h4"]) # Black mates
	var game: Dictionary = league.new_game("Astrid", "Bjorn")
	LeagueStore.record_position(game, mate, "Checkmate")
	assert_eq(game["result"], "0-1")
	var rows: Array[Dictionary] = league.standings()
	assert_eq(rows[0]["name"], "Bjorn")
	assert_eq(rows[0]["elo"], 1216)
	assert_eq(rows[1]["elo"], 1184)
	assert_eq([rows[0]["wins"], rows[1]["losses"]], [1, 1])

	mate.unmake_move() # the result is undone: nothing is counted any more
	LeagueStore.record_position(game, mate, "")
	assert_eq(game["result"], "*")
	assert_eq(league.standings()[0]["elo"], 1200)
	assert_eq(league.unfinished().size(), 1)


func test_engine_games_rate_against_fixed_elo() -> void:
	var league: LeagueStore = LeagueStore.new()
	league.add_player("Astrid")
	var game: Dictionary = league.new_game("Astrid", LeagueStore.ENGINES[2])
	game["result"] = "1-0"
	var row: Dictionary = league.standings()[0]
	assert_eq(row["elo"], 1200 + roundi(32.0 * (1.0 - LeagueStore.expected(1200.0, 2000.0))))
	assert_eq(league.standings().size(), 1, "engines are not listed")
	assert_eq(LeagueStore.engine_level("Stockfish medium"), StockfishEngine.Difficulty.MEDIUM)
	assert_eq(LeagueStore.engine_level("Astrid"), -1)


func test_piano_score_fits_its_bars() -> void:
	var beat: float = 60.0 / Music.BPM
	for bar: Array in Music.MELODY:
		var end: float = 0.0
		for note: Array in bar:
			end = maxf(end, (note[0] as float) + (note[2] as float))
		assert_almost_eq(end, 4.0, 0.001, "each melody bar fills 4 beats")
	for note: Array in Music.score():
		assert_lt(note[0] as float, Music.length_seconds())
		assert_between(note[1] as int, 21, 108, "piano range")
	assert_eq(Music.CHORDS.size(), Music.MELODY.size())
	var tone: PackedFloat32Array = Music.piano_tone(69)
	assert_eq(tone.size(), int(Music.TAIL * Music.RATE))
	assert_gt(absf(tone[2000]), 0.0)
	assert_almost_eq(beat * 4.0 * 16.0, Music.length_seconds(), 0.001)
