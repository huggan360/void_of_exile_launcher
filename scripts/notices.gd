class_name Notices
extends RefCounted
## News and alerts the developers post on the website's admin panel
## (GET /api/public/notices?for=launcher). Alerts sit in bars right under the
## top bar: blue (info) and yellow (warning) close with the x, red (critical)
## stays until the developers end it. A closed alert is remembered by id and
## rev in launcher.cfg, so an edited alert shows again.

const URL := "/api/public/notices?for=launcher"
const FILE := "user://launcher.cfg"
const COLORS := {info = Color("73c7ff"), warning = Color("ffcc33"), critical = Color("ff5a5f")}


static func color(level: String) -> Color:
	return COLORS.get(level, COLORS.info)


static func closed() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	return cfg.get_value("notices", "closed", {})


static func close(n: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	var all: Dictionary = cfg.get_value("notices", "closed", {})
	all[str(n.get("id", 0))] = int(n.get("rev", 1))
	cfg.set_value("notices", "closed", all)
	cfg.save(FILE)


## The alerts to show: red always, the others unless closed at this rev.
static func visible_alerts(alerts: Array) -> Array:
	var shut := closed()
	return alerts.filter(func(n: Dictionary) -> bool:
		return not n.get("closable", true) or int(shut.get(str(n.get("id", 0)), 0)) != int(n.get("rev", 1)))


## A small x drawn with lines (the fonts have no cross glyph).
static func close_button() -> Button:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(30, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "Close"
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var c := b.size * 0.5
		var col := UI.TEXT if b.is_hovered() else UI.DIM
		b.draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), col, 2.2, true)
		b.draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), col, 2.2, true))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b


static func alert_bar(n: Dictionary, on_close: Callable) -> Control:
	var tint := color(str(n.get("level", "info")))
	var box := PanelContainer.new()
	var style := UI.flat(Color(0.145, 0.165, 0.176, 0.9), UI.RADIUS, 0)
	style.bg_color = Color(0.145, 0.165, 0.176, 0.9).lerp(tint, 0.14)
	style.border_width_left = 4
	style.border_color = tint
	style.content_margin_left = 18
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var title := UI.heading(str(n.get("title", "")), 20, tint)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var body := UI.label(str(n.get("body", "")), 17, Color(UI.TEXT, 0.9))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	var link := str(n.get("link", ""))
	if link != "":
		var more := UI.button("Read more", 15)
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		more.pressed.connect(OS.shell_open.bind(link))
		row.add_child(more)
	if n.get("closable", true):
		var x := close_button()
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		x.pressed.connect(func() -> void:
			close(n)
			on_close.call())
		row.add_child(x)
	else:
		var keep := Control.new()  # same height as a closable bar
		keep.custom_minimum_size = Vector2(4, 30)
		row.add_child(keep)
	return box


static func news_card(n: Dictionary) -> Control:
	var card := UI.glass_panel(20)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var when := Time.get_date_string_from_unix_time(int(n.get("at", 0)))
	col.add_child(UI.eyebrow(("Pinned  -  " if n.get("pinned", false) else "") + "News  -  " + when, UI.LIME))
	col.add_child(UI.heading(str(n.get("title", "")), 30))
	for para in str(n.get("body", "")).split("\n\n", false):
		var l := UI.label(para.strip_edges(), 17, Color(UI.TEXT, 0.9))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	var link := str(n.get("link", ""))
	if link != "":
		var more := UI.button("Read more", 16)
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		more.pressed.connect(OS.shell_open.bind(link))
		col.add_child(more)
	return card
