class_name Lobby
extends CanvasLayer
## Main menu over the live board: a glass rail on the left (pages, music, settings, quit) and
## one page beside it. New game, Games (in progress and finished, with actions on every row),
## Players and Leaderboard. Reads a LeagueStore and edits only its players and unfinished games;
## games are started by main through signals.

signal start_requested(white: String, black: String)
signal resume_requested(id: int)
signal replay_requested(id: int)
signal settings_requested
signal music_toggled
signal quit_requested

enum Page { PLAY, GAMES, PLAYERS, LEADERBOARD }

const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const CONTINUE_ROWS: int = 2

var store: LeagueStore
var engine_available: bool = true

var _rail: PanelContainer
var _content: Control
var _pages: Array[PanelContainer] = []
var _nav: Array[Button] = []
var _page: Page = Page.PLAY
var _games_count: Label
var _music_button: Button

var _white: OptionButton
var _black: OptionButton
var _play_error: Label
var _continue_box: VBoxContainer
var _continue_rows: VBoxContainer

var _show_finished: bool = false
var _tab_running: Button
var _tab_finished: Button
var _game_rows: VBoxContainer
var _games_empty: Label

var _name_edit: LineEdit
var _player_error: Label
var _player_rows: VBoxContainer
var _players_empty: Label
var _standings: Tree


func _ready() -> void:
	layer = 8
	visible = false
	var root: MarginContainer = MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		root.add_theme_constant_override("margin_" + side, ValtaflTheme.px(16))
	add_child(root)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", ValtaflTheme.px(16))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	_rail = _glass_panel(row)
	_rail.custom_minimum_size.x = ValtaflTheme.px(196)
	_build_rail()
	_content = Control.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_content)
	_build_play()
	_build_games()
	_build_players()
	_build_leaderboard()
	_show_page(Page.PLAY, false)


func open(league: LeagueStore, engine_ok: bool) -> void:
	store = league
	engine_available = engine_ok
	refresh()
	visible = true


## Shows a problem on the New game page (a game that cannot be resumed, for instance).
func show_error(text: String) -> void:
	_show_page(Page.PLAY)
	_play_error.text = text


func show_music(on: bool) -> void:
	_music_button.set_pressed_no_signal(on)
	_music_button.text = "Music on" if on else "Music off"


## Rail and page fade in one after the other; used when the opening splash hands over.
func reveal() -> void:
	for item: CanvasItem in [_rail, _pages[_page]]:
		item.modulate.a = 0.0
	if UiMotion.reduced():
		_rail.modulate.a = 1.0
		_pages[_page].modulate.a = 1.0
		return
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(_rail, "modulate:a", 1.0, 0.8)
	tween.tween_property(_pages[_page], "modulate:a", 1.0, 0.9).set_delay(0.45)


## Where the rail shows the logo, so the splash can land its logo there.
func logo_rect() -> Rect2:
	var logo: Control = _rail.find_child("Logo", true, false) as Control
	return logo.get_global_rect() if logo != null else Rect2()


## Rebuilds every page from the store.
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
	_play_error.text = "" if not store.players.is_empty() else "Add a player on the Players page to start."

	var running: Array[Dictionary] = store.unfinished()
	var finished: Array[Dictionary] = store.finished()
	_games_count.text = str(running.size()) if not running.is_empty() else ""
	_tab_running.text = "In progress  %d" % running.size()
	_tab_finished.text = "Finished  %d" % finished.size()

	_clear(_continue_rows)
	for i: int in mini(running.size(), CONTINUE_ROWS):
		_running_row(_continue_rows, running[i], false)
	_continue_box.visible = not running.is_empty()

	_clear(_game_rows)
	for game: Dictionary in (finished if _show_finished else running):
		if _show_finished:
			_finished_row(_game_rows, game)
		else:
			_running_row(_game_rows, game, true)
	_set_empty(_game_rows, _games_empty)
	_games_empty.text = "No finished games yet. Every game you finish is kept here, ready to watch again." \
			if _show_finished else "Nothing in progress. A game you leave before the end waits here."

	var stats: Dictionary = {}
	for row: Dictionary in store.standings():
		stats[row["name"]] = row
	_clear(_player_rows)
	for name: String in store.players:
		_player_row(name, stats.get(name, {}) as Dictionary)
	_set_empty(_player_rows, _players_empty)

	_standings.clear()
	var root: TreeItem = _standings.create_item()
	var rank: int = 1
	for row: Dictionary in store.standings():
		var item: TreeItem = _standings.create_item(root)
		var cells: Array = [rank, row["name"], roundi(row["elo"] as float), row["played"], row["wins"], row["draws"], row["losses"]]
		for c: int in cells.size():
			item.set_text(c, str(cells[c]))
			if c != 1:
				item.set_text_alignment(c, HORIZONTAL_ALIGNMENT_RIGHT)
		rank += 1


# --- Rail ------------------------------------------------------------------------------

func _build_rail() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", ValtaflTheme.px(4))
	_rail.add_child(box)
	var brand: HBoxContainer = HBoxContainer.new()
	brand.add_theme_constant_override("separation", ValtaflTheme.px(8))
	box.add_child(brand)
	var logo: TextureRect = TextureRect.new()
	logo.name = "Logo"
	logo.texture = Splash.LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2.ONE * ValtaflTheme.px(48)
	brand.add_child(logo)
	var title: Label = Label.new()
	title.text = "Valtafl"
	title.theme_type_variation = "BrandLabel"
	brand.add_child(title)
	_gap(box, 24)

	var group: ButtonGroup = ButtonGroup.new()
	for page: Page in [Page.PLAY, Page.GAMES, Page.PLAYERS, Page.LEADERBOARD]:
		var nav: Button = _nav_button(box, ["New game", "Games", "Players", "Leaderboard"][page] as String)
		nav.button_group = group
		nav.pressed.connect(_show_page.bind(page))
		_nav.append(nav)
	_games_count = Label.new()
	_games_count.theme_type_variation = "CaptionLabel"
	_games_count.tooltip_text = "Games in progress"
	_games_count.set_anchors_preset(Control.PRESET_FULL_RECT)
	_games_count.offset_right = -ValtaflTheme.px(16)
	_games_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_games_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_games_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav[Page.GAMES].add_child(_games_count)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_music_button = _button(box, "Music on")
	_music_button.toggle_mode = true
	_music_button.tooltip_text = "Turn the piano music on or off. Set its volume in Settings."
	_music_button.pressed.connect(func() -> void: music_toggled.emit())
	_gap(box, 4)
	_nav_button(box, "Settings", false).pressed.connect(func() -> void: settings_requested.emit())
	_nav_button(box, "Quit", false).pressed.connect(func() -> void: quit_requested.emit())


func _show_page(page: Page, animate: bool = true) -> void:
	_page = page
	for i: int in _nav.size():
		_nav[i].set_pressed_no_signal(i == page)
	for i: int in _pages.size():
		_pages[i].visible = i == page
	if animate and not UiMotion.reduced():
		var shown: PanelContainer = _pages[page]
		shown.modulate.a = 0.0
		create_tween().tween_property(shown, "modulate:a", 1.0, UiMotion.ENTER).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


# --- Pages -----------------------------------------------------------------------------

func _build_play() -> void:
	var page: VBoxContainer = _new_page("New game", "Two players at this computer, or one of them against Stockfish.", false)
	var seats: GridContainer = GridContainer.new()
	seats.columns = 2
	seats.add_theme_constant_override("h_separation", ValtaflTheme.px(16))
	seats.add_theme_constant_override("v_separation", ValtaflTheme.px(8))
	page.add_child(seats)
	_white = _seat(seats, "White")
	_black = _seat(seats, "Black")
	var swap_row: HBoxContainer = HBoxContainer.new()
	swap_row.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(swap_row)
	var swap: Button = _button(swap_row, "Swap sides")
	swap.theme_type_variation = "FlatButton"
	swap.tooltip_text = "Exchange White and Black"
	swap.pressed.connect(_on_swap)
	var start: Button = _button(page, "Start game")
	start.theme_type_variation = "AccentButton"
	start.custom_minimum_size.y = ValtaflTheme.px(44)
	start.pressed.connect(_on_start)
	_play_error = _label(page, "", "ErrorLabel")

	_continue_box = VBoxContainer.new()
	_continue_box.add_theme_constant_override("separation", ValtaflTheme.px(8))
	page.add_child(_continue_box)
	_gap(_continue_box, 16)
	var head: HBoxContainer = HBoxContainer.new()
	_continue_box.add_child(head)
	var title: Label = _label(head, "Continue a game", "SectionLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all: Button = _button(head, "All games")
	all.theme_type_variation = "FlatButton"
	all.pressed.connect(_show_page.bind(Page.GAMES))
	_continue_rows = VBoxContainer.new()
	_continue_rows.add_theme_constant_override("separation", ValtaflTheme.px(8))
	_continue_box.add_child(_continue_rows)


func _build_games() -> void:
	var page: VBoxContainer = _new_page("Games", "", true)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", ValtaflTheme.px(4))
	page.add_child(tabs)
	var group: ButtonGroup = ButtonGroup.new()
	_tab_running = _nav_button(tabs, "In progress")
	_tab_finished = _nav_button(tabs, "Finished")
	for tab: Button in [_tab_running, _tab_finished]:
		tab.button_group = group
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.pressed.connect(func() -> void:
			_show_finished = tab == _tab_finished
			_tab_running.set_pressed_no_signal(not _show_finished)
			_tab_finished.set_pressed_no_signal(_show_finished)
			refresh())
	_tab_running.set_pressed_no_signal(true)
	_game_rows = _scroll_rows(page)
	_games_empty = _empty_hint(page)


func _build_players() -> void:
	var page: VBoxContainer = _new_page("Players", "Everyone who plays here. Names appear in New game and on the leaderboard.", true)
	var add_row: HBoxContainer = HBoxContainer.new()
	add_row.add_theme_constant_override("separation", ValtaflTheme.px(8))
	page.add_child(add_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name"
	_name_edit.max_length = LeagueStore.MAX_NAME
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size.y = ValtaflTheme.px(36)
	add_row.add_child(_name_edit)
	var add: Button = _button(add_row, "Add player")
	add.pressed.connect(_on_register)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_register())
	_player_error = _label(page, "", "ErrorLabel")
	_player_rows = _scroll_rows(page)
	_players_empty = _empty_hint(page)
	_players_empty.text = "No players yet. Type a name above to add the first one."


func _build_leaderboard() -> void:
	var page: VBoxContainer = _new_page("Leaderboard", "Everyone starts at 1200 Elo. Stockfish counts as 800, 1400 or 2000 (easy, medium, hard). W, D, L: won, drawn, lost.", true)
	_standings = Tree.new()
	var titles: Array[String] = ["#", "Player", "Elo", "Games", "W", "D", "L"]
	var widths: Array[int] = [32, 0, 56, 64, 40, 40, 40]
	_standings.columns = titles.size()
	_standings.column_titles_visible = true
	_standings.hide_root = true
	_standings.select_mode = Tree.SELECT_ROW
	_standings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c: int in titles.size():
		_standings.set_column_title(c, titles[c])
		_standings.set_column_expand(c, widths[c] == 0)
		_standings.set_column_custom_minimum_width(c, ValtaflTheme.px(widths[c] if widths[c] > 0 else 100))
		if c != 1:
			_standings.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_RIGHT)
	page.add_child(_standings)


# --- Rows ------------------------------------------------------------------------------

func _running_row(parent: Control, game: Dictionary, with_discard: bool) -> void:
	var plies: int = (game["moves"] as Array).size()
	var meta: String = "%d %s  ·  %s" % [plies, "move" if plies == 1 else "moves", _nice_date(game)]
	var actions: HBoxContainer = _row(parent, "%s vs %s" % [game["white"], game["black"]], meta)
	var id: int = game["id"] as int
	if with_discard:
		var discard: Button = _button(actions, "Discard")
		discard.theme_type_variation = "FlatButton"
		discard.tooltip_text = "Delete this unfinished game"
		discard.pressed.connect(func() -> void:
			if discard.theme_type_variation != "DangerButton":
				discard.theme_type_variation = "DangerButton" # ask once more before deleting for good
				discard.text = "Delete for good"
				get_tree().create_timer(4.0).timeout.connect(func() -> void:
					if is_instance_valid(discard):
						discard.theme_type_variation = "FlatButton"
						discard.text = "Discard")
				return
			store.remove_game(id)
			store.save()
			refresh())
	var resume: Button = _button(actions, "Resume")
	resume.pressed.connect(func() -> void: resume_requested.emit(id))


func _finished_row(parent: Control, game: Dictionary) -> void:
	var outcome: String = "Draw"
	match game["result"]:
		"1-0":
			outcome = "%s won" % game["white"]
		"0-1":
			outcome = "%s won" % game["black"]
	var how: String = (game["reason"] as String).get_slice(":", 0)
	if game["result"] == "1/2-1/2" and not how.is_empty():
		outcome = how
	elif not how.is_empty():
		outcome += "  ·  " + how
	var plies: int = (game["moves"] as Array).size()
	var actions: HBoxContainer = _row(parent, "%s vs %s" % [game["white"], game["black"]],
			"%s  ·  %d moves  ·  %s" % [outcome, plies, _nice_date(game)])
	var watch: Button = _button(actions, "Watch replay")
	var id: int = game["id"] as int
	watch.pressed.connect(func() -> void: replay_requested.emit(id))


func _player_row(name: String, stats: Dictionary) -> void:
	var meta: String = "No games yet"
	if not stats.is_empty() and (stats["played"] as int) > 0:
		meta = "%d Elo  ·  %d %s  ·  %d won, %d drawn, %d lost" % [roundi(stats["elo"] as float), stats["played"],
				"game" if stats["played"] == 1 else "games", stats["wins"], stats["draws"], stats["losses"]]
	var actions: HBoxContainer = _row(_player_rows, name, meta)
	var play: Button = _button(actions, "Play as White")
	play.theme_type_variation = "FlatButton"
	play.pressed.connect(func() -> void:
		for i: int in _white.item_count:
			if _white.get_item_text(i) == name:
				_white.select(i)
		_show_page(Page.PLAY))


## One list row: title and a quiet meta line on the left, buttons on the right (returned).
func _row(parent: Control, title: String, meta: String) -> HBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = "RowPanel"
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", ValtaflTheme.px(12))
	panel.add_child(row)
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_label(text, title, "")
	_label(text, meta, "CaptionLabel").text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", ValtaflTheme.px(8))
	actions.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(actions)
	return actions


# --- Actions ---------------------------------------------------------------------------

func _on_start() -> void:
	if _white.selected < 0 or _black.selected < 0:
		_play_error.text = "Add a player on the Players page to start."
		return
	var white: String = _white.get_item_text(_white.selected)
	var black: String = _black.get_item_text(_black.selected)
	if white == black:
		_play_error.text = "Pick two different players."
	elif LeagueStore.engine_level(white) >= 0 and LeagueStore.engine_level(black) >= 0:
		_play_error.text = "At least one side must be a person."
	else:
		_play_error.text = ""
		start_requested.emit(white, black)


func _on_swap() -> void:
	var w: int = _white.selected
	_white.select(_black.selected)
	_black.select(w)


func _on_register() -> void:
	var error: String = store.add_player(_name_edit.text)
	_player_error.text = error
	if error.is_empty():
		_name_edit.clear()
		store.save()
		refresh()


## "2026-12-07 23:00:12" -> "7 Dec, 23:00"
static func _nice_date(game: Dictionary) -> String:
	var date: String = game["date"] as String
	var month: int = date.substr(5, 2).to_int()
	if date.length() < 16 or month < 1 or month > 12:
		return date
	return "%d %s, %s" % [date.substr(8, 2).to_int(), MONTHS[month - 1], date.substr(11, 5)]


# --- Building blocks -------------------------------------------------------------------

## A page: glass panel at the left of the content area, title, optional intro line.
func _new_page(title: String, intro: String, tall: bool) -> VBoxContainer:
	var panel: PanelContainer = _glass_panel(_content)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE if tall else Control.PRESET_TOP_LEFT)
	panel.custom_minimum_size.x = ValtaflTheme.px(440)
	_pages.append(panel)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", ValtaflTheme.px(12))
	panel.add_child(page)
	_label(page, title, "TitleLabel")
	if not intro.is_empty():
		_label(page, intro, "CaptionLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gap(page, 4)
	return page


func _glass_panel(parent: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var glass: ShaderMaterial = ValtaflTheme.glass_material()
	panel.theme_type_variation = "GlassPanel" if glass != null else "PanelContainer"
	panel.material = glass
	parent.add_child(panel)
	return panel


func _seat(grid: GridContainer, side: String) -> OptionButton:
	_label(grid, side, "")
	var option: OptionButton = OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size.y = ValtaflTheme.px(36)
	option.tooltip_text = "Who plays %s" % side
	grid.add_child(option)
	return option


func _scroll_rows(page: VBoxContainer) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", ValtaflTheme.px(8))
	scroll.add_child(rows)
	return rows


## A quiet line that takes the list's place while the list is empty (see _set_empty).
func _empty_hint(page: VBoxContainer) -> Label:
	var label: Label = _label(page, "", "CaptionLabel")
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _set_empty(rows: VBoxContainer, hint: Label) -> void:
	var empty: bool = rows.get_child_count() == 0
	hint.visible = empty
	(rows.get_parent() as Control).visible = not empty


func _nav_button(parent: Control, text: String, toggle: bool = true) -> Button:
	var button: Button = _button(parent, text)
	button.theme_type_variation = "NavButton"
	button.toggle_mode = toggle
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return button


func _button(parent: Control, text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = ValtaflTheme.px(32) # 44 px at the 1.4 scale
	parent.add_child(button)
	return button


func _label(parent: Control, text: String, variation: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	if not variation.is_empty():
		label.theme_type_variation = variation
	parent.add_child(label)
	return label


func _gap(parent: Control, height: int) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = ValtaflTheme.px(height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)


static func _clear(box: Node) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
