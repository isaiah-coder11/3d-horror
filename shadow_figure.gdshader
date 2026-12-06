shader_type spatial;
// A shadow with nobody casting it.
//
// Painted flat on a wall and multiplied into whatever the lamps are doing to
// that plating, so it darkens the wall the way a real shadow would instead of
// sitting on it like a sticker. Where the wall is unlit there is nothing to
// darken and the figure disappears, exactly as it should.
//
// The shape is a person walking: head, shoulders, two arms and two legs, the
// limbs scissoring on `gait`, edges softened so it reads as a shadow and not a
// cut-out.
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow_color : source_color = vec3(0.08, 0.085, 0.11);
uniform float gait = 0.0;
uniform float softness : hint_range(0.001, 0.08) = 0.015;

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

void fragment() {
	// The quad is the figure's own frame: y runs from the ground at 0 to the
	// crown at 1, and x is centred, already in the same units.
	vec2 p = vec2((UV.x - 0.5) * 0.62, UV.y);

	float swing = sin(gait) * 0.055;
	float lift = cos(gait) * 0.018;

	float body = capsule(p, vec2(0.0, 0.79), vec2(0.0, 0.52), 0.072);      // trunk
	body = min(body, length(p - vec2(0.0, 0.90)) - 0.052);                  // head
	body = min(body, capsule(p, vec2(-0.055, 0.80), vec2(-0.13 + swing, 0.56 + lift), 0.026));
	body = min(body, capsule(p, vec2(0.055, 0.80), vec2(0.13 - swing, 0.56 - lift), 0.026));
	body = min(body, capsule(p, vec2(-0.045, 0.53), vec2(-0.05 + swing, 0.04), 0.038));
	body = min(body, capsule(p, vec2(0.045, 0.53), vec2(0.05 - swing, 0.04), 0.038));

	float mask = smoothstep(softness, -softness, body) * opacity;
	ALBEDO = mix(vec3(1.0), shadow_color, mask);
	ALPHA = 1.0;
}
