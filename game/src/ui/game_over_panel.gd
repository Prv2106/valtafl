class_name GameOverPanel
extends CanvasLayer
## Result card shown when the game ends.

signal new_game_pressed
signal rewind_pressed
signal save_pressed

var _title: Label


func _ready() -> void:
	layer = 5
	visible = false
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_add_button(row, "New game", new_game_pressed)
	_add_button(row, "Rewind", rewind_pressed)
	_add_button(row, "Save replay", save_pressed)
	var close: Button = Button.new()
	close.text = "View board"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	row.add_child(close)


func open(text: String) -> void:
	_title.text = text
	visible = true


func _add_button(parent: Control, text: String, pressed_signal: Signal) -> void:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		hide()
		pressed_signal.emit())
	parent.add_child(button)
