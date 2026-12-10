class_name Splash
extends CanvasLayer
## Opening moment: the logo flickers on like a lamp being lit, then glides into its place in
## the menu while the hall fades and the camera settles on the board.
## Plays once; any click or key skips it. Reduce motion skips it.

signal landing ## the menu should appear now (also on skip)

const LOGO: Texture2D = preload("res://assets/branding/logo.png")
const LAND: float = 1.4
const CLEAR: float = 2.6 ## the dark hall opens from the centre outwards, softer than a flat fade
const CLEAR_SHADER: String = """
shader_type canvas_item;
uniform float reveal = 0.0;
uniform vec2 aspect = vec2(1.6, 1.0);
void fragment() {
	float d = length((UV - 0.5) * aspect) / length(aspect * 0.5);
	COLOR.a *= smoothstep(reveal - 0.6, reveal, d);
}
"""

var target: Rect2 ## where the logo lands, in screen pixels; set by whoever listens to landing

var _bg: ColorRect
var _logo: TextureRect
var _tween: Tween


func _ready() -> void:
	layer = 100
	_bg = ColorRect.new()
	_bg.color = ValtaflTheme.BG
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var side: float = ValtaflTheme.px(420)
	_logo.custom_minimum_size = Vector2(side, side)
	_logo.set_anchors_preset(Control.PRESET_CENTER)
	_logo.offset_left = -side / 2.0
	_logo.offset_top = -side / 2.0
	_logo.offset_right = side / 2.0
	_logo.offset_bottom = side / 2.0
	_logo.pivot_offset = Vector2(side, side) / 2.0
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.modulate = Color(1, 1, 1, 0)
	_bg.add_child(_logo)
	if UiMotion.reduced():
		landing.emit.call_deferred()
		queue_free()
		return
	_play()


func _play() -> void:
	_tween = create_tween()
	# Lamp catching: a few uneven flickers, then a steady light.
	for step: Array in [[0.5, 0.14], [0.08, 0.12], [0.75, 0.16], [0.2, 0.1], [0.9, 0.12], [0.45, 0.1], [1.0, 0.6]]:
		_tween.tween_property(_logo, "modulate:a", step[0] as float, step[1] as float)
	_tween.tween_interval(1.4)
	_tween.tween_callback(_land)


## The dark hall opens from the centre and the logo glides into its place in the menu (`target`, from landing).
func _land() -> void:
	landing.emit()
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween = tween
	var size: Vector2 = _bg.get_viewport_rect().size
	var clear: ShaderMaterial = ShaderMaterial.new()
	clear.shader = Shader.new()
	clear.shader.code = CLEAR_SHADER
	clear.set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))
	_bg.material = clear
	tween.tween_method(func(r: float) -> void: clear.set_shader_parameter("reveal", r), 0.0, 1.6, CLEAR)
	if target.size.x > 0.0:
		var from: Rect2 = _logo.get_global_rect()
		_logo.pivot_offset = Vector2.ZERO
		_logo.global_position = from.position
		tween.tween_property(_logo, "global_position", target.position, LAND).set_trans(Tween.TRANS_QUART)
		tween.tween_property(_logo, "scale", Vector2.ONE * target.size.x / from.size.x, LAND).set_trans(Tween.TRANS_QUART)
		tween.tween_property(_logo, "modulate:a", 0.0, 0.3).set_delay(LAND - 0.15)
	else:
		tween.tween_property(_logo, "modulate:a", 0.0, LAND * 0.6)
	tween.chain().tween_callback(queue_free)


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed()
	if pressed and _tween != null and _tween.is_valid():
		get_viewport().set_input_as_handled()
		_tween.kill()
		_tween = null
		landing.emit()
		queue_free()
