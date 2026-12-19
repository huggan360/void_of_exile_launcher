class_name Glass
extends Node2D
## Draws the blurred backdrop behind a glass panel (the game blurs the screen
## itself; the launcher's backdrop is one picture, so a blurred copy of it,
## lined up with where the sharp one is drawn, looks the same and costs nothing).
## A Node2D so containers never lay it out; it draws the panel's own rectangle.

const BLURRED := preload("res://assets/backdrop_blur.jpg")
## Where the sharp backdrop is drawn in the window (set by the launcher).
static var shown := Rect2()
var _owner: Control
var _radius := 8.0


static func attach(panel: Control, radius := 8.0) -> void:
	var g := Glass.new()
	g._owner = panel
	g._radius = radius
	g.show_behind_parent = true
	panel.add_child(g, false, Node.INTERNAL_MODE_FRONT)


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glass.gdshader")
	m.set_shader_parameter("blurred", BLURRED)
	m.set_shader_parameter("radius", _radius)
	material = m


func _process(_delta: float) -> void:
	if is_visible_in_tree(): queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_owner): return
	var m := material as ShaderMaterial
	var rect := _owner.get_global_rect()
	m.set_shader_parameter("panel_pos", rect.position)
	m.set_shader_parameter("panel_size", rect.size)
	m.set_shader_parameter("shown_pos", shown.position)
	m.set_shader_parameter("shown_size", shown.size if shown.size != Vector2.ZERO else get_viewport_rect().size)
	var s := _owner.size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([Color.WHITE]),
		PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]))
