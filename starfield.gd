extends Node3D
## Slow sweep of the star field around the hull, so the windows read as looking
## out on space rather than at a painted backdrop.
##
## The field is rotated about the ship's vertical axis instead of translated:
## a rotation keeps every star at the same distance from the ship, so none can
## drift through a wall, and there is no wrap seam to pop at.

@export var sweep_degrees_per_second := 0.7
@export var pivot := Vector3(0.0, 2.0, 0.0)

var _stars: Array[MeshInstance3D] = []
var _offsets: Array[Vector3] = []
var _angle := 0.0


func _ready() -> void:
	# Walk up to the scene root this node belongs to.
	var scene_root: Node = self
	while scene_root.get_parent() != null and scene_root.get_parent() != get_tree().root:
		scene_root = scene_root.get_parent()

	for node in scene_root.find_children("Star_*", "MeshInstance3D", true, false):
		var star := node as MeshInstance3D
		_stars.append(star)
		_offsets.append(star.global_position - pivot)


func _process(delta: float) -> void:
	_angle = fposmod(_angle + deg_to_rad(sweep_degrees_per_second) * delta, TAU)
	for i in _stars.size():
		var star := _stars[i]
		if not is_instance_valid(star):
			continue
		star.global_position = pivot + _offsets[i].rotated(Vector3.UP, _angle)
