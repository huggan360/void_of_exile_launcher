class_name UI
## The game's tactical interface (scripts/ui/ui_style.gd in void_of_exile):
## borderless graphite glass at 0.68, a lighter control face, lime, off-white
## text, Rajdhani for text and Barlow Condensed Bold Italic for headings.
## Hover and primary buttons fill lime with a short shear.

const BG := Color("252a2d")
const SURFACE := Color(0.204, 0.224, 0.231, 0.68)
const CONTROL := Color(0.235, 0.259, 0.267, 0.68)
const CONTROL_HI := Color(0.306, 0.333, 0.341, 0.74)
const TEXT := Color("eff3ea")
const DIM := Color("a5b0aa")
const FAINT := Color("6f7a75")
const LIME := Color("c6f566")
const BAD := Color("ff8080")
const RADIUS := 5
const SKEW := Vector2(-0.18, 0)

static var _font: Font
static var _bold: Font
static var _heading: Font
static var _theme: Theme


static func font() -> Font:
	if _font == null: _font = load("res://assets/fonts/Rajdhani-Medium.ttf")
	return _font


static func bold() -> Font:
	if _bold == null: _bold = load("res://assets/fonts/Rajdhani-SemiBold.ttf")
	return _bold


static func heading_font() -> Font:
	if _heading == null: _heading = load("res://assets/fonts/BarlowCondensed-BoldItalic.ttf")
	return _heading


static func flat(fill: Color, radius := RADIUS, margin := 12.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.corner_detail = 8
	box.set_content_margin_all(margin)
	return box


## A glass card: graphite over the blurred backdrop (add_glass draws the blur).
static func panel(margin := 22.0, radius := 8) -> StyleBoxFlat:
	return flat(SURFACE, radius, margin)


## Puts a glass panel (blurred backdrop under its graphite) into `parent`.
static func glass_panel(margin := 22.0, radius := 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel(margin, radius))
	Glass.attach(p, radius)
	return p


static func label(text: String, size := 18, color := TEXT, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", bold() if heavy else font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


## Angular italic heading, upper case like the game's titles.
static func heading(text: String, size := 40, color := TEXT) -> Label:
	var l := label(text.to_upper(), size, color)
	l.add_theme_font_override("font", heading_font())
	return l


static func eyebrow(text: String, color := DIM) -> Label:
	var l := label(text.to_upper(), 14, color, true)
	return l


## Gray glass that fills lime and shears on hover; `primary` is lime always,
## `danger` fills red. Text and hit area stay put.
static func button(text: String, size := 18, kind := "normal") -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, size, kind)
	return b


static func style_button(b: Button, size := 18, kind := "normal") -> Button:
	b.add_theme_font_override("font", heading_font() if size >= 26 else bold())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("ui_kind", kind)
	ButtonMotion.attach(b)
	return b


static func face(kind: String, state: String) -> StyleBoxFlat:
	var fill := CONTROL
	var shear := Vector2.ZERO
	var active := kind == "primary" or state in ["hover", "pressed"]
	if active:
		fill = BAD if kind == "danger" else LIME
		shear = SKEW
	if state == "pressed": fill = fill.darkened(0.07)
	if state == "disabled": fill = Color(CONTROL, 0.45); shear = SKEW if kind == "primary" else Vector2.ZERO
	if kind == "tab":
		fill = Color(0, 0, 0, 0)
		shear = Vector2.ZERO
	var box := flat(fill, RADIUS, 8)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.skew = shear
	return box


static func ink(kind: String, state: String) -> Color:
	if kind == "tab":
		return LIME if state == "pressed" else TEXT if state == "hover" else DIM
	if state == "disabled": return Color(DIM, 0.45)
	return BG if kind == "primary" or state in ["hover", "pressed"] else TEXT


static func field(placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 44)
	var normal := flat(CONTROL, 6, 10)
	normal.content_margin_left = 14
	var focus := flat(CONTROL_HI, 6, 10)
	focus.content_margin_left = 14
	focus.border_width_bottom = 2
	focus.border_color = LIME
	e.add_theme_stylebox_override("normal", normal)
	e.add_theme_stylebox_override("focus", focus)
	e.add_theme_stylebox_override("read_only", normal)
	e.add_theme_font_override("font", font())
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", FAINT)
	e.add_theme_color_override("caret_color", LIME)
	e.add_theme_color_override("selection_color", Color(LIME, 0.25))
	return e


## The game's on/off switch: a lime knob on the right when on.
static func toggle() -> CheckButton:
	var c := CheckButton.new()
	for state in ["checked", "checked_disabled", "unchecked", "unchecked_disabled"]:
		c.add_theme_icon_override(state, _switch(state.begins_with("checked"), state.ends_with("disabled")))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		c.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return c


static func _switch(on: bool, disabled: bool) -> Texture2D:
	var image := Image.create(46, 26, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var track := Color("34413b")
	var knob := Color(LIME, 0.4 if disabled else 1.0) if on else Color("56615d")
	for y in range(2, 24):
		for x in range(2, 44): image.set_pixel(x, y, track)
	for y in range(6, 20):
		for x in range(27 if on else 6, 40 if on else 19): image.set_pixel(x, y, knob)
	return ImageTexture.create_from_image(image)


static func theme() -> Theme:
	if _theme != null: return _theme
	_theme = Theme.new()
	_theme.default_font = font()
	_theme.default_font_size = 18
	_theme.set_color("font_color", "Label", TEXT)
	_theme.set_color("default_color", "RichTextLabel", TEXT)
	_theme.set_font("normal_font", "RichTextLabel", font())
	_theme.set_font("bold_font", "RichTextLabel", bold())
	var popup := flat(Color(0.145, 0.165, 0.176, 0.97), 8, 8)
	_theme.set_stylebox("panel", "PopupMenu", popup)
	_theme.set_stylebox("hover", "PopupMenu", flat(LIME, 4, 6))
	_theme.set_color("font_color", "PopupMenu", TEXT)
	_theme.set_color("font_hover_color", "PopupMenu", BG)
	_theme.set_font("font", "PopupMenu", bold())
	_theme.set_font_size("font_size", "PopupMenu", 18)
	_theme.set_constant("v_separation", "PopupMenu", 10)
	for bar in ["VScrollBar", "HScrollBar"]:
		_theme.set_stylebox("scroll", bar, flat(Color(0.043, 0.067, 0.071, 0.6), 3, 0))
		var grab := flat(Color(LIME, 0.5), 3, 0)
		grab.content_margin_left = 5
		grab.content_margin_top = 5
		_theme.set_stylebox("grabber", bar, grab)
		var hi := flat(Color(LIME, 0.85), 3, 0)
		hi.content_margin_left = 5
		hi.content_margin_top = 5
		_theme.set_stylebox("grabber_highlight", bar, hi)
		_theme.set_stylebox("grabber_pressed", bar, hi)
	_theme.set_stylebox("background", "ProgressBar", flat(Color(0.043, 0.067, 0.071, 0.8), 3, 0))
	_theme.set_stylebox("fill", "ProgressBar", flat(LIME, 3, 0))
	for type in ["OptionButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var box := flat(CONTROL_HI if state == "hover" else CONTROL, 6, 10)
			box.content_margin_left = 14
			_theme.set_stylebox(state, type, box)
		_theme.set_font("font", type, bold())
		_theme.set_color("font_color", type, TEXT)
		_theme.set_color("font_hover_color", type, TEXT)
	_theme.set_stylebox("panel", "TooltipPanel", popup)
	return _theme
