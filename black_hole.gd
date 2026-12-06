extends Node3D
## The thing the ship is falling towards.
##
## One picture of a black hole, hung on a quad out in the dark: the accretion
## disc burns along the horizontal, its light bent over the top of the shadow,
## and the hole swallows everything behind it. The quad is kept turned to
## whoever is looking at it, so it never reads as a picture seen from the side.
##
## Open this scene on its own and press F6 to look at it. The preview camera and
## the starry sky are switched on only when the scene is run by itself, so the
## game can use the same scene as scenery outside a window.

const DISK_TEXTURE := preload("res://black_hole_disk.webp")
const DISK_SHADER := preload("res://black_hole.gdshader")
const SKY_SHADER := preload("res://space_sky.gdshader")

@export_group("The hole")
## Metres across the disc, as seen from the ship. The height follows the
## picture's own proportions.
@export var diameter := 46.0
## How hot it burns. Above 1.0 the brightest gas blooms.
@export var brightness := 2.2
## Keep it turned to whoever is looking.
@export var faces_camera := true

@export_group("Orbit")
## Degrees of the ship's slow circle around the hole that pass each second:
## the hole swings across the windows instead of hanging there like a poster.
## Slower than the worlds nearer the ship, which is what distance does.
@export var orbit_degrees := 0.1
## What the ship circles: her own axis, so the hole keeps its height in the sky
## and never comes near the hull.
@export var orbit_center := Vector3(0.0, 2.0, 0.0)

@export_group("Preview")
## Metres from the disc where the preview camera stands.
@export var preview_distance := 25.0
@export var preview_fov := 58.0

@onready var _disc: MeshInstance3D = $Disc

var _material: ShaderMaterial
var _orbit_angle := 0.0
var _orbit_radius := -1.0
var _orbit_height := 0.0


func _ready() -> void:
	var aspect := float(DISK_TEXTURE.get_width()) / float(maxi(DISK_TEXTURE.get_height(), 1))

	# Each black hole gets its own quad and its own material, so two of them in
	# one scene can be different sizes and different temperatures.
	var quad := QuadMesh.new()
	quad.size = Vector2(diameter, diameter / maxf(aspect, 0.01))
	_disc.mesh = quad

	_material = ShaderMaterial.new()
	_material.shader = DISK_SHADER
	_material.set_shader_parameter("disk_texture", DISK_TEXTURE)
	_material.set_shader_parameter("aspect", aspect)
	_disc.material_override = _material
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.extra_cull_margin = diameter
	_apply()

	# Checked a frame later, once the scene tree knows which scene is being
	# played: run on its own, this one lends itself a camera and a sky to be
	# seen against, and inside the game both are left out.
	call_deferred("_maybe_preview")


func _maybe_preview() -> void:
	if not is_inside_tree() or get_tree().current_scene != self:
		return
	_start_preview()


func _process(delta: float) -> void:
	_orbit(delta)
	if faces_camera:
		_face_camera()


## The ship is not standing still: she is falling around the hole, so the hole
## swings across her windows. Only the angle changes. The distance and the
## height stay put, exactly as a world seen from orbit would.
func _orbit(delta: float) -> void:
	if _orbit_radius < 0.0:
		var offset := global_position - orbit_center
		_orbit_radius = Vector2(offset.x, offset.z).length()
		_orbit_height = offset.y
		_orbit_angle = atan2(offset.z, offset.x)
	if _orbit_radius < 0.01 or is_zero_approx(orbit_degrees):
		return
	_orbit_angle = fposmod(_orbit_angle + deg_to_rad(orbit_degrees) * delta, TAU)
	global_position = orbit_center + Vector3(
		cos(_orbit_angle) * _orbit_radius, _orbit_height, sin(_orbit_angle) * _orbit_radius)


func _face_camera() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_camera := camera.global_position - global_position
	if to_camera.length_squared() < 0.01:
		return
	# Point the picture's face (+Z) at the camera, leaving its place in the sky
	# alone.
	global_transform = global_transform.looking_at(global_position - to_camera, Vector3.UP)


## Push the dials onto the shader: size is in the mesh, heat on the material.
func _apply() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("brightness", brightness)


func _start_preview() -> void:
	# The camera is made here, not authored in the scene: scenery hung outside
	# the ship must never be able to take the view away from the suit.
	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	camera.position = Vector3(0.0, 0.0, preview_distance)
	camera.fov = preview_fov
	camera.current = true
	add_child(camera)

	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	# Quieter than the sky the game draws: the hole needs room to be the only
	# thing in the frame.
	sky_material.set_shader_parameter("star_density", 0.06)
	sky_material.set_shader_parameter("star_brightness", 1.1)
	sky_material.set_shader_parameter("star_size", 0.9)
	sky_material.set_shader_parameter("dust_strength", 0.55)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	environment.glow_enabled = true
	environment.glow_intensity = 1.0
	environment.glow_bloom = 0.06
	environment.glow_hdr_threshold = 1.1

	var world := WorldEnvironment.new()
	world.name = "PreviewEnvironment"
	world.environment = environment
	add_child(world)
