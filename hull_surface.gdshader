shader_type spatial;
// A working ship's interior finish, in the dark.
//
// The rooms are built from plain boxes, so this shader supplies everything the
// geometry cannot: staggered hull plates with recessed seams, rivet rows along
// those seams, a heavy structural frame every few metres, a darker painted
// band along the floor, worn bare metal on plate edges, and settled grime with
// vertical streaks. Everything is generated from world position, so the pattern
// carries across separate wall and ceiling boxes as if they were one hull.
//
// Colours and spacing are per-material parameters, so the same shader gives
// walls, decks, ceilings and painted trim their own character.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 upper_tint : source_color = vec3(0.2, 0.22, 0.26);
uniform vec3 lower_tint : source_color = vec3(0.115, 0.13, 0.16);
uniform vec3 grime_color : source_color = vec3(0.075, 0.07, 0.062);
uniform float lower_height = 1.05;
uniform float lower_fade : hint_range(0.0, 1.0) = 0.75;
uniform float metallic : hint_range(0.0, 1.0) = 0.55;
uniform float roughness : hint_range(0.0, 1.0) = 0.55;
uniform float paint : hint_range(0.0, 1.0) = 0.0;
uniform float panel_size : hint_range(0.2, 12.0) = 2.1;
uniform float frame_size : hint_range(1.0, 24.0) = 6.4;
uniform float seam_width : hint_range(0.002, 0.05) = 0.014;
uniform float seam_strength : hint_range(0.0, 1.0) = 1.0;
uniform float rivet_spacing : hint_range(0.1, 1.0) = 0.34;
uniform float rivet_size : hint_range(0.005, 0.06) = 0.021;
uniform float rivet_strength : hint_range(0.0, 1.0) = 0.8;
uniform float wear_strength : hint_range(0.0, 1.0) = 0.65;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.55;
uniform float streak_strength : hint_range(0.0, 2.0) = 1.0;
// Damp patches: pooled coolant and old spills leave a wet skin that catches
// the lamps, so a deck is not one dry matte slab. 0 keeps the surface dry.
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
// Plate-to-plate variety for the big hull surfaces: 0 keeps one even finish,
// 1 lets plates differ in tone, swaps some for replacement plates in another
// colour and lays broad grime clouds and scuffs across the seams. Props keep 0.
uniform float panel_variety : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);

	// Pick the two world axes the current face spans, so the plating on walls,
	// floors and ceilings stays square and continuous from box to box.
	vec3 an = abs(n);
	vec2 uv = world_pos.xy;
	if (an.x > an.y && an.x > an.z) {
		uv = world_pos.zy;
	} else if (an.z > an.y) {
		uv = world_pos.xy;
	} else {
		uv = world_pos.xz;
	}

	// Hull plates.
	vec2 cell = uv / panel_size;
	vec2 cid = floor(cell);
	vec2 inner = fract(cell);
	float edge = min(min(inner.x, 1.0 - inner.x), min(inner.y, 1.0 - inner.y)) * panel_size;
	float variation = hash21(cid + 17.3);

	float seam = (1.0 - smoothstep(seam_width * 0.35, seam_width, edge)) * seam_strength;

	// Structural frame: a darker, wider line on a slower grid.
	vec2 frame_cell = fract(uv / frame_size);
	float frame_edge = min(min(frame_cell.x, 1.0 - frame_cell.x), min(frame_cell.y, 1.0 - frame_cell.y)) * frame_size;
	float frame_line = (1.0 - smoothstep(seam_width * 0.6, seam_width * 2.4, frame_edge)) * seam_strength;

	// Rows of rivets just inside every plate seam.
	vec2 rivet_cell = fract(uv / rivet_spacing) - 0.5;
	float rivet_dist = length(rivet_cell) * rivet_spacing;
	float rivet = (1.0 - smoothstep(rivet_size * 0.4, rivet_size, rivet_dist))
			* (1.0 - smoothstep(0.0, 0.085, edge)) * rivet_strength;

	// Two-tone paint: a darker band from the deck up to the window line.
	float lower = (1.0 - smoothstep(lower_height - 0.05, lower_height + 0.05, world_pos.y)) * lower_fade;
	vec3 base = mix(upper_tint, lower_tint, lower);
	base *= 1.0 + (variation - 0.5) * mix(0.12, 0.045, paint);

	// Variety between plates: each plate is cut and painted a little differently,
	// a few are later replacements in another colour, and broad grime clouds
	// drift across plate borders so a wall never reads as one flat sheet.
	float tone = hash21(cid + vec2(5.7, 9.1));
	float drift = hash21(cid + vec2(31.4, 2.3));
	vec3 cool_warm = mix(vec3(1.07, 0.97, 0.90), vec3(0.90, 0.98, 1.09), drift);
	base *= mix(vec3(1.0), (0.86 + tone * 0.30) * cool_warm, panel_variety * 0.75);
	float swapped = step(0.875, hash21(cid + vec2(77.1, 3.4)));
	vec3 patch_tint = mix(vec3(0.115, 0.125, 0.145), vec3(0.29, 0.23, 0.14),
			hash21(cid + vec2(13.3, 6.1)));
	patch_tint *= 0.80 + 0.45 * hash21(cid + vec2(2.0, 8.8));
	base = mix(base, patch_tint, swapped * panel_variety * 0.62);

	float cloud = smoothstep(0.46, 0.86, fbm2(uv * 0.21 + vec2(3.7, 8.1)));
	base = mix(base, grime_color, cloud * panel_variety * 0.32);

	// Paint worn through to bare metal along plate edges.
	float bare = (1.0 - smoothstep(0.0, 0.075, edge)) * wear_strength;
	base = mix(base, base * 1.7 + vec3(0.025), bare * 0.35);

	// Grime sits at the bottom of the walls and on upward faces, blotchy.
	float blotch = fbm2(uv * 1.15 + vec2(world_pos.y * 0.45));
	float low_grime = 1.0 - smoothstep(0.0, 1.25, world_pos.y);
	float dust = smoothstep(0.4, 1.0, n.y) * 0.45;
	float grime = clamp((blotch - 0.4) * 1.15 + low_grime * 0.5 + dust, 0.0, 1.0) * grime_strength;
	base = mix(base, grime_color, grime * 0.5);

	// Vertical drip streaks down the walls.
	float streak = fbm2(vec2(uv.x * 7.5, uv.y * 0.6 + 4.7));
	float streak_mask = smoothstep(0.62, 0.95, streak) * streak_strength;
	base = mix(base, grime_color, streak_mask * 0.22 * (0.35 + low_grime));

	// Scuffs and scrapes across the paint.
	float scuff = smoothstep(0.72, 0.94, fbm2(vec2(uv.x * 17.0 + uv.y * 3.1, uv.y * 1.4 + 4.2)));
	base = mix(base, base * 1.6 + vec3(0.02), scuff * panel_variety * 0.22);

	// Wet patches: the paint darkens and the surface turns glossy where it is damp.
	float damp = smoothstep(0.5, 0.8, fbm2(uv * 0.36 + vec2(11.3, 4.9)));
	float wet = damp * wetness;
	base *= 1.0 - 0.30 * wet;

	base *= 1.0 - 0.42 * seam - 0.30 * frame_line;
	base = mix(base, base * 1.9 + vec3(0.02), rivet * 0.75);

	float rough = roughness + seam * 0.2 + frame_line * 0.12 + grime * 0.18 - bare * 0.14 - rivet * 0.12 - wet * 0.5
			+ (tone - 0.5) * 0.20 * panel_variety + cloud * 0.10 * panel_variety;

	ALBEDO = base;
	METALLIC = clamp(mix(metallic, metallic * 0.3, paint) - grime * 0.25 + rivet * 0.12, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	AO = clamp(1.0 - seam * 0.5 - frame_line * 0.3 - grime * 0.32, 0.0, 1.0);
}
