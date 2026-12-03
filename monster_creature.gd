extends Node3D
## The thing that comes out of the vents: a starved, wet-skinned thing with a
## long toothed head and two ring-lit eyes. The body is built in the scene file
## so it can be nudged node by node in the editor; this script only animates it.
##
## monster_director.gd calls flare() when the thing takes hold of the suit.

@export var eye_glow := 3.2           # emission multiplier on the eye rings
@export var eye_light_energy := 1.4   # the small white light between the eyes
@export var idle_motion := true

var _t := 0.0
var _flare := 0.0
var _head_rest := Transform3D.IDENTITY
var _ring_mat: StandardMaterial3D

@onready var _head: Node3D = get_node_or_null("Body/Neck/Head")
@onready var _light: OmniLight3D = get_node_or_null("Body/Neck/Head/EyeGlow")


func _ready() -> void:
	_t = randf() * TAU
	if is_instance_valid(_head):
		_head_rest = _head.transform
	var ring := get_node_or_null("Body/Neck/Head/Eye_L/Ring") as MeshInstance3D
	if ring and ring.material_override is StandardMaterial3D:
		_ring_mat = ring.material_override
	_apply_glow()


func _process(delta: float) -> void:
	_t += delta
	if _flare > 0.0:
		_flare = maxf(0.0, _flare - delta * 2.2)

	# Slow, wrong breathing: the head tips and sways, the eyes never blink.
	if idle_motion and is_instance_valid(_head):
		_head.transform = _head_rest
		_head.rotate_z(sin(_t * 0.63) * 0.035)
		_head.rotate_x(sin(_t * 0.47 + 1.3) * 0.03)
		_head.position.y += sin(_t * 1.05) * 0.01

	_apply_glow()


## Momentary flare, used when it takes hold of the suit.
func flare() -> void:
	_flare = 1.0
	_apply_glow()


func _apply_glow() -> void:
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = eye_glow * (1.0 + _flare * 1.8)
	if is_instance_valid(_light):
		_light.light_energy = eye_light_energy * (1.0 + _flare * 2.5)
