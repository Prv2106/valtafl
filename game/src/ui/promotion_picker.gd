class_name PromotionPicker
extends CanvasLayer
## Modal choice of the promotion piece. Emits picked(type) or cancelled.

signal picked(piece_type: int)
signal cancelled

const _CHOICES: Array[Array] = [
	["Queen", ChessPosition.QUEEN],
	["Rook", ChessPosition.ROOK],
	["Bishop", ChessPosition.BISHOP],
	["Knight", ChessPosition.KNIGHT],
]


func _ready() -> void:
	layer = 10
	visible = false
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "Promote to"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for choice: Array in _CHOICES:
		var button: Button = Button.new()
		button.text = choice[0]
		button.custom_minimum_size = Vector2(110, 48)
		var piece_type: int = choice[1]
		button.pressed.connect(_on_pick.bind(piece_type))
		row.add_child(button)
	var cancel: Button = Button.new()
	cancel.text = "Cancel (Esc)"
	cancel.pressed.connect(_on_cancel)
	box.add_child(cancel)


func open() -> void:
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel()


func _on_pick(piece_type: int) -> void:
	visible = false
	picked.emit(piece_type)


func _on_cancel() -> void:
	visible = false
	cancelled.emit()
