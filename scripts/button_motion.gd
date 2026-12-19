class_name ButtonMotion
extends Node
## The game's button motion (scripts/ui/ui_motion.gd): the face eases between
## gray and lime and leans over on hover. Text and hit area never move.

var _owner: Button
var _face: StyleBoxFlat
var _goal: StyleBoxFlat
var _kind := "normal"
var _state_key := ""


static func attach(b: Button) -> void:
	var m := ButtonMotion.new()
	m._owner = b
	b.add_child(m, false, Node.INTERNAL_MODE_FRONT)


func _ready() -> void:
	_kind = str(_owner.get_meta("ui_kind", "normal"))
	_face = UI.face(_kind, _state()).duplicate()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_owner.add_theme_stylebox_override(state, _face)
	for sig: Signal in [_owner.mouse_entered, _owner.mouse_exited, _owner.button_down, _owner.button_up, _owner.focus_entered, _owner.focus_exited]:
		sig.connect(func() -> void: set_process(true))
	_owner.toggled.connect(func(_on: bool) -> void: set_process(true))
	_owner.draw.connect(func() -> void: if _goal == null or _state_key != _key(): set_process(true))
	_apply_ink()


func _key() -> String:
	return str([_owner.disabled, _owner.is_pressed(), _owner.is_hovered()])


func _state() -> String:
	if _owner.disabled: return "disabled"
	if _owner.is_pressed() or (_owner.toggle_mode and _owner.button_pressed): return "pressed"
	if _owner.is_hovered(): return "hover"
	return "normal"


func _apply_ink() -> void:
	var c := UI.ink(_kind, _state())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_owner.add_theme_color_override(key, c)
	_owner.add_theme_color_override("font_disabled_color", UI.ink(_kind, "disabled"))


func _process(delta: float) -> void:
	if not is_instance_valid(_owner): return
	_state_key = _key()
	_goal = UI.face(_kind, _state())
	var w := 1.0 - exp(-delta * 22.0)
	_face.bg_color = _face.bg_color.lerp(_goal.bg_color, w)
	_face.skew = _face.skew.lerp(_goal.skew, w)
	_apply_ink()
	_owner.queue_redraw()
	if _face.bg_color.is_equal_approx(_goal.bg_color) and _face.skew.is_equal_approx(_goal.skew): set_process(false)
