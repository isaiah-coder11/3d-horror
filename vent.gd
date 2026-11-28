extends Node3D
## Wall vent. Walk past it and a pair of eyes glares out from between the slats,
## holds for a moment, then disappears again.

@export var trigger_radius := 4.5
@export var hold_time := 1.6
@export var cooldown := 6.0
@export var glow_energy := 0.8

var _eye_meshes: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _player: Node3D
var _hold := 0.0
var _cool := 0.0
var _awake := false


func _ready() -> void:
	for child in get_children():
		if child is OmniLight3D:
			_light = child
			_light.light_energy = 0.0
		elif child is MeshInstance3D and String(child.name).contains("_Eye"):
			var eye := child as MeshInstance3D
			_eye_meshes.append(eye)
			eye.visible = false
	_player = get_tree().get_first_node_in_group("player")
	_cool = randf_range(0.0, 3.0)


func _process(delta: float) -> void:
	if _cool > 0.0:
		_cool -= delta

	if _player == null:
		return

	if _awake:
		_hold -= delta
		if _hold <= 0.0:
			_awake = false
			_set_awake(false)
			_cool = cooldown + randf_range(0.0, 3.0)
		return

	if _cool <= 0.0 and global_position.distance_to(_player.global_position) < trigger_radius:
		_awake = true
		_hold = hold_time + randf_range(0.0, 0.8)
		_set_awake(true)


func _set_awake(on: bool) -> void:
	for eye in _eye_meshes:
		eye.visible = on
	if _light:
		_light.light_energy = glow_energy if on else 0.0
