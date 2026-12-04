extends Node3D
## The thing that comes out of the vents: a starved, wet-skinned thing with a
## long toothed head and two ring-lit eyes. The body is built in the scene file
## so it can be nudged node by node in the editor; this script only animates it.
##
## It is never quite still. It breathes, it lurches with every metre it walks,
## its jaw keeps working, its head twitches now and then, and it tips its face
## down to keep its eyes on the suit's visor — so what you see is the eyes and
## the teeth, not just the chest.
##
## monster_director.gd calls flare() when the thing takes hold of the suit, and
## face_point() to point the suit's forced stare at its eyes.

@export var eye_glow := 3.2           # emission multiplier on the eye rings
@export var eye_light_energy := 1.4   # the small white light between the eyes
@export var idle_motion := true
@export var look_at_visor := true     # the head tips to keep its eyes on you
@export var hunch := 0.3              # how far it leans over the suit (radians)
@export var chomp := 0.05             # how far the lower jaw drops (metres)

var _t := 0.0
var _flare := 0.0
var _gait := 0.0
var _twitch := 0.0
var _next_twitch := 2.0
var _look_pitch := 0.0
var _look_yaw := 0.0

var _body: Node3D
var _head: Node3D
var _light: OmniLight3D
var _ring_mat: StandardMaterial3D

var _body_rest := Transform3D.IDENTITY
var _head_rest := Transform3D.IDENTITY
var _last_pos := Vector3.ZERO

var _jaw: Array[Node3D] = []
var _jaw_rest: Array[Vector3] = []


func _ready() -> void:
	_t = randf() * TAU
	_body = get_node_or_null("Body") as Node3D
	_head = get_node_or_null("Body/Neck/Head") as Node3D
	_light = get_node_or_null("Body/Neck/Head/EyeGlow") as OmniLight3D
	if _body != null:
		_body_rest = _body.transform
	if is_instance_valid(_head):
		_head_rest = _head.transform
		_collect_jaw()
	var ring := get_node_or_null("Body/Neck/Head/Eye_L/Ring") as MeshInstance3D
	if ring and ring.material_override is StandardMaterial3D:
		_ring_mat = ring.material_override
	_last_pos = global_position
	_apply_glow()


func _process(delta: float) -> void:
	_t += delta
	if _flare > 0.0:
		_flare = maxf(0.0, _flare - delta * 2.2)

	# How fast it is actually travelling, so a walk reads as a walk and a shape
	# that is standing still only breathes.
	var moved := global_position - _last_pos
	_last_pos = global_position
	var speed := moved.length() / maxf(delta, 0.0001)
	var walking := clampf(speed / 3.0, 0.0, 1.0)
	_gait += speed * delta * 2.4

	var cam := get_viewport().get_camera_3d()
	var closeness := 0.0
	if cam != null:
		var to_cam := cam.global_position - global_position
		var flat := Vector2(to_cam.x, to_cam.z).length()
		closeness = clampf(1.0 - (flat - 1.2) / 4.5, 0.0, 1.0)

	if idle_motion and _body != null:
		# All of this is on Body, the one node every limb hangs from, so nothing
		# comes apart: breathing, a step lurch, a lean over the suit.
		_body.transform = _body_rest
		_body.position.y += sin(_t * 1.05) * 0.014
		_body.position.z += sin(_gait) * 0.035 * walking
		_body.rotate_z(sin(_gait * 0.5) * 0.05 * walking + sin(_t * 0.41) * 0.012)
		_body.rotate_x(-hunch * closeness)

	if idle_motion and is_instance_valid(_head):
		_head.transform = _head_rest

		# Slow, wrong breathing: the head sways, the eyes never blink.
		var sway_z := sin(_t * 0.63) * 0.035
		var sway_x := sin(_t * 0.47 + 1.3) * 0.03

		# Every few seconds a sharp, wrong little jerk of the skull.
		_next_twitch -= delta
		if _next_twitch <= 0.0:
			_next_twitch = randf_range(1.8, 4.6)
			_twitch = 1.0
		if _twitch > 0.0:
			_twitch = maxf(0.0, _twitch - delta * 5.5)
			sway_z += sin(_t * 34.0) * 0.1 * _twitch

		# Keep the eyes on the suit's visor, wherever it is.
		var pitch := 0.0
		var yaw := 0.0
		var neck := _head.get_parent() as Node3D
		if look_at_visor and cam != null and neck != null:
			var local := neck.global_transform.affine_inverse() * cam.global_position
			var to := local - _head_rest.origin
			var reach := Vector2(to.x, to.z).length()
			pitch = clampf(atan2(to.y, maxf(reach, 0.01)), -0.9, 0.12)
			yaw = clampf(-atan2(to.x, maxf(-to.z, 0.01)), -0.6, 0.6)
		_look_pitch = lerpf(_look_pitch, pitch, clampf(delta * 7.0, 0.0, 1.0))
		_look_yaw = lerpf(_look_yaw, yaw, clampf(delta * 5.0, 0.0, 1.0))
		_head.rotate_y(_look_yaw)
		_head.rotate_x(_look_pitch + sway_x)
		_head.rotate_z(sway_z)
		_head.position.y += sin(_t * 1.05) * 0.01

		# The jaw works, faster and wider the closer it gets.
		var open := (sin(_t * (2.2 + closeness * 3.4)) * 0.5 + 0.5) * chomp * (0.35 + closeness)
		for i in _jaw.size():
			_jaw[i].position = _jaw_rest[i] + Vector3(0, -open, 0)

	_apply_glow()


## The lower jaw is a row of separate meshes under the skull: dropping them
## together opens the maw without pulling the head apart.
func _collect_jaw() -> void:
	var chin := _head.get_node_or_null("Chin") as Node3D
	if chin != null:
		_jaw.append(chin)
	for i in 7:
		var tooth := _head.get_node_or_null("Tooth_Lower_%d" % i) as Node3D
		if tooth != null:
			_jaw.append(tooth)
	for node in _jaw:
		_jaw_rest.append(node.position)


## Where the suit's forced stare should land when the thing takes hold: its
## eyes, not the middle of its chest.
func face_point() -> Vector3:
	if is_instance_valid(_head):
		var eye := _head.get_node_or_null("Eye_L") as Node3D
		if eye != null:
			return eye.global_position
		return _head.global_position
	return global_position + Vector3(0, 2.0, 0)


## Momentary flare, used when it takes hold of the suit.
func flare() -> void:
	_flare = 1.0
	_apply_glow()


func _apply_glow() -> void:
	var alive := 1.0 + sin(_t * 1.7) * 0.06
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = eye_glow * alive * (1.0 + _flare * 1.8)
	if is_instance_valid(_light):
		_light.light_energy = eye_light_energy * alive * (1.0 + _flare * 2.5)
