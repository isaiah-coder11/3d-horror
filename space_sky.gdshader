shader_type sky;
// Deep space, seen through the ship's windows.
//
// The rooms are lit by almost nothing and the glass takes light away, so the
// stars here are drawn a little larger and brighter than the real sky would
// be: they have to survive both the glass and the dark. A faint band of dust
// curves overhead so the ship reads as drifting in space instead of sitting
// inside a black box.

uniform vec3 void_color : source_color = vec3(0.004, 0.006, 0.013);
uniform vec3 dust_color : source_color = vec3(0.10, 0.15, 0.30);
uniform vec3 star_color : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 dust_axis = vec3(0.18, 0.55, 0.82);
uniform float dust_strength : hint_range(0.0, 1.0) = 0.7;
uniform float star_density : hint_range(0.0, 1.0) = 0.3;
uniform float star_brightness : hint_range(0.0, 8.0) = 2.6;
uniform float star_size : hint_range(0.2, 3.0) = 1.5;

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

// One star per cell of the sky, kept small so it stays a point of light.
float star_layer(vec3 dir, float cells, float cut, float radius) {
	vec3 p = dir * cells;
	vec3 cell = floor(p);
	if (hash13(cell + 7.7) < cut) {
		return 0.0;
	}
	vec3 jitter = vec3(
			hash13(cell + vec3(1.7, 0.3, 0.0)),
			hash13(cell + vec3(0.0, 3.1, 0.9)),
			hash13(cell + vec3(0.5, 0.0, 5.3)));
	vec3 center = cell + 0.15 + jitter * 0.7;
	float d = length(p - center);
	float core = smoothstep(radius, radius * 0.25, d);
	float halo = smoothstep(radius * 2.4, radius, d) * 0.18;
	return core + halo;
}

void sky() {
	vec3 dir = EYEDIR;

	// A soft band of dust across the sky, like a spiral arm seen edge on.
	float band = pow(max(1.0 - abs(dot(dir, normalize(dust_axis))), 0.0), 3.0);
	float cloud = noise3(dir * 4.0) * noise3(dir * 9.0 + vec3(3.1, 1.7, 5.3)) * 3.4;
	vec3 col = void_color + dust_color * band * cloud * dust_strength;

	// Three layers: near stars are bigger, far ones only just show.
	float cut = mix(0.975, 0.88, star_density);
	float light = star_layer(dir, 70.0, cut, 0.16 * star_size);
	light += star_layer(dir, 160.0, cut, 0.30 * star_size) * 0.55;
	light += star_layer(dir, 320.0, cut, 0.50 * star_size) * 0.30;
	COLOR = col + star_color * light * star_brightness;
}
