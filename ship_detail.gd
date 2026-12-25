extends Node3D
## Gives the ship a finished, manufactured look:
##
## * the hull, decks, ceilings, window surrounds and door trim get a procedural
##   panelled-metal finish (`hull_surface.gdshader`), with plate seams, rivets,
##   structural frames, worn edges, floor grime and drip streaks;
## * every long wall gets an industrial service run — cable trunking with
##   clamps, junction boxes with status lamps, and a painted ID plate;
## * ceilings get a steel cable tray with clamps along their long axis;
## * every doorway gets a worn hazard-painted threshold.
##
## All of it is merged into a handful of MultiMesh batches, so the whole
## dressing costs a few draw calls. Spacing and colours are exported for
## tuning in the inspector.
##
## Nothing here moves: a MultiMesh cannot be picked or collided with, which is
## what we want for trim that only exists to be looked at.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")
const HAZARD_SHADER: Shader = preload("res://hazard_stripes.gdshader")

@export_group("What to build")
@export var build_plating := true
@export var build_wall_detail := true
@export var build_ceiling := true
@export var build_door_frames := true
@export var build_room_signs := true

@export_group("Spacing")
@export var plate_size := 1.75      # deck plate footprint (m)
@export var plate_gap := 0.05       # seam between plates (m)
@export var rib_spacing := 2.7      # vertical wall ribs (m)
@export var beam_spacing := 3.4     # ceiling cross beams (m)
@export var strut_height := 0.14    # thickness of the wall stringers (m)

@export_group("Service runs")
@export var build_wall_trim := true     # skirting and head trim on every wall
@export var build_wall_runs := true     # cable trunking at the wall base
@export var build_wall_boxes := true    # junction boxes, lamps, ID plates
@export var build_ceiling_trays := true # cable tray under the deckhead
@export var build_thresholds := true    # hazard-painted hatch sills
@export var clamp_spacing := 1.9        # trunking clamps (m)
@export var box_spacing := 3.6          # junction box spacing (m)

const MAT_FRAME := Color(0.27, 0.24, 0.20)
const MAT_PLATE := Color(0.15, 0.135, 0.115)
const MAT_DOOR := Color(0.33, 0.27, 0.18)
const MAT_RUN := Color(0.13, 0.115, 0.10)
const MAT_BOX := Color(0.35, 0.31, 0.25)

## Doorways: axis = which way the wall faces, at = wall coordinate on that
## axis, center = position along the other axis, width/bottom/top = the hole.
## `sign` is the name stencilled over the hatch, on the side it is walked
## through from — the same words the HUD and the job list use for the room.
const DOORS := [
	{"axis": "x", "at": -4.20, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "BIO PLANT"},
	{"axis": "x", "at": 4.20, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "DOCK"},
	{"axis": "x", "at": -13.80, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "BIO PLANT"},
	{"axis": "x", "at": 13.80, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "DOCK"},
	{"axis": "x", "at": 32.20, "center": 2.50, "width": 3.00, "bottom": 3.20, "top": 5.20},
	{"axis": "z", "at": 19.80, "center": 0.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "REACTOR"},
	{"axis": "z", "at": -20.00, "center": 0.00, "width": 3.00, "bottom": 0.00, "top": 2.80, "sign": "COCKPIT"},
	# Crew cabins: narrow hatches off the spine, two on the west side and one
	# on the east, south of the two work halls.
	{"axis": "x", "at": -4.20, "center": 7.00, "width": 1.80, "bottom": 0.00, "top": 2.20, "sign": "CABIN 1"},
	{"axis": "x", "at": -4.20, "center": 14.80, "width": 1.80, "bottom": 0.00, "top": 2.20, "sign": "CABIN 2"},
	{"axis": "x", "at": 4.20, "center": 15.00, "width": 1.80, "bottom": 0.00, "top": 2.20, "sign": "CABIN 3"},
]

var _frame_mat: ShaderMaterial
var _plate_mat: ShaderMaterial
var _door_mat: ShaderMaterial
var _run_mat: ShaderMaterial
var _box_mat: ShaderMaterial
var _lamp_mat: StandardMaterial3D
var _hazard_mat: ShaderMaterial

var _plates: Array[Transform3D] = []
var _walls: Array[AABB] = []
var _ribs: Array[Transform3D] = []
var _beams: Array[Transform3D] = []
var _doors: Array[Transform3D] = []
var _trims: Array[Transform3D] = []
var _runs: Array[Transform3D] = []
var _boxes: Array[Transform3D] = []
var _lamps: Array[Transform3D] = []
var _trays: Array[Transform3D] = []
var _marks: Array[Transform3D] = []


func _ready() -> void:
	_frame_mat = _metal(MAT_FRAME, 0.75, 0.45, 1.9, 0.35, 0.5)
	_plate_mat = _metal(MAT_PLATE, 0.5, 0.72, 1.75, 0.0, 0.65)
	_door_mat = _metal(MAT_DOOR, 0.38, 0.36, 1.5, 0.25, 0.35, 1.0)
	_run_mat = _metal(MAT_RUN, 0.55, 0.58, 1.1, 0.2, 0.0)
	_box_mat = _metal(MAT_BOX, 0.55, 0.5, 0.8, 0.15, 0.4, 0.6)
	_lamp_mat = _status_lamp()
	_hazard_mat = ShaderMaterial.new()
	_hazard_mat.shader = HAZARD_SHADER

	var shell := _shell()
	if shell == null:
		push_warning("ship_detail: no Ship node found, nothing built")
		return

	_collect(shell)
	_batch("ShipFrame_Plating", _plates, _plate_mat)
	_batch("ShipFrame_Structure", _ribs, _frame_mat)
	_batch("ShipFrame_Ceiling", _beams, _frame_mat)
	_batch("ShipFrame_Doorways", _doors, _door_mat)
	_batch("ShipFrame_Trim", _trims, _door_mat)
	_batch("ShipFrame_ServiceRuns", _runs, _run_mat)
	_batch("ShipFrame_JunctionBoxes", _boxes, _box_mat)
	_batch("ShipFrame_StatusLamps", _lamps, _lamp_mat)
	_batch("ShipFrame_CableTrays", _trays, _frame_mat)
	_batch("ShipFrame_Thresholds", _marks, _hazard_mat)
	print("ship_detail: %d plates, %d wall ribs, %d ceiling parts, %d door parts"
		% [_plates.size(), _ribs.size(), _beams.size(), _doors.size()])
	print("ship_detail: %d trim, %d service runs, %d junction boxes, %d trays, %d thresholds"
		% [_trims.size(), _runs.size(), _boxes.size(), _trays.size(), _marks.size()])
	var signs := 0
	for spec in DOORS:
		if spec.has("sign"):
			signs += 1
	if build_room_signs:
		print("ship_detail: %d room names over the hatches" % signs)


func _shell() -> Node3D:
	var parent := get_parent()
	if parent == null:
		return null
	var node := parent.get_node_or_null("Ship")
	if node is Node3D:
		return node as Node3D
	return null


func _collect(shell: Node3D) -> void:
	for child in shell.get_children():
		if not child is MeshInstance3D:
			continue
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		var part := String(mi.name)
		if part.begins_with("CatwalkRail"):
			continue
		if part.begins_with("Deck_") or part.begins_with("Catwalk") or part.begins_with("Pit_Floor"):
			if build_plating:
				_deck(box)
		elif part.begins_with("Ceil_"):
			if build_ceiling:
				_ceiling(box)
		elif part.begins_with("Wall_"):
			_walls.append(box)
			if build_wall_detail:
				_wall(box)
			_wall_dress(box)

	if build_door_frames:
		for spec in DOORS:
			_door(spec)
	if build_thresholds:
		for spec in DOORS:
			_threshold(spec)
	if build_room_signs:
		for spec in DOORS:
			if spec.has("sign"):
				_room_sign(spec)


# ------------------------------------------------------------------ pieces

## Deck plating: a tile grid with seams, sitting 4 mm proud of the deck so the
## floor reads as bolted plate rather than one flat slab.
func _deck(box: AABB) -> void:
	if box.size.x < 0.6 or box.size.z < 0.6:
		return
	var top := box.end.y
	var nx := maxi(1, int(box.size.x / plate_size))
	var nz := maxi(1, int(box.size.z / plate_size))
	var cell_x := box.size.x / float(nx)
	var cell_z := box.size.z / float(nz)
	for ix in nx:
		for iz in nz:
			var cx := box.position.x + (float(ix) + 0.5) * cell_x
			var cz := box.position.z + (float(iz) + 0.5) * cell_z
			_plates.append(_box(
				Vector3(cx, top - 0.026, cz),
				Vector3(cell_x - plate_gap, 0.06, cell_z - plate_gap)))


## Ceiling: cross beams plus, in the bigger rooms, a duct run with clamps.
func _ceiling(box: AABB) -> void:
	var area := box.size.x * box.size.z
	if area < 12.0:
		return
	var bottom := box.position.y
	var center := box.get_center()
	var along_z := box.size.z >= box.size.x
	var long_len := box.size.z if along_z else box.size.x
	var short_len := box.size.x if along_z else box.size.z
	var count := maxi(1, int(round(long_len / beam_spacing)))
	for i in count + 1:
		var t := -long_len * 0.5 + long_len * float(i) / float(count)
		if along_z:
			_beams.append(_box(Vector3(center.x, bottom + 0.08, center.z + t),
				Vector3(short_len - 0.10, 0.16, 0.12)))
		else:
			_beams.append(_box(Vector3(center.x + t, bottom + 0.08, center.z),
				Vector3(0.12, 0.16, short_len - 0.10)))

	if area > 80.0:
		var y := bottom + 0.28
		if along_z:
			_beams.append(_box(Vector3(center.x, y, center.z),
				Vector3(0.34, 0.22, long_len - 1.20)))
		else:
			_beams.append(_box(Vector3(center.x, y, center.z),
				Vector3(long_len - 1.20, 0.22, 0.34)))

	_ceiling_tray(box, along_z, long_len, short_len)


## A cable tray along the deckhead, with clamps: the utilities have to run
## somewhere, and a bare ceiling is the fastest way to read as a box again.
func _ceiling_tray(box: AABB, along_z: bool, long_len: float, short_len: float) -> void:
	if not build_ceiling_trays or long_len < 3.0 or short_len < 2.4:
		return
	var center := box.get_center()
	var y := box.position.y + 0.25
	var offset := short_len * 0.5 - 0.85
	if along_z:
		_trays.append(_box(Vector3(center.x + offset, y, center.z),
			Vector3(0.30, 0.09, long_len - 1.0)))
	else:
		_trays.append(_box(Vector3(center.x, y, center.z + offset),
			Vector3(long_len - 1.0, 0.09, 0.30)))

	var count := maxi(1, int(long_len / 1.8))
	for i in count + 1:
		var t := -long_len * 0.5 + long_len * float(i) / float(count)
		if along_z:
			_trays.append(_box(Vector3(center.x + offset, y - 0.01, center.z + t),
				Vector3(0.38, 0.14, 0.07)))
		else:
			_trays.append(_box(Vector3(center.x + t, y - 0.01, center.z + offset),
				Vector3(0.07, 0.14, 0.38)))


## Walls: vertical ribs and two horizontal stringers, each standing about 6 cm
## proud of the wall face on both sides.
func _wall(box: AABB) -> void:
	if box.size.y < 2.5:
		return
	var along_z := box.size.z >= box.size.x
	var long_len := box.size.z if along_z else box.size.x
	var thick := box.size.x if along_z else box.size.z
	var center := box.get_center()
	var count := maxi(1, int(round(long_len / rib_spacing)))
	for i in count:
		var t := -long_len * 0.5 + long_len * (float(i) + 0.5) / float(count)
		if along_z:
			_ribs.append(_box(Vector3(center.x, center.y, center.z + t),
				Vector3(thick + 0.12, box.size.y - 0.06, 0.16)))
		else:
			_ribs.append(_box(Vector3(center.x + t, center.y, center.z),
				Vector3(0.16, box.size.y - 0.06, thick + 0.12)))

	for fraction in [0.24, 0.62]:
		var y := box.position.y + box.size.y * float(fraction)
		if along_z:
			_ribs.append(_box(Vector3(center.x, y, center.z),
				Vector3(thick + 0.10, strut_height, long_len - 0.05)))
		else:
			_ribs.append(_box(Vector3(center.x, y, center.z),
				Vector3(long_len - 0.05, strut_height, thick + 0.10)))


## Everything that turns a bulkhead into a working ship: base and head trim,
## trunking with clamps along the floor line, junction boxes with a status lamp
## and an ID plate. Only floor-standing walls get the low runs, so nothing is
## left floating across a window band.
func _wall_dress(box: AABB) -> void:
	if box.size.y < 1.0:
		return
	var along_z := box.size.z >= box.size.x
	var long_len := box.size.z if along_z else box.size.x
	var thick := box.size.x if along_z else box.size.z
	var center := box.get_center()
	var floor_wall := box.position.y < 0.2

	if build_wall_trim:
		for y: float in [box.position.y + 0.055, box.end.y - 0.055]:
			if along_z:
				_trims.append(_box(Vector3(center.x, y, center.z),
					Vector3(thick + 0.10, 0.11, long_len)))
			else:
				_trims.append(_box(Vector3(center.x, y, center.z),
					Vector3(long_len, 0.11, thick + 0.10)))

	if build_wall_runs and floor_wall and long_len > 4.0:
		var y := box.position.y + 0.32
		var face := thick * 0.5 + 0.065
		for side: float in [-1.0, 1.0]:
			if along_z:
				_runs.append(_box(Vector3(center.x + side * face, y, center.z),
					Vector3(0.13, 0.13, long_len - 0.10)))
			else:
				_runs.append(_box(Vector3(center.x, y, center.z + side * face),
					Vector3(long_len - 0.10, 0.13, 0.13)))
		var count := maxi(1, int(long_len / clamp_spacing))
		for i in count + 1:
			var t := -long_len * 0.5 + long_len * float(i) / float(count)
			for side: float in [-1.0, 1.0]:
				if along_z:
					_runs.append(_box(Vector3(center.x + side * face, y, center.z + t),
						Vector3(0.20, 0.20, 0.09)))
				else:
					_runs.append(_box(Vector3(center.x + t, y, center.z + side * face),
						Vector3(0.09, 0.20, 0.20)))

	if build_wall_boxes and floor_wall and long_len > 3.4:
		var count := maxi(1, int(long_len / box_spacing))
		for i in count:
			var t := -long_len * 0.5 + long_len * (float(i) + 0.5) / float(count)
			var side := 1.0 if i % 2 == 0 else -1.0
			var face := thick * 0.5 + 0.035
			var y := box.position.y + 0.70
			if along_z:
				_boxes.append(_box(Vector3(center.x + side * face, y, center.z + t),
					Vector3(0.13, 0.44, 0.36)))
				_trims.append(_box(Vector3(center.x + side * face, y - 0.32, center.z + t),
					Vector3(0.10, 0.15, 0.34)))
				_lamps.append(_box(Vector3(center.x + side * (face + 0.075), y + 0.10, center.z + t),
					Vector3(0.035, 0.05, 0.05)))
			else:
				_boxes.append(_box(Vector3(center.x + t, y, center.z + side * face),
					Vector3(0.36, 0.44, 0.13)))
				_trims.append(_box(Vector3(center.x + t, y - 0.32, center.z + side * face),
					Vector3(0.34, 0.15, 0.10)))
				_lamps.append(_box(Vector3(center.x + t, y + 0.10, center.z + side * (face + 0.075)),
					Vector3(0.05, 0.05, 0.035)))


## Doorways: two jambs and a head, each a single bar that butt-joins the next.
##
## Two frame bars must never share a volume. When they do, the bars' own faces
## end up in the same plane in the overlap, and the pair fights for the pixel:
## that is the shimmer down the corner of every hatch. So the jambs stop at the
## head's underside instead of running up through it, the head laps a little
## past their outer faces instead of splitting them, and nothing is deeper than
## needed — a frame only has to clear the bulkhead by a couple of centimetres
## more than the wall trim does.
##
## The frame still laps `inset` over the bulkhead's cut faces and `sill` under
## the deck, so the hatch's own cuts are buried inside the frame rather than
## left lying beside it.
func _door(spec: Dictionary) -> void:
	var width: float = spec["width"]
	var bottom: float = spec["bottom"]
	var top: float = spec["top"]
	var at: float = spec["at"]
	var center: float = spec["center"]
	var depth := 0.56          # 8 cm proud of the bulkhead on both sides
	var side := 0.18           # jamb face width
	var thick := 0.24          # how deep the head hangs
	var inset := 0.04          # how far the frame laps the bulkhead's cuts
	var sill := 0.12           # and how far under the deck
	var head_bottom := top - inset
	var jamb_mid := (bottom - sill + head_bottom) * 0.5
	var jamb_height := head_bottom - bottom + sill
	var jamb_off := width * 0.5 + side * 0.5 - inset   # centred on the cut edge
	var head_len := width + side * 2.0 + 0.06          # laps past both jambs
	var head_mid := head_bottom + thick * 0.5
	if String(spec["axis"]) == "x":
		for s: float in [-1.0, 1.0]:
			_doors.append(_box(Vector3(at, jamb_mid, center + s * jamb_off),
				Vector3(depth, jamb_height, side)))
		_doors.append(_box(Vector3(at, head_mid, center),
			Vector3(depth, thick, head_len)))
	else:
		for s: float in [-1.0, 1.0]:
			_doors.append(_box(Vector3(center + s * jamb_off, jamb_mid, at),
				Vector3(side, jamb_height, depth)))
		_doors.append(_box(Vector3(center, head_mid, at),
			Vector3(head_len, thick, depth)))


## The name of the room a hatch leads to, stencilled on a plate bolted over its
## frame.
##
## The plate goes on the face the hatch is walked up to from — the side looking
## back at the middle of the ship — and stands proud of the ribs and trim, so the
## name can be read from down the corridor. The words are the room names the HUD
## and the job list use, so "stowed in BIO PLANT" has something to point at.
func _room_sign(spec: Dictionary) -> void:
	var axis := String(spec["axis"])
	var at: float = spec["at"]
	var center: float = spec["center"]
	var top: float = spec["top"]
	var text := String(spec["sign"])

	# How thick the bulkhead the hatch is cut into is, so the plate sits on its
	# face rather than floating off it. Falls back to the usual wall thickness.
	var thick := 0.40
	for wall in _walls:
		var mid := wall.get_center()
		var along := mid.x if axis == "x" else mid.z
		var span := wall.size.x if axis == "x" else wall.size.z
		if absf(along - at) <= 0.08 and span <= 1.0:
			thick = span
			break

	# Toward the middle of the ship: the side every hatch is approached from.
	var side := 1.0 if at < 0.0 else -1.0
	var face := at + side * thick * 0.5
	var proud := 0.09     # clears the wall ribs (6 cm) and the head trim (5 cm)
	var y := top + 0.50

	var yaw := 0.0
	var pos := Vector3.ZERO
	var size := Vector3.ZERO
	if axis == "x":
		yaw = 90.0 if side > 0.0 else -90.0
		pos = Vector3(face + side * proud, y, center)
		size = Vector3(0.06, 0.46, 2.30)
	else:
		yaw = 0.0 if side > 0.0 else 180.0
		pos = Vector3(center, y, face + side * proud)
		size = Vector3(2.30, 0.46, 0.06)

	# The tag names the spot along the wall too, so several signs on one
	# bulkhead (the spine has four) do not share a node name.
	var tag := "%s%d_%d" % [axis, int(round(at * 10.0)), int(round(center * 10.0))]

	var plate := MeshInstance3D.new()
	plate.name = "RoomSign_%s" % tag
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _metal(Color(0.10, 0.085, 0.07), 0.45, 0.55)
	plate.mesh = mesh
	plate.position = pos
	add_child(plate)

	# The paint itself, in the same stencil the rest of the deck is lettered in.
	var facing := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	var label := Label3D.new()
	label.name = "RoomSignText_%s" % tag
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.24 / 64.0
	label.modulate = Color(0.96, 0.86, 0.55)
	label.outline_size = 12
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.rotation_degrees = Vector3(0.0, yaw, 0.0)
	label.position = pos + facing * 0.045
	add_child(label)


## A worn hazard stripe across the sill of each hatch.
func _threshold(spec: Dictionary) -> void:
	var width: float = spec["width"]
	var bottom: float = spec["bottom"]
	var at: float = spec["at"]
	var center: float = spec["center"]
	var y := bottom + 0.032
	if String(spec["axis"]) == "x":
		_marks.append(_box(Vector3(at, y, center), Vector3(0.22, 0.024, width)))
	else:
		_marks.append(_box(Vector3(center, y, at), Vector3(width, 0.024, 0.22)))


# ------------------------------------------------------------------ helpers

func _batch(node_name: String, xforms: Array[Transform3D], mat: Material) -> void:
	if xforms.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = mat

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = xforms.size()

	# Explicit bounds: a MultiMesh built from code keeps a zero AABB, which
	# makes the renderer cull the whole batch as soon as the origin leaves view.
	var bounds := AABB()
	for i in xforms.size():
		var xform := xforms[i]
		multimesh.set_instance_transform(i, xform)
		var half := xform.basis.get_scale() * 0.5
		var piece := AABB(xform.origin - half, half * 2.0)
		bounds = piece if i == 0 else bounds.merge(piece)
	multimesh.custom_aabb = bounds

	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.custom_aabb = bounds
	node.transform = global_transform.affine_inverse()
	add_child(node)


func _box(center: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis().scaled(size), center)


func _status_lamp() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.32)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.58, 0.16)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.3
	return mat


## The same procedural finish the hull uses, tuned per part. Colours are the
## part's paint; seams, rivets and grime do the rest.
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
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("paint", painted)
	mat.set_shader_parameter("grime_strength", 0.4)
	mat.set_shader_parameter("wear_strength", 0.5)
	return mat
