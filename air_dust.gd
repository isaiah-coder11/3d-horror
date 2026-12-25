extends Node3D
## Dust hanging in the ship's air.
##
## The suit lamp and every room light have something to catch: small motes drift
## in a box of air around the suit, so beams have depth in them. The node
## follows the suit's position but not its view, so the dust stays still in the
## world when the head turns. It is faint on purpose: seen, not noticed.

@export var amount := 130
@export var box := Vector3(4.4, 1.3, 4.4)
@export var center_height := 1.5
@export var size_min := 0.006
@export var size_max := 0.016
@export var drift_speed := 0.04
@export var tint := Color(1.0, 0.9, 0.74, 0.5)

var _player: Node3D


func _ready() -> void:
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = amount
	motes.lifetime = 18.0
	motes.preprocess = 9.0
	motes.local_coords = false
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = box
	motes.direction = Vector3(0.2, 0.1, 0.0)
	motes.spread = 180.0
	motes.gravity = Vector3(0.0, -0.006, 0.0)
	motes.initial_velocity_min = drift_speed * 0.25
	motes.initial_velocity_max = drift_speed
	motes.scale_amount_min = size_min
	motes.scale_amount_max = size_max
	motes.color = tint
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _mote_material()
	motes.mesh = quad
	add_child(motes)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		global_position = _player.global_position + Vector3(0.0, center_height, 0.0)


func _mote_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.albedo_texture = _soft_dot()
	mat.disable_receive_shadows = true
	return mat


func _soft_dot() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex
