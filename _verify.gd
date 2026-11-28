extends SceneTree
## Temporary headless harness.

var _frames := 0
var _body: CharacterBody3D
var _scene: Node
var _probed := false


func _process(_delta: float) -> bool:
	if _scene == null:
		_scene = load("res://Godot_space.tscn").instantiate()
		root.add_child(_scene)
		_body = _scene.get_node("CharacterBody3D")
		print("nodes in ship: ", _scene.get_node("Ship").get_child_count())

	_frames += 1

	if _frames == 30 and not _probed:
		_probed = true
		var space := root.get_world_3d().direct_space_state
		var origin := Vector3(0, 2, 0)
		var probes := {
			"-X wall": Vector3(-1, 0, 0),
			"+X wall (solid part)": Vector3(1, 0, 0),
			"-Z wall": Vector3(0, 0, -1),
			"+Z wall": Vector3(0, 0, 1),
			"ceiling": Vector3(0, 1, 0),
			"floor": Vector3(0, -1, 0),
		}
		for label in probes:
			var dir: Vector3 = probes[label]
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 30.0)
			var hit := space.intersect_ray(query)
			var dist := -1.0
			if hit:
				dist = origin.distance_to(hit["position"])
			print("%-22s hit at %.3f m" % [label, dist])
		# The breach should be a hole: fire along +X from inside the gap.
		var gap_origin := Vector3(0, 2.0, 3.5)
		var gap_query := PhysicsRayQueryParameters3D.create(gap_origin, gap_origin + Vector3(1, 0, 0) * 30.0)
		print("breach (should miss)  hit=%s" % str(space.intersect_ray(gap_query).is_empty()))

	return _frames >= 200
