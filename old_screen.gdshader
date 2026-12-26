shader_type canvas_item;
render_mode unshaded;

// Old screen finish: the whole 3D view is reread as an old colour film print
// seen through a worn suit visor. The colours lose some strength and turn warm,
// the blacks lift a little, the edges of the lens bend the room by a hair and
// split the colour there, fine grain moves over the picture, soft scanlines run
// across it and the brightness breathes slightly. Grime sits on the inside of
// the visor near the rim, and every slow breath fogs the lower corners for a
// moment. Now and then, for a blink, one band of the picture tears sideways and
// the colour drains, as if the ship itself skipped a step. The screen edges dim
// to a deep shadow but never quite go black, so the shape of the room still
// shows at the rim. The HUD sits on a higher layer and is not touched.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;

uniform float inner_radius : hint_range(0.0, 0.7) = 0.2;
uniform float outer_radius : hint_range(0.05, 0.75) = 0.68;
uniform float strength : hint_range(0.0, 1.0) = 0.60;

// Colour of the film: 0 keeps the true colours, 1 is full sepia.
uniform float sepia : hint_range(0.0, 1.0) = 0.45;
uniform vec3 warm_tint : source_color = vec3(1.0, 0.86, 0.66);
// Faded print: the darkest black is no longer fully black.
uniform float fade : hint_range(0.0, 0.2) = 0.03;
uniform vec3 fade_color : source_color = vec3(0.07, 0.055, 0.04);

uniform float grain : hint_range(0.0, 0.25) = 0.06;
uniform float scanlines : hint_range(0.0, 0.25) = 0.05;
uniform float line_count = 360.0;
uniform float flicker : hint_range(0.0, 0.08) = 0.012;

// The lens of the visor: a weak fish-eye curve and a thin colour fringe.
uniform float lens_warp : hint_range(0.0, 0.12) = 0.03;
uniform float aberration : hint_range(0.0, 0.01) = 0.0015;

// Grime on the inside of the glass, only where the rim darkens.
uniform float smudge : hint_range(0.0, 0.2) = 0.05;
uniform vec3 smudge_color : source_color = vec3(0.72, 0.76, 0.78);

// Breath mist on the lower rim, one slow breath every few seconds.
uniform float breath_mist : hint_range(0.0, 0.4) = 0.11;
uniform vec3 mist_color : source_color = vec3(0.78, 0.83, 0.86);
uniform float breath_rate = 0.19;

// The false step: one band tears for a blink, at an uneven interval.
uniform float glitch_every = 43.0;
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.6;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);

	// The visor bends the room slightly at the rim.
	vec2 duv = 0.5 + c * (1.0 + lens_warp * r2);

	// A rare tear: one horizontal band slips sideways for a blink, once every
	// glitch_every seconds or so, and the colour slips out of it.
	float cyc = TIME / glitch_every;
	float ci = floor(cyc);
	float cf = fract(cyc);
	float g_start = 0.12 + hash11(ci * 7.13 + 2.7) * 0.76;
	float g_len = 0.09 / glitch_every;
	float g = smoothstep(g_start, g_start + g_len * 0.1, cf)
		* (1.0 - smoothstep(g_start + g_len * 0.9, g_start + g_len, cf));
	float band_y = hash11(ci * 3.71 + 9.2);
	float in_band = smoothstep(band_y - 0.004, band_y + 0.004, uv.y)
		* (1.0 - smoothstep(band_y + 0.045, band_y + 0.06, uv.y));
	duv.x += (in_band * 0.02 + 0.0012) * glitch_strength * g;

	// Thin colour fringe that grows toward the rim and spikes on the tear.
	vec2 dir = normalize(c + vec2(0.000001));
	float ab = aberration * (0.3 + 2.4 * r2) * (1.0 + 3.0 * g);
	vec3 col;
	col.r = texture(screen_tex, duv + dir * ab).r;
	col.g = texture(screen_tex, duv).g;
	col.b = texture(screen_tex, duv - dir * ab).b;

	// Old colour film: strength comes out, a warm cast goes in.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma) * warm_tint, sepia);

	// Faded print.
	col = mix(col, fade_color, fade);

	// The tear drains the colour for the blink it lasts.
	col = mix(col, vec3(dot(col, vec3(0.333))) * warm_tint, 0.45 * g * glitch_strength);

	// Vignette edge distance, needed for the grime and breath masks below.
	float edge = smoothstep(inner_radius, outer_radius, length(c));

	// Smears on the inside of the glass near the rim: fixed, so they stay on
	// the visor while the room moves behind them.
	float blot = noise2(uv * 9.0 + 3.1) * 0.6 + noise2(uv * 23.0 + 7.7) * 0.4;
	float mark = smoothstep(0.55, 0.86, blot) * edge;
	col = mix(col, col * 0.6 + smudge_color * 0.18, mark * smudge);

	// Breath: mist creeps in from the lower rim, thins, and comes back.
	float breath = 0.5 + 0.5 * sin(TIME * 6.2831853 * breath_rate - 1.2);
	breath = smoothstep(0.15, 1.0, breath);
	float low = smoothstep(0.38, 1.0, uv.y);
	float side = smoothstep(0.12, 0.5, abs(uv.x - 0.5));
	float drift = noise2(uv * 4.0 + vec2(TIME * 0.03, -TIME * 0.02));
	float mist = breath * breath_mist
		* clamp(low * (0.5 + 0.5 * side) + edge * 0.22, 0.0, 1.0)
		* (0.35 + 0.9 * drift);
	col = mix(col, col * 0.62 + mist_color * (0.16 + 0.25 * luma), clamp(mist, 0.0, 1.0));

	// Fine grain, a new field every frame.
	vec2 cell = floor(FRAGCOORD.xy * 0.75);
	float n = hash21(cell + floor(TIME * 24.0) * vec2(37.0, 17.0));
	col += (n - 0.5) * grain * (1.0 + 0.6 * g);

	// Soft scanlines and a slow brightness breath, like an old tube.
	float line = 0.5 + 0.5 * sin(uv.y * line_count * 6.2831853);
	col *= 1.0 - scanlines * line;
	col *= 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 17.0));

	// Vignette: darken the edges, leaving the geometry at the rim readable.
	col *= 1.0 - edge * strength;

	COLOR = vec4(col, 1.0);
}
