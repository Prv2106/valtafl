class_name SettingsPanel
extends CanvasLayer
## Start menu and settings: opponent, side, board toggles and volume.
## Edits a SettingsStore and reports through signals; never touches the game itself.

signal changed ## a setting that applies at once (toggles, volume, opponent)
signal new_game_pressed ## start over with the chosen opponent and side
signal closed

var settings: SettingsStore

var _opponent: OptionButton
var _side: OptionButton
var _highlights: CheckBox
var _flip: CheckBox
var _volume: HSlider
var _engine_note: Label
var _resume: Button


func _ready() -> void:
	layer = 6
	visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.07, 0.96)
	style.border_color = Color(0.86, 0.72, 0.45, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title: Label = Label.new()
	title.text = "Valtafl"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	_opponent = _option(grid, "Opponent", ["Human (Pass & Play)", "Stockfish easy", "Stockfish medium", "Stockfish hard"])
	_side = _option(grid, "Play as (next game)", ["White", "Black"])
	_highlights = _check(grid, "Move highlights (H)")
	_flip = _check(grid, "POV flip in Pass & Play (F)")
	_add_label(grid, "Volume")
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.custom_minimum_size = Vector2(220, 0)
	_volume.focus_mode = Control.FOCUS_NONE
	grid.add_child(_volume)

	_engine_note = Label.new()
	_engine_note.modulate = Color(0.95, 0.6, 0.5)
	_engine_note.visible = false
	box.add_child(_engine_note)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var start: Button = _button(row, "New game")
	start.pressed.connect(func() -> void:
		hide()
		new_game_pressed.emit())
	_resume = _button(row, "Resume")
	_resume.pressed.connect(close)

	_opponent.item_selected.connect(func(i: int) -> void:
		settings.opponent = i - 1
		_side.disabled = settings.opponent < 0
		changed.emit())
	_side.item_selected.connect(func(i: int) -> void: settings.human_color = ChessPosition.BLACK if i == 1 else ChessPosition.WHITE)
	_highlights.toggled.connect(func(on: bool) -> void:
		settings.highlights = on
		changed.emit())
	_flip.toggled.connect(func(on: bool) -> void:
		settings.flip = on
		changed.emit())
	_volume.value_changed.connect(func(v: float) -> void:
		settings.volume = v
		changed.emit())


## Shows the panel with the current settings. `can_resume` is false on the start menu.
func open(store: SettingsStore, engine_available: bool, can_resume: bool = true) -> void:
	settings = store
	_opponent.select(settings.opponent + 1)
	for i: int in range(1, _opponent.item_count):
		_opponent.set_item_disabled(i, not engine_available)
	_side.select(1 if settings.human_color == ChessPosition.BLACK else 0)
	_side.disabled = settings.opponent < 0
	_highlights.set_pressed_no_signal(settings.highlights)
	_flip.set_pressed_no_signal(settings.flip)
	_volume.set_value_no_signal(settings.volume)
	_engine_note.text = "Stockfish was not found: only Pass & Play is available."
	_engine_note.visible = not engine_available
	_resume.visible = can_resume
	visible = true


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _resume.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _option(grid: GridContainer, text: String, items: Array[String]) -> OptionButton:
	_add_label(grid, text)
	var option: OptionButton = OptionButton.new()
	for item: String in items:
		option.add_item(item)
	option.focus_mode = Control.FOCUS_NONE
	grid.add_child(option)
	return option


func _check(grid: GridContainer, text: String) -> CheckBox:
	_add_label(grid, text)
	var check: CheckBox = CheckBox.new()
	check.focus_mode = Control.FOCUS_NONE
	grid.add_child(check)
	return check


func _add_label(grid: GridContainer, text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	grid.add_child(label)


func _button(row: HBoxContainer, text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(140, 44)
	button.focus_mode = Control.FOCUS_NONE
	row.add_child(button)
	return button
