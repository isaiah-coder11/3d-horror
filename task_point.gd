extends Node3D
## A daily job marker. Walk up to it and press E to complete the job for the day.
## The marker glows amber while the job is open and green once it is done.

@export var task_title := "Task"
@export var room := "ROOM"
@export var prompt := "Do the job"
@export var interact_radius := 2.8
@export var reward_parts := 6   # escape-pod parts handed over when the job is done

var done := false

var _marker: MeshInstance3D
var _light: OmniLight3D
var _mat_open: StandardMaterial3D
var _mat_done: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("task")
	add_to_group("interactable")
	_mat_open = _make_material(Color(1.0, 0.62, 0.2, 1), Color(1.0, 0.5, 0.12, 1), 2.8)
	_mat_done = _make_material(Color(0.4, 1.0, 0.55, 1), Color(0.3, 1.0, 0.45, 1), 1.6)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.26, 0.26, 0.06)
	mesh.material = _mat_open

	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	_marker.mesh = mesh
	add_child(_marker)

	_light = OmniLight3D.new()
	_light.name = "MarkerLight"
	_light.light_color = Color(1.0, 0.6, 0.25, 1)
	_light.light_energy = 0.8
	_light.omni_range = 3.5
	add_child(_light)

	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	_marker.rotate_y(delta * 1.2)
	_marker.position.y = sin(_t * 1.6) * 0.06


func is_done() -> bool:
	return done


func can_interact() -> bool:
	return not done


func display_prompt() -> String:
	if done:
		return ""
	return "[E]  %s   (+%d parts)      %s" % [prompt, reward_parts, room]


func interact() -> void:
	if done:
		return
	complete()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and reward_parts > 0:
		player.set("parts", int(player.get("parts")) + reward_parts)


func complete() -> void:
	if done:
		return
	done = true
	_marker.mesh.material = _mat_done
	_light.light_color = Color(0.4, 1.0, 0.5, 1)
	_light.light_energy = 0.45


func reset_task() -> void:
	done = false
	_marker.mesh.material = _mat_open
	_light.light_color = Color(1.0, 0.6, 0.25, 1)
	_light.light_energy = 0.8


func _make_material(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m
