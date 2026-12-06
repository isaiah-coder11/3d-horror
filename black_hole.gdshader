shader_type spatial;
// The black hole beyond the bow.
//
// A single picture of an accretion disc, hung flat in the dark. The picture's
// own black background is thrown away, so the disc burns out of empty space
// instead of sitting on a black rectangle, while the hole's shadow is kept
// solid: whatever is behind it is swallowed. Nothing out there lights it, so it
// is drawn unshaded and hotter than the glow threshold, where the ship's bloom
// takes over and makes it burn.
render_mode unshaded, blend_mix, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D disk_texture : source_color, filter_linear_mipmap, repeat_disable;

// How hot the disc burns. Above 1.0 the brightest gas passes the glow
// threshold and blooms.
uniform float brightness : hint_range(0.0, 6.0) = 2.2;

// The picture's black background becomes transparency between these two
// luminances, so the gas fades into space rather than ending at a hard edge.
uniform float fade_low : hint_range(0.0, 0.3) = 0.008;
uniform float fade_high : hint_range(0.01, 0.6) = 0.20;

// The hole itself: a black disc in the picture that has to stay opaque, or a
// star would shine through it. Measured from the picture at import.
uniform vec2 shadow_center = vec2(0.449, 0.415);
uniform float shadow_radius : hint_range(0.0, 0.6) = 0.225;
uniform float shadow_softness : hint_range(0.001, 0.2) = 0.055;

// The picture's width over its height, so the shadow stays round on a quad
// that is wider than it is tall. The script sets this from the texture.
uniform float aspect = 1.775;

// One frame of gas would read as a photograph. A slow breath of heat and a
// drift narrower than a pixel keep it alive without smearing it.
uniform float breath : hint_range(0.0, 0.3) = 0.045;
uniform float breath_speed : hint_range(0.0, 2.0) = 0.21;
uniform float drift : hint_range(0.0, 0.01) = 0.0018;
uniform float drift_speed : hint_range(0.0, 4.0) = 0.55;

void fragment() {
	vec2 uv = UV;
	float time = TIME;

	// The gas slides against itself, a hair at a time.
	uv += vec2(
		sin(uv.y * 11.0 + time * drift_speed) * drift,
		cos(uv.x * 8.0 - time * drift_speed * 0.7) * drift * 0.7);

	vec3 picture = texture(disk_texture, uv).rgb;
	float luminance = max(picture.r, max(picture.g, picture.b));

	// Where the picture is bright enough to be real gas.
	float lit = smoothstep(fade_low, fade_high, luminance);

	// Where the hole is. Inside the shadow the alpha stays at one and the
	// colour is black, so the hole is a hole and not a window.
	float slice = length((UV - shadow_center) * vec2(aspect, 1.0));
	float shadow = 1.0 - smoothstep(shadow_radius - shadow_softness, shadow_radius + shadow_softness, slice);

	float heat = brightness * (1.0 + breath * sin(time * breath_speed));
	ALBEDO = picture * heat;
	ALPHA = max(lit, shadow);
}
