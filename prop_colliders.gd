extends Node
## Gives solid collision to the prop meshes whose names match `prefixes`.
## Runs once on load, so the props stay editable in the scene view.

@export var prefixes := PackedStringArray([
	"Bio_Tray",
	"Bio_RackLeg",
	"Dock_Crate",
	"Dock_Scaffold",
	"Dock_Pod",
	"Dock_WeldRig",
	"Dock_HullPlateLoose",
	"Dock_BodyBag",
	"Bio_Tarp",
	"Bio_DryTray",
	"Cockpit_Console",
	"Cockpit_Chair",
	"Reactor_DeadConsole",
])

var _added := 0


func _ready() -> void:
	# Walk up to the scene root this node belongs to (works even when the scene
	# was instanced manually rather than as the tree's current scene).
	var scene_root: Node = self
	while scene_root.get_parent() != null and scene_root.get_parent() != get_tree().root:
		scene_root = scene_root.get_parent()

	for node in scene_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or not _matches(mesh_node.name):
			continue
		_add_collider(mesh_node)
	print("prop_colliders: %d props made solid" % _added)


func _matches(node_name: String) -> bool:
	for prefix in prefixes:
		if node_name.begins_with(prefix):
			return true
	return false


func _add_collider(mesh_node: MeshInstance3D) -> void:
	var aabb := mesh_node.mesh.get_aabb()
	var basis := mesh_node.transform.basis
	var center := mesh_node.transform.origin + basis * aabb.get_center()

	# A collision shape that carries a squash makes the physics engine guess, so
	# the squash is baked into the shape instead. The size is measured on the
	# mesh's own three axes, not on the axes of a bounding box around them: a
	# turned prop has longer and shorter axes than its bounding box, and reading
	# the wrong ones was what made some boxes stick out past their mesh.
	var size := Vector3(
		maxf(aabb.size.x, 0.02),
		maxf(aabb.size.y, 0.02),
		maxf(aabb.size.z, 0.02))

	# A plain static body: props never move on their own, they only ride the
	# turning ship. A kinematic AnimatableBody3D here made the Jolt character
	# controller stick to props and catch on thin boxes like the grow trays.
	var body := StaticBody3D.new()
	body.name = "Solid_" + String(mesh_node.name)
	# Hung off the mesh's own parent, so it turns with the ship the way the
	# plates and the deck do.
	var host := mesh_node.get_parent() as Node3D
	if host == null:
		host = mesh_node

	var collider := CollisionShape3D.new()
	collider.name = "Shape"

	if _is_square(basis):
		# Three square corners: one turned box copies the mesh exactly.
		var box := BoxShape3D.new()
		box.size = size * Vector3(basis.x.length(), basis.y.length(), basis.z.length())
		collider.shape = box
		body.transform = Transform3D(basis.orthonormalized(), center)
	else:
		# A sheared prop (a plate lying at an odd angle) is not a box any more,
		# so its own eight corners become the shape. Nothing is lost that way.
		var hull := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for i in 8:
			points.append(basis * _corner(size, i))
		hull.points = points
		collider.shape = hull
		body.transform = Transform3D(Basis(), center)

	body.add_child(collider)
	# Marked as a prop so the monster's wall and ceiling searches never take a
	# prop for a bulkhead.
	body.add_to_group("prop_solid")
	host.add_child(body)
	_added += 1


## True when the mesh's own three axes still meet at right angles, so a box can
## copy it exactly.
func _is_square(basis: Basis) -> bool:
	var ax := basis.x.normalized()
	var ay := basis.y.normalized()
	var az := basis.z.normalized()
	if basis.x.length() < 0.00001 or basis.y.length() < 0.00001 or basis.z.length() < 0.00001:
		return false
	return absf(ax.dot(ay)) < 0.002 and absf(ax.dot(az)) < 0.002 and absf(ay.dot(az)) < 0.002


## One of the eight corners of a box of `size`, so the shape and the probe can
## count the corners in the same order.
func _corner(size: Vector3, i: int) -> Vector3:
	return Vector3(
		size.x * (0.5 if (i & 1) else -0.5),
		size.y * (0.5 if (i & 2) else -0.5),
		size.z * (0.5 if (i & 4) else -0.5))
