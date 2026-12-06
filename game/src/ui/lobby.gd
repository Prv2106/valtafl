class_name Lobby
extends CanvasLayer
## Full-screen pre-game menu: start or resume a game, register players, standings and history.
## Reads a LeagueStore and edits only its player list; games are started by main through signals.

signal start_requested(white: String, black: String)
signal resume_requested(id: int)
signal replay_requested(id: int)
signal settings_requested
signal quit_requested

var store: LeagueStore
var engine_available: bool = true

var _white: OptionButton
var _black: OptionButton
var _play_error: Label
var _unfinished: ItemList
var _unfinished_ids: Array[int] = []
var _resume_button: Button
var _discard_button: Button
var _name_edit: LineEdit
var _player_error: Label
var _player_list: ItemList
var _standings: Tree
var _history: Tree
var _watch_button: Button
var _empty_unfinished: Label
var _empty_players: Label
var _empty_history: Label


func _ready() -> void:
	layer = 8
	visible = false
	var bg: ColorRect = ColorRect.new()
	bg.color = ValtaflTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 120)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	box.add_child(header)
	var title: Label = Label.new()
	title.text = "Valtafl"
	title.theme_type_variation = "DisplayLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var settings_button: Button = _button(header, "Settings")
	settings_button.theme_type_variation = "FlatButton"
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	var quit_button: Button = _button(header, "Quit")
	quit_button.theme_type_variation = "FlatButton"
	quit_button.pressed.connect(func() -> void: quit_requested.emit())

	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	_build_play(tabs)
	_build_players(tabs)
	_build_standings(tabs)
	_build_history(tabs)
	tabs.tab_changed.connect(func(_i: int) -> void: refresh())


func open(league: LeagueStore, engine_ok: bool) -> void:
	store = league
	engine_available = engine_ok
	refresh()
	visible = true


## Shows a problem on the Play tab (a game that cannot be resumed, for instance).
func show_error(text: String) -> void:
	_play_error.text = text


## Rebuilds every list from the store.
func refresh() -> void:
	if store == null:
		return
	for option: OptionButton in [_white, _black]:
		var previous: String = option.get_item_text(option.selected) if option.selected >= 0 else ""
		option.clear()
		for name: String in store.players:
			option.add_item(name)
		for i: int in LeagueStore.ENGINES.size():
			option.add_item(LeagueStore.ENGINES[i])
			option.set_item_disabled(option.item_count - 1, not engine_available)
		for i: int in option.item_count:
			if option.get_item_text(i) == previous:
				option.select(i)
	if _white.selected == _black.selected and _black.item_count > 1 and store.players.size() > 1:
		_black.select(1)
	_play_error.text = "" if not store.players.is_empty() else "Register a player in the Players tab to start."

	_unfinished.clear()
	_unfinished_ids.clear()
	for game: Dictionary in store.unfinished():
		var plies: int = (game["moves"] as Array).size()
		_unfinished.add_item("%s   %s vs %s   (%d %s)" % [_short_date(game), game["white"], game["black"], plies, "move" if plies == 1 else "moves"])
		_unfinished_ids.append(game["id"] as int)
	_resume_button.disabled = true
	_discard_button.disabled = true
	_empty_unfinished.visible = _unfinished_ids.is_empty()

	_player_list.clear()
	for name: String in store.players:
		_player_list.add_item(name)
	_empty_players.visible = store.players.is_empty()

	_standings.clear()
	var root: TreeItem = _standings.create_item()
	var rank: int = 1
	for row: Dictionary in store.standings():
		var item: TreeItem = _standings.create_item(root)
		var cells: Array = [rank, row["name"], row["elo"], row["played"], row["wins"], row["draws"], row["losses"]]
		for c: int in cells.size():
			item.set_text(c, str(cells[c]))
		rank += 1

	_history.clear()
	var hroot: TreeItem = _history.create_item()
	for game: Dictionary in store.finished():
		var item: TreeItem = _history.create_item(hroot)
		var cells: Array = [_short_date(game), game["white"], game["black"], game["result"], game["reason"]]
		for c: int in cells.size():
			item.set_text(c, str(cells[c]))
		item.set_metadata(0, game["id"])
	_watch_button.disabled = true
	_empty_history.visible = store.finished().is_empty()


func _build_play(tabs: TabContainer) -> void:
	var page: VBoxContainer = _page(tabs, "Play")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	page.add_child(grid)
	_white = _option(grid, "White")
	_black = _option(grid, "Black")
	var start: Button = _button(page, "Start game")
	start.theme_type_variation = "AccentButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	start.pressed.connect(_on_start)
	_play_error = _error_label(page)

	var resume_title: Label = Label.new()
	resume_title.text = "Unfinished games"
	resume_title.theme_type_variation = "SectionLabel"
	page.add_child(resume_title)
	_unfinished = ItemList.new()
	_unfinished.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_unfinished)
	_empty_unfinished = _empty_hint(_unfinished, "No unfinished games. A game you leave before the end waits here.")
	var row: HBoxContainer = HBoxContainer.new()
	page.add_child(row)
	_resume_button = _button(row, "Resume")
	_discard_button = _button(row, "Discard")
	_unfinished.item_selected.connect(func(_i: int) -> void:
		_resume_button.disabled = false
		_discard_button.disabled = false)
	_unfinished.item_activated.connect(func(i: int) -> void: resume_requested.emit(_unfinished_ids[i]))
	_resume_button.pressed.connect(func() -> void:
		var sel: PackedInt32Array = _unfinished.get_selected_items()
		if not sel.is_empty():
			resume_requested.emit(_unfinished_ids[sel[0]]))
	_discard_button.pressed.connect(func() -> void:
		var sel: PackedInt32Array = _unfinished.get_selected_items()
		if not sel.is_empty():
			store.remove_game(_unfinished_ids[sel[0]])
			store.save()
			refresh())


func _build_players(tabs: TabContainer) -> void:
	var page: VBoxContainer = _page(tabs, "Players")
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "New player name"
	_name_edit.max_length = LeagueStore.MAX_NAME
	_name_edit.custom_minimum_size = Vector2(320, 0)
	row.add_child(_name_edit)
	var add: Button = _button(row, "Register")
	add.pressed.connect(_on_register)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_register())
	_player_error = _error_label(page)
	_player_list = ItemList.new()
	_player_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_player_list)
	_empty_players = _empty_hint(_player_list, "No players yet. Type a name above to register the first one.")


func _build_standings(tabs: TabContainer) -> void:
	var page: VBoxContainer = _page(tabs, "Leaderboard")
	_standings = _tree(page, ["#", "Player", "Elo", "Games", "W", "D", "L"], [60, 0, 100, 110, 70, 70, 70])
	var note: Label = Label.new()
	note.text = "Everyone starts at 1200. Stockfish counts as 800 / 1400 / 2000 (easy / medium / hard)."
	note.theme_type_variation = "CaptionLabel"
	page.add_child(note)


func _build_history(tabs: TabContainer) -> void:
	var page: VBoxContainer = _page(tabs, "History")
	_history = _tree(page, ["Date", "White", "Black", "Result", "How it ended"], [220, 0, 0, 110, 0])
	_empty_history = _empty_hint(_history, "No finished games yet. Every game you finish is listed here with its replay.")
	_watch_button = _button(page, "Watch replay")
	_watch_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_history.item_selected.connect(func() -> void: _watch_button.disabled = false)
	_history.item_activated.connect(_on_watch)
	_watch_button.pressed.connect(_on_watch)


func _on_start() -> void:
	if _white.selected < 0 or _black.selected < 0:
		_play_error.text = "Register a player in the Players tab to start."
		return
	var white: String = _white.get_item_text(_white.selected)
	var black: String = _black.get_item_text(_black.selected)
	if white == black:
		_play_error.text = "Pick two different players."
	elif LeagueStore.engine_level(white) >= 0 and LeagueStore.engine_level(black) >= 0:
		_play_error.text = "At least one side must be a player."
	else:
		_play_error.text = ""
		start_requested.emit(white, black)


func _on_register() -> void:
	var error: String = store.add_player(_name_edit.text)
	_player_error.text = error
	if error.is_empty():
		_name_edit.clear()
		store.save()
		refresh()


func _on_watch() -> void:
	var item: TreeItem = _history.get_selected()
	if item != null:
		replay_requested.emit(item.get_metadata(0) as int)


static func _short_date(game: Dictionary) -> String:
	return (game["date"] as String).left(16)


func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = title
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	tabs.add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	return page


func _option(grid: GridContainer, text: String) -> OptionButton:
	var label: Label = Label.new()
	label.text = text
	grid.add_child(label)
	var option: OptionButton = OptionButton.new()
	option.custom_minimum_size = Vector2(320, 0)
	grid.add_child(option)
	return option


## `widths`: fixed width per column, 0 = share the remaining space.
func _tree(page: VBoxContainer, columns: Array[String], widths: Array[int]) -> Tree:
	var tree: Tree = Tree.new()
	tree.columns = columns.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_ROW
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c: int in columns.size():
		tree.set_column_title(c, columns[c])
		tree.set_column_expand(c, widths[c] == 0)
		tree.set_column_custom_minimum_width(c, widths[c] if widths[c] > 0 else 160)
		tree.set_column_clip_content(c, widths[c] == 0)
	page.add_child(tree)
	return tree


## A quiet line centred inside an empty list.
func _empty_hint(list: Control, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = "CaptionLabel"
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(label)
	return label


func _error_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = "ErrorLabel"
	parent.add_child(label)
	return label


func _button(parent: Control, text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 48)
	parent.add_child(button)
	return button
