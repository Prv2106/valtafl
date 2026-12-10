class_name Hud
extends CanvasLayer
## Turn and game status, action buttons and control hints. Reads core state; never changes it.

signal new_game_pressed
signal rewind_pressed
signal forward_pressed
signal save_pressed
signal load_pressed
signal flip_pressed
signal menu_pressed
signal music_pressed

var _status: Label
var _message: Label
var _hints: Label
var _flip_button: Button
var _music_button: Button
var _rewind_button: Button
var _forward_button: Button
var _highlights_on: bool = true


func _ready() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, ValtaflTheme.px(16))
	add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)

	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", ValtaflTheme.px(16))
	box.add_child(top)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	top.add_child(titles)
	_status = Label.new()
	_status.theme_type_variation = "TitleLabel"
	titles.add_child(_status)
	_message = Label.new()
	_message.theme_type_variation = "SectionLabel"
	titles.add_child(_message)

	var bar: PanelContainer = PanelContainer.new()
	bar.theme_type_variation = "BarPanel"
	bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(bar)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", ValtaflTheme.px(4))
	bar.add_child(buttons)
	_rewind_button = _add_button(buttons, "Undo", "Take back the last move (U or Left arrow)", rewind_pressed)
	_forward_button = _add_button(buttons, "Redo", "Replay the move you took back (R or Right arrow)", forward_pressed)
	_flip_button = _add_button(buttons, "", "Turn the board to the side to move after each move (F)", flip_pressed)
	_add_button(buttons, "Save", "Save this game as PGN and JSON (S)", save_pressed)
	_add_button(buttons, "Load", "Open a saved replay (L)", load_pressed)
	_add_button(buttons, "New game", "Start again with the same players (N)", new_game_pressed)
	_music_button = _add_button(buttons, "", "Turn the piano music on or off", music_pressed)
	_add_button(buttons, "Menu", "Settings and the way back to the lobby (M)", menu_pressed)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var hint_bar: PanelContainer = PanelContainer.new()
	hint_bar.theme_type_variation = "BarPanel"
	hint_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hint_bar)
	_hints = Label.new()
	_hints.theme_type_variation = "CaptionLabel"
	hint_bar.add_child(_hints)
	show_flip(true)
	show_highlights(true)


func show_position(chess: ChessPosition, can_redo: bool = false) -> void:
	_status.text = status_text(chess)
	_rewind_button.disabled = not chess.can_undo()
	_forward_button.disabled = not can_redo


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
	show_message("" if index < 0 else "Replay, move %d of %d  ·  Left and Right arrows to step  ·  Esc to leave" % [index, total])


func show_flip(enabled: bool) -> void:
	_flip_button.text = "Flip: %s" % ("on" if enabled else "off")


func show_music(on: bool) -> void:
	_music_button.text = "Music: %s" % ("on" if on else "off")


func show_highlights(enabled: bool) -> void:
	_highlights_on = enabled
	_hints.text = "Click a piece, then a square  ·  Right-drag to orbit  ·  Scroll to zoom  ·  Highlights %s (H)" \
			% ("on" if enabled else "off")


func _add_button(parent: Control, text: String, tip: String, pressed_signal: Signal) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.tooltip_text = tip
	button.theme_type_variation = "FlatButton"
	button.focus_mode = Control.FOCUS_NONE # keep keyboard shortcuts for the board
	button.custom_minimum_size = Vector2(0, ValtaflTheme.px(32))
	button.pressed.connect(func() -> void: pressed_signal.emit())
	parent.add_child(button)
	return button
