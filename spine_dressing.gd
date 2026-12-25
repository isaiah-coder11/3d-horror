extends Node3D
## Dressing for the spine hall: what the crew left on the side strips.
##
## The hall was a bare corridor with a locker bank, two vents and blood on the
## deck. This fills the side strips (the floor either side of the raised
## walkway, x 2.5 to 3.9 either side of the middle) with the things a working
## deck collects, all of it built from code in the same panelled-metal finish
## as the lockers and cabins:
##
## * West, z -8 to -4.7: a haul staging bay stopped mid-load — stacked crates,
##   one on its side, spill tins, loose pages, and a maintenance trolley left
##   tipped on its side with its cables running to the bio hatch.
## * East, z -14.5 to -7.3: a gas cylinder rack with one cylinder missing from
##   its slot, the missing one lying on the deck, two drums and one on its
##   side, and a wet leak under the wall.
## * West, z 10.6 to 11.9: a suit slumped against the wall between the two
##   cabins, helmet off beside it, chest lamp still lit.
## * West, z 8.2 to 9.8: the spill from Cabin 1's hatch — plates, a mug and
##   pages across the strip.
## * East, z 5.6 to 10.8: the crew's footlockers (one open, one padlocked), a
##   duffel and a stack of crates.
## * East, z 17.5: a sack barrow left against the wall by Cabin 3.
##
## Every solid prop carries its own collider, measured from the same numbers as
## its mesh. Small things (paper, cable, cloth) have no collider.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")
const HAZARD_SHADER: Shader = preload("res://hazard_stripes.gdshader")

@export var build_dressing := true

@export_group("Placement")
## Top of the side-strip deck plating, where every prop here stands.
@export var floor_y := 0.01
@export_range(0.0, 1.0) var grime := 0.5

@export_group("What to dress")
@export var build_west_staging := true
@export var build_cylinder_rack := true
@export var build_slumped_suit := true
@export var build_cabin_spill := true
@export var build_east_footlockers := true
@export var build_hand_truck := true

var _m: Dictionary = {}
var _hazard: ShaderMaterial
var _parts := 0
var _solids := 0


func _ready() -> void:
	if not build_dressing:
		return
	_make_materials()
	if build_west_staging:
		_build_west_staging()
	if build_cylinder_rack:
		_build_cylinder_rack()
	if build_slumped_suit:
		_build_slumped_suit()
	if build_cabin_spill:
		_build_cabin_spill()
	if build_east_footlockers:
		_build_east_footlockers()
	if build_hand_truck:
		_build_hand_truck()
	print("spine_dressing: %d parts, %d solid props along the spine" % [_parts, _solids])


# ------------------------------------------------------------------ materials

func _make_materials() -> void:
	_m["crate"] = _metal(Color(0.255, 0.265, 0.215), 0.25, 0.62, 0.9, 0.3, 0.35, 0.8)
	_m["crate_alt"] = _metal(Color(0.21, 0.235, 0.265), 0.25, 0.62, 0.9, 0.3, 0.35, 0.8)
	_m["steel"] = _metal(Color(0.40, 0.38, 0.33), 0.90, 0.32, 0.25, 0.25, 0.2, 0.0)
	_m["trim"] = _metal(Color(0.115, 0.13, 0.16), 0.40, 0.62, 0.34, 0.65, 0.45, 1.0)
	_m["strap"] = _metal(Color(0.085, 0.09, 0.10), 0.55, 0.55, 1.1, 0.2, 0.0, 0.0)
	_m["rubber"] = _metal(Color(0.035, 0.035, 0.04), 0.05, 0.92, 0.6, 0.0, 0.0, 0.0)
	_m["teal"] = _metal(Color(0.15, 0.27, 0.33), 0.35, 0.50, 1.2, 0.2, 0.0, 0.9)
	_m["ochre"] = _metal(Color(0.44, 0.33, 0.11), 0.30, 0.52, 1.2, 0.2, 0.0, 0.9)
	_m["pale"] = _metal(Color(0.44, 0.40, 0.33), 0.35, 0.50, 1.2, 0.2, 0.0, 0.9)
	_m["drum"] = _metal(Color(0.16, 0.21, 0.29), 0.35, 0.55, 1.4, 0.25, 0.2, 0.9)
	_m["suit"] = _metal(Color(0.50, 0.48, 0.41), 0.05, 0.86, 1.3, 0.25, 0.0, 1.0)
	_m["suit_dark"] = _metal(Color(0.20, 0.20, 0.17), 0.05, 0.90, 1.1, 0.1, 0.0, 1.0)
	_m["cloth"] = _metal(Color(0.19, 0.185, 0.16), 0.0, 0.95, 0.7, 0.0, 0.0, 1.0)
	_m["cloth_dark"] = _metal(Color(0.10, 0.10, 0.095), 0.0, 0.95, 0.7, 0.0, 0.0, 1.0)
	_m["ceramic"] = _standard(Color(0.55, 0.55, 0.52), 0.05, 0.38)
	_m["paper"] = _standard(Color(0.80, 0.77, 0.68), 0.0, 0.92)
	_m["wet"] = _standard(Color(0.03, 0.035, 0.032), 0.15, 0.08)
	_m["visor"] = _standard(Color(0.012, 0.014, 0.018), 0.55, 0.06)

	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.20, 0.13, 0.06)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.62, 0.26)
	lamp.emission_energy_multiplier = 1.4
	lamp.roughness = 0.3
	_m["lamp"] = lamp

	_hazard = ShaderMaterial.new()
	_hazard.shader = HAZARD_SHADER
	_hazard.set_shader_parameter("stripe_width", 0.026)


func _standard(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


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


# ------------------------------------------------------------------ west staging

func _build_west_staging() -> void:
	var root := Node3D.new()
	root.name = "WestStaging"
	add_child(root)

	_stage_crate(root, "Crate_A", Vector3(0.72, 0.64, 0.72),
		Vector3(-3.42, floor_y + 0.32, -7.35), 5.0, _m["crate"], "H-07", 1.0)
	_stage_crate(root, "Crate_B", Vector3(0.64, 0.52, 0.62),
		Vector3(-3.44, floor_y + 0.26, -6.50), -6.0, _m["crate_alt"], "H-12", 1.0)
	_stage_crate(root, "Crate_C", Vector3(0.44, 0.34, 0.42),
		Vector3(-3.44, floor_y + 0.845, -7.32), 16.0, _m["crate"], "BIO-2", 1.0)
	_stage_crate(root, "Crate_D", Vector3(0.56, 0.46, 0.52),
		Vector3(-3.06, floor_y + 0.23, -5.72), 28.0, _m["crate_alt"], "H-14", 1.0)

	# Spill tins knocked off the stack.
	_cyl(root, "Tin_A", 0.085, 0.20, Vector3(-3.42, floor_y + 0.085, -5.08), _m["ochre"], Vector3(0, 24, 88))
	_cyl(root, "Tin_B", 0.075, 0.18, Vector3(-3.30, floor_y + 0.09, -4.82), _m["teal"])

	# Loose pages off a clipboard.
	var pages := [Vector2(-3.12, -6.12), Vector2(-2.93, -5.92), Vector2(-3.26, -4.46)]
	var page_yaw := [38.0, -22.0, 72.0]
	for i in 3:
		var p: Vector2 = pages[i]
		_box(root, "Page_%d" % i, Vector3(0.21, 0.004, 0.30),
			Vector3(p.x, floor_y + 0.005 + 0.002 * float(i), p.y), _m["paper"],
			Vector3(0.0, float(page_yaw[i]), 0.0))

	_build_trolley(root)

	# The trolley's cables run from under the cart along the wall to the bio hatch.
	var cable_a: Array[Vector2] = [
		Vector2(-2.98, -1.90), Vector2(-3.30, -1.72), Vector2(-3.66, -1.34),
		Vector2(-3.72, -0.72), Vector2(-3.58, -0.20), Vector2(-3.66, 0.18),
	]
	_cable(root, "Cable_A", cable_a, 0.024, _m["rubber"])
	var cable_b: Array[Vector2] = [
		Vector2(-3.05, -1.96), Vector2(-3.40, -1.86), Vector2(-3.74, -1.50),
		Vector2(-3.78, -0.80), Vector2(-3.66, -0.30), Vector2(-3.74, 0.12),
	]
	_cable(root, "Cable_B", cable_b, 0.014, _m["strap"])


func _build_trolley(root: Node3D) -> void:
	var cart := Node3D.new()
	cart.name = "Trolley"
	# Built upright, then tipped onto its side against the wall: the turn about
	# z lays the upright cart out along x with its wheels toward the wall.
	cart.position = Vector3(-3.74, 0.27, -2.35)
	cart.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	root.add_child(cart)

	_box(cart, "Deck", Vector3(0.50, 0.04, 0.70), Vector3(0.0, 0.90, 0.0), _m["crate_alt"])
	_box(cart, "Shelf", Vector3(0.46, 0.03, 0.64), Vector3(0.0, 0.40, 0.0), _m["trim"])
	for i in 4:
		var sx := -0.21 if i % 2 == 0 else 0.21
		var sz := -0.31 if i < 2 else 0.31
		_box(cart, "Post_%d" % i, Vector3(0.04, 0.88, 0.04), Vector3(sx, 0.46, sz), _m["trim"])
		_cyl(cart, "Wheel_%d" % i, 0.075, 0.05, Vector3(sx * 0.95, 0.075, sz), _m["rubber"], Vector3(0, 0, 90))
		_box(cart, "Cap_%d" % i, Vector3(0.052, 0.03, 0.052), Vector3(sx, 0.91, sz), _m["steel"])
	for s: float in [-1.0, 1.0]:
		_box(cart, "HandlePostN" if s < 0.0 else "HandlePostS", Vector3(0.035, 0.16, 0.035),
			Vector3(0.22, 0.98, s * 0.31), _m["steel"])
	_box(cart, "HandleBar", Vector3(0.035, 0.035, 0.66), Vector3(0.22, 1.06, 0.0), _m["steel"])
	_solid_box(cart, "Trolley", Vector3(0.50, 1.08, 0.72), Vector3(0.0, 0.54, 0.0))


## One cargo crate: panelled box, lid, two strap bands, corner caps, a worn
## hazard strip low on the corridor face and a stencilled code above it.
## `face` is +1 when the crate fronts the corridor toward +x, -1 toward -x.
func _stage_crate(parent: Node3D, crate_name: String, size: Vector3, center: Vector3, yaw: float,
		mat: Material, code: String, face: float) -> void:
	var crate := Node3D.new()
	crate.name = crate_name
	crate.position = center
	crate.rotation_degrees = Vector3(0.0, yaw, 0.0)
	parent.add_child(crate)

	_box(crate, "Body", size, Vector3.ZERO, mat)
	_box(crate, "Lid", Vector3(size.x + 0.03, 0.05, size.z + 0.03),
		Vector3(0.0, size.y * 0.5 + 0.01, 0.0), _m["trim"])
	for s: float in [-1.0, 1.0]:
		_box(crate, "StrapX%s" % ("N" if s < 0.0 else "S"),
			Vector3(0.06, size.y + 0.004, size.z + 0.022),
			Vector3(s * size.x * 0.30, 0.0, 0.0), _m["strap"])
		_box(crate, "StrapZ%s" % ("N" if s < 0.0 else "S"),
			Vector3(size.x + 0.022, 0.07, size.z + 0.022),
			Vector3(0.0, s * size.y * 0.32, 0.0), _m["strap"])
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		_box(crate, "Corner_%d" % i, Vector3(0.065, size.y + 0.012, 0.065),
			Vector3(sx * (size.x * 0.5 - 0.02), 0.0, sz * (size.z * 0.5 - 0.02)), _m["trim"])

	var front := face * (size.x * 0.5)
	_box(crate, "HazardBand", Vector3(0.008, 0.05, size.z * 0.62),
		Vector3(front + face * 0.006, -size.y * 0.5 + 0.085, 0.0), _hazard)
	_stencil(crate, code, Vector3(front + face * 0.012, size.y * 0.12, 0.0), 0.105,
		Color(0.68, 0.70, 0.65), Vector3(0.0, 90.0 * face, 0.0))

	_solid_box(crate, "Crate", Vector3(size.x + 0.03, size.y + 0.04, size.z + 0.03),
		Vector3(0.0, 0.01, 0.0))


## A laid cable along the deck: one short box per leg, pointing between the
## (x, z) points. No collider.
func _cable(root: Node3D, run_name: String, pts: Array[Vector2], radius: float, mat: Material) -> void:
	var seg := 0
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var d := b - a
		if d.length() < 0.001:
			continue
		_box(root, "%s_%d" % [run_name, seg], Vector3(radius * 2.0, radius * 2.0, d.length()),
			Vector3((a.x + b.x) * 0.5, floor_y + radius + 0.004, (a.y + b.y) * 0.5),
			mat, Vector3(0.0, rad_to_deg(atan2(d.x, d.y)), 0.0))
		seg += 1


# ------------------------------------------------------------------ east: gas rack

func _build_cylinder_rack() -> void:
	var root := Node3D.new()
	root.name = "EastCylinders"
	add_child(root)

	# Wall rack: two uprights, three rails, and a retaining bar across the fronts.
	var rx := 3.77
	var rz := -13.36
	for s: float in [-1.0, 1.0]:
		_box(root, "RackPostN" if s < 0.0 else "RackPostS", Vector3(0.06, 1.56, 0.06),
			Vector3(rx, floor_y + 0.78, rz + s * 1.08), _m["trim"])
		_box(root, "ChainClampN" if s < 0.0 else "ChainClampS", Vector3(0.09, 0.12, 0.09),
			Vector3(rx, floor_y + 1.08, rz + s * 1.08), _m["steel"])
	for i in 3:
		var rail_y: float = [0.28, 0.78, 1.40][i]
		_box(root, "RackRail_%d" % i, Vector3(0.05, 0.055, 2.22),
			Vector3(rx, floor_y + rail_y, rz), _m["trim"])
	_box(root, "ChainBar", Vector3(0.026, 0.05, 2.22), Vector3(3.375, floor_y + 1.08, rz), _m["strap"])

	# Three cylinders still racked; the fourth slot is empty and its cylinder
	# lies on the deck where it fell.
	_gas_cylinder(root, "Cyl_O2", Vector3(3.545, floor_y, -14.02), _m["teal"], "O2")
	_gas_cylinder(root, "Cyl_N2", Vector3(3.545, floor_y, -13.58), _m["pale"], "N2")
	_gas_cylinder(root, "Cyl_AR", Vector3(3.545, floor_y, -12.70), _m["ochre"], "AR")
	_gas_cylinder(root, "Cyl_Fallen", Vector3(3.10, floor_y + 0.135, -12.25), _m["teal"], "",
		Vector3(90.0, 22.0, 0.0))
	_solid_box(root, "CylinderRack", Vector3(0.48, 1.52, 2.24), Vector3(3.58, floor_y + 0.76, rz))

	# Drums south of the rack: two standing and one on its side.
	_drum(root, "Drum_A", Vector3(3.54, floor_y, -9.62), _m["drum"], "B-3")
	_drum(root, "Drum_B", Vector3(3.50, floor_y, -9.00), _m["drum"], "B-4")
	_drum(root, "Drum_Fallen", Vector3(3.30, floor_y + 0.305, -8.22), _m["drum"], "",
		Vector3(90.0, -14.0, 0.0))

	# A wet leak: a dark run down the plate and a shallow puddle under it.
	_box(root, "WallDrip_A", Vector3(0.016, 1.50, 0.085), Vector3(3.935, floor_y + 0.78, -10.52), _m["wet"])
	_box(root, "WallDrip_B", Vector3(0.014, 0.90, 0.040), Vector3(3.937, floor_y + 0.48, -10.71), _m["wet"])
	_cyl(root, "Puddle_A", 0.34, 0.008, Vector3(3.08, floor_y + 0.006, -10.52), _m["wet"],
		Vector3(0, 25, 0), -1.0, Vector3(1.45, 1.0, 1.0))
	_cyl(root, "Puddle_B", 0.19, 0.008, Vector3(3.42, floor_y + 0.006, -10.84), _m["wet"],
		Vector3(0, -10, 0), -1.0, Vector3(1.2, 1.0, 1.0))
	_cyl(root, "Puddle_C", 0.12, 0.008, Vector3(2.88, floor_y + 0.006, -10.30), _m["wet"],
		Vector3(0, 40, 0), -1.0, Vector3(1.1, 1.0, 1.0))


## A tall gas cylinder, built from its base at the node origin so the same
## builder serves a standing one and a fallen one. The code stencil faces -x,
## into the corridor, and is left off a cylinder that lies upside down.
func _gas_cylinder(parent: Node3D, cyl_name: String, at: Vector3, mat: Material, code: String,
		root_rot := Vector3.ZERO) -> void:
	var cyl := Node3D.new()
	cyl.name = cyl_name
	cyl.position = at
	cyl.rotation_degrees = root_rot
	parent.add_child(cyl)

	var r := 0.135
	var h := 1.42
	_cyl(cyl, "Foot", r + 0.008, 0.05, Vector3(0.0, 0.025, 0.0), _m["trim"])
	_cyl(cyl, "Body", r, 1.24, Vector3(0.0, 0.67, 0.0), mat)
	_cyl(cyl, "Shoulder", r, 0.12, Vector3(0.0, 1.35, 0.0), mat, Vector3.ZERO, r * 0.32)
	_cyl(cyl, "Neck", r * 0.30, 0.07, Vector3(0.0, 1.44, 0.0), _m["trim"])
	_cyl(cyl, "Valve", 0.032, 0.075, Vector3(0.0, 1.50, 0.0), _m["steel"])
	_box(cyl, "ValveWheel", Vector3(0.09, 0.018, 0.024), Vector3(0.0, 1.535, 0.0), _m["steel"],
		Vector3(0.0, 35.0, 0.0))
	if not code.is_empty():
		_stencil(cyl, code, Vector3(-(r + 0.006), 0.98, 0.0), 0.10,
			Color(0.82, 0.82, 0.76), Vector3(0.0, -90.0, 0.0))
	_solid_cyl(cyl, "Cylinder", r + 0.005, h, Vector3(0.0, h * 0.5, 0.0))


## A painted steel drum, built from its base at the node origin.
func _drum(parent: Node3D, drum_name: String, at: Vector3, mat: Material, code: String,
		root_rot := Vector3.ZERO) -> void:
	var drum := Node3D.new()
	drum.name = drum_name
	drum.position = at
	drum.rotation_degrees = root_rot
	parent.add_child(drum)

	var r := 0.29
	var h := 0.86
	_cyl(drum, "Body", r, h, Vector3(0.0, h * 0.5, 0.0), mat)
	for i in 3:
		var rib_y: float = [0.27, 0.43, 0.59][i]
		_cyl(drum, "Rib_%d" % i, r + 0.012, 0.03, Vector3(0.0, rib_y, 0.0), _m["trim"])
	_cyl(drum, "Lid", r - 0.02, 0.025, Vector3(0.0, h + 0.005, 0.0), mat)
	_cyl(drum, "Bung", 0.035, 0.03, Vector3(0.12, h + 0.028, 0.08), _m["steel"])
	if not code.is_empty():
		_stencil(drum, code, Vector3(-(r + 0.018), 0.68, 0.0), 0.10,
			Color(0.78, 0.80, 0.74), Vector3(0.0, -90.0, 0.0))
	_solid_cyl(drum, "Drum", r + 0.015, h + 0.03, Vector3(0.0, (h + 0.03) * 0.5, 0.0))


# ------------------------------------------------------------------ west: slumped suit

func _build_slumped_suit() -> void:
	var root := Node3D.new()
	root.name = "SlumpedSuit"
	root.position = Vector3(-3.49, floor_y, 11.55)
	add_child(root)

	# Local frame: +x is out into the corridor, the wall is at local x = -0.45.
	_box(root, "Hips", Vector3(0.40, 0.24, 0.46), Vector3(-0.12, 0.13, 0.0), _m["cloth_dark"])
	_box(root, "Torso", Vector3(0.34, 0.58, 0.48), Vector3(-0.21, 0.52, 0.0), _m["suit"],
		Vector3(0.0, 0.0, 10.0))
	_box(root, "Shoulders", Vector3(0.30, 0.13, 0.64), Vector3(-0.29, 0.80, 0.0), _m["suit"],
		Vector3(0.0, 0.0, 10.0))
	_cyl(root, "Collar", 0.115, 0.06, Vector3(-0.325, 0.90, 0.0), _m["trim"], Vector3(0.0, 0.0, 10.0))
	_box(root, "ChestPack", Vector3(0.11, 0.17, 0.28), Vector3(-0.02, 0.60, 0.0), _m["trim"],
		Vector3(0.0, 0.0, 10.0))
	_box(root, "ChestLamp", Vector3(0.012, 0.04, 0.07), Vector3(0.04, 0.62, 0.0), _m["lamp"],
		Vector3(0.0, 0.0, 10.0))

	# One arm fallen to the deck, one across the lap.
	_box(root, "Arm_UpperN", Vector3(0.14, 0.36, 0.15), Vector3(-0.30, 0.66, 0.33), _m["suit"],
		Vector3(0.0, 0.0, 18.0))
	_box(root, "Arm_ForeN", Vector3(0.13, 0.42, 0.13), Vector3(-0.13, 0.30, 0.38), _m["suit"],
		Vector3(0.0, 0.0, 24.0))
	_box(root, "Glove_N", Vector3(0.14, 0.10, 0.15), Vector3(-0.02, 0.07, 0.40), _m["cloth_dark"])
	_box(root, "Arm_UpperS", Vector3(0.15, 0.14, 0.36), Vector3(-0.22, 0.66, -0.34), _m["suit"])
	_box(root, "Arm_ForeS", Vector3(0.36, 0.12, 0.13), Vector3(-0.03, 0.42, -0.14), _m["suit"],
		Vector3(0.0, 38.0, 0.0))
	_box(root, "Glove_S", Vector3(0.13, 0.10, 0.14), Vector3(0.12, 0.40, 0.0), _m["cloth_dark"])

	# Legs out along the deck toward the walkway.
	_box(root, "Pelvis", Vector3(0.34, 0.20, 0.42), Vector3(0.02, 0.11, 0.0), _m["cloth_dark"])
	_box(root, "Leg_N", Vector3(0.80, 0.15, 0.17), Vector3(0.27, 0.09, -0.13), _m["suit"],
		Vector3(0.0, -8.0, 0.0))
	_box(root, "Leg_S", Vector3(0.76, 0.15, 0.17), Vector3(0.24, 0.09, 0.14), _m["suit"],
		Vector3(0.0, 11.0, 0.0))
	_box(root, "Knee_N", Vector3(0.13, 0.06, 0.19), Vector3(0.34, 0.17, -0.15), _m["trim"],
		Vector3(0.0, -8.0, 0.0))
	_box(root, "Knee_S", Vector3(0.13, 0.06, 0.19), Vector3(0.32, 0.17, 0.16), _m["trim"],
		Vector3(0.0, 11.0, 0.0))
	_box(root, "Boot_N", Vector3(0.25, 0.16, 0.18), Vector3(0.72, 0.085, -0.26), _m["suit_dark"],
		Vector3(0.0, -8.0, 0.0))
	_box(root, "Boot_S", Vector3(0.25, 0.16, 0.18), Vector3(0.66, 0.085, 0.19), _m["suit_dark"],
		Vector3(0.0, 11.0, 0.0))

	# The helmet, off and set on the deck beside the suit, visor turned up the
	# hall toward the cabins.
	var helm := Node3D.new()
	helm.name = "Helmet"
	helm.position = Vector3(0.30, 0.155, -0.78)
	helm.rotation_degrees = Vector3(0.0, -25.0, 0.0)
	root.add_child(helm)
	_sphere(helm, "Shell", 0.155, Vector3.ZERO, _m["suit"])
	_cyl(helm, "NeckRing", 0.12, 0.05, Vector3(0.0, -0.125, 0.0), _m["trim"])
	_sphere(helm, "Visor", 0.155, Vector3(0.085, 0.005, 0.0), _m["visor"], Vector3.ZERO,
		Vector3(0.52, 0.62, 0.86))
	_box(helm, "ChinVent", Vector3(0.04, 0.03, 0.08), Vector3(0.14, -0.075, 0.0), _m["trim"])
	_cyl(helm, "LampHousing", 0.028, 0.05, Vector3(0.15, 0.075, 0.06), _m["trim"], Vector3(0.0, 0.0, 90.0))

	# A dropped tool by the suit's hand.
	_box(root, "ToolBox", Vector3(0.22, 0.08, 0.14), Vector3(0.16, 0.04, 0.62), _m["steel"],
		Vector3(0.0, -18.0, 0.0))

	_solid_box(root, "Suit_Torso", Vector3(0.62, 0.96, 0.66), Vector3(-0.12, 0.48, 0.0))
	_solid_box(root, "Suit_Legs", Vector3(0.86, 0.24, 0.52), Vector3(0.30, 0.12, 0.0))
	_solid_box(root, "Helmet", Vector3(0.30, 0.31, 0.30), Vector3(0.30, 0.155, -0.78))


# ------------------------------------------------------------------ west: cabin 1 spill

func _build_cabin_spill() -> void:
	var root := Node3D.new()
	root.name = "CabinSpill"
	add_child(root)

	# Plates and a mug knocked out of Cabin 1: someone left the table in a hurry.
	_cyl(root, "Plate_0", 0.105, 0.016, Vector3(-3.28, floor_y + 0.010, 8.70), _m["ceramic"],
		Vector3(0.0, 20.0, 3.0))
	_cyl(root, "Plate_1", 0.105, 0.016, Vector3(-3.56, floor_y + 0.010, 8.88), _m["ceramic"],
		Vector3(0.0, -15.0, 2.0))
	_cyl(root, "Mug", 0.042, 0.10, Vector3(-2.98, floor_y + 0.042, 8.98), _m["ceramic"],
		Vector3(90.0, 28.0, 0.0))

	var pages := [Vector2(-3.22, 8.36), Vector2(-2.80, 8.60), Vector2(-3.44, 9.12), Vector2(-2.60, 9.42)]
	var page_yaw := [40.0, -18.0, 78.0, 4.0]
	for i in 4:
		var p: Vector2 = pages[i]
		_box(root, "Page_%d" % i, Vector3(0.21, 0.004, 0.30),
			Vector3(p.x, floor_y + 0.004, p.y), _m["paper"], Vector3(0.0, float(page_yaw[i]), 0.0))
	_box(root, "Rag", Vector3(0.30, 0.05, 0.24), Vector3(-3.52, floor_y + 0.035, 9.68), _m["cloth"],
		Vector3(0.0, 22.0, 0.0))


# ------------------------------------------------------------------ east: footlockers

func _build_east_footlockers() -> void:
	var root := Node3D.new()
	root.name = "EastFootlockers"
	add_child(root)

	_footlocker(root, "Footlocker_1", Vector3(3.58, floor_y, 5.95), 3.0, false, false, "F-1")
	_footlocker(root, "Footlocker_2", Vector3(3.57, floor_y, 6.66), -2.0, false, true, "F-2")
	_footlocker(root, "Footlocker_3", Vector3(3.60, floor_y, 7.37), 2.0, true, false, "F-3")
	_footlocker(root, "Footlocker_4", Vector3(3.58, floor_y, 8.08), -4.0, false, false, "F-4")

	# A duffel dropped between the trunks and the crates.
	var duffel := Node3D.new()
	duffel.name = "Duffel"
	duffel.position = Vector3(3.06, floor_y, 8.80)
	duffel.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	root.add_child(duffel)
	_box(duffel, "Bag", Vector3(0.34, 0.26, 0.66), Vector3(0.0, 0.13, 0.0), _m["cloth"])
	_box(duffel, "EndN", Vector3(0.30, 0.20, 0.06), Vector3(0.0, 0.12, -0.34), _m["cloth_dark"])
	_box(duffel, "EndS", Vector3(0.30, 0.20, 0.06), Vector3(0.0, 0.12, 0.34), _m["cloth_dark"])
	for s: float in [-1.0, 1.0]:
		_box(duffel, "StrapN" if s < 0.0 else "StrapS", Vector3(0.36, 0.03, 0.055),
			Vector3(0.0, 0.265, s * 0.16), _m["strap"])
		_box(duffel, "ZipN" if s < 0.0 else "ZipS", Vector3(0.025, 0.10, 0.055),
			Vector3(0.0, 0.16, s * 0.28), _m["cloth_dark"])
	_solid_box(duffel, "Duffel", Vector3(0.36, 0.29, 0.74), Vector3(0.0, 0.145, 0.0))

	# Crates stacked up to the east working locker.
	_stage_crate(root, "Crate_E", Vector3(0.64, 0.56, 0.68),
		Vector3(3.40, floor_y + 0.28, 9.70), 7.0, _m["crate"], "C-01", -1.0)
	_stage_crate(root, "Crate_F", Vector3(0.54, 0.44, 0.56),
		Vector3(3.42, floor_y + 0.22, 10.46), -6.0, _m["crate_alt"], "C-02", -1.0)
	_stage_crate(root, "Crate_G", Vector3(0.40, 0.30, 0.40),
		Vector3(3.40, floor_y + 0.745, 9.68), 20.0, _m["crate"], "C-03", -1.0)


## A crew footlocker, front facing the corridor (-x): steel base and corners,
## body, lid (closed, or up on its hinge), latch, an optional padlock and the
## stencilled trunk code. The trunk that is open has clothes pulled out.
func _footlocker(parent: Node3D, locker_name: String, at: Vector3, yaw: float, open_lid: bool,
		padlock: bool, code: String) -> void:
	var trunk := Node3D.new()
	trunk.name = locker_name
	trunk.position = at
	trunk.rotation_degrees = Vector3(0.0, yaw, 0.0)
	parent.add_child(trunk)

	_box(trunk, "Base", Vector3(0.44, 0.05, 0.68), Vector3(0.0, 0.025, 0.0), _m["trim"])
	_box(trunk, "Body", Vector3(0.42, 0.34, 0.66), Vector3(0.0, 0.22, 0.0), _m["crate_alt"])
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		_box(trunk, "Corner_%d" % i, Vector3(0.05, 0.36, 0.05),
			Vector3(sx * 0.195, 0.22, sz * 0.315), _m["trim"])
	if open_lid:
		# Lid stood up on the back hinge, leaning back toward the wall.
		_box(trunk, "Lid", Vector3(0.06, 0.66, 0.66), Vector3(0.266, 0.715, 0.0), _m["crate_alt"],
			Vector3(0.0, 0.0, -10.0))
		_box(trunk, "LidTrim", Vector3(0.07, 0.05, 0.68), Vector3(0.266, 1.03, 0.0), _m["trim"],
			Vector3(0.0, 0.0, -10.0))
		# Clothes pulled over the front edge and heaped on the deck.
		_box(trunk, "ClothDrape", Vector3(0.06, 0.34, 0.36), Vector3(-0.225, 0.30, 0.06), _m["cloth"],
			Vector3(0.0, 0.0, 6.0))
		_box(trunk, "ClothHeap_A", Vector3(0.34, 0.06, 0.42), Vector3(-0.38, 0.04, 0.10), _m["cloth"],
			Vector3(0.0, 18.0, 0.0))
		_box(trunk, "ClothHeap_B", Vector3(0.22, 0.10, 0.28), Vector3(-0.20, 0.07, 0.04), _m["cloth_dark"],
			Vector3(0.0, 35.0, 4.0))
		_box(trunk, "Boot", Vector3(0.11, 0.24, 0.26), Vector3(-0.46, 0.12, -0.18), _m["suit_dark"],
			Vector3(0.0, -22.0, 0.0))
	else:
		_box(trunk, "Lid", Vector3(0.44, 0.07, 0.68), Vector3(0.0, 0.425, 0.0), _m["crate_alt"])
		_box(trunk, "LidTrim", Vector3(0.46, 0.025, 0.70), Vector3(0.0, 0.405, 0.0), _m["trim"])

	_stencil(trunk, code, Vector3(-0.217, 0.24, 0.0), 0.085, Color(0.68, 0.70, 0.65),
		Vector3(0.0, -90.0, 0.0))
	_box(trunk, "Latch", Vector3(0.015, 0.075, 0.10), Vector3(-0.215, 0.37, 0.0), _m["steel"])
	if padlock:
		_box(trunk, "PadlockBody", Vector3(0.035, 0.07, 0.055), Vector3(-0.24, 0.33, 0.0), _m["steel"])
		_box(trunk, "PadlockShackle", Vector3(0.016, 0.04, 0.02), Vector3(-0.24, 0.385, 0.0), _m["steel"])

	_solid_box(trunk, "Trunk", Vector3(0.46, 0.46, 0.70), Vector3(0.0, 0.23, 0.0))
	if open_lid:
		_solid_box(trunk, "TrunkLid", Vector3(0.10, 0.68, 0.68), Vector3(0.266, 0.715, 0.0),
			Vector3(0.0, 0.0, -10.0))


# ------------------------------------------------------------------ east: hand truck

func _build_hand_truck() -> void:
	var root := Node3D.new()
	root.name = "HandTruck"
	# Leaning back against the east wall by Cabin 3's hatch.
	root.position = Vector3(3.70, floor_y + 0.02, 17.55)
	root.rotation_degrees = Vector3(0.0, 0.0, -12.0)
	add_child(root)

	for s: float in [-1.0, 1.0]:
		_box(root, "RailN" if s < 0.0 else "RailS", Vector3(0.05, 1.10, 0.05),
			Vector3(0.0, 0.55, s * 0.21), _m["trim"])
		_cyl(root, "WheelN" if s < 0.0 else "WheelS", 0.11, 0.05,
			Vector3(0.02, 0.11, s * 0.27), _m["rubber"], Vector3(90.0, 0.0, 0.0))
		_cyl(root, "HubN" if s < 0.0 else "HubS", 0.045, 0.058,
			Vector3(0.02, 0.11, s * 0.27), _m["steel"], Vector3(90.0, 0.0, 0.0))
	for i in 3:
		var bar_y: float = [0.24, 0.62, 0.98][i]
		_box(root, "CrossBar_%d" % i, Vector3(0.05, 0.05, 0.47), Vector3(0.0, bar_y, 0.0), _m["trim"])
	_box(root, "TopBar", Vector3(0.06, 0.06, 0.52), Vector3(0.0, 1.10, 0.0), _m["steel"])
	_box(root, "ToePlate", Vector3(0.30, 0.03, 0.50), Vector3(-0.11, 0.03, 0.0), _m["steel"])
	_box(root, "Strap", Vector3(0.015, 0.44, 0.065), Vector3(-0.035, 0.72, 0.02), _m["cloth"],
		Vector3(0.0, 0.0, 4.0))
	_solid_box(root, "HandTruck", Vector3(0.30, 1.14, 0.55), Vector3(-0.06, 0.57, 0.0))


# ------------------------------------------------------------------- helpers

## Stencilled lettering, upright to a viewer facing the surface it sits on.
func _stencil(parent: Node3D, text: String, at: Vector3, height: float, color: Color,
		rot := Vector3.ZERO) -> Label3D:
	var label := Label3D.new()
	label.name = "Stencil"
	label.text = text
	label.font_size = 48
	label.pixel_size = height / 48.0
	label.outline_size = 0
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.double_sided = false
	label.modulate = color
	label.position = at
	label.rotation_degrees = rot
	parent.add_child(label)
	return label


func _box(parent: Node3D, part_name: String, size: Vector3, at: Vector3, mat: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot
	parent.add_child(mi)
	_parts += 1
	return mi


func _cyl(parent: Node3D, part_name: String, radius: float, height: float, at: Vector3,
		mat: Material, rot := Vector3.ZERO, top_radius := -1.0, scl := Vector3.ONE) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	_parts += 1
	return mi


func _sphere(parent: Node3D, part_name: String, radius: float, at: Vector3, mat: Material,
		rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	_parts += 1
	return mi


## A solid collider that copies the mesh it stands for: hung off the same
## parent at the same place and turn, sized from the same numbers.
func _solid_box(parent: Node3D, part_name: String, size: Vector3, at: Vector3,
		rot := Vector3.ZERO) -> void:
	# Static, not kinematic: the prop only rides the turning ship, and a
	# kinematic body made the Jolt character stick to it when sprinting past.
	var body := StaticBody3D.new()
	body.name = "Solid_" + part_name
	body.position = at
	body.rotation_degrees = rot
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.add_to_group("prop_solid")
	parent.add_child(body)
	_solids += 1


func _solid_cyl(parent: Node3D, part_name: String, radius: float, height: float,
		at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Solid_" + part_name
	body.position = at
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider.shape = shape
	body.add_child(collider)
	body.add_to_group("prop_solid")
	parent.add_child(body)
	_solids += 1
