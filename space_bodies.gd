extends Node3D
## The worlds the ship passes on her way through the dark.
##
## A handful of planets and a couple of suns, built here at startup and then
## drifting slowly around the ship's own axis, so any window can catch one going
## by. Nothing here touches the ship or the rooms: every world rides far outside
## the hull, where only a window ever sees it.
##
## Every dial is an export: how many worlds, how big, how far out, how fast they
## crawl across the sky, and the colours they are made of.

const PLANET_SHADER := preload("res://planet_surface.gdshader")
const SUN_SHADER := preload("res://star_glow.gdshader")

@export_group("Planets")
@export var planet_count := 5
@export var planet_radius_min := 6.0    ## metres, as seen from the ship
@export var planet_radius_max := 14.0
@export var planet_distance_min := 72.0 ## metres from the ship's axis
@export var planet_distance_max := 118.0
@export var ring_chance := 0.45         ## how often a planet wears rings

@export_group("Suns")
@export var sun_count := 2
@export var sun_radius_min := 7.0
@export var sun_radius_max := 13.0
@export var sun_distance_min := 165.0
@export var sun_distance_max := 245.0

@export_group("Drift")
## How fast a world crawls across the sky, in degrees per second. Slower than
## the stars, so a planet takes its time crossing a window.
@export var drift_degrees := 0.35
## Each world gets its own speed, this much either side of the mean.
@export var drift_variation := 0.35
## Where they turn about: the ship's own axis.
@export var orbit_center := Vector3(0.0, 2.0, 0.0)

## The worlds are spread round the ship, one at each window's doorway to the
## sky, so there is always something to see out of the glass.
const FIRST_ANGLE := -PI * 0.5

## One world: where it is in its slow circle, how fast it turns, and the node
## that carries it through the sky.
class Body:
	var node: Node3D
	var disc: Node3D
	var angle := 0.0
	var speed := 0.0
	var radius := 60.0
	var height := 0.0
	var spin := 0.05


var _palette: Array[Dictionary] = [
	{"day": Color(0.30, 0.44, 0.33), "band": Color(0.60, 0.57, 0.45), "air": Color(0.36, 0.58, 0.95)},
	{"day": Color(0.46, 0.34, 0.27), "band": Color(0.74, 0.58, 0.40), "air": Color(0.95, 0.62, 0.42)},
	{"day": Color(0.26, 0.33, 0.46), "band": Color(0.52, 0.62, 0.76), "air": Color(0.62, 0.78, 1.0)},
	{"day": Color(0.38, 0.38, 0.40), "band": Color(0.62, 0.63, 0.66), "air": Color(0.72, 0.80, 0.92)},
	{"day": Color(0.42, 0.30, 0.42), "band": Color(0.66, 0.50, 0.68), "air": Color(0.86, 0.66, 1.0)},
]

var _bodies: Array[Body] = []


func _ready() -> void:
	for i in planet_count:
		_build_planet(i)
	for i in sun_count:
		_build_sun(i)


func _process(delta: float) -> void:
	for body in _bodies:
		var node := body.node
		if node == null or not is_instance_valid(node):
			continue
		body.angle = fposmod(body.angle + body.speed * delta, TAU)
		node.global_position = orbit_center + Vector3(
			cos(body.angle) * body.radius, body.height, sin(body.angle) * body.radius)
		if is_instance_valid(body.disc):
			body.disc.rotate_y(body.spin * delta)


func _build_planet(index: int) -> void:
	var radius := randf_range(planet_radius_min, planet_radius_max)
	var pal: Dictionary = _palette[index % _palette.size()]

	var node := Node3D.new()
	node.name = "Planet_%d" % index
	add_child(node)

	var disc := MeshInstance3D.new()
	disc.name = "World"
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	disc.mesh = sphere
	disc.scale = Vector3.ONE * radius
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.rotation = Vector3(deg_to_rad(randf_range(-24.0, 24.0)), 0.0, deg_to_rad(randf_range(-18.0, 18.0)))

	var mat := ShaderMaterial.new()
	mat.shader = PLANET_SHADER
	mat.set_shader_parameter("day_color", pal["day"])
	mat.set_shader_parameter("band_color", pal["band"])
	mat.set_shader_parameter("atmosphere_color", pal["air"])
	mat.set_shader_parameter("band_frequency", randf_range(4.0, 12.0))
	mat.set_shader_parameter("band_strength", randf_range(0.25, 0.7))
	mat.set_shader_parameter("cloud_strength", randf_range(0.1, 0.55))
	mat.set_shader_parameter("world_seed", randf_range(0.0, 40.0))
	disc.material_override = mat
	node.add_child(disc)

	if randf() < ring_chance:
		var rings := MeshInstance3D.new()
		rings.name = "Rings"
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 1.55
		torus.outer_radius = radius * 1.95
		torus.rings = 64
		torus.ring_segments = 6
		rings.mesh = torus
		rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rings.rotation = Vector3(deg_to_rad(randf_range(62.0, 86.0)), 0.0, deg_to_rad(randf_range(-22.0, 22.0)))
		var ring_mat := StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring_mat.albedo_color = Color(0.76, 0.72, 0.62, 0.55)
		rings.material_override = ring_mat
		node.add_child(rings)

	var body := Body.new()
	body.node = node
	body.disc = disc
	body.radius = randf_range(planet_distance_min, planet_distance_max)
	body.height = randf_range(-9.0, 11.0)
	body.angle = _spread(index, planet_count)
	body.speed = _speed()
	body.spin = randf_range(0.02, 0.08)
	_bodies.append(body)


func _build_sun(index: int) -> void:
	var radius := randf_range(sun_radius_min, sun_radius_max)

	var node := Node3D.new()
	node.name = "Sun_%d" % index
	add_child(node)

	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	disc.mesh = sphere
	disc.scale = Vector3.ONE * radius
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = SUN_SHADER
	var warm := randf()
	mat.set_shader_parameter("core_color", Color(1.0, 0.96 - warm * 0.12, 0.86 - warm * 0.3))
	mat.set_shader_parameter("core_energy", randf_range(3.5, 8.0))
	mat.set_shader_parameter("edge_energy", randf_range(1.5, 4.5))
	disc.material_override = mat
	node.add_child(disc)

	var body := Body.new()
	body.node = node
	body.disc = disc
	body.radius = randf_range(sun_distance_min, sun_distance_max)
	body.height = randf_range(-20.0, 26.0)
	body.angle = _spread(index, sun_count) + randf_range(-0.5, 0.5)
	body.speed = _speed()
	body.spin = randf_range(0.03, 0.09)
	_bodies.append(body)


## Worlds are laid out one per window direction, then nudged so they never look
## like they were placed on a grid.
func _spread(index: int, count: int) -> float:
	var step := TAU / float(maxi(count, 1))
	return FIRST_ANGLE + step * float(index) + randf_range(-0.35, 0.35)


func _speed() -> float:
	var mean := deg_to_rad(drift_degrees)
	return mean * randf_range(1.0 - drift_variation, 1.0 + drift_variation)
