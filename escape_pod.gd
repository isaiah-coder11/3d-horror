extends Node3D
## Escape pod construction site. The finished pod stands here as a blue
## hologram; every part the crew loads in turns one section of it real.
## Load `parts_needed` parts (carried from the wall lockers and the tasks) and
## the pod is finished.
##
## Controls: stand next to it with parts in hand and press E.

@export var parts_needed := 96   # 8 parts on a perfect day: twelve of them to finish
@export var interact_radius := 3.4
@export var room := "ESCAPE DOCK"

var progress := 0
var done := false

var _parts: Array[MeshInstance3D] = []
var _stages: Array[int] = []
var _holo: StandardMaterial3D
var _solid: StandardMaterial3D
var _label: Label3D
var _glow: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("escape_pod")
	_holo = _make_holo()
	_solid = _make_solid()
	_build_pod()
	_build_label()


func _process(delta: float) -> void:
	_t += delta
	if not done:
		rotate_y(delta * 0.15)  # still only a projection: let it turn
		_glow.light_energy = 0.15 + sin(_t * 2.0) * 0.04


# ------------------------------------------------------------- interaction

func can_interact() -> bool:
	if done:
		return false
	return int(_player_parts()) > 0


func interact() -> void:
	if not can_interact():
		return
	var player := get_tree().get_first_node_in_group("player")
	var carried := int(player.get("parts"))
	player.set("parts", 0)
	add_parts(carried)


func add_parts(count: int) -> void:
	if done or count <= 0:
		return
	progress = mini(parts_needed, progress + count)
	for i in _parts.size():
		_parts[i].material_override = _solid if progress >= _stages[i] else _holo
	_update_label()
	if progress >= parts_needed:
		_finish()


func display_prompt() -> String:
	if done:
		return "ESCAPE POD READY"
	if int(_player_parts()) > 0:
		return "[E]  Load %d parts into the pod      %s" % [_player_parts(), room]
	return ""


func _player_parts() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.get("parts"))


# ---------------------------------------------------------------- the pod

func _build_pod() -> void:
	# Floor pad: the projection stays on the deck even when the pod is finished.
	var pad := CylinderMesh.new()
	pad.top_radius = 2.1
	pad.bottom_radius = 2.1
	pad.height = 0.04
	pad.radial_segments = 32
	var pad_node := MeshInstance3D.new()
	pad_node.name = "PodPad"
	pad_node.mesh = pad
	pad_node.material_override = _holo
	pad_node.position = Vector3(0, 0.02, 0)
	add_child(pad_node)

	var base := CylinderMesh.new()
	base.top_radius = 1.55
	base.bottom_radius = 1.55
	base.height = 0.32
	base.radial_segments = 24
	_add_part(base, Vector3(0, 0.18, 0), 0.17)

	var lower := CylinderMesh.new()
	lower.top_radius = 1.4
	lower.bottom_radius = 1.4
	lower.height = 1.5
	lower.radial_segments = 24
	_add_part(lower, Vector3(0, 1.1, 0), 0.33)

	var upper := CylinderMesh.new()
	upper.top_radius = 1.05
	upper.bottom_radius = 1.4
	upper.height = 1.3
	upper.radial_segments = 24
	_add_part(upper, Vector3(0, 2.5, 0), 0.5)

	var nose := CylinderMesh.new()
	nose.top_radius = 0.12
	nose.bottom_radius = 1.05
	nose.height = 1.1
	nose.radial_segments = 20
	_add_part(nose, Vector3(0, 3.7, 0), 0.67)

	for i in 3:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.14, 1.1, 1.0)
		var angle := TAU * i / 3.0
		var fin_node := _add_part(fin, Vector3(cos(angle) * 1.5, 0.75, sin(angle) * 1.5), 0.83)
		fin_node.rotation.y = -angle

	var hatch := BoxMesh.new()
	hatch.size = Vector3(0.9, 1.3, 0.1)
	_add_part(hatch, Vector3(0, 1.15, 1.38), 1.0)

	var window := SphereMesh.new()
	window.radius = 0.34
	window.height = 0.68
	_add_part(window, Vector3(0, 2.75, 1.1), 1.0)

	_glow = OmniLight3D.new()
	_glow.name = "PodGlow"
	_glow.light_color = Color(0.35, 0.7, 1.0)
	_glow.light_energy = 0.15
	_glow.omni_range = 7.0
	_glow.position = Vector3(0, 2.0, 0)
	add_child(_glow)


func _add_part(mesh: Mesh, local_position: Vector3, share: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "PodPart_%d" % _parts.size()
	node.mesh = mesh
	node.material_override = _holo
	node.position = local_position
	add_child(node)
	_parts.append(node)
	# `share` is where this section turns solid within the whole build, so the
	# pod keeps filling in evenly whatever `parts_needed` is set to.
	_stages.append(clampi(roundi(parts_needed * share), 1, parts_needed))
	return node


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "PodLabel"
	_label.text = "ESCAPE POD   0 / %d" % parts_needed
	_label.font_size = 64
	_label.pixel_size = 0.005
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.outline_size = 12
	_label.modulate = Color(0.55, 0.8, 1.0)
	_label.position = Vector3(0, 5.0, 0)
	add_child(_label)


func _finish() -> void:
	done = true
	_glow.light_color = Color(0.45, 1.0, 0.55)
	_glow.light_energy = 0.18
	_label.text = "ESCAPE POD   COMPLETE"
	_label.modulate = Color(0.55, 1.0, 0.65)

	# The finished pod is solid: the crew can no longer walk through it.
	var body := StaticBody3D.new()
	body.name = "PodBody"
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 1.45
	cylinder.height = 4.3
	shape.shape = cylinder
	shape.position = Vector3(0, 2.15, 0)
	body.add_child(shape)
	add_child(body)


func _update_label() -> void:
	_label.text = "ESCAPE POD   %d / %d" % [progress, parts_needed]


# ------------------------------------------------------------- materials

func _make_holo() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.35, 0.7, 1.0, 0.2)
	m.emission_enabled = true
	m.emission = Color(0.3, 0.65, 1.0)
	m.emission_energy_multiplier = 1.6
	return m


func _make_solid() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.43, 0.48)
	m.metallic = 0.6
	m.roughness = 0.45
	return m
