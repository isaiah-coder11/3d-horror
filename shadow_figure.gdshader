shader_type spatial;
// A shadow with nobody casting it.
//
// Painted flat on a wall and blended over whatever is behind it. It reads
// against the plating it is drawn on: on a lit wall it is a black shape that
// eats the light, and in a corridor with no beam in it the same shape shows as
// a faint cold one, the way a body is seen in near-dark. Nothing here casts it.
//
// The shape is a person walking: head, shoulders, two arms and two legs, the
// limbs scissoring on `gait`, edges softened so it reads as a shadow and not a
// cut-out.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow_color : source_color = vec3(0.015, 0.017, 0.024);
uniform vec3 dark_figure : source_color = vec3(0.3, 0.34, 0.42);
uniform float body_alpha : hint_range(0.0, 1.0) = 0.9;
uniform float ghost_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float gait = 0.0;
uniform float softness : hint_range(0.001, 0.08) = 0.022;

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

void fragment() {
	// The quad is the figure's own frame: y runs from the ground at 0 to the
	// crown at 1, and x is centred, already in the same units. A quad's UVs run
	// downwards, so the height is flipped to keep the head at the top.
	vec2 p = vec2((UV.x - 0.5) * 0.62, 1.0 - UV.y);

	float swing = sin(gait) * 0.055;
	float lift = cos(gait) * 0.018;

	float body = capsule(p, vec2(0.0, 0.79), vec2(0.0, 0.52), 0.072);      // trunk
	body = min(body, length(p - vec2(0.0, 0.90)) - 0.052);                  // head
	body = min(body, capsule(p, vec2(-0.055, 0.80), vec2(-0.13 + swing, 0.56 + lift), 0.026));
	body = min(body, capsule(p, vec2(0.055, 0.80), vec2(0.13 - swing, 0.56 - lift), 0.026));
	body = min(body, capsule(p, vec2(-0.045, 0.53), vec2(-0.05 + swing, 0.04), 0.038));
	body = min(body, capsule(p, vec2(0.045, 0.53), vec2(0.05 - swing, 0.04), 0.038));

	float mask = smoothstep(softness, -softness, body) * opacity;

	// How much light is already on the plating here: enough of it and the figure
	// is a shadow, almost none and it is a faint shape in the dark.
	vec3 behind = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float wall = max(behind.r, max(behind.g, behind.b));
	float lit = smoothstep(0.10, 0.16, wall);

	ALBEDO = mix(dark_figure, shadow_color, lit);
	ALPHA = mask * mix(ghost_alpha, body_alpha, lit);
}
