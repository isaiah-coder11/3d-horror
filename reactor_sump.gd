extends Node3D
## Dresses the sump under the reactor core.
##
## The pit is a hole in the deck with the core column running straight through
## it, so on its own it reads as an unfinished box: bare plating, a column
## disappearing into the floor and nothing marking where the machine ends and
## the deck begins. This adds the parts that make it look built:
##
## * a machined plinth and a hot ring where the core meets it;
## * a worn hazard circle painted on the sump floor;
## * hazard edging around the pit opening, so the drop is visible from the deck;
## * coolant conduits running from the walls into the plinth;
## * two pieces of torn plating lying flat on the floor.
##
## Everything is static decoration: no collision, no lights, a handful of
## draw calls. Positions are in the reactor room's own coordinates, which is
## the space this node and its parent live in.

const HAZARD: Shader = preload("res://hazard_stripes.gdshader")

const CORE := Vector3(0.0, 0.0, 28.143)   # the core column's footprint
const FLOOR_TOP := -2.20                  # top of the sump plating
const DECK_TOP := 0.0

var _dark: StandardMaterial3D
var _panel: StandardMaterial3D
var _hot: StandardMaterial3D
var _hazard: ShaderMaterial


func _ready() -> void:
	_dark = _metal(Color(0.10, 0.105, 0.12), 0.7, 0.5)
	_panel = _metal(Color(0.31, 0.33, 0.38), 0.7, 0.4)
	_hot = StandardMaterial3D.new()
	_hot.albedo_color = Color(0.9, 0.45, 0.1)
	_hot.emission_enabled = true
	_hot.emission = Color(1.0, 0.42, 0.08)
	_hot.emission_energy_multiplier = 2.6
	_hot.roughness = 0.45
	_hazard = ShaderMaterial.new()
	_hazard.shader = HAZARD

	_plinth()
	_dressing()
	_pit_rim()


## The base the core actually stands on: a machined plinth with a hot collar at
## its throat, so the column reads as mounted rather than poked through a hole.
func _plinth() -> void:
	var base := MeshInstance3D.new()
	base.name = "Sump_Plinth"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.60
	mesh.bottom_radius = 1.66
	mesh.height = 0.22
	mesh.radial_segments = 32
	mesh.material = _dark
	base.mesh = mesh
	base.position = CORE + Vector3(0, FLOOR_TOP + 0.11, 0)
	add_child(base)

	var collar := MeshInstance3D.new()
	collar.name = "Sump_CoreCollar"
	var ring := CylinderMesh.new()
	ring.top_radius = 1.19
	ring.bottom_radius = 1.19
	ring.height = 0.07
	ring.radial_segments = 32
	ring.material = _hot
	collar.mesh = ring
	collar.position = CORE + Vector3(0, FLOOR_TOP + 0.245, 0)
	add_child(collar)

	# six ribs down the plinth, so it is not one smooth drum
	for i in 6:
		var angle := TAU * float(i) / 6.0
		var rib := _box("Sump_PlinthRib_%d" % i, Vector3(0.16, 0.18, 0.30), _panel)
		rib.position = CORE + Vector3(sin(angle) * 1.52, FLOOR_TOP + 0.09, cos(angle) * 1.52)
		rib.rotation.y = angle


## Hazard circle on the floor, coolant feeds into the plinth, and the plating
## that came off when the core was last opened — all sitting on the deck, none
## of it floating.
func _dressing() -> void:
	var circle := MeshInstance3D.new()
	circle.name = "Sump_HazardRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.72
	torus.outer_radius = 1.86
	torus.rings = 48
	torus.ring_segments = 8
	torus.material = _hazard
	circle.mesh = torus
	circle.position = CORE + Vector3(0, FLOOR_TOP + 0.05, 0)
	add_child(circle)

	var feeds := [
		{"len": 1.55, "at": Vector3(-2.35, -2.13, 27.30)},
		{"len": 1.55, "at": Vector3(2.35, -2.13, 28.90)},
	]
	for i in feeds.size():
		var feed: Dictionary = feeds[i]
		var pipe := _cyl(0.075, feed["len"], _panel)
		pipe.name = "Sump_Feed_%d" % i
		pipe.position = feed["at"]
		pipe.rotation = Vector3(0, 0, PI * 0.5)   # laid along the deck
		var clamp := _box("Sump_FeedClamp_%d" % i, Vector3(0.10, 0.19, 0.30), _dark)
		clamp.position = (feed["at"] as Vector3) + Vector3(1.1 if i == 0 else -1.1, 0.0, 0.0)

	var debris := [
		{"size": Vector3(0.95, 0.06, 0.58), "at": Vector3(-2.05, -2.165, 29.62), "yaw": 0.42},
		{"size": Vector3(0.82, 0.06, 0.50), "at": Vector3(2.15, -2.165, 26.72), "yaw": -0.28},
	]
	for i in debris.size():
		var piece: Dictionary = debris[i]
		var mi := _box("Sump_Plate_%d" % i, piece["size"], _panel)
		mi.position = piece["at"]
		mi.rotation = Vector3(0.04, piece["yaw"], -0.03)


## Hazard edging around the pit opening. The long strips run the full width and
## the short ones butt against them, so no two markings share a face.
func _pit_rim() -> void:
	var strips := [
		{"size": Vector3(6.82, 0.02, 0.42), "at": Vector3(0, DECK_TOP + 0.012, 24.80)},
		{"size": Vector3(6.82, 0.02, 0.42), "at": Vector3(0, DECK_TOP + 0.012, 31.20)},
		{"size": Vector3(0.42, 0.02, 5.98), "at": Vector3(-3.20, DECK_TOP + 0.012, 28.0)},
		{"size": Vector3(0.42, 0.02, 5.98), "at": Vector3(3.20, DECK_TOP + 0.012, 28.0)},
	]
	for i in strips.size():
		var strip: Dictionary = strips[i]
		var mi := _box("Sump_Rim_%d" % i, strip["size"], _hazard)
		mi.position = strip["at"]


func _box(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	add_child(mi)
	return mi


func _cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.material = mat
	mi.mesh = mesh
	add_child(mi)
	return mi


func _metal(tint: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = rough
	return mat
