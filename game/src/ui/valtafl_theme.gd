class_name ValtaflTheme
extends RefCounted
## The one Theme every screen uses, built from the tokens in DESIGN.md. UI code asks for
## type variations ("TitleLabel", "AccentButton"...) instead of overriding colours or sizes.

const BG: Color = Color("#14110F")
const SURFACE: Color = Color("#1E1A17")
const SURFACE_RAISED: Color = Color("#2A2420")
const SURFACE_HOVER: Color = Color("#342C27")
const LINE: Color = Color("#3A322C")
const TEXT: Color = Color("#EDE4D6")
const TEXT_MUTED: Color = Color("#A89C8C")
const TEXT_DISABLED: Color = Color("#6E6459")
const ACCENT: Color = Color("#D4A55A")
const ACCENT_HOVER: Color = Color("#E0B670")
const ACCENT_TEXT: Color = Color("#1B1510")
const DANGER: Color = Color("#D9644A")
const SCRIM: Color = Color(0, 0, 0, 0.6)
const GLASS_ALPHA: float = 0.74 ## tint of the glass panels over the blurred board

const SCALE: float = 1.4 ## matches gui/theme/default_theme_scale, which a custom theme does not get
const DISPLAY: int = 40
const TITLE: int = 28
const BODY: int = 18
const CAPTION: int = 15


const GLASS_SHADER: String = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float tint_alpha = 0.74;
void fragment() {
	vec2 o = SCREEN_PIXEL_SIZE * 10.0;
	vec3 b = textureLod(screen_tex, SCREEN_UV, 4.0).rgb * 0.36;
	b += textureLod(screen_tex, SCREEN_UV + vec2(o.x, o.y), 4.0).rgb * 0.16;
	b += textureLod(screen_tex, SCREEN_UV + vec2(-o.x, o.y), 4.0).rgb * 0.16;
	b += textureLod(screen_tex, SCREEN_UV + vec2(o.x, -o.y), 4.0).rgb * 0.16;
	b += textureLod(screen_tex, SCREEN_UV + vec2(-o.x, -o.y), 4.0).rgb * 0.16;
	float cover = clamp(COLOR.a / tint_alpha, 0.0, 1.0);
	COLOR = vec4(mix(b, COLOR.rgb, clamp(COLOR.a, 0.0, 1.0)), cover);
}
"""

static var _glass: ShaderMaterial
static var _no_glass: int = -1


static func px(value: float) -> int:
	return roundi(value * SCALE)


static func build() -> Theme:
	var t: Theme = Theme.new()
	t.default_font_size = px(BODY)

	for type: String in ["Label", "Button", "OptionButton", "CheckBox", "LineEdit", "ItemList", "Tree", "TabContainer", "PopupMenu"]:
		t.set_color("font_color", type, TEXT)
	t.set_color("font_disabled_color", "Button", TEXT_DISABLED)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)

	_variation_label(t, "DisplayLabel", DISPLAY, ACCENT)
	_variation_label(t, "TitleLabel", TITLE, TEXT)
	_variation_label(t, "SectionLabel", BODY, TEXT_MUTED)
	_variation_label(t, "CaptionLabel", CAPTION, TEXT_MUTED)
	_variation_label(t, "ErrorLabel", CAPTION, DANGER)

	# Buttons: raised surface; AccentButton is the one primary action per screen.
	_button_styles(t, "Button", SURFACE_RAISED, SURFACE_HOVER, LINE)
	for type: String in ["OptionButton"]:
		_button_styles(t, type, SURFACE_RAISED, SURFACE_HOVER, LINE)
	t.set_type_variation("AccentButton", "Button")
	_button_styles(t, "AccentButton", ACCENT, ACCENT_HOVER, ACCENT)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "AccentButton", ACCENT_TEXT)
	t.set_type_variation("FlatButton", "Button")
	_button_styles(t, "FlatButton", Color(0, 0, 0, 0), SURFACE_RAISED, Color(0, 0, 0, 0))
	t.set_color("font_color", "FlatButton", TEXT_MUTED)
	t.set_color("font_hover_color", "FlatButton", TEXT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckBox", _focus())
	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_icon("checked", "CheckBox", _check_icon(true))
	t.set_icon("unchecked_disabled", "CheckBox", _check_icon(false))
	t.set_icon("checked_disabled", "CheckBox", _check_icon(true))

	# Panels and containers.
	t.set_stylebox("panel", "PanelContainer", _box(SURFACE, LINE, 10, 24))
	t.set_type_variation("ModalPanel", "PanelContainer")
	var modal: StyleBoxFlat = _box(SURFACE, LINE, 10, 24)
	modal.shadow_color = Color(0, 0, 0, 0.4)
	modal.shadow_size = px(8)
	t.set_stylebox("panel", "ModalPanel", modal)
	t.set_type_variation("BarPanel", "PanelContainer")
	t.set_stylebox("panel", "BarPanel", _box(Color(SURFACE, 0.92), LINE, 10, 8))
	t.set_stylebox("panel", "TabContainer", _box(SURFACE, LINE, 10, 24))
	t.set_stylebox("tab_selected", "TabContainer", _tab(SURFACE, ACCENT))
	t.set_stylebox("tab_unselected", "TabContainer", _tab(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	t.set_stylebox("tab_hovered", "TabContainer", _tab(SURFACE_RAISED, Color(0, 0, 0, 0)))
	t.set_stylebox("tab_focus", "TabContainer", _focus())
	t.set_color("font_selected_color", "TabContainer", TEXT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)
	t.set_color("font_hovered_color", "TabContainer", TEXT)

	# Inputs and lists.
	t.set_stylebox("normal", "LineEdit", _box(SURFACE_RAISED, LINE, 6, 12))
	t.set_stylebox("focus", "LineEdit", _focus())
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", ACCENT)
	for type: String in ["ItemList", "Tree"]:
		t.set_stylebox("panel", type, _box(BG, LINE, 6, 8))
		t.set_stylebox("focus", type, _focus())
		t.set_stylebox("selected", type, _box(SURFACE_RAISED, ACCENT, 4, 8))
		t.set_stylebox("selected_focus", type, _box(SURFACE_RAISED, ACCENT, 4, 8))
		t.set_stylebox("hovered", type, _box(SURFACE_RAISED, Color(0, 0, 0, 0), 4, 8))
		t.set_color("font_selected_color", type, TEXT)
		t.set_color("guide_color", type, LINE)
	t.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("title_button_normal", "Tree", _box(SURFACE, LINE, 0, 8))
	t.set_stylebox("title_button_hover", "Tree", _box(SURFACE, LINE, 0, 8))
	t.set_stylebox("title_button_pressed", "Tree", _box(SURFACE, LINE, 0, 8))
	t.set_color("title_button_color", "Tree", TEXT_MUTED)
	t.set_color("font_color", "Tree", TEXT)
	t.set_constant("v_separation", "ItemList", px(4))
	t.set_stylebox("panel", "PopupMenu", _box(SURFACE_RAISED, LINE, 6, 8))
	t.set_stylebox("hover", "PopupMenu", _box(SURFACE_HOVER, Color(0, 0, 0, 0), 4, 8))
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	# Lobby: glass rail and pages over the board, navigation items, list rows.
	t.set_type_variation("GlassPanel", "PanelContainer")
	t.set_stylebox("panel", "GlassPanel", _box(Color(SURFACE, GLASS_ALPHA), LINE, 14, 24))
	t.set_type_variation("RowPanel", "PanelContainer")
	t.set_stylebox("panel", "RowPanel", _box(Color(SURFACE_RAISED, 0.6), Color(0, 0, 0, 0), 10, 16))
	_variation_label(t, "BrandLabel", TITLE, ACCENT)
	t.set_type_variation("NavButton", "Button")
	var nav_on: StyleBoxFlat = _box(SURFACE_RAISED, Color(0, 0, 0, 0), 8, 16)
	nav_on.border_color = ACCENT
	nav_on.border_width_left = 3
	for state: String in ["normal", "disabled"]:
		t.set_stylebox(state, "NavButton", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 16))
	t.set_stylebox("hover", "NavButton", _box(Color(SURFACE_HOVER, 0.7), Color(0, 0, 0, 0), 8, 16))
	t.set_stylebox("pressed", "NavButton", nav_on)
	t.set_stylebox("hover_pressed", "NavButton", nav_on)
	t.set_stylebox("focus", "NavButton", _focus())
	t.set_color("font_color", "NavButton", TEXT_MUTED)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, "NavButton", TEXT)
	t.set_type_variation("DangerButton", "Button")
	_button_styles(t, "DangerButton", DANGER, DANGER.lightened(0.1), DANGER)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "DangerButton", ACCENT_TEXT)

	t.set_stylebox("slider", "HSlider", _box(SURFACE_RAISED, LINE, 4, 2))
	t.set_stylebox("grabber_area", "HSlider", _box(ACCENT, ACCENT, 4, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(ACCENT_HOVER, ACCENT_HOVER, 4, 2))
	t.set_stylebox("focus", "HSlider", _focus())
	return t


## Frosted glass for a GlassPanel: blurs what is behind it and tints it with the panel colour.
## Returns null when the system asks for less transparency (macOS Reduce transparency).
static func glass_material() -> ShaderMaterial:
	if _no_glass < 0:
		var out: Array = []
		_no_glass = 0
		if OS.get_name() == "macOS" \
				and OS.execute("defaults", ["read", "com.apple.universalaccess", "reduceTransparency"], out) == 0:
			_no_glass = 1 if str(out[0]).strip_edges() == "1" else 0
	if _no_glass == 1:
		return null
	if _glass == null:
		var shader: Shader = Shader.new()
		shader.code = GLASS_SHADER
		_glass = ShaderMaterial.new()
		_glass.shader = shader
		_glass.set_shader_parameter("tint_alpha", GLASS_ALPHA)
	return _glass


static func _variation_label(t: Theme, name: String, size: int, color: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, px(size))
	t.set_color("font_color", name, color)


static func _button_styles(t: Theme, type: String, fill: Color, hover: Color, border: Color) -> void:
	t.set_stylebox("normal", type, _box(fill, border, 6, 16))
	t.set_stylebox("hover", type, _box(hover, border, 6, 16))
	t.set_stylebox("pressed", type, _box(fill.darkened(0.15), border, 6, 16))
	t.set_stylebox("disabled", type, _box(Color(fill, fill.a * 0.35), Color(border, border.a * 0.35), 6, 16))
	t.set_stylebox("focus", type, _focus())


static func _box(fill: Color, border: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	s.set_corner_radius_all(px(radius))
	s.content_margin_left = px(pad)
	s.content_margin_right = px(pad)
	s.content_margin_top = px(pad * 0.5)
	s.content_margin_bottom = px(pad * 0.5)
	s.anti_aliasing = true
	return s


static func _tab(fill: Color, underline: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = _box(fill, Color(0, 0, 0, 0), 6, 16)
	s.border_color = underline
	s.border_width_bottom = 2
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	return s


## Square box: 2 px muted outline when off, filled brass with a dark centre mark when on.
static func _check_icon(on: bool) -> ImageTexture:
	var size: int = px(20)
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(ACCENT if on else Color(0, 0, 0, 0))
	if on:
		var inset: int = floori(size / 3.0)
		img.fill_rect(Rect2i(inset, inset, size - 2 * inset, size - 2 * inset), ACCENT_TEXT)
	else:
		for i: int in 2:
			img.fill_rect(Rect2i(i, i, size - 2 * i, 1), TEXT_MUTED)
			img.fill_rect(Rect2i(i, size - 1 - i, size - 2 * i, 1), TEXT_MUTED)
			img.fill_rect(Rect2i(i, i, 1, size - 2 * i), TEXT_MUTED)
			img.fill_rect(Rect2i(size - 1 - i, i, 1, size - 2 * i), TEXT_MUTED)
	return ImageTexture.create_from_image(img)


static func _focus() -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = ACCENT
	s.set_border_width_all(2)
	s.set_corner_radius_all(px(6))
	s.expand_margin_left = 2
	s.expand_margin_right = 2
	s.expand_margin_top = 2
	s.expand_margin_bottom = 2
	return s
