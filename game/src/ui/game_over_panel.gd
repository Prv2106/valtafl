class_name GameOverPanel
extends CanvasLayer
## Result card shown when the game ends.

signal new_game_pressed
signal rewind_pressed
signal save_pressed

var _title: Label
var _panel: PanelContainer
var _scrim: ColorRect


func _ready() -> void:
	layer = 5
	visible = false
	var scrim: ColorRect = ColorRect.new()
	_scrim = scrim
	scrim.color = Color(ValtaflTheme.SCRIM, 0.35) # lighter than menus: the final position stays readable
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	_panel = panel
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.theme_type_variation = "ModalPanel"
	panel.add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_add_button(row, "Rematch", new_game_pressed).theme_type_variation = "AccentButton"
	_add_button(row, "Take back", rewind_pressed)
	_add_button(row, "Save replay", save_pressed)
	var close: Button = Button.new()
	close.text = "View board"
	close.theme_type_variation = "FlatButton"
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(hide)
	row.add_child(close)


func open(text: String) -> void:
	_title.text = text
	visible = true
	UiMotion.pop_in(_panel, _scrim)


func _add_button(parent: Control, text: String, pressed_signal: Signal) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120, 44)
	button.pressed.connect(func() -> void:
		hide()
		pressed_signal.emit())
	parent.add_child(button)
	return button
