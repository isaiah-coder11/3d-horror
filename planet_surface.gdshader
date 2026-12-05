shader_type spatial;
// A planet, as seen from the ship's windows.
//
// There is no sun in this scene, so the world lights itself: a soft terminator
// from an authored sun direction, banded cloud belts, and a thin lit rim where
// the atmosphere catches the light. Fog is skipped — planets are in vacuum, and
// the ship's fog is the air inside her, not the space outside.
render_mode unshaded, cull_back, fog_disabled;

uniform vec3 day_color : source_color = vec3(0.42, 0.50, 0.36);
uniform vec3 band_color : source_color = vec3(0.66, 0.60, 0.48);
uniform vec3 night_color : source_color = vec3(0.012, 0.016, 0.034);
uniform vec3 atmosphere_color : source_color = vec3(0.34, 0.55, 0.95);
uniform vec3 sun_direction = vec3(0.55, 0.42, 0.72);
uniform float band_frequency : hint_range(1.0, 24.0) = 7.0;
uniform float band_strength : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_strength : hint_range(0.0, 1.0) = 0.35;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.65;
uniform float glow_strength : hint_range(0.0, 0.5) = 0.06;
uniform float world_seed = 0.0;

varying vec3 local_dir;
varying vec3 world_normal;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(cell);
	float n100 = hash13(cell + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(cell + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(cell + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(cell + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(cell + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(cell + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(cell + vec3(1.0, 1.0, 1.0));
	return mix(
			mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
			f.z);
}

void vertex() {
	local_dir = normalize(VERTEX);
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(local_dir);
	vec3 shade_point = n + vec3(world_seed);

	// Belts across the equator, broken up so they never read as stripes.
	float belts = sin(n.y * band_frequency * 3.0 + noise3(shade_point * 2.6) * 2.4);
	belts = smoothstep(-0.4, 0.8, belts);
	float cloud = noise3(shade_point * 4.0 + vec3(belts)) * noise3(shade_point * 9.0) * 1.9;
	vec3 surface = mix(day_color, band_color, clamp(belts * band_strength + cloud * cloud_strength, 0.0, 1.0));

	// Which face of the world the sun is on: the night side is only just there.
	float lit = smoothstep(-0.1, 0.7, dot(normalize(world_normal), normalize(sun_direction)));
	vec3 col = surface * (0.055 + 1.2 * lit) + night_color;

	// The atmosphere: a thin bright edge on the lit limb.
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	col += atmosphere_color * rim * rim_strength * (0.2 + lit);

	ALBEDO = col + surface * glow_strength;
}
