extends Node3D
## The closed locker bank on the spine's west wall, south of the first working
## locker. The scene used to hold five loose slabs there — a back sheet, four
## doors spread far apart and a shelf — which read as a few grey rectangles on
## the bulkhead. This builds a real run of crew lockers in their place: a
## carcass with end cheeks, stiles between the units, a head rail, a plinth and
## a cap, and one door per locker with its own panel, vent louvres, pull handle,
## latch, hinges, hazard band and stencilled number. It borrows the parts and
## the paint of `resource_locker.gd`, so the wall of closed lockers and the
## lockers the player can open look like the same furniture.
##
## The bank stands on the deck with its back to the wall and its doors facing
## the corridor (+X). One middle door is left open a crack, showing the dark
## inside and a shelf, and one door has a paper slip taped to it. The whole bank
## is one solid box, measured from the same constants as the mesh.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")
const HAZARD_SHADER: Shader = preload("res://hazard_stripes.gdshader")

@export var build_bank := true

@export_group("Placement")
## Back-bottom-middle of the bank, on the deck. The wall's inner face is at
## x = -4.0; the wall ribs stand out to x = -3.94, so the bank starts at -3.90.
@export var anchor := Vector3(-3.90, 0.0, -10.91)
@export var units := 5
@export var unit_width := 0.94
@export var first_code := 11      # the first door stencil number, e.g. LK-11

@export_group("Look")
@export var shell_color := Color(0.205, 0.225, 0.26)
@export var trim_color := Color(0.115, 0.13, 0.16)
@export var interior_color := Color(0.035, 0.04, 0.048)
@export_range(0.0, 1.0) var grime := 0.5

@export_group("Life")
## Door left open a crack, by unit index (-1 for none), and how far it swings.
@export var ajar_unit := 2
@export_range(0.0, 45.0) var ajar_angle := 15.0
## Unit whose door carries a paper slip taped to it (-1 for none).
@export var note_unit := 1

const DEPTH := 0.43          # back of the bank to the front of the frame
const HEIGHT := 1.80         # carcass height before the cap
const CAP_H := 0.07
const PLINTH_H := 0.12
const STILE := 0.045         # width of the frame post between two doors
const HEAD_H := 0.06
const DOOR_T := 0.03
const DOOR_W_INSET := 0.10   # door is this much narrower than its unit
const DOOR_INSET := 0.015    # door face sits this far behind the frame front
const DOOR_BOTTOM := 0.13
const DOOR_H := 1.60         # door top lands 1 cm under the head rail

var _shell: ShaderMaterial
var _shell_alt: ShaderMaterial
var _panel: ShaderMaterial
var _trim: ShaderMaterial
var _interior: ShaderMaterial
var _steel: ShaderMaterial
var _cloth: ShaderMaterial
var _paper: StandardMaterial3D
var _tape: StandardMaterial3D
var _hazard: ShaderMaterial


func _ready() -> void:
	if not build_bank:
		return
	position = anchor
	_make_materials()
	_build_carcass()
	for i in units:
		_build_door(i)
	_build_collision()
	print("spine_lockers: %d lockers on the spine wall" % units)


# ------------------------------------------------------------------ materials

func _make_materials() -> void:
	_shell = _metal(shell_color, 0.30, 0.60, 0.44, 0.55, 0.35, 1.0)
	# Two-tone paint: the lower half of the unit is a darker band, like the
	# walls and the working lockers.
	_shell.set_shader_parameter("lower_tint", shell_color.darkened(0.55))
	_shell.set_shader_parameter("lower_height", 0.58)
	_shell.set_shader_parameter("lower_fade", 1.0)
	# A replacement door, a shade off the rest, so the run is not a row of clones.
	_shell_alt = _metal(shell_color.darkened(0.09), 0.32, 0.58, 0.44, 0.55, 0.3, 1.0)
	_shell_alt.set_shader_parameter("lower_tint", shell_color.darkened(0.60))
	_shell_alt.set_shader_parameter("lower_height", 0.58)
	_shell_alt.set_shader_parameter("lower_fade", 1.0)
	_panel = _metal(shell_color.darkened(0.22), 0.30, 0.58, 0.42, 0.5, 0.2, 1.0)
	_panel.set_shader_parameter("lower_tint", shell_color.darkened(0.62))
	_panel.set_shader_parameter("lower_height", 0.58)
	_panel.set_shader_parameter("lower_fade", 1.0)
	_trim = _metal(trim_color, 0.40, 0.62, 0.34, 0.65, 0.45, 1.0)
	_interior = _metal(interior_color, 0.42, 0.70, 0.5, 0.18, 0.0, 0.0)
	_steel = _metal(Color(0.40, 0.38, 0.33), 0.90, 0.32, 0.25, 0.25, 0.2, 0.0)
	_cloth = _metal(Color(0.105, 0.10, 0.085), 0.04, 0.95, 0.30, 0.0, 0.0, 1.0)

	_hazard = ShaderMaterial.new()
	_hazard.shader = HAZARD_SHADER
	_hazard.set_shader_parameter("stripe_width", 0.030)

	_paper = StandardMaterial3D.new()
	_paper.albedo_color = Color(0.80, 0.77, 0.68)
	_paper.roughness = 0.92
	_tape = StandardMaterial3D.new()
	_tape.albedo_color = Color(0.52, 0.46, 0.30)
	_tape.roughness = 0.7


# ------------------------------------------------------------------ carcass

func _build_carcass() -> void:
	var length := float(units) * unit_width
	var body := Node3D.new()
	body.name = "Carcass"
	add_child(body)

	# Back sheet, painted dark inside so the ajar door shows a black cavity.
	_box(body, Vector3(0.02, HEIGHT, length), Vector3(0.01, HEIGHT * 0.5, 0.0), _interior, "Back")

	# End cheeks: the two closed sides of the run.
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(DEPTH, HEIGHT, 0.04),
			Vector3(DEPTH * 0.5, HEIGHT * 0.5, s * (length * 0.5 - 0.02)), _shell,
			"EndPanelN" if s < 0.0 else "EndPanelS")

	# A frame post between each pair of doors.
	for i in range(1, units):
		var z := -length * 0.5 + float(i) * unit_width
		_box(body, Vector3(0.10, HEIGHT - PLINTH_H - HEAD_H, STILE),
			Vector3(DEPTH - 0.05, PLINTH_H + (HEIGHT - PLINTH_H - HEAD_H) * 0.5, z), _trim,
			"Stile%d" % i)

	# Recessed plinth under the doors, head rail over them, cap on top.
	_box(body, Vector3(DEPTH - 0.04, PLINTH_H, length),
		Vector3((DEPTH - 0.04) * 0.5, PLINTH_H * 0.5, 0.0), _trim, "Plinth")
	_box(body, Vector3(DEPTH + 0.01, HEAD_H, length),
		Vector3(DEPTH * 0.5, HEIGHT - HEAD_H * 0.5, 0.0), _trim, "HeadRail")
	_box(body, Vector3(DEPTH + 0.06, CAP_H, length + 0.06),
		Vector3(DEPTH * 0.5 + 0.02, HEIGHT + CAP_H * 0.5, 0.0), _trim, "Cap")


# ------------------------------------------------------------------ doors

func _build_door(i: int) -> void:
	var length := float(units) * unit_width
	var z_c := -length * 0.5 + (float(i) + 0.5) * unit_width
	var dw := unit_width - DOOR_W_INSET
	var pivot := Node3D.new()
	pivot.name = "Door%d" % i
	# The hinge line stands on the door's -z edge, so a turn of the pivot
	# swings the free edge out into the corridor.
	pivot.position = Vector3(DEPTH - DOOR_INSET - DOOR_T * 0.5, DOOR_BOTTOM + DOOR_H * 0.5, z_c - dw * 0.5)
	add_child(pivot)

	var face := _shell if i % 2 == 0 else _shell_alt
	_box(pivot, Vector3(DOOR_T, DOOR_H, dw), Vector3(0.0, 0.0, dw * 0.5), face, "Slab")

	# Raised panel on the lower two thirds of the door.
	_box(pivot, Vector3(0.010, 0.66, dw - 0.16), Vector3(0.020, -0.20, dw * 0.5), _panel, "Panel")

	# Vent louvres across the upper third: a dark well behind turned blades.
	_box(pivot, Vector3(0.008, 0.22, 0.46), Vector3(0.019, 0.48, dw * 0.5), _interior, "VentWell")
	for k in 5:
		_box(pivot, Vector3(0.014, 0.016, 0.46),
			Vector3(0.026, 0.48 + (float(k) - 2.0) * 0.044, dw * 0.5), _trim, "Louvre%d" % k,
			Vector3(0.0, 0.0, -35.0))

	# Pull handle, backplate, standoffs and latch on the free edge.
	var hz := dw * 0.5 + 0.31
	_box(pivot, Vector3(0.010, 0.34, 0.08), Vector3(0.020, 0.04, hz), _panel, "HandlePlate")
	_box(pivot, Vector3(0.026, 0.20, 0.024), Vector3(0.038, 0.04, hz), _steel, "HandleBar")
	for s: float in [-1.0, 1.0]:
		_box(pivot, Vector3(0.022, 0.024, 0.022), Vector3(0.028, 0.04 + s * 0.085, hz), _steel,
			"HandleStandoffN" if s < 0.0 else "HandleStandoffS")
	_box(pivot, Vector3(0.018, 0.05, 0.035), Vector3(0.024, -0.13, hz), _steel, "Latch")

	# Three hinge knuckles on the hinge edge.
	for k in 3:
		_cyl(pivot, 0.012, 0.10, Vector3(0.022, (float(k) - 1.0) * 0.55, 0.0), _steel, "Hinge%d" % k)

	# Worn hazard band along the bottom edge, and the unit number stencilled
	# above the raised panel near the hinge.
	_box(pivot, Vector3(0.006, 0.055, dw - 0.10),
		Vector3(0.018, -DOOR_H * 0.5 + 0.06, dw * 0.5), _hazard, "HazardBand")
	_stencil(pivot, "LK-%02d" % (first_code + i), Vector3(0.022, 0.25, 0.14), 32, 0.0022,
		Color(0.62, 0.66, 0.70))

	if i == note_unit:
		# A paper slip taped to the door, as if someone left a warning behind.
		_box(pivot, Vector3(0.004, 0.13, 0.10), Vector3(0.029, -0.30, 0.28), _paper, "Note", Vector3(0.0, 0.0, 4.0))
		_box(pivot, Vector3(0.005, 0.028, 0.045), Vector3(0.031, -0.238, 0.28), _tape, "NoteTape", Vector3(0.0, 0.0, 4.0))

	if i == ajar_unit:
		pivot.rotation_degrees.y = ajar_angle
		_build_inside(z_c)

	if i == units - 1:
		# One padlock left hanging on the hasp of the end locker.
		_box(pivot, Vector3(0.024, 0.055, 0.042), Vector3(0.036, -0.13, hz), _steel, "PadlockBody")
		_box(pivot, Vector3(0.014, 0.03, 0.016), Vector3(0.036, -0.092, hz), _steel, "PadlockShackle")


## What shows through the gap of the ajar door: a shelf and a few belongings,
## left behind when the shift ended.
func _build_inside(z_c: float) -> void:
	var inside := Node3D.new()
	inside.name = "Inside"
	add_child(inside)
	_box(inside, Vector3(0.33, 0.018, 0.80), Vector3(0.21, 1.02, z_c), _trim, "Shelf")
	_box(inside, Vector3(0.22, 0.09, 0.26), Vector3(0.20, 1.075, z_c - 0.14), _cloth, "RagBundle", Vector3(0.0, 12.0, 0.0))
	_box(inside, Vector3(0.13, 0.11, 0.15), Vector3(0.21, 1.085, z_c + 0.24), _trim, "Tin", Vector3(0.0, -8.0, 0.0))
	_box(inside, Vector3(0.015, 0.36, 0.52), Vector3(0.07, 1.42, z_c), _trim, "HookRail")


# ------------------------------------------------------------------ collision

## The bank is solid. The box is measured from the same constants the mesh is
## built from — back sheet, carcass, cap overhang and proud handles — so the
## bank and its collision can never drift apart.
func _build_collision() -> void:
	var length := float(units) * unit_width
	var height := HEIGHT + CAP_H
	var body := StaticBody3D.new()
	body.name = "Solid"
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(DEPTH + 0.06, height, length + 0.06)
	collider.shape = box
	collider.position = Vector3(DEPTH * 0.5 + 0.015, height * 0.5, 0.0)
	body.add_child(collider)
	add_child(body)


# ------------------------------------------------------------------- helpers

## Stencilled lettering on a +X facing surface (door face, font is upright to a
## viewer standing in the corridor).
func _stencil(parent: Node3D, text: String, at: Vector3, font_size: int, pixel_size: float,
		color: Color, yaw_deg := 90.0) -> Label3D:
	var label := Label3D.new()
	label.name = "Code"
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.double_sided = false
	label.modulate = color
	label.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	label.position = at
	parent.add_child(label)
	return label


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, part_name: String,
		rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, radius: float, height: float, at: Vector3, mat: Material,
		part_name: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _metal(color: Color, metalness: float, grain: float, panel := 2.0,
		seams := 0.3, rivets := 0.0, painted := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HULL_SHADER
	mat.set_shader_parameter("upper_tint", color)
	mat.set_shader_parameter("lower_tint", color)
	mat.set_shader_parameter("lower_fade", 0.0)
	mat.set_shader_parameter("metallic", metalness)
	mat.set_shader_parameter("roughness", grain)
	mat.set_shader_parameter("panel_size", panel)
	mat.set_shader_parameter("seam_width", 0.006)
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_spacing", 0.11)
	mat.set_shader_parameter("rivet_size", 0.007)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("paint", painted)
	mat.set_shader_parameter("grime_strength", grime * 0.8)
	mat.set_shader_parameter("wear_strength", 0.45)
	mat.set_shader_parameter("streak_strength", 0.7)
	return mat
