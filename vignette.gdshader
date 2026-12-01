shader_type canvas_item;
render_mode unshaded;

// Everything outside the middle of the screen falls away to black, so the
// suit lamp is the only thing really lighting what you look at.
uniform vec4 edge_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float inner_radius : hint_range(0.0, 1.5) = 0.34;
uniform float outer_radius : hint_range(0.05, 2.0) = 0.98;
uniform float strength : hint_range(0.0, 1.0) = 0.97;
uniform float aspect_scale : hint_range(0.4, 1.6) = 0.78;

void fragment() {
	vec2 uv = SCREEN_UV - vec2(0.5);
	uv.x *= aspect_scale;
	float d = length(uv) * 1.7;
	float edge = smoothstep(inner_radius, outer_radius, d);
	COLOR = vec4(edge_color.rgb, edge * strength);
}
