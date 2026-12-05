class_name SettingsPanel
extends CanvasLayer
## Settings: board toggles, sound and music volume. In a game it also leads back to the lobby.
## Edits a SettingsStore and reports through signals; never touches the game itself.

signal changed ## every setting applies at once
signal lobby_pressed
signal closed

var settings: SettingsStore

var _highlights: CheckBox
var _flip: CheckBox
var _volume: HSlider
var _music: HSlider
var _lobby: Button


func _ready() -> void:
	layer = 9 # above the lobby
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
	_highlights = _check(grid, "Move highlights (H)")
	_flip = _check(grid, "POV flip in Pass & Play (F)")
	_volume = _slider(grid, "Sound effects")
	_music = _slider(grid, "Piano music")

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_lobby = _button(row, "Back to lobby")
	_lobby.pressed.connect(func() -> void:
		hide()
		lobby_pressed.emit())
	_button(row, "Close").pressed.connect(close)

	_highlights.toggled.connect(func(on: bool) -> void:
		settings.highlights = on
		changed.emit())
	_flip.toggled.connect(func(on: bool) -> void:
		settings.flip = on
		changed.emit())
	_volume.value_changed.connect(func(v: float) -> void:
		settings.volume = v
		changed.emit())
	_music.value_changed.connect(func(v: float) -> void:
		settings.music = v
		changed.emit())


## Shows the panel with the current settings. `in_game` adds the way back to the lobby.
func open(store: SettingsStore, in_game: bool) -> void:
	settings = store
	_highlights.set_pressed_no_signal(settings.highlights)
	_flip.set_pressed_no_signal(settings.flip)
	_volume.set_value_no_signal(settings.volume)
	_music.set_value_no_signal(settings.music)
	_lobby.visible = in_game
	visible = true


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _slider(grid: GridContainer, text: String) -> HSlider:
	_add_label(grid, text)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(220, 0)
	slider.focus_mode = Control.FOCUS_NONE
	grid.add_child(slider)
	return slider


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
