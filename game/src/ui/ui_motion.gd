class_name UiMotion
extends RefCounted
## Short, interruptible UI transitions (DESIGN.md "Motion"). With the system's reduce-motion
## preference on, every transition becomes an instant change.

const ENTER: float = 0.2
const EXIT: float = 0.12
const LAYER_FADE: float = 0.3

static var _reduced: int = -1 ## -1 unknown, 0 off, 1 on


## macOS: Accessibility > Display > Reduce motion. Other systems expose no setting to Godot.
static func reduced() -> bool:
	if _reduced < 0:
		var out: Array = []
		_reduced = 0
		if OS.get_name() == "macOS" \
				and OS.execute("defaults", ["read", "com.apple.universalaccess", "reduceMotion"], out) == 0:
			_reduced = 1 if str(out[0]).strip_edges() == "1" else 0
	return _reduced == 1


## Modal entrance: the scrim fades in, the panel scales up from 96 % and fades in.
static func pop_in(panel: Control, scrim: CanvasItem = null) -> void:
	_kill(panel)
	panel.modulate.a = 1.0
	panel.scale = Vector2.ONE
	if scrim != null:
		scrim.modulate.a = 1.0
	if reduced():
		return
	await panel.get_tree().process_frame # let the container size the panel before using its centre
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.96, 0.96)
	panel.modulate.a = 0.0
	var tween: Tween = panel.create_tween().set_parallel()
	panel.set_meta("ui_tween", tween)
	tween.tween_property(panel, "scale", Vector2.ONE, ENTER * 1.5).set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 1.0, ENTER).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if scrim != null:
		scrim.modulate.a = 0.0
		tween.tween_property(scrim, "modulate:a", 1.0, ENTER)


## Modal exit, faster than the entrance; `done` runs once it is gone (hide the layer there).
static func pop_out(panel: Control, scrim: CanvasItem, done: Callable) -> void:
	_kill(panel)
	if reduced():
		done.call()
		return
	var tween: Tween = panel.create_tween().set_parallel()
	panel.set_meta("ui_tween", tween)
	tween.tween_property(panel, "modulate:a", 0.0, EXIT)
	tween.tween_property(panel, "scale", Vector2(0.98, 0.98), EXIT)
	if scrim != null:
		tween.tween_property(scrim, "modulate:a", 0.0, EXIT)
	tween.chain().tween_callback(done)


## Fades every top-level control of a CanvasLayer in (`show` true) or out, then hides it.
static func fade_layer(layer: CanvasLayer, show: bool) -> void:
	var items: Array[CanvasItem] = []
	for child: Node in layer.get_children():
		if child is CanvasItem:
			items.append(child as CanvasItem)
	if layer.has_meta("ui_tween"):
		(layer.get_meta("ui_tween") as Tween).kill()
	if show:
		layer.visible = true
	if reduced() or items.is_empty():
		for item: CanvasItem in items:
			item.modulate.a = 1.0
		layer.visible = show
		return
	var tween: Tween = layer.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	layer.set_meta("ui_tween", tween)
	for item: CanvasItem in items:
		if show:
			item.modulate.a = 0.0
		tween.tween_property(item, "modulate:a", 1.0 if show else 0.0, LAYER_FADE)
	if not show:
		tween.chain().tween_callback(func() -> void:
			layer.visible = false
			for item: CanvasItem in items:
				item.modulate.a = 1.0)


static func _kill(panel: Control) -> void:
	if panel.has_meta("ui_tween"):
		(panel.get_meta("ui_tween") as Tween).kill()
