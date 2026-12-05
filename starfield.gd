extends Node3D
## The star field seen through the ship's windows.
##
## The field turns slowly about the ship's vertical axis, but a full turn
## would carry the nearest stars into the rooms. Turning about the axis keeps
## every star at its own distance from the ship, yet a star can still swing
## round into a room, so the field only turns through an arc that ends before
## the first star would reach one, then eases back the other way.
##
## The arc is measured here at startup from the hull's own Wall_* meshes, so
## moving a wall in the editor still keeps the stars out of the ship.

@export var drift_degrees_per_second := 0.7   ## fastest the field turns, mid-swing
@export var pivot := Vector3(0.0, 2.0, 0.0)   ## the ship's axis, world space
## Every star stays this far outside the hull's outside walls.
@export var hull_margin := 0.6
## The hand-placed stars are small and the glass is thick, so they are drawn
## larger and brighter than life: a star has to be seen from inside a room.
@export var star_scale := 2.2
@export var star_energy := 8.0

const SAMPLE_STEP_DEGREES := 0.1   ## fine enough to catch a star grazing a room

var _stars: Array[MeshInstance3D] = []
var _offsets: Array[Vector3] = []   ## each star's distance from the pivot
var _boxes: Array[AABB] = []        ## the rooms, in world space
var _arc := 0.0                     ## degrees the field turns, one side only
var _swing_seconds := 60.0
var _phase := 0.0                   ## 0 at the authored layout, PI at the arc's end


func _ready() -> void:
	# Walk up to the scene root this node belongs to.
	var scene_root: Node = self
	while scene_root.get_parent() != null and scene_root.get_parent() != get_tree().root:
		scene_root = scene_root.get_parent()

	_collect_rooms(scene_root)

	for node in scene_root.find_children("Star_*", "MeshInstance3D", true, false):
		var star := node as MeshInstance3D
		_stars.append(star)
		_offsets.append(star.global_position - pivot)

	if _stars.is_empty():
		return

	_brighten_stars()
	_measure_arc()
	if is_zero_approx(_arc):
		return
	# A sine swing is fastest mid-way, and that fastest turn is the export.
	_swing_seconds = PI * absf(_arc) / maxf(drift_degrees_per_second, 0.001)


func _brighten_stars() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.92, 0.97, 1.0)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color(0.78, 0.9, 1.0)
	glow.emission_energy_multiplier = star_energy
	for star in _stars:
		star.scale *= star_scale
		star.material_override = glow


func _collect_rooms(scene_root: Node) -> void:
	var rooms := {}
	for node in scene_root.find_children("Wall_*", "MeshInstance3D", true, false):
		var wall := node as MeshInstance3D
		var room := String(wall.name).get_slice("_", 1)
		var box: AABB = wall.global_transform * wall.get_aabb()
		if rooms.has(room):
			rooms[room] = (rooms[room] as AABB).merge(box)
		else:
			rooms[room] = box
	for box in rooms.values():
		_boxes.append((box as AABB).grow(hull_margin))


func _measure_arc() -> void:
	var turn_positive := 180.0
	var turn_negative := 180.0
	for offset in _offsets:
		turn_positive = minf(turn_positive, _clear_turn(offset, 1.0))
		turn_negative = minf(turn_negative, _clear_turn(offset, -1.0))
	# Turn the way with more room, so the authored layout stays the start of
	# the swing and the stars look the same as they always did at rest.
	_arc = -turn_negative if turn_negative >= turn_positive else turn_positive


func _clear_turn(offset: Vector3, direction: float) -> float:
	var degrees := 0.0
	while degrees < 180.0:
		degrees += SAMPLE_STEP_DEGREES
		var turned := offset.rotated(Vector3.UP, deg_to_rad(direction * degrees))
		if _inside_room(pivot + turned):
			return maxf(degrees - SAMPLE_STEP_DEGREES, 0.0)
	return 180.0


func _inside_room(point: Vector3) -> bool:
	for box in _boxes:
		if box.has_point(point):
			return true
	return false


func _process(delta: float) -> void:
	if is_zero_approx(_arc):
		return
	# A half cosine eases the swing in and out of each end, so the field
	# never starts or stops turning with a jolt.
	_phase = fposmod(_phase + TAU * delta / _swing_seconds, TAU)
	var turned := _arc * 0.5 * (1.0 - cos(_phase))
	for i in _stars.size():
		var star := _stars[i]
		if is_instance_valid(star):
			star.global_position = pivot + _offsets[i].rotated(Vector3.UP, deg_to_rad(turned))
