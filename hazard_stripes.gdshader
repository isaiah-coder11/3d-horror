shader_type spatial;
// Worn yellow-and-black hazard paint for hatch sills and deck markings.
//
// The diagonal bands are generated in world space so a marking box of any
// length still reads as one continuous strip, and a little noise breaks the
// paint up where boots and cargo have scuffed it.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 paint_color : source_color = vec3(0.72, 0.55, 0.07);
uniform vec3 dark_color : source_color = vec3(0.045, 0.045, 0.05);
uniform float stripe_width : hint_range(0.02, 0.5) = 0.10;
uniform float roughness : hint_range(0.0, 1.0) = 0.68;
uniform float scuff : hint_range(0.0, 1.0) = 0.55;

varying vec3 world_pos;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = world_pos.x + world_pos.z;
	float band = step(0.5, fract(along / (stripe_width * 2.0)));
	vec3 col = mix(dark_color, paint_color, band);

	float wear = noise2(world_pos.xz * 26.0) * noise2(world_pos.xz * 7.0);
	float bare = smoothstep(0.35, 0.85, wear) * scuff;
	col = mix(col, col * 0.45, bare * 0.6);

	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = 0.08;
}
