extends Node3D
## The thing in the walls. Built from primitives at runtime so the director can
## drop it out of any vent: a tall, thin silhouette with two red eyes. Nothing
## else on the ship glows red except a face.

@export var body_color := Color(0.035, 0.033, 0.04)
@export var body_roughness := 0.55
@export var eye_color := Color(1.0, 0.10, 0.06)
@export var eye_glow := 3.4
@export var eye_light := 0.55

var _t := 0.0
var _torso: MeshInstance3D
var _head: MeshInstance3D
var _eyes: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = body_color
	_mat.metallic = 0.25
	_mat.roughness = body_roughness

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = eye_color
	_eye_mat.emission_enabled = true
	_eye_mat.emission = eye_color
	_eye_mat.emission_energy_multiplier = eye_glow

	_build()
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta

	# Slow, wrong breathing: the chest fills, the head tips, the eyes never blink.
	if is_instance_valid(_torso):
		_torso.position.y = 1.52 + sin(_t * 1.3) * 0.025
		_torso.rotation.z = sin(_t * 0.61) * 0.03
	if is_instance_valid(_head):
		_head.rotation.z = sin(_t * 0.9 + 1.0) * 0.05
	for eye in _eyes:
		eye.scale = Vector3.ONE * (1.0 + sin(_t * 2.4) * 0.08)
	if is_instance_valid(_light):
		_light.light_energy = eye_light * (0.8 + sin(_t * 1.7) * 0.2)


## Momentary flare, used when it takes hold of the suit.
func flare() -> void:
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = eye_glow * 2.2
	if is_instance_valid(_light):
		_light.light_energy = eye_light * 3.0


# ------------------------------------------------------------------- build

func _build() -> void:
	var torso := CapsuleMesh.new()
	torso.radius = 0.30
	torso.height = 1.55
	_torso = _piece(torso, Vector3(0, 1.52, 0), Vector3(0.80, 1.0, 0.62))
	_torso.rotation.x = 0.10

	var shoulders := BoxMesh.new()
	shoulders.size = Vector3(0.78, 0.16, 0.26)
	_piece(shoulders, Vector3(0, 2.14, -0.02), Vector3.ONE)

	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	_head = _piece(head, Vector3(0, 2.44, 0.02), Vector3(1.0, 1.35, 1.0))

	for side in [-1.0, 1.0]:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.05
		arm.bottom_radius = 0.075
		arm.height = 1.34
		var arm_node := _piece(arm, Vector3(0.42 * side, 1.48, 0.02), Vector3.ONE)
		arm_node.rotation.z = 0.06 * side

		var hand := SphereMesh.new()
		hand.radius = 0.085
		hand.height = 0.12
		_piece(hand, Vector3(0.46 * side, 0.78, 0.04), Vector3(1.0, 0.7, 1.4))

		var leg := CylinderMesh.new()
		leg.top_radius = 0.085
		leg.bottom_radius = 0.065
		leg.height = 1.02
		_piece(leg, Vector3(0.15 * side, 0.51, 0), Vector3.ONE)

		var eye := SphereMesh.new()
		eye.radius = 0.045
		eye.height = 0.06
		var eye_node := MeshInstance3D.new()
		eye_node.name = "Eye_%s" % ("L" if side < 0.0 else "R")
		eye_node.mesh = eye
		eye_node.material_override = _eye_mat
		eye_node.position = Vector3(0.072 * side, 2.47, 0.16)
		eye_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eye_node)
		_eyes.append(eye_node)

	_light = OmniLight3D.new()
	_light.name = "EyeGlow"
	_light.light_color = eye_color
	_light.light_energy = eye_light
	_light.omni_range = 5.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.45, 0.24)
	add_child(_light)


func _piece(mesh: Mesh, pos: Vector3, piece_scale: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat
	node.position = pos
	node.scale = piece_scale
	add_child(node)
	return node
