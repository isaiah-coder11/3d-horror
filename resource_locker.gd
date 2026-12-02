extends Node3D
## A little wall cupboard holding one kind of ship material. The name of the
## material is written above it; stand next to it and press E to take one.
## Lockers supply the jobs, not the pod: only finished work makes a pod part.

@export var resource_name := "Hull Plate"
@export var amount := 2
@export var interact_radius := 2.4
@export var room := "SPINE"

var left := 0

var _body: MeshInstance3D
var _plate: MeshInstance3D
var _light: OmniLight3D
var _label: Label3D
var _mat_full: StandardMaterial3D
var _mat_empty: StandardMaterial3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("locker")
	left = amount
	_mat_full = _make_material(Color(0.3, 0.33, 0.38), Color(1.0, 0.62, 0.22), 1.1)
	_mat_empty = _make_material(Color(0.13, 0.14, 0.16), Color(0.05, 0.05, 0.06), 0.0)

	var cabinet := BoxMesh.new()
	cabinet.size = Vector3(0.9, 1.6, 0.45)
	_body = MeshInstance3D.new()
	_body.name = "LockerBody"
	_body.mesh = cabinet
	_body.material_override = _mat_full
	_body.position = Vector3(0, 0.8, 0)
	add_child(_body)

	var plate := BoxMesh.new()
	plate.size = Vector3(0.62, 0.16, 0.02)
	_plate = MeshInstance3D.new()
	_plate.name = "LockerPlate"
	_plate.mesh = plate
	_plate.material_override = _mat_full
	_plate.position = Vector3(0, 1.36, 0.24)
	add_child(_plate)

	_light = OmniLight3D.new()
	_light.name = "LockerLight"
	_light.light_color = Color(1.0, 0.6, 0.2)
	_light.light_energy = 0.08
	_light.omni_range = 2.8
	_light.position = Vector3(0, 1.45, 0.35)
	add_child(_light)

	_label = Label3D.new()
	_label.name = "LockerLabel"
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.outline_size = 10
	_label.position = Vector3(0, 2.0, 0)
	add_child(_label)

	_refresh()


func can_interact() -> bool:
	return left > 0


func interact() -> void:
	if left <= 0:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	player.call("add_material", resource_name, 1)
	left -= 1
	_refresh()


## The ship's fabricator refills every cupboard when the day turns over, so
## the jobs can be paid for again tomorrow.
func restock() -> void:
	left = amount
	_refresh()


func display_prompt() -> String:
	if left <= 0:
		return ""
	return "[E]  Take %s  (%d left)      %s" % [resource_name, left, room]


func _refresh() -> void:
	if left > 0:
		_label.text = "%s  x%d" % [resource_name, left]
		_label.modulate = Color(1.0, 0.75, 0.35)
		_body.material_override = _mat_full
		_plate.material_override = _mat_full
		_light.light_energy = 0.08
		_light.light_color = Color(1.0, 0.6, 0.2)
	else:
		_label.text = "%s — empty" % resource_name
		_label.modulate = Color(0.5, 0.5, 0.52)
		_body.material_override = _mat_empty
		_plate.material_override = _mat_empty
		_light.light_energy = 0.0


func _make_material(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m
