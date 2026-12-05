shader_type spatial;
// A distant sun seen through the glass.
//
// There are no lights out here, so the disc is drawn unshaded and brighter than
// the glow threshold, which is what gives it its halo. Fog is skipped: the fog
// in the ship is her air, not the space outside her.
render_mode unshaded, cull_back, fog_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float core_energy : hint_range(0.0, 20.0) = 5.0;
uniform float edge_energy : hint_range(0.0, 20.0) = 2.5;

void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = core_color * (core_energy + edge_energy * pow(edge, 3.0));
}
