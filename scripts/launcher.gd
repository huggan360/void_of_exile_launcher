extends Control
## Void of Exile launcher, in the game's tactical style: the Ancient Gate
## behind graphite glass, a top bar (Play, Server, News, Settings and the
## account), the page, and a bottom bar with the big lime button. The game only
## starts on the latest release; updates download just the chunks that changed
## (updater.gd). The Server page hosts a server of your own (server_host.gd).

const VERSION := "1.3.0"
const RECHECK := 300.0
const NOTICE_RECHECK := 60.0
const BACKDROP := preload("res://assets/backdrop.jpg")

var net := Net.new()
var accounts := Accounts.new()
var updater: Updater
var host: ServerHost
## "game" or "server": what the big button does.
var mode := "game"

var latest := {}
var me := {}
var busy := false
var _recheck := RECHECK
var _notice_recheck := 0.0
## The last /public/notices answer: {alerts, news}.
var notices := {}
## Where news and alerts come from (`--notices-api=<url>` points it at a local account service).
var notices_api := ""
var _public_ip := ""
var _preview := false

var background: TextureRect
var pages := {}
var tabs := {}
var account_button: Button
var account_menu: PopupMenu
# Play page
var cover: TextureRect
var release_eyebrow: Label
var release_title: Label
var release_notes: VBoxContainer
# Bottom bar
var play: Button
var stop_button: Button
var status: Label
var bar: ProgressBar
var ink: InkWeapon
var installed_label: Label
# News
var news_list: VBoxContainer
# Alerts under the top bar
var alert_box: VBoxContainer
var alert_margin: Control
# Login
var login: Control
var login_name: LineEdit
var login_pass: LineEdit
var login_error: Label
var login_go: Button
# Server page
var server_signin: Control
var server_body: Control
var server_state: Label
var server_dot: ColorRect
var server_address: Label
var server_fields := {}
var more_box: Control
var players_title: Label
var players_list: VBoxContainer
var log_box: Control
var server_log: RichTextLabel
# Settings
var library_label: Label
var launcher_update: Button
var _launcher_latest := {}


func _ready() -> void:
	theme = UI.theme()
	get_window().min_size = Vector2i(1060, 660)
	add_child(net)
	updater = Updater.new(net, Paths.game_dir())
	add_child(updater)
	updater.progress.connect(_on_progress)
	host = ServerHost.new(net)
	add_child(host)
	host.updater.progress.connect(_on_progress)
	host.changed.connect(_on_host_changed)
	host.log_line.connect(_on_server_log)
	get_tree().auto_accept_quit = false
	_build()
	resized.connect(_fit_backdrop)
	_fit_backdrop()
	_refresh_account()
	_check()
	_check_launcher()
	_find_address()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--notices-api="): notices_api = arg.trim_prefix("--notices-api=")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): _shots(arg.trim_prefix("--shots="))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if host and host.running:
			status.text = "Stopping your server: saving the players"
			await host.shutdown()
		get_tree().quit()


func _process(delta: float) -> void:
	_recheck -= delta
	if _recheck <= 0.0 and not busy:
		_recheck = RECHECK
		_check()
	_notice_recheck -= delta
	if _notice_recheck <= 0.0:
		_notice_recheck = NOTICE_RECHECK
		_load_notices()


## The backdrop covers the window; glass panels read the same placement.
func _fit_backdrop() -> void:
	var tex_size := Vector2(BACKDROP.get_size())
	var s := maxf(size.x / tex_size.x, size.y / tex_size.y)
	var shown := tex_size * s
	Glass.shown = Rect2((size - shown) * 0.5, shown)
	background.position = Glass.shown.position
	background.size = shown


# --- layout -------------------------------------------------------------------------

func _build() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	background = TextureRect.new()
	background.texture = BACKDROP
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	add_child(_shade())
	var col := VBoxContainer.new()
	col.set_anchors_preset(PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	col.add_child(_top_bar())
	alert_box = VBoxContainer.new()
	alert_box.add_theme_constant_override("separation", 6)
	alert_margin = _margin(alert_box, 32, 0, 6)
	alert_margin.visible = false
	col.add_child(alert_margin)
	var stack := Control.new()
	stack.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(stack)
	pages.play = _play_page()
	pages.server = _server_page()
	pages.news = _news_page()
	pages.settings = _settings_page()
	for p: Control in pages.values():
		p.set_anchors_preset(PRESET_FULL_RECT)
		stack.add_child(p)
	col.add_child(_bottom_bar())
	login = _login_overlay()
	add_child(login)
	account_menu = PopupMenu.new()
	account_menu.id_pressed.connect(_on_account_menu)
	add_child(account_menu)
	_show_page("play")


## Darker to the left where the text sits, and towards the bottom bar.
func _shade() -> Control:
	var g := Gradient.new()
	g.set_color(0, Color(0.055, 0.067, 0.071, 0.92))
	g.set_color(1, Color(0.055, 0.067, 0.071, 0.15))
	g.add_point(0.45, Color(0.055, 0.067, 0.071, 0.6))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0.5)
	tex.fill_to = Vector2(1, 0.5)
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	return shade


func _margin(node: Control, h := 36, top := 0, bottom := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(node)
	return m


func _top_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.custom_minimum_size.y = 76
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 10)
	var emblem := TextureRect.new()
	emblem.texture = load("res://assets/emblem.png")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(42, 42)
	emblem.size_flags_vertical = SIZE_SHRINK_CENTER
	brand.add_child(emblem)
	var word := UI.heading("Void of Exile", 30)
	word.size_flags_vertical = SIZE_SHRINK_CENTER
	brand.add_child(word)
	row.add_child(brand)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	for key in ["play", "server", "news", "settings"]:
		var b := UI.button({play = "Play", server = "Server", news = "News", settings = "Settings"}[key], 20, "tab")
		b.add_theme_font_override("font", UI.heading_font())
		b.toggle_mode = true
		b.text = b.text.to_upper()
		b.pressed.connect(_show_page.bind(key))
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		tabs[key] = b
		nav.add_child(b)
	row.add_child(nav)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	account_button = UI.button("Sign in", 18)
	account_button.size_flags_vertical = SIZE_SHRINK_CENTER
	account_button.pressed.connect(_on_account_button)
	row.add_child(account_button)
	return _margin(row, 32, 8)


func _show_page(key: String) -> void:
	for k: String in pages:
		pages[k].visible = k == key
		(tabs[k] as Button).set_pressed_no_signal(k == key)
		(tabs[k] as Button).queue_redraw()
	if key == "news": _load_news()
	if key in ["play", "server"]:
		mode = "server" if key == "server" else "game"
		if mode == "server" and host.latest.is_empty(): host.check()
		_update_play()


# --- play page ------------------------------------------------------------------------

func _play_page() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	release_eyebrow = UI.eyebrow("", UI.LIME)
	left.add_child(release_eyebrow)
	release_title = UI.heading("", 60)
	release_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(release_title)
	release_notes = VBoxContainer.new()
	release_notes.add_theme_constant_override("separation", 8)
	left.add_child(release_notes)
	var more := UI.button("All updates", 17)
	more.size_flags_horizontal = SIZE_SHRINK_BEGIN
	more.pressed.connect(_show_page.bind("news"))
	left.add_child(_spacer(6))
	left.add_child(more)
	row.add_child(left)
	var right := CenterContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var card := UI.glass_panel(8, 10)
	card.clip_contents = true
	cover = TextureRect.new()
	cover.custom_minimum_size = Vector2(500, 281)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	card.add_child(cover)
	right.add_child(card)
	row.add_child(right)
	return _margin(row, 48, 10, 20)


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c


## A line with the game's lime diamond in front.
func _bullet(text: String, size := 18) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var dot := ColorRect.new()
	dot.color = UI.LIME
	dot.custom_minimum_size = Vector2(8, 8)
	dot.rotation = PI / 4
	dot.pivot_offset = Vector2(4, 4)
	dot.size_flags_vertical = SIZE_SHRINK_BEGIN
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(10, 22)
	dot.position = Vector2(1, 8)
	holder.add_child(dot)
	line.add_child(holder)
	var l := UI.label(text, size, Color(UI.TEXT, 0.9))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(l)
	return line


func _bottom_bar() -> Control:
	var bar_box := UI.glass_panel(0, 0)
	(bar_box.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.145, 0.165, 0.176, 0.8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	bar_box.add_child(_margin(row, 36, 16, 18))
	ink = InkWeapon.new()
	ink.custom_minimum_size = Vector2(58, 58)
	ink.visible = false
	row.add_child(ink)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 8)
	status = UI.label("", 19, UI.TEXT, true)
	installed_label = UI.label("", 15, UI.DIM)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 6
	bar.show_percentage = false
	bar.visible = false
	info.add_child(status)
	info.add_child(bar)
	info.add_child(installed_label)
	row.add_child(info)
	play = UI.button("PLAY", 38, "primary")
	play.custom_minimum_size = Vector2(300, 72)
	play.pressed.connect(_on_play)
	row.add_child(play)
	stop_button = UI.button("STOP SERVER", 34, "danger")
	stop_button.custom_minimum_size = Vector2(300, 72)
	stop_button.visible = false
	stop_button.pressed.connect(func() -> void: host.stop())
	row.add_child(stop_button)
	return bar_box


# --- news and settings ----------------------------------------------------------------

func _news_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	news_list = VBoxContainer.new()
	news_list.size_flags_horizontal = SIZE_EXPAND_FILL
	news_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_margin(news_list, 48, 8, 20))
	return scroll


func _settings_page() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	var box := UI.glass_panel(28)
	box.custom_minimum_size.x = 620
	box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	box.add_child(inner)
	inner.add_child(UI.heading("Settings", 40))
	inner.add_child(UI.eyebrow("Install folder (the game and your server)"))
	library_label = UI.label(Paths.library(), 17)
	library_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	inner.add_child(library_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var open := UI.button("Open folder", 17)
	open.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(Paths.library())
		OS.shell_open(Paths.library()))
	var change := UI.button("Change folder", 17)
	change.pressed.connect(_pick_library)
	var verify := UI.button("Repair game files", 17)
	verify.pressed.connect(func() -> void: _install(true))
	row.add_child(open)
	row.add_child(change)
	row.add_child(verify)
	inner.add_child(row)
	inner.add_child(_spacer(6))
	inner.add_child(UI.eyebrow("Launcher"))
	inner.add_child(UI.label("Version %s on %s" % [VERSION, Updater.platform()], 17, UI.DIM))
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 10)
	launcher_update = UI.button("", 17, "primary")
	launcher_update.visible = false
	launcher_update.pressed.connect(_update_launcher)
	links.add_child(launcher_update)
	var site := UI.button("Website", 17)
	site.pressed.connect(func() -> void: OS.shell_open(Net.SITE))
	links.add_child(site)
	var account := UI.button("Account settings", 17)
	account.pressed.connect(func() -> void: OS.shell_open(Net.SITE + "/account"))
	links.add_child(account)
	inner.add_child(links)
	col.add_child(box)
	return _margin(col, 48, 8, 20)


# --- developer news and alerts (scripts/notices.gd) -----------------------------------

func _load_notices() -> void:
	var r := await net.fetch((notices_api if notices_api != "" else Net.SITE) + Notices.URL)
	if not r.ok: return
	var changed: bool = JSON.stringify(r.data.get("alerts", [])) + JSON.stringify(r.data.get("news", [])) \
			!= JSON.stringify(notices.get("alerts", [])) + JSON.stringify(notices.get("news", []))
	notices = r.data
	if changed:
		_draw_alerts()
		if pages.news.visible: _load_news()


func _draw_alerts() -> void:
	for c in alert_box.get_children(): c.queue_free()
	var shown := Notices.visible_alerts(notices.get("alerts", []))
	for n: Dictionary in shown:
		alert_box.add_child(Notices.alert_bar(n, _draw_alerts))
	alert_margin.visible = not shown.is_empty()


func _load_news() -> void:
	var r := await net.fetch("/launcher/v1/releases")
	if not r.ok: return
	for c in news_list.get_children(): c.queue_free()
	var posts: Array = notices.get("news", [])
	if not posts.is_empty():
		news_list.add_child(UI.eyebrow("From the developers", UI.LIME))
		for n: Dictionary in posts: news_list.add_child(Notices.news_card(n))
		news_list.add_child(_spacer(6))
		news_list.add_child(UI.eyebrow("Updates", UI.LIME))
	for rel: Dictionary in r.data.get("releases", []):
		var card := UI.glass_panel(16)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		card.add_child(row)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		frame.clip_contents = true
		frame.size_flags_vertical = SIZE_SHRINK_BEGIN
		var thumb := TextureRect.new()
		thumb.custom_minimum_size = Vector2(260, 146)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(thumb)
		row.add_child(frame)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		col.add_child(UI.eyebrow("%s  -  %s" % [rel.get("version", ""), rel.get("date", "")], UI.LIME))
		col.add_child(UI.heading(str(rel.get("title", "")), 30))
		for n: Variant in rel.get("notes", []): col.add_child(_bullet(str(n), 16))
		row.add_child(col)
		news_list.add_child(card)
		if rel.get("cover_url"): _set_thumb(thumb, str(rel.cover_url))


func _set_thumb(rect: TextureRect, url: String) -> void:
	var tex := await net.image(url)
	if tex and is_instance_valid(rect): rect.texture = tex


# --- account ----------------------------------------------------------------------------

func _refresh_account() -> void:
	me = {}
	_draw_account()
	_update_play()
	_draw_server()
	var token := accounts.token()
	if token == "": return
	var r := await net.fetch("/api/me", HTTPClient.METHOD_GET, {}, token)
	if r.ok:
		me = r.data
	elif r.status in [401, 403]:
		accounts.forget(accounts.current())
		if r.status == 403: status.text = r.error  # suspended
	_draw_account()
	_update_play()
	_draw_server()


func _draw_account() -> void:
	var user := accounts.current()
	if user == "":
		account_button.text = "Sign in"
		return
	var level: Variant = me.get("progress", {}).get("level")
	account_button.text = ("%s   Lv %s" % [user, level]) if level != null else user


func _on_account_button() -> void:
	if accounts.current() == "":
		_open_login()
		return
	account_menu.clear()
	var i := 0
	for saved_user: String in accounts.saved():
		account_menu.add_radio_check_item(saved_user, i)
		account_menu.set_item_checked(i, saved_user == accounts.current())
		account_menu.set_item_metadata(i, saved_user)
		i += 1
	account_menu.add_separator()
	account_menu.add_item("Account settings", 1002)
	account_menu.add_item("Add account", 1000)
	account_menu.add_item("Sign out", 1001)
	var at := Vector2i(account_button.get_screen_position()) + Vector2i(0, int(account_button.size.y) + 6)
	account_menu.popup(Rect2i(at, Vector2i(int(maxf(account_button.size.x, 220.0)), 0)))


func _on_account_menu(id: int) -> void:
	if id == 1000:
		_open_login()
	elif id == 1001:
		net.fetch("/api/logout", HTTPClient.METHOD_POST, {}, accounts.token())
		accounts.forget(accounts.current())
		_refresh_account()
	elif id == 1002:
		OS.shell_open(Net.SITE + "/account")
	else:
		accounts.use(str(account_menu.get_item_metadata(account_menu.get_item_index(id))))
		_refresh_account()


func _login_overlay() -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color(0.025, 0.035, 0.033, 0.7)
	overlay.set_anchors_preset(PRESET_FULL_RECT)
	overlay.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	overlay.add_child(center)
	var box := UI.glass_panel(34)
	box.custom_minimum_size.x = 460
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	box.add_child(col)
	col.add_child(UI.heading("Sign in", 44))
	col.add_child(UI.label("The same account as the game and the website.", 17, UI.DIM))
	login_name = UI.field("Name")
	login_pass = UI.field("Password", true)
	login_name.text_submitted.connect(func(_t: String) -> void: login_pass.grab_focus())
	login_pass.text_submitted.connect(func(_t: String) -> void: _sign_in())
	col.add_child(login_name)
	col.add_child(login_pass)
	login_error = UI.label("", 16, UI.BAD)
	login_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(login_error)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	login_go = UI.button("Sign in", 19, "primary")
	login_go.size_flags_horizontal = SIZE_EXPAND_FILL
	login_go.pressed.connect(_sign_in)
	var cancel := UI.button("Cancel", 19)
	cancel.pressed.connect(func() -> void: login.visible = false)
	row.add_child(login_go)
	row.add_child(cancel)
	col.add_child(row)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 10)
	var join := UI.button("Create an account", 16, "tab")
	join.pressed.connect(func() -> void: OS.shell_open(Net.SITE + "/join"))
	links.add_child(join)
	col.add_child(links)
	return overlay


func _open_login() -> void:
	login_error.text = ""
	login_name.text = ""
	login_pass.text = ""
	login.visible = true
	login_name.grab_focus()


func _sign_in() -> void:
	if login_name.text.strip_edges() == "" or login_pass.text == "":
		login_error.text = "Enter your name and password."
		return
	login_go.disabled = true
	login_error.text = ""
	var r := await net.fetch("/api/login", HTTPClient.METHOD_POST, {username = login_name.text.strip_edges(), password = login_pass.text})
	login_go.disabled = false
	login_pass.text = ""
	if not r.ok:
		login_error.text = r.error  # a suspended account gets the whole message
		return
	accounts.add(str(r.data.account.username), str(r.data.token))
	login.visible = false
	_refresh_account()


# --- releases --------------------------------------------------------------------------

func _check() -> void:
	if status.text == "": status.text = "Looking for updates"
	var r := await net.fetch("/launcher/v1/latest")
	if r.ok:
		latest = r.data
		if status.text == "Looking for updates": status.text = ""
		_draw_release()
	else:
		latest = {}
		status.text = "Can't reach void.plainshow.se" if r.status == 0 or r.status >= 500 else "No release yet"
	_update_play()


func _draw_release() -> void:
	release_eyebrow.text = ("Latest update  -  %s  -  %s" % [latest.get("version", ""), latest.get("date", "")]).to_upper()
	release_title.text = str(latest.get("title", "")).to_upper()
	for c in release_notes.get_children(): c.queue_free()
	var notes: Array = latest.get("notes", [])
	for n: Variant in notes.slice(0, 5): release_notes.add_child(_bullet(str(n)))
	if latest.get("cover_url"):
		var tex := await net.image(str(latest.cover_url))
		if tex: cover.texture = tex


# --- play / install --------------------------------------------------------------------

func _update_play() -> void:
	if mode == "server":
		_update_server_button()
		return
	stop_button.visible = false
	play.visible = true
	var have := updater.installed_version()
	installed_label.text = ("Installed  %s" % have) if have != "" else ""
	if busy: return
	play.disabled = false
	if accounts.current() == "":
		play.text = "SIGN IN"
	elif latest.is_empty():
		play.text = "PLAY"
		play.disabled = true
	elif not latest.get("platforms", {}).has(Updater.platform()):
		play.text = "SOON"
		play.disabled = true
		status.text = "Void of Exile isn't out for this system yet"
	elif have == "":
		play.text = "INSTALL"
		status.text = "%s  -  %s" % [latest.version, Updater._mb(int(latest.platforms[Updater.platform()].get("download", 0)))]
	elif not updater.is_current(latest):
		play.text = "UPDATE"
		status.text = "%s is out" % latest.version if have != str(latest.version) else "An update for %s is out" % have
	else:
		play.text = "PLAY"
		if status.text in ["", "Ready to play"]: status.text = "Ready to play"


func _on_play() -> void:
	if mode == "server":
		_on_server_button()
		return
	if accounts.current() == "":
		_open_login()
	elif not updater.is_current(latest):
		_install(false)
	else:
		_launch()


func _install(verify: bool) -> void:
	if busy or latest.is_empty(): return
	busy = true
	play.disabled = true
	play.text = "UPDATING" if updater.installed_version() != "" else "INSTALLING"
	bar.visible = true
	bar.value = 0
	ink.visible = true
	ink.pick()
	var err := await updater.update(latest, verify)
	busy = false
	bar.visible = false
	ink.visible = false
	status.text = err if err != "" else "Ready to play"
	_update_play()


func _on_progress(done: int, total: int, text: String) -> void:
	bar.max_value = maxf(1.0, total)
	bar.value = done
	status.text = text


func _launch() -> void:
	var exe := updater.executable()
	if exe == "" or not FileAccess.file_exists(exe):
		status.text = "The game files are missing. Repair them in Settings."
		return
	OS.set_environment("VOID_LAUNCHER_SESSION", accounts.current() + "\t" + accounts.token())
	var pid := OS.create_process(exe, [])
	OS.unset_environment("VOID_LAUNCHER_SESSION")
	if pid <= 0:
		status.text = "Couldn't start the game."
		return
	status.text = "Void of Exile is running"
	get_window().mode = Window.MODE_MINIMIZED


# --- server ------------------------------------------------------------------------------

## The easy server page: the few things a host sets, who is on, and the log
## folded away. The big button at the bottom starts and stops it.
func _server_page() -> Control:
	var page := Control.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var pad := _margin(row, 48, 8, 20)
	pad.set_anchors_preset(PRESET_FULL_RECT)
	page.add_child(pad)
	server_body = row

	var left := UI.glass_panel(26)
	left.custom_minimum_size.x = 470
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 12)
	left.add_child(lcol)
	lcol.add_child(UI.heading("Your server", 40))
	var state_row := HBoxContainer.new()
	state_row.add_theme_constant_override("separation", 10)
	server_dot = ColorRect.new()
	server_dot.custom_minimum_size = Vector2(10, 10)
	server_dot.size_flags_vertical = SIZE_SHRINK_CENTER
	state_row.add_child(server_dot)
	server_state = UI.label("", 18, UI.TEXT, true)
	state_row.add_child(server_state)
	lcol.add_child(state_row)
	server_address = UI.label("", 16, UI.DIM)
	server_address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lcol.add_child(server_address)
	lcol.add_child(_spacer(4))
	_setting(lcol, "name", "Name", UI.field("My Void Realm"))
	_setting(lcol, "motd", "Welcome message", UI.field("Welcome to the Void."))
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 16)
	lcol.add_child(pair)
	_setting(pair, "max_players", "Players", _number(1, 300))
	_setting(pair, "public", "In the server list", UI.toggle())
	var more := UI.button("More settings", 16, "tab")
	more.size_flags_horizontal = SIZE_SHRINK_BEGIN
	lcol.add_child(more)
	var more_col := VBoxContainer.new()
	more_col.add_theme_constant_override("separation", 12)
	more_col.visible = false
	more_box = more_col
	more.pressed.connect(func() -> void:
		more_col.visible = not more_col.visible
		more.text = "Fewer settings" if more_col.visible else "More settings")
	var pair2 := HBoxContainer.new()
	pair2.add_theme_constant_override("separation", 16)
	_setting(pair2, "port", "Port", _number(1024, 65000))
	var memory := OptionButton.new()
	for mb in [2048, 3072, 4096, 6144, 8192, 0]:
		memory.add_item("No limit" if mb == 0 else "%d GB" % (mb / 1024))
		memory.set_item_metadata(memory.item_count - 1, mb)
	memory.custom_minimum_size.y = 44
	_setting(pair2, "max_memory_mb", "Memory", memory)
	more_col.add_child(pair2)
	_setting(more_col, "player_collision", "Players bump into each other", UI.toggle())
	lcol.add_child(more_col)
	var hint := UI.label("It plays exactly like the official servers. Friends outside your network need UDP forwarded to the port and the one after it.", 15, UI.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lcol.add_child(hint)
	var scroll_left := ScrollContainer.new()
	scroll_left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_left.custom_minimum_size.x = 490
	scroll_left.add_child(left)
	row.add_child(scroll_left)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	var who := UI.glass_panel(22)
	who.size_flags_vertical = SIZE_EXPAND_FILL
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 10)
	who.add_child(wcol)
	var head := HBoxContainer.new()
	players_title = UI.heading("Players", 30)
	players_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(players_title)
	var log_toggle := UI.button("Show log", 16)
	head.add_child(log_toggle)
	wcol.add_child(head)
	var pscroll := ScrollContainer.new()
	pscroll.size_flags_vertical = SIZE_EXPAND_FILL
	pscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	players_list = VBoxContainer.new()
	players_list.size_flags_horizontal = SIZE_EXPAND_FILL
	players_list.add_theme_constant_override("separation", 6)
	pscroll.add_child(players_list)
	wcol.add_child(pscroll)
	right.add_child(who)
	var logs := UI.glass_panel(16)
	logs.size_flags_vertical = SIZE_EXPAND_FILL
	logs.visible = false
	log_box = logs
	server_log = RichTextLabel.new()
	server_log.scroll_following = true
	server_log.size_flags_vertical = SIZE_EXPAND_FILL
	server_log.add_theme_font_size_override("normal_font_size", 14)
	server_log.add_theme_color_override("default_color", Color(UI.TEXT, 0.8))
	server_log.selection_enabled = true
	logs.add_child(server_log)
	right.add_child(logs)
	log_toggle.pressed.connect(func() -> void:
		logs.visible = not logs.visible
		log_toggle.text = "Hide log" if logs.visible else "Show log")
	row.add_child(right)

	# Signed out: hosting is tied to an account.
	var gate := CenterContainer.new()
	gate.set_anchors_preset(PRESET_FULL_RECT)
	var box := UI.glass_panel(32)
	var gcol := VBoxContainer.new()
	gcol.add_theme_constant_override("separation", 14)
	box.add_child(gcol)
	gcol.add_child(UI.heading("Host a server", 40))
	var why := UI.label("Play with friends on your own computer. Sign in first: your server is tied to your account.", 18, UI.DIM)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 400
	gcol.add_child(why)
	var sign := UI.button("Sign in", 19, "primary")
	sign.size_flags_horizontal = SIZE_SHRINK_BEGIN
	sign.pressed.connect(_open_login)
	gcol.add_child(sign)
	gate.add_child(box)
	page.add_child(gate)
	server_signin = gate
	_fill_settings()
	_draw_server()
	return page


func _setting(parent: Container, key: String, title: String, control: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(UI.eyebrow(title))
	col.add_child(control)
	parent.add_child(col)
	server_fields[key] = control
	if control is LineEdit:
		(control as LineEdit).text_changed.connect(func(_t: String) -> void: _settings_changed())
	elif control is SpinBox:
		(control as SpinBox).value_changed.connect(func(_v: float) -> void: _settings_changed())
	elif control is OptionButton:
		(control as OptionButton).item_selected.connect(func(_i: int) -> void: _settings_changed())
	elif control is CheckButton:
		(control as CheckButton).toggled.connect(func(_on: bool) -> void: _settings_changed())


func _number(low: int, high: int) -> SpinBox:
	var n := SpinBox.new()
	n.min_value = low
	n.max_value = high
	n.rounded = true
	var e := n.get_line_edit()
	var look := UI.field("")
	for state in ["normal", "focus"]: e.add_theme_stylebox_override(state, look.get_theme_stylebox(state))
	e.add_theme_font_override("font", UI.font())
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_color_override("font_color", UI.TEXT)
	e.custom_minimum_size.y = 44
	look.free()
	return n


func _fill_settings() -> void:
	var s := host.settings
	(server_fields.name as LineEdit).text = str(s.name)
	(server_fields.motd as LineEdit).text = str(s.motd)
	(server_fields.max_players as SpinBox).set_value_no_signal(int(s.max_players))
	(server_fields.port as SpinBox).set_value_no_signal(int(s.port))
	var memory := server_fields.max_memory_mb as OptionButton
	for i in memory.item_count:
		if int(memory.get_item_metadata(i)) == int(s.max_memory_mb): memory.select(i)
	for key in ["player_collision", "public"]:
		(server_fields[key] as CheckButton).set_pressed_no_signal(bool(s[key]))


func _settings_changed() -> void:
	var memory := server_fields.max_memory_mb as OptionButton
	var server_name := (server_fields.name as LineEdit).text.strip_edges()
	host.save_settings({
		name = server_name.left(40) if server_name != "" else "My Void Realm",
		motd = (server_fields.motd as LineEdit).text.strip_edges().left(110),
		max_players = int((server_fields.max_players as SpinBox).value),
		port = int((server_fields.port as SpinBox).value),
		max_memory_mb = int(memory.get_item_metadata(memory.selected)) if memory.selected >= 0 else 4096,
		player_collision = (server_fields.player_collision as CheckButton).button_pressed,
		public = (server_fields.public as CheckButton).button_pressed,
	})
	_draw_address()


## Your public address, for friends outside your network.
func _find_address() -> void:
	var r := await net.fetch("/api/status")
	if r.ok: _public_ip = str(r.data.get("your_ip", ""))
	_draw_address()


func _draw_address() -> void:
	if server_address == null: return
	var port := int(host.settings.get("port", 24565))
	var lines := PackedStringArray()
	if bool(host.settings.get("public", true)): lines.append("Everyone finds it under Find a Server in the game.")
	else: lines.append("Friends on your network find it under Find a Server.")
	if _public_ip != "": lines.append("Your address: %s:%d" % [_public_ip, port])
	server_address.text = "\n".join(lines)


func _draw_server() -> void:
	if server_body == null: return
	var signed := accounts.current() != "" or _preview
	server_signin.visible = not signed
	server_body.visible = signed
	for key: String in server_fields:
		var c: Control = server_fields[key]
		if c is LineEdit: (c as LineEdit).editable = not host.running
		elif c is SpinBox: (c as SpinBox).editable = not host.running
		elif c is BaseButton: (c as BaseButton).disabled = host.running
	var have := host.updater.installed_version()
	if host.running:
		server_dot.color = UI.LIME if not host.stopping else UI.BAD
		server_state.text = "Stopping: saving the players" if host.stopping else "Running  -  %s" % str(host.info.get("version", have))
		players_title.text = "PLAYERS  %d / %d" % [host.players.size(), int(host.settings.max_players)]
	else:
		server_dot.color = UI.FAINT
		server_state.text = "Stopped" if have != "" else "Not installed yet"
		players_title.text = "PLAYERS"
	_draw_address()
	for c in players_list.get_children(): c.queue_free()
	if host.running and host.players.is_empty():
		players_list.add_child(UI.label("Nobody is on yet.", 17, UI.DIM))
	elif not host.running:
		players_list.add_child(UI.label("Start the server to see who plays on it.", 17, UI.DIM))
	for p: Dictionary in host.players:
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", UI.flat(UI.CONTROL, 6, 10))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		line.add_child(r)
		var n := UI.label(str(p.get("name", "?")), 18, UI.BAD if p.get("dead", false) else UI.TEXT, true)
		n.custom_minimum_size.x = 150
		r.add_child(n)
		r.add_child(UI.label("%s %d" % [str(p.get("class_id", "")).capitalize(), int(p.get("level", 0))], 16, UI.LIME))
		var where := UI.label(str(p.get("place", "")), 16, UI.DIM)
		where.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(where)
		r.add_child(UI.label("%d ms" % int(p.get("ping", 0)), 15, UI.DIM))
		var kick := UI.button("Kick", 15, "danger")
		kick.pressed.connect(host.kick.bind(str(p.get("name", ""))))
		r.add_child(kick)
		players_list.add_child(line)


func _on_host_changed() -> void:
	_draw_server()
	if mode == "server": _update_play()


func _on_server_log(line: String) -> void:
	if server_log: server_log.add_text(line + "\n")


func _update_server_button() -> void:
	var have := host.updater.installed_version()
	installed_label.text = ("Server  %s" % have) if have != "" else ""
	play.visible = not host.running
	stop_button.visible = host.running
	stop_button.disabled = host.stopping
	if busy: return
	play.disabled = false
	if accounts.current() == "":
		play.text = "SIGN IN"
	elif host.latest.is_empty():
		play.text = "START"
		play.disabled = true
		status.text = "Looking for the server build"
	elif not host.available():
		play.text = "SOON"
		play.disabled = true
		status.text = "The server runs on Linux for now"
	elif have == "":
		play.text = "INSTALL"
		status.text = "Server %s  -  %s" % [host.latest.version, Updater._mb(int(host.latest.platforms[Updater.platform()].get("download", 0)))]
	elif not host.updater.is_current(host.latest):
		play.text = "UPDATE"
		status.text = "Server %s is out" % host.latest.version
	else:
		play.text = "START"
		status.text = "Your server is running" if host.running else "Ready to start"


func _on_server_button() -> void:
	if accounts.current() == "":
		_open_login()
	elif not host.updater.is_current(host.latest):
		if busy or host.latest.is_empty(): return
		busy = true
		play.disabled = true
		play.text = "INSTALLING"
		bar.visible = true
		bar.value = 0
		var err := await host.updater.update(host.latest)
		busy = false
		bar.visible = false
		status.text = err if err != "" else "Server ready"
		_draw_server()
		_update_play()
	else:
		play.disabled = true
		status.text = "Starting your server"
		var err := await host.start(accounts.current(), accounts.token())
		status.text = err if err != "" else "Your server is running"
		_update_play()


# --- install folder and the launcher's own updates ---------------------------------------

## Moves the game and the server build to another folder (or, across drives,
## installs them there again).
func _pick_library() -> void:
	if busy or host.running:
		status.text = "Wait until the download or your server is done."
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.title = "Install Void of Exile in"
	dialog.current_dir = Paths.library()
	add_child(dialog)
	dialog.dir_selected.connect(func(dir: String) -> void:
		dialog.queue_free()
		_move_library(dir))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.6)


func _move_library(root: String) -> void:
	if root == "" or root == Paths.library(): return
	var moved := true
	for pair: Array in [[updater, Paths.game_dir(root)], [host.updater, Paths.server_dir(root)]]:
		var u: Updater = pair[0]
		var target: String = pair[1]
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if DirAccess.dir_exists_absolute(u.install_dir) and not DirAccess.dir_exists_absolute(target):
			if DirAccess.rename_absolute(u.install_dir, target) != OK: moved = false
		u.install_dir = target
	Paths.set_library(root)
	library_label.text = Paths.library()
	status.text = "Moved to %s" % root if moved else "Couldn't move the files there: they will be installed again in the new folder."
	_update_play()
	_draw_server()


## The newest launcher (mirrored on void.plainshow.se by the release sync).
func _check_launcher() -> void:
	var r := await net.fetch("/files/launcher/latest.json")
	if not r.ok or _newer(str(r.data.get("version", "")), VERSION) <= 0: return
	_launcher_latest = r.data
	launcher_update.text = "Update to %s" % str(r.data.version)
	launcher_update.visible = true
	status.text = "A new launcher is out: Settings, Update."


## Windows: fetch the online installer and let it replace this launcher (it
## starts the new one when done). Elsewhere: the download page.
func _update_launcher() -> void:
	if OS.get_name() != "Windows":
		OS.shell_open(Net.SITE + "/download")
		return
	if host.running or busy:
		status.text = "Stop your server and wait for downloads before updating the launcher."
		return
	launcher_update.disabled = true
	status.text = "Downloading the launcher update"
	var r := await net.fetch("/files/launcher/VoidOfExileSetup.exe", HTTPClient.METHOD_GET, {}, "", false)
	if not r.ok:
		launcher_update.disabled = false
		status.text = "Couldn't download the update: " + r.error
		return
	var setup := OS.get_user_data_dir().path_join("VoidOfExileSetup.exe")
	var f := FileAccess.open(setup, FileAccess.WRITE)
	f.store_buffer(r.body)
	f.close()
	# /S: silent, into this launcher's own folder (NSIS reads /D= last).
	var install_root := OS.get_executable_path().get_base_dir().get_base_dir()
	if OS.create_process(setup, ["/S", "/D=" + install_root.replace("/", "\\")]) <= 0:
		launcher_update.disabled = false
		status.text = "Couldn't start the update."
		return
	get_tree().quit()


## >0 when version a is newer than b ("1.10.0" > "1.9.2").
static func _newer(a: String, b: String) -> int:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q: return 1 if p > q else -1
	return 0


## --shots=<dir>: stills of every page (signed in as a preview name, nothing saved), then quit.
func _shots(dir: String) -> void:
	_preview = true
	await get_tree().create_timer(4.0).timeout
	for key in ["play", "server", "news", "settings", "login"]:
		if key == "login":
			_show_page("play")
			_open_login()
		else:
			login.visible = false
			account_button.text = "Preview   Lv 12"
			_draw_server()
			_show_page(key)
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("launcher_%s.png" % key))
	get_tree().quit()

