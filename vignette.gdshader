shader_type canvas_item;
render_mode unshaded;

// Screen-edge darkening: the middle stays clear, the corners fall to black, so
// the suit lamp is the only thing really lighting what you look at. Distance is
// measured from the centre of the screen in half-screen units (0 = centre,
// 0.5 = edge midpoint, 0.71 = corner).
uniform float inner_radius : hint_range(0.0, 0.7) = 0.2;
uniform float outer_radius : hint_range(0.05, 0.75) = 0.58;
uniform float strength : hint_range(0.0, 1.0) = 0.97;

void fragment() {
	float d = length(SCREEN_UV - vec2(0.5));
	float edge = smoothstep(inner_radius, outer_radius, d);
	COLOR = vec4(0.0, 0.0, 0.0, edge * strength);
}
