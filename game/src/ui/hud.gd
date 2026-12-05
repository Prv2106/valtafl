class_name Hud
extends CanvasLayer
## Turn and game status, action buttons and control hints. Reads core state; never changes it.

signal new_game_pressed
signal rewind_pressed
signal save_pressed
signal load_pressed
signal flip_pressed
signal opponent_pressed

var _status: Label
var _message: Label
var _hints: Label
var _flip_button: Button
var _rewind_button: Button
var _opponent_button: Button
var _highlights_on: bool = true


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

	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 26)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_status)
	_add_button(top, "New (N)", new_game_pressed)
	_rewind_button = _add_button(top, "Rewind (U)", rewind_pressed)
	_add_button(top, "Save (S)", save_pressed)
	_add_button(top, "Load (L)", load_pressed)
	_flip_button = _add_button(top, "", flip_pressed)
	_opponent_button = _add_button(top, "", opponent_pressed)

	_message = Label.new()
	_message.modulate = Color(0.95, 0.85, 0.6)
	box.add_child(_message)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	_hints = Label.new()
	_hints.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_hints)
	show_flip(true)
	show_opponent("Human")
	show_highlights(true)


func show_position(chess: ChessPosition) -> void:
	_status.text = status_text(chess)
	_rewind_button.disabled = not chess.can_undo()


static func status_text(chess: ChessPosition) -> String:
	var winner: String = "Black" if chess.side == ChessPosition.WHITE else "White"
	match chess.outcome():
		ChessPosition.Outcome.CHECKMATE:
			return "Checkmate: %s wins" % winner
		ChessPosition.Outcome.STALEMATE:
			return "Draw by stalemate"
		ChessPosition.Outcome.INSUFFICIENT_MATERIAL:
			return "Draw: insufficient material"
		ChessPosition.Outcome.FIFTY_MOVE:
			return "Draw: 50-move rule"
		ChessPosition.Outcome.THREEFOLD:
			return "Draw by threefold repetition"
	var mover: String = "White" if chess.side == ChessPosition.WHITE else "Black"
	return "%s to move%s" % [mover, " (check)" if chess.in_check() else ""]


func show_message(text: String) -> void:
	_message.text = text


func show_replay(index: int, total: int) -> void:
	show_message("" if index < 0 else "Replay: move %d of %d    Left/Right: step    Esc: play on from here" % [index, total])


func show_flip(enabled: bool) -> void:
	_flip_button.text = "POV flip: %s (F)" % ("on" if enabled else "off")


func show_opponent(name: String) -> void:
	_opponent_button.text = "Opponent: %s (E)" % name


func show_highlights(enabled: bool) -> void:
	_highlights_on = enabled
	_hints.text = "Left-click: select / move    Right-drag: orbit    Wheel: zoom    H: highlights %s" \
			% ("on" if enabled else "off")


func _add_button(parent: Control, text: String, pressed_signal: Signal) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE # keep keyboard shortcuts for the board
	button.pressed.connect(func() -> void: pressed_signal.emit())
	parent.add_child(button)
	return button
