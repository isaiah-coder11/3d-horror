extends Node3D
## A work order bolted to a hunk of wreckage: a scrap panel with one big button,
## dropped on a small pile of debris. Walk up to it and press E to do the job.
## The button pulses amber while the job is open and turns green once it is done.

@export var task_title := "Task"
@export var room := "ROOM"
@export var prompt := "Do the job"
@export var interact_radius := 2.8
@export var reward_parts := 2   # escape-pod parts handed over when the job is done
@export var resource_name := "Hull Plate"   # material the job spends (from the lockers)
@export var cost_amount := 3   # units of that material the job needs before it can be done
@export var tool_reward := ""   # tool the job leaves in your hands (blank = none)
@export var face_yaw := 0.0     # turn the pile so the button faces into the room

var done := false

var _pile: Node3D
var _button: MeshInstance3D
var _led: MeshInstance3D
var _light: OmniLight3D
var _mat_button: StandardMaterial3D
var _mat_led: StandardMaterial3D
var _t := 0.0

const AMBER := Color(1.0, 0.6, 0.18)
const GREEN := Color(0.35, 1.0, 0.5)


func _ready() -> void:
	add_to_group("task")
	add_to_group("interactable")

	_pile = Node3D.new()
	_pile.name = "Pile"
	_pile.rotation.y = face_yaw
	add_child(_pile)

	_build_debris()
	_build_panel()

	_light = OmniLight3D.new()
	_light.name = "ButtonLight"
	_light.light_color = AMBER
	_light.light_energy = 0.12
	_light.omni_range = 3.2
	_light.position = Vector3(0, 0.8, 0.4)
	_pile.add_child(_light)

	_t = randf() * TAU


func _process(delta: float) -> void:
	if done:
		return
	# Slow, gentle breathing rather than a fast blink.
	_t += delta
	var pulse := sin(_t * 2.0) * 0.35
	_mat_button.emission_energy_multiplier = 1.7 + pulse
	_mat_led.emission_energy_multiplier = 1.5 + pulse * 1.4


# ------------------------------------------------------------------- build

## A small heap of torn hull plate the panel is resting on. The arrangement is
## seeded from the node position, so every room's pile is laid out differently.
func _build_debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(global_position.x) * 173.0 + abs(global_position.z) * 613.0) + 11

	var steel := _steel_material()
	var sizes := [
		Vector3(0.92, 0.14, 0.62),
		Vector3(0.70, 0.12, 0.84),
		Vector3(0.58, 0.10, 0.54),
		Vector3(0.84, 0.08, 0.42),
		Vector3(0.50, 0.09, 0.68),
	]

	var height := 0.05
	for i in sizes.size():
		var chunk := MeshInstance3D.new()
		chunk.name = "Debris_%d" % i
		var mesh := BoxMesh.new()
		var base: Vector3 = sizes[i]
		mesh.size = Vector3(base.x * rng.randf_range(0.85, 1.2),
			base.y, base.z * rng.randf_range(0.85, 1.2))
		mesh.material = steel
		chunk.mesh = mesh
		chunk.position = Vector3(rng.randf_range(-0.28, 0.28), height,
			rng.randf_range(-0.30, 0.10))
		chunk.rotation = Vector3(rng.randf_range(-0.1, 0.1),
			rng.randf_range(-PI, PI), rng.randf_range(-0.1, 0.1))
		_pile.add_child(chunk)
		height += base.y * 0.55


func _build_panel() -> void:
	var panel := Node3D.new()
	panel.name = "WorkPanel"
	panel.position = Vector3(0, 0.40, 0.02)
	panel.rotation = Vector3(-0.34, 0, 0)   # leaning back on the heap
	_pile.add_child(panel)

	var metal := _steel_material()
	var body := MeshInstance3D.new()
	body.name = "Panel"
	var plate := BoxMesh.new()
	plate.size = Vector3(0.56, 0.70, 0.06)
	plate.material = metal
	body.mesh = plate
	body.position = Vector3(0, 0.33, 0)
	panel.add_child(body)

	# collar + the one big button, both standing proud of the panel face
	var collar := MeshInstance3D.new()
	collar.name = "ButtonCollar"
	var ring := CylinderMesh.new()
	ring.top_radius = 0.105
	ring.bottom_radius = 0.105
	ring.height = 0.03
	ring.material = metal
	collar.mesh = ring
	collar.rotation = Vector3(PI * 0.5, 0, 0)
	collar.position = Vector3(0, 0.31, 0.045)
	panel.add_child(collar)

	_mat_button = _glow_material(AMBER, 1.7)
	_button = MeshInstance3D.new()
	_button.name = "Button"
	var cap := CylinderMesh.new()
	cap.top_radius = 0.075
	cap.bottom_radius = 0.075
	cap.height = 0.05
	cap.material = _mat_button
	_button.mesh = cap
	_button.rotation = Vector3(PI * 0.5, 0, 0)
	_button.position = Vector3(0, 0.31, 0.075)
	panel.add_child(_button)

	_mat_led = _glow_material(AMBER, 1.5)
	_led = MeshInstance3D.new()
	_led.name = "StatusLED"
	var led := BoxMesh.new()
	led.size = Vector3(0.18, 0.03, 0.02)
	led.material = _mat_led
	_led.mesh = led
	_led.position = Vector3(0, 0.58, 0.035)
	panel.add_child(_led)

	# two rails, so it reads as a hatch control rather than a floating cube
	for i in 2:
		var rail := MeshInstance3D.new()
		rail.name = "Rail_%d" % i
		var bar := BoxMesh.new()
		bar.size = Vector3(0.60, 0.04, 0.08)
		bar.material = metal
		rail.mesh = bar
		rail.position = Vector3(0, 0.10 + i * 0.44, 0.03)
		panel.add_child(rail)


# ------------------------------------------------------------------ tasks

func is_done() -> bool:
	return done


func can_interact() -> bool:
	return not done and _have() >= cost_amount


func display_prompt() -> String:
	if done:
		return ""
	var have := _have()
	if have < cost_amount:
		return "%s   —   needs %d x %s  (you have %d)      %s" % [prompt, cost_amount, resource_name, have, room]
	return "[E]  %s   (+%d pod parts)      %s" % [prompt, reward_parts, room]


func interact() -> void:
	if not can_interact():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if not bool(player.call("take_material", resource_name, cost_amount)):
		return
	complete()
	if reward_parts > 0:
		player.set("parts", int(player.get("parts")) + reward_parts)
	if not tool_reward.is_empty():
		player.call("add_tool", tool_reward)


func _have() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.call("material_count", resource_name))


func complete() -> void:
	if done:
		return
	done = true
	_mat_button.albedo_color = Color(0.55, 0.95, 0.65)
	_mat_button.emission = GREEN
	_mat_button.emission_energy_multiplier = 0.9
	_mat_led.emission = GREEN
	_mat_led.emission_energy_multiplier = 1.0
	_light.light_color = GREEN
	_light.light_energy = 0.06


func reset_task() -> void:
	done = false
	_mat_button.albedo_color = Color(1.0, 0.78, 0.5)
	_mat_button.emission = AMBER
	_mat_led.emission = AMBER
	_light.light_color = AMBER
	_light.light_energy = 0.12


# ---------------------------------------------------------------- materials

func _steel_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.19, 0.20, 0.23)
	mat.metallic = 0.55
	mat.roughness = 0.85
	return mat


func _glow_material(albedo: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.78, 0.5)
	mat.emission_enabled = true
	mat.emission = albedo
	mat.emission_energy_multiplier = energy
	return mat
