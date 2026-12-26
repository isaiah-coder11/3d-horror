extends Node
## Builds a proper light fitting around every ceiling lamp panel.
##
## The ceiling lamps in the scene were single bright boxes, so from below each
## one read as a blown-out white rectangle. This node hides those boxes and
## builds a recessed fitting in their place: a dark rim frame, a warm frosted
## diffuser set inside it and a few cross ribs that cut the glowing face into
## strips. Everything is merged into two MultiMesh batches per room, so the
## whole set of fittings costs a handful of draw calls.

@export var build_fixtures := true
## Fitting sizes in metres.
@export var rim_width := 0.055
@export var rim_height := 0.13
@export var rib_spacing := 0.85
@export var rib_width := 0.05

const FRAME_COLOR := Color(0.085, 0.08, 0.074)
const DIFFUSER_ALBEDO := Color(0.62, 0.58, 0.50)
const DIFFUSER_GLOW := Color(1.0, 0.84, 0.62)
const DIFFUSER_ENERGY := 1.05

var _frame_mat: StandardMaterial3D
var _diffuser_mat: StandardMaterial3D


func _ready() -> void:
	if not build_fixtures:
		return
	_frame_mat = _metal(FRAME_COLOR, 0.7, 0.42)
	_diffuser_mat = _diffuser()
	var root := get_parent()
	if root == null:
		return

	# parent -> {"frame": Array[Transform3D], "glow": Array[Transform3D]}
	var batches := {}
	var found := 0
	for node in root.find_children("*Housing*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh) or not (mi.get_parent() is Node3D):
			continue
		var part := String(mi.name)
		# Only the ceiling panels of the ship and its rooms. Cabin lamp housings
		# and small prop housings keep their own builders.
		if not (part.ends_with("_Housing") or part.begins_with("Spine_LampHousing")):
			continue
		var dims := mi.transform.basis.get_scale()
		if dims.x < 0.2 or dims.z < 0.15:
			continue
		var parent := mi.get_parent()
		var entry: Dictionary = batches.get(parent, {"frame": [], "glow": []})
		_fit(entry["frame"], entry["glow"], mi.transform.origin,
			mi.transform.basis.orthonormalized(), dims)
		batches[parent] = entry
		mi.visible = false
		found += 1

	for parent in batches:
		var entry: Dictionary = batches[parent]
		_batch(parent as Node, "LampFixture_Frame", entry["frame"], _frame_mat)
		_batch(parent as Node, "LampFixture_Glow", entry["glow"], _diffuser_mat)
	print("lamp_fixtures: %d ceiling fittings rebuilt" % found)


## Lays out one fitting: rim bars round the edge, a frosted diffuser inside it
## and cross ribs over the diffuser. Positions are metres in the parent's space.
func _fit(frame: Array, glow: Array, at: Vector3, turn: Basis, dims: Vector3) -> void:
	var x := dims.x
	var t := dims.y
	var z := dims.z
	var long_x := x >= z
	var rim_y := 0.015
	var rw := rim_width
	var rh := rim_height

	if long_x:
		for s: float in [-1.0, 1.0]:
			frame.append(_part(at, turn, Vector3(0.0, rim_y, s * (z * 0.5 + rw * 0.5)),
				Vector3(x + rw * 2.0, rh, rw)))
			frame.append(_part(at, turn, Vector3(s * (x * 0.5 + rw * 0.5), rim_y, 0.0),
				Vector3(rw, rh, z)))
	else:
		for s: float in [-1.0, 1.0]:
			frame.append(_part(at, turn, Vector3(s * (x * 0.5 + rw * 0.5), rim_y, 0.0),
				Vector3(rw, rh, z + rw * 2.0)))
			frame.append(_part(at, turn, Vector3(0.0, rim_y, s * (z * 0.5 + rw * 0.5)),
				Vector3(x, rh, rw)))

	# Frosted diffuser, set inside the rim so the dark frame shows from below.
	var inset := 0.07
	var dx := maxf(0.06, x - inset)
	var dz := maxf(0.06, z - inset)
	var dt := maxf(0.012, t * 0.85)
	var dy := -0.004
	glow.append(_part(at, turn, Vector3(0.0, dy, 0.0), Vector3(dx, dt, dz)))

	# Cross ribs over the face: the glowing panel is cut into short strips.
	var long_len := x if long_x else z
	var count := maxi(1, int(floor(long_len / rib_spacing)))
	var rib_h := 0.07
	var rib_y := dy - dt * 0.5 - rib_h * 0.35
	for i in count:
		var p := -long_len * 0.5 + long_len * (float(i) + 0.5) / float(count)
		if long_x:
			frame.append(_part(at, turn, Vector3(p, rib_y, 0.0),
				Vector3(rib_width, rib_h, dz)))
		else:
			frame.append(_part(at, turn, Vector3(0.0, rib_y, p),
				Vector3(dx, rib_h, rib_width)))


func _part(at: Vector3, turn: Basis, offset: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(turn * Basis().scaled(size), at + turn * offset)


func _batch(parent: Node, node_name: String, xforms: Array, mat: Material) -> void:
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
		var xform: Transform3D = xforms[i]
		multimesh.set_instance_transform(i, xform)
		var half := xform.basis.get_scale() * 0.5
		var piece := AABB(xform.origin - half, half * 2.0)
		bounds = piece if i == 0 else bounds.merge(piece)
	multimesh.custom_aabb = bounds

	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.custom_aabb = bounds
	parent.add_child(node)


func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func _diffuser() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = DIFFUSER_ALBEDO
	mat.roughness = 0.38
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission = DIFFUSER_GLOW
	mat.emission_energy_multiplier = DIFFUSER_ENERGY
	return mat
