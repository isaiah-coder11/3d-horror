extends Node3D
## Structural dressing that makes the boxed-out rooms read as a ship: deck
## plating, wall ribs with horizontal stringers, ceiling beams with a duct run,
## and framed doorways. Everything is derived from the Ship hull meshes, so it
## follows the rooms if the hull is moved or resized in the editor.
##
## The detail is merged into a handful of MultiMesh instances, so all of it
## costs about four draw calls. Tune the spacing below to taste.

@export_group("What to build")
@export var build_plating := true
@export var build_wall_detail := true
@export var build_ceiling := true
@export var build_door_frames := true

@export_group("Spacing")
@export var plate_size := 1.75      # deck plate footprint (m)
@export var plate_gap := 0.05       # seam between plates (m)
@export var rib_spacing := 2.7      # vertical wall ribs (m)
@export var beam_spacing := 3.4     # ceiling cross beams (m)
@export var strut_height := 0.14    # thickness of the wall stringers (m)

const MAT_FRAME := Color(0.26, 0.28, 0.32)
const MAT_PLATE := Color(0.15, 0.16, 0.19)
const MAT_DOOR := Color(0.31, 0.33, 0.37)

## Doorways: axis = which way the wall faces, at = wall coordinate on that
## axis, center = position along the other axis, width/bottom/top = the hole.
const DOORS := [
	{"axis": "x", "at": -4.20, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
	{"axis": "x", "at": 4.20, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
	{"axis": "x", "at": -13.80, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
	{"axis": "x", "at": 13.80, "center": 2.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
	{"axis": "x", "at": 32.20, "center": 2.50, "width": 3.00, "bottom": 3.20, "top": 5.20},
	{"axis": "z", "at": 19.80, "center": 0.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
	{"axis": "z", "at": -20.00, "center": 0.00, "width": 3.00, "bottom": 0.00, "top": 2.80},
]

var _frame_mat: StandardMaterial3D
var _plate_mat: StandardMaterial3D
var _door_mat: StandardMaterial3D

var _plates: Array[Transform3D] = []
var _ribs: Array[Transform3D] = []
var _beams: Array[Transform3D] = []
var _doors: Array[Transform3D] = []


func _ready() -> void:
	_frame_mat = _metal(MAT_FRAME, 0.8, 0.42)
	_plate_mat = _metal(MAT_PLATE, 0.55, 0.72)
	_door_mat = _metal(MAT_DOOR, 0.85, 0.35)

	var shell := _shell()
	if shell == null:
		push_warning("ship_detail: no Ship node found, nothing built")
		return

	_collect(shell)
	_batch("ShipFrame_Plating", _plates, _plate_mat)
	_batch("ShipFrame_Structure", _ribs, _frame_mat)
	_batch("ShipFrame_Ceiling", _beams, _frame_mat)
	_batch("ShipFrame_Doorways", _doors, _door_mat)
	print("ship_detail: %d plates, %d wall ribs, %d ceiling parts, %d door parts"
		% [_plates.size(), _ribs.size(), _beams.size(), _doors.size()])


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
			if build_wall_detail:
				_wall(box)

	if build_door_frames:
		for spec in DOORS:
			_door(spec)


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


## Doorways: jambs and a head, thick enough to stand proud of the bulkhead.
func _door(spec: Dictionary) -> void:
	var width: float = spec["width"]
	var bottom: float = spec["bottom"]
	var top: float = spec["top"]
	var at: float = spec["at"]
	var center: float = spec["center"]
	var depth := 0.64
	var side := 0.20
	var height := top - bottom + 0.24
	var mid := bottom + height * 0.5 - 0.12
	for s: float in [-1.0, 1.0]:
		var offset := s * (width * 0.5 + side * 0.5)
		if String(spec["axis"]) == "x":
			_doors.append(_box(Vector3(at, mid, center + offset), Vector3(depth, height, side)))
		else:
			_doors.append(_box(Vector3(center + offset, mid, at), Vector3(side, height, depth)))
	if String(spec["axis"]) == "x":
		_doors.append(_box(Vector3(at, top + 0.12, center),
			Vector3(depth, 0.24, width + side * 2.0)))
	else:
		_doors.append(_box(Vector3(center, top + 0.12, at),
			Vector3(width + side * 2.0, 0.24, depth)))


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


func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat
