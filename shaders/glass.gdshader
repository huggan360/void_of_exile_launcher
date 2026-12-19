shader_type canvas_item;
render_mode unshaded;
// Glass: the pre-blurred backdrop under a panel, with the panel's rounded corners.
uniform sampler2D blurred : filter_linear, repeat_disable;
uniform vec2 panel_pos;      // panel's top-left in the window
uniform vec2 panel_size;
uniform vec2 shown_pos;      // where the backdrop is drawn (cover fit)
uniform vec2 shown_size;
uniform float radius = 8.0;
void fragment() {
	vec2 px = panel_pos + UV * panel_size;
	vec3 backdrop = texture(blurred, clamp((px - shown_pos) / shown_size, 0.0, 1.0)).rgb;
	float r = min(radius, min(panel_size.x, panel_size.y) * 0.5);
	vec2 half_size = panel_size * 0.5;
	vec2 q = abs(UV * panel_size - half_size) - half_size + vec2(r);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
	COLOR = vec4(backdrop, 1.0 - smoothstep(-0.75, 0.75, edge));
}
