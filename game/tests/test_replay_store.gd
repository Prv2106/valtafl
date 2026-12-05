extends GutTest

const NAME: String = "gut-test-replay"


func after_each() -> void:
	for ext: String in [".pgn", ".json"]:
		DirAccess.remove_absolute(ReplayStore.DIR.path_join(NAME + ext))


func test_save_and_load_round_trip() -> void:
	var game: ChessPosition = ChessPosition.new()
	for uci: String in ["d2d4", "d7d5", "c2c4"]:
		game.make_move(ChessNotation.uci_to_move(game, uci))
	var paths: PackedStringArray = ReplayStore.save(game, NAME)
	assert_eq(paths.size(), 2)
	assert_true(paths[0].ends_with(".pgn") and FileAccess.file_exists(paths[0]))
	assert_string_contains(FileAccess.get_file_as_string(paths[0]), "1. d4 d5 2. c4 *")
	var loaded: ChessPosition = ReplayStore.load_json(paths[1])
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.to_fen(), game.to_fen())


func test_load_missing_or_invalid() -> void:
	assert_null(ReplayStore.load_json("user://does-not-exist.json"))
	var path: String = ReplayStore.DIR.path_join(NAME + ".json")
	DirAccess.make_dir_recursive_absolute(ReplayStore.DIR)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"moves\": [\"e2e5\"]}")
	file.close()
	assert_null(ReplayStore.load_json(path))


func test_camera_flip_to_side() -> void:
	var rig: CameraRig = CameraRig.new()
	add_child_autofree(rig)
	rig.face_side(ChessPosition.BLACK)
	assert_almost_eq(rig.yaw, PI, 0.001)
	watch_signals(rig)
	rig.flip_to(ChessPosition.BLACK)
	await wait_for_signal(rig.flip_finished, 1.0)
	assert_signal_emitted(rig, "flip_finished", "already facing: finishes at once")
	rig.flip_to(ChessPosition.WHITE)
	await wait_for_signal(rig.flip_finished, 2.0)
	assert_almost_eq(wrapf(rig.yaw, -PI, PI), 0.0, 0.001)
