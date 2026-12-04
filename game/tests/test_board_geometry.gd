extends GutTest


func test_corners() -> void:
	assert_eq(BoardGeometry.square_to_world(0), Vector3(-3.5, 0, 3.5), "a1 is White's left corner")
	assert_eq(BoardGeometry.square_to_world(63), Vector3(3.5, 0, -3.5), "h8")


func test_round_trip_all_squares() -> void:
	for sq: int in 64:
		assert_eq(BoardGeometry.world_to_square(BoardGeometry.square_to_world(sq)), sq)
		# Points near a square's edge still map to it.
		var near_edge: Vector3 = BoardGeometry.square_to_world(sq) + Vector3(0.49, 0, -0.49)
		assert_eq(BoardGeometry.world_to_square(near_edge), sq)


func test_outside_board() -> void:
	for p: Vector3 in [Vector3(4.01, 0, 0), Vector3(-4.01, 0, 0), Vector3(0, 0, 4.01), Vector3(0, 0, -4.01)]:
		assert_eq(BoardGeometry.world_to_square(p), -1, str(p))


func test_pick_from_camera() -> void:
	var cam: Camera3D = Camera3D.new()
	add_child_autofree(cam)
	cam.look_at_from_position(Vector3(0, 10, 0.001), Vector3.ZERO)
	var center: Vector2 = get_viewport().get_visible_rect().size / 2.0
	var sq: int = BoardGeometry.pick_square(cam, center)
	assert_true(sq in [27, 28, 35, 36], "camera straight above hits a centre square, got %d" % sq)
