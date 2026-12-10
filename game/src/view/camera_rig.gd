class_name CameraRig
extends Node3D
## Orbit camera: a pivot at the origin with a Camera3D child.
## Right-drag orbits, the wheel zooms. flip_to() turns the view to a player's side.

signal flip_finished

const MIN_PITCH: float = deg_to_rad(25.0)
const MAX_PITCH: float = deg_to_rad(75.0)
const MIN_DISTANCE: float = 7.0
const MAX_DISTANCE: float = 16.0
const ORBIT_SPEED: float = 0.006
const ZOOM_STEP: float = 0.6
const FLIP_TIME: float = 0.6

var yaw: float = 0.0 # 0 = White's side (+Z)
var pitch: float = deg_to_rad(52.0)
var distance: float = 14.0 # far enough to see the whole board and its border
var camera: Camera3D
var reduce_motion: bool = false ## set by the UI from the system preference: flips snap

var _dragging: bool = false


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(ZOOM_STEP)
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event
		orbit(-motion.relative.x * ORBIT_SPEED, motion.relative.y * ORBIT_SPEED)


func orbit(delta_yaw: float, delta_pitch: float) -> void:
	yaw += delta_yaw
	pitch = clampf(pitch + delta_pitch, MIN_PITCH, MAX_PITCH)
	_apply()


func zoom(delta: float) -> void:
	distance = clampf(distance + delta, MIN_DISTANCE, MAX_DISTANCE)
	_apply()


## Turns the view behind `color`'s pieces by the shortest way, keeping pitch and distance.
## Always emits flip_finished, even when no turn is needed.
func flip_to(color: int) -> void:
	var delta: float = wrapf((0.0 if color == ChessPosition.WHITE else PI) - yaw, -PI, PI)
	if reduce_motion:
		_set_yaw(yaw + delta)
		flip_finished.emit.call_deferred()
		return
	if absf(delta) < 0.01:
		flip_finished.emit.call_deferred()
		return
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_set_yaw, yaw, yaw + delta, FLIP_TIME)
	tween.finished.connect(func() -> void: flip_finished.emit())


## Snaps the view behind `color`'s pieces (White = +Z), keeping pitch and distance.
func face_side(color: int) -> void:
	_set_yaw(0.0 if color == ChessPosition.WHITE else PI)


## The camera eases down onto the board from a little higher and farther away.
func settle_in() -> void:
	if reduce_motion:
		return
	var end_pitch: float = pitch
	var end_distance: float = distance
	pitch = minf(pitch + deg_to_rad(10.0), MAX_PITCH)
	distance = minf(distance + 2.5, MAX_DISTANCE)
	_apply()
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(p: float) -> void:
		pitch = p
		_apply(), pitch, end_pitch, 0.9)
	tween.tween_method(func(d: float) -> void:
		distance = d
		_apply(), distance, end_distance, 0.9)


func _set_yaw(value: float) -> void:
	yaw = value
	_apply()


func _apply() -> void:
	rotation = Vector3(-pitch, yaw, 0.0)
	if camera != null:
		camera.position = Vector3(0.0, 0.0, distance)
