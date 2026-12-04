class_name Hud
extends CanvasLayer
## Turn and game status, plus control hints. Reads core state; never changes it.

var _status: Label
var _hints: Label


func _ready() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 26)
	box.add_child(_status)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	_hints = Label.new()
	_hints.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_hints)
	show_highlights(true)


func show_position(chess: ChessPosition) -> void:
	var mover: String = "White" if chess.side == ChessPosition.WHITE else "Black"
	var text: String
	match chess.outcome():
		ChessPosition.Outcome.CHECKMATE:
			text = "Checkmate: %s wins" % ("Black" if chess.side == ChessPosition.WHITE else "White")
		ChessPosition.Outcome.STALEMATE:
			text = "Draw by stalemate"
		ChessPosition.Outcome.INSUFFICIENT_MATERIAL:
			text = "Draw: insufficient material"
		ChessPosition.Outcome.FIFTY_MOVE:
			text = "Draw: 50-move rule"
		ChessPosition.Outcome.THREEFOLD:
			text = "Draw by threefold repetition"
		_:
			text = "%s to move%s" % [mover, " (check)" if chess.in_check() else ""]
	_status.text = text


func show_highlights(enabled: bool) -> void:
	_hints.text = "Left-click: select / move    Right-drag: orbit    Wheel: zoom    H: highlights %s" \
			% ("on" if enabled else "off")
