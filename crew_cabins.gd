extends Node3D
## The three crew cabins off the spine.
##
## Each one is a small room behind a hatch in the spine wall, left the way its
## crew left it: the bed dragged half off its frame, chairs on the floor, a desk
## buried under loose pages, and one page on each desk to read with E. The
## shells (deck, ceiling and walls) live in the scene; the furniture, the
## scattered paper and the notes are built here, so a cabin can be retuned
## from one place. Edit the note words in `CABINS`.
##
## Layout frame: x runs from -3.2 (far wall) to +3.2 (door wall), z from -2.2
## (north wall) to +2.2 (south wall). Cabin 3 sits on the other side of the
## spine, so its frame is turned 180 degrees to put the door on its own wall.

const FLICKER := preload("res://flicker.gd")
const DESK_NOTE := preload("res://desk_note.gd")
const AMBIENCE := preload("res://ambience.gd")
const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")

@export var build_cabins := true

## `plates` sets plates out on the deck (Cabin 1: six plates for five crew).
## `under_bed` adds a dark shape under the bed (Cabin 2). `ambience_*` puts a
## sound in the room: the drone in Cabin 1, breathing under the bed in Cabin 2,
## and something moving inside the walls of Cabin 3.
const CABINS := [
	{
		"id": 1,
		"center": Vector3(-7.6, 0.0, 7.0),
		"turn": 0.0,
		"seed": 1701,
		"room": "CABIN 1",
		"plates": 6,
		"ambience_path": "res://audio/ambience_spine.wav",
		"ambience_db": -15.0,
		"ambience_pitch": 0.9,
		"ambience_gap_min": 0.0,
		"ambience_gap_max": 0.0,
		"note_title": "NOTE — CABIN 1",
		"note_body": "I COUNTED THE CREW AGAIN TODAY.\nSIX OF US. THE MANIFEST SAYS FIVE.\nI KEEP SETTING SIX PLATES.\nNOBODY HAS ASKED ME WHO THE SIXTH ONE IS.\nPLEASE DO NOT ASK ME.",
	},
	{
		"id": 2,
		"center": Vector3(-7.6, 0.0, 14.8),
		"turn": 0.0,
		"seed": 2904,
		"room": "CABIN 2",
		"under_bed": true,
		"ambience_path": "res://audio/breathing.wav",
		"ambience_db": -10.0,
		"ambience_pitch": 0.8,
		"ambience_gap_min": 0.0,
		"ambience_gap_max": 0.0,
		"note_title": "NOTE — CABIN 2",
		"note_body": "IT SLEEPS UNDER MY BED. I HEAR IT BREATHING.\nLAST NIGHT IT BREATHED IN TIME WITH ME.\nI WOKE UP ON THE FLOOR. IT WAS IN MY BED.\nIT HAD MY FACE.\nI DID NOT MOVE UNTIL IT GOT UP AND LEFT.",
	},
	{
		"id": 3,
		"center": Vector3(7.6, 0.0, 15.0),
		"turn": 180.0,
		"seed": 3312,
		"room": "CABIN 3",
		"ambience_path": "res://audio/scurry.wav",
		"ambience_db": -12.0,
		"ambience_pitch": 0.75,
		"ambience_gap_min": 18.0,
		"ambience_gap_max": 46.0,
		"note_title": "NOTE — CABIN 3",
		"note_body": "IF YOU ARE READING THIS, I HAVE GONE INTO THE WALLS.\nDO NOT LOOK FOR ME.\nWHEN I KNOCK, DO NOT ANSWER.\nIT KNOWS MY VOICE NOW.",
	},
]

var _panel_mat: Material
var _frame_mat: Material
var _mattress_mat: StandardMaterial3D
var _sheet_mat: StandardMaterial3D
var _blanket_mat: StandardMaterial3D
var _pillow_mat: StandardMaterial3D
var _paper_mat: StandardMaterial3D
var _cloth_mat: StandardMaterial3D
var _mug_mat: StandardMaterial3D
var _plate_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D


func _ready() -> void:
	if not build_cabins:
		return
	_make_materials()
	for entry in CABINS:
		_build_cabin(entry)
	print("crew_cabins: %d cabins off the spine" % CABINS.size())


func _make_materials() -> void:
	# The hard furniture wears the same panelled, grimy finish as the walls and
	# ribs, so a desk or bed frame reads as part of the ship, not a clean prop.
	_panel_mat = _hull_mat(Color(0.24, 0.21, 0.17), 0.5, 0.62, 1.1, 0.5, 0.35, 0.62, 0.72)
	_frame_mat = _hull_mat(Color(0.13, 0.11, 0.09), 0.55, 0.55, 0.9, 0.3, 0.2, 0.55, 0.62)
	_mattress_mat = _mat(Color(0.46, 0.45, 0.41), 0.0, 0.96)
	_sheet_mat = _mat(Color(0.58, 0.58, 0.54), 0.0, 0.96)
	_blanket_mat = _mat(Color(0.32, 0.22, 0.13), 0.0, 0.96)
	_pillow_mat = _mat(Color(0.66, 0.64, 0.58), 0.0, 0.96)
	_paper_mat = _mat(Color(0.86, 0.83, 0.74), 0.0, 0.9)
	_cloth_mat = _mat(Color(0.30, 0.23, 0.19), 0.0, 0.95)
	_mug_mat = _mat(Color(0.44, 0.42, 0.38), 0.05, 0.55)
	_plate_mat = _mat(Color(0.52, 0.52, 0.49), 0.05, 0.4)
	_dark_mat = _mat(Color(0.022, 0.022, 0.028), 0.0, 0.97)
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.94, 0.88, 0.72)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.82, 0.55)
	_lamp_mat.emission_energy_multiplier = 1.3


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


## The hull's own panelled-metal finish, the same shader the walls, ribs and
## ship fittings wear.
func _hull_mat(color: Color, metalness: float, grain: float, panel: float,
		seams: float, rivets: float, grime: float, wear: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HULL_SHADER
	mat.set_shader_parameter("upper_tint", color)
	mat.set_shader_parameter("lower_tint", color)
	mat.set_shader_parameter("lower_fade", 0.0)
	mat.set_shader_parameter("metallic", metalness)
	mat.set_shader_parameter("roughness", grain)
	mat.set_shader_parameter("panel_size", panel)
	mat.set_shader_parameter("frame_size", 4.0)
	mat.set_shader_parameter("seam_width", 0.012)
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_spacing", 0.3)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("grime_strength", grime)
	mat.set_shader_parameter("wear_strength", wear)
	return mat


func _build_cabin(entry: Dictionary) -> void:
	var frame := Node3D.new()
	frame.name = "Cabin_%d" % int(entry["id"])
	frame.position = entry["center"] as Vector3
	frame.rotation_degrees = Vector3(0, float(entry["turn"]), 0)
	add_child(frame)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(entry["seed"])

	_build_bed(frame)
	_build_desk(frame, rng)
	_build_chairs(frame, rng)
	_build_clutter(frame, rng)
	_build_personal(frame, rng, entry)
	_build_light(frame, entry)
	_build_ambience(frame, entry)
	_build_note(frame, entry)


# -------------------------------------------------------------------- props

## The bed in havoc: legs askew, headboard snapped back, the pad shoved off the
## frame and hanging over the edge, sheets dragged onto the deck, pillow thrown
## into the middle of the room.
func _build_bed(frame: Node3D) -> void:
	var bed := Node3D.new()
	bed.name = "Bed"
	bed.position = Vector3(-2.15, 0.0, -0.78)
	bed.rotation_degrees = Vector3(0, 9, 0)
	frame.add_child(bed)

	for i in 4:
		var lx := -0.46 if i % 2 == 0 else 0.46
		var lz := -0.94 if i < 2 else 0.94
		_box(bed, "Leg_%d" % i, Vector3(0.07, 0.24, 0.07), Vector3(lx, 0.12, lz),
			Vector3.ZERO, _frame_mat, true)

	_box(bed, "Frame", Vector3(1.06, 0.13, 2.06), Vector3(0, 0.30, 0), Vector3.ZERO, _frame_mat, true)
	_box(bed, "Headboard", Vector3(1.06, 0.62, 0.07), Vector3(0.04, 0.60, -1.03),
		Vector3(-16, 0, 5), _panel_mat, true)
	_box(bed, "Footboard", Vector3(1.06, 0.28, 0.07), Vector3(0, 0.44, 1.03),
		Vector3(9, 0, -4), _panel_mat, false)

	var mattress := Node3D.new()
	mattress.name = "Mattress"
	mattress.position = Vector3(0.40, 0.38, 0.18)
	mattress.rotation_degrees = Vector3(-7, 15, 20)
	bed.add_child(mattress)
	_box(mattress, "Pad", Vector3(0.96, 0.20, 1.92), Vector3.ZERO, Vector3.ZERO, _mattress_mat, true)
	_box(mattress, "Blanket", Vector3(0.90, 0.10, 0.98), Vector3(-0.05, 0.13, 0.42),
		Vector3(5, -9, 6), _blanket_mat, false)
	_box(mattress, "SheetFold", Vector3(0.80, 0.05, 0.34), Vector3(0.10, 0.14, -0.48),
		Vector3(-4, 11, 9), _sheet_mat, false)

	# Sheets dragged off the pad and heaped on the deck.
	_box(bed, "SheetTrail", Vector3(0.70, 0.045, 1.15), Vector3(0.84, 0.24, 0.40),
		Vector3(0, 24, -32), _sheet_mat, false)
	_box(bed, "SheetHeap", Vector3(0.78, 0.20, 0.86), Vector3(0.88, 0.11, 0.64),
		Vector3(0, -16, 5), _sheet_mat, false)
	_box(bed, "Pillow", Vector3(0.56, 0.14, 0.38), Vector3(0.84, 0.09, -1.30),
		Vector3(7, 33, 9), _pillow_mat, true)


## The desk against the south wall, buried under loose pages, a drawer pulled
## out, a lamp knocked flat.
func _build_desk(frame: Node3D, rng: RandomNumberGenerator) -> void:
	var desk := Node3D.new()
	desk.name = "Desk"
	desk.position = Vector3(0.95, 0.0, 1.64)
	desk.rotation_degrees = Vector3(0, 3.5, 0)
	frame.add_child(desk)

	_box(desk, "Top", Vector3(1.72, 0.06, 0.70), Vector3(0, 0.76, 0), Vector3.ZERO, _panel_mat, true)
	_box(desk, "SideL", Vector3(0.34, 0.70, 0.62), Vector3(-0.64, 0.37, 0), Vector3.ZERO, _frame_mat, true)
	_box(desk, "SideR", Vector3(0.34, 0.70, 0.62), Vector3(0.64, 0.37, 0), Vector3.ZERO, _frame_mat, true)
	_box(desk, "BackPanel", Vector3(1.26, 0.42, 0.05), Vector3(0, 0.46, 0.30), Vector3.ZERO, _frame_mat, false)
	_box(desk, "Drawer", Vector3(0.76, 0.11, 0.34), Vector3(0, 0.52, -0.47), Vector3(0, 3, -3),
		_frame_mat, false)
	# A desk lamp knocked flat across the top.
	_cyl(desk, "LampBase", 0.085, 0.032, Vector3(-0.40, 0.807, 0.08), Vector3.ZERO, _frame_mat, true)
	_cyl(desk, "LampArm", 0.013, 0.36, Vector3(-0.24, 0.822, 0.11), Vector3(0, 20, 82), _frame_mat, false)
	_cyl(desk, "LampShade", 0.075, 0.12, Vector3(-0.03, 0.83, 0.17), Vector3(0, 20, 82), _lamp_mat, false)

	# Loose pages: over the top, sliding off the edge, and on the deck.
	for i in 13:
		var px := rng.randf_range(0.20, 1.72)
		var pz := rng.randf_range(1.34, 1.98)
		if absf(px - 1.30) < 0.22 and absf(pz - 1.55) < 0.22:
			px += 0.34
		var lift := 0.004 * float(i % 3)
		_box(frame, "Note_%d" % i, Vector3(0.21, 0.004, 0.30), Vector3(px, 0.795 + lift, pz),
			Vector3(rng.randf_range(-5, 5), rng.randf_range(-75, 75), rng.randf_range(-5, 5)), _paper_mat)
	for i in 4:
		var fx := rng.randf_range(0.25, 1.55)
		var fz := rng.randf_range(0.80, 1.22)
		_box(frame, "FloorPage_%d" % i, Vector3(0.21, 0.004, 0.30),
			Vector3(fx, 0.012 + 0.004 * float(i % 2), fz),
			Vector3(rng.randf_range(-3, 3), rng.randf_range(-180, 180), 0), _paper_mat)
	for i in 2:
		_box(frame, "Crumpled_%d" % i, Vector3(0.075, 0.06, 0.07),
			Vector3(rng.randf_range(0.2, 1.5), 0.034, rng.randf_range(0.75, 1.15)),
			Vector3(rng.randf_range(-30, 30), rng.randf_range(0, 180), rng.randf_range(-30, 30)), _paper_mat)


func _build_chairs(frame: Node3D, rng: RandomNumberGenerator) -> void:
	# One chair flipped right over in the middle of the deck.
	_chair(frame, "Chair_Flipped",
		Vector3(rng.randf_range(-1.15, -0.75), 0.97, rng.randf_range(0.35, 0.75)),
		Vector3(180 + rng.randf_range(-6, 6), rng.randf_range(20, 55), rng.randf_range(4, 9)))
	# The other kicked onto its side in front of the desk.
	_chair(frame, "Chair_Side",
		Vector3(rng.randf_range(0.10, 0.40), 0.245, rng.randf_range(0.88, 1.06)),
		Vector3(0, rng.randf_range(50, 80), 90 + rng.randf_range(-4, 4)))


func _chair(frame: Node3D, chair_name: String, pos: Vector3, rot: Vector3) -> void:
	var chair := Node3D.new()
	chair.name = chair_name
	chair.position = pos
	chair.rotation_degrees = rot
	frame.add_child(chair)
	_box(chair, "Seat", Vector3(0.46, 0.07, 0.46), Vector3(0, 0.46, 0), Vector3.ZERO, _blanket_mat, true)
	_box(chair, "Back", Vector3(0.46, 0.52, 0.06), Vector3(0, 0.73, -0.20), Vector3(-6, 0, 0), _frame_mat, true)
	for i in 4:
		var sx := -0.19 if i % 2 == 0 else 0.19
		var sz := -0.19 if i < 2 else 0.19
		_box(chair, "Leg_%d" % i, Vector3(0.05, 0.46, 0.05), Vector3(sx, 0.23, sz),
			Vector3.ZERO, _frame_mat)


func _build_clutter(frame: Node3D, rng: RandomNumberGenerator) -> void:
	# A crate shoved over by the bed and two bundles of clothes on the deck.
	_box(frame, "Crate", Vector3(0.44, 0.40, 0.42), Vector3(-1.45, 0.215, -1.62),
		Vector3(88, 28, 0), _panel_mat, true)
	_box(frame, "Cloth_0", Vector3(0.42, 0.06, 0.34), Vector3(-1.05, 0.035, -1.35),
		Vector3(0, rng.randf_range(-40, 40), 4), _cloth_mat)
	_box(frame, "Cloth_1", Vector3(0.36, 0.05, 0.30), Vector3(1.65, 0.03, 1.15),
		Vector3(0, rng.randf_range(-60, 60), -3), _cloth_mat)


## What each cabin says about the person who slept in it: a mug on every desk,
## a pair of boots kicked off by the hatch, six plates set out in Cabin 1 and
## a dark mass under the bed in Cabin 2.
func _build_personal(frame: Node3D, rng: RandomNumberGenerator, entry: Dictionary) -> void:
	_cyl(frame, "Mug", 0.040, 0.10, Vector3(1.58, 0.86, 1.80), Vector3.ZERO, _mug_mat, false)
	_box(frame, "Boot_L", Vector3(0.11, 0.26, 0.27), Vector3(2.72, 0.13, 1.30),
		Vector3(0, 16, 0), _frame_mat)
	_box(frame, "Boot_R", Vector3(0.11, 0.26, 0.27), Vector3(2.72, 0.13, 1.62),
		Vector3(0, -9, 0), _frame_mat)

	var plates := int(entry.get("plates", 0))
	for i in plates:
		var pz := -1.88 + rng.randf_range(-0.025, 0.025)
		var px := -0.95 + 0.285 * float(i)
		var tilt := Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(-8.0, 8.0), 0.0)
		_cyl(frame, "Plate_%d" % i, 0.105, 0.016, Vector3(px, 0.012, pz), tilt, _plate_mat, false)

	if bool(entry.get("under_bed", false)):
		_box(frame, "UnderBedShape", Vector3(0.60, 0.24, 1.50), Vector3(-2.20, 0.13, -0.74),
			Vector3(0, 9, 0), _dark_mat)


## The room's own sound, quiet and low: the ship's drone in Cabin 1, breathing
## from under the bed in Cabin 2, and something moving inside the walls of
## Cabin 3 every so often.
func _build_ambience(frame: Node3D, entry: Dictionary) -> void:
	var path := str(entry.get("ambience_path", ""))
	if path.is_empty():
		return
	var id := int(entry["id"])
	var player := AudioStreamPlayer3D.new()
	player.name = "Audio_Cabin_%d" % id
	if id == 2:
		player.position = Vector3(-2.10, 0.24, -0.74)
		player.max_distance = 10.0
	elif id == 3:
		player.position = Vector3(-0.6, 1.4, -2.05)
		player.max_distance = 14.0
	else:
		player.position = Vector3(-1.5, 1.0, -1.2)
		player.max_distance = 14.0
	player.unit_size = 2.6
	player.set_script(AMBIENCE)
	player.set("path", path)
	player.set("db", float(entry.get("ambience_db", -14.0)))
	player.set("pitch", float(entry.get("ambience_pitch", 1.0)))
	player.set("min_gap", float(entry.get("ambience_gap_min", 0.0)))
	player.set("max_gap", float(entry.get("ambience_gap_max", 0.0)))
	frame.add_child(player)


func _build_light(frame: Node3D, entry: Dictionary) -> void:
	var id := int(entry["id"])
	_box(frame, "LampHousing", Vector3(0.56, 0.05, 0.22), Vector3(0, 3.37, 0), Vector3.ZERO, _lamp_mat)
	var lamp := OmniLight3D.new()
	lamp.name = "Cabin_Lamp_%d" % id
	lamp.position = Vector3(0, 3.02, 0)
	lamp.light_color = Color(1.0, 0.82, 0.62)
	lamp.omni_range = 5.3
	lamp.light_energy = 0.62
	lamp.set_script(FLICKER)
	lamp.set("base_energy", 0.62)
	lamp.set("flicker_rate", 4.2 + 0.5 * float(id))
	lamp.set("depth", 0.34)
	lamp.set("dropout_chance", 0.05)
	lamp.set("phase", 1.3 * float(id))
	frame.add_child(lamp)


func _build_note(frame: Node3D, entry: Dictionary) -> void:
	var note := Node3D.new()
	note.name = "DeskNote_%d" % int(entry["id"])
	note.position = Vector3(1.30, 0.802, 1.55)
	note.rotation_degrees = Vector3(0, -14, 0)
	note.set_script(DESK_NOTE)
	note.set("note_title", entry["note_title"])
	note.set("note_body", entry["note_body"])
	note.set("room", entry["room"])
	frame.add_child(note)


# ------------------------------------------------------------------ helpers

func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot: Vector3,
		mat: Material, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if solid:
		_solid_box(parent, node_name, size, pos, rot)
	return mi


## A collider that copies the mesh it stands for: same parent, same place, same
## size, so the box can never sit outside the thing it is meant to be.
func _solid_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3,
		rot: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Solid_" + node_name
	body.position = pos
	body.rotation_degrees = rot
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.add_to_group("prop_solid")
	parent.add_child(body)


func _cyl(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3,
		rot: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		body.name = "Solid_" + node_name
		body.position = pos
		body.rotation_degrees = rot
		var collider := CollisionShape3D.new()
		collider.name = "Shape"
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		collider.shape = shape
		body.add_child(collider)
		body.add_to_group("prop_solid")
		parent.add_child(body)
	return mi
