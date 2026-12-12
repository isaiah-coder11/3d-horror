extends Node
## Gives solid collision to the prop meshes whose names match `prefixes`.
## Runs once on load, so the props stay editable in the scene view.

@export var prefixes := PackedStringArray([
	"Spine_Locker",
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
	var scale := basis.get_scale().abs()

	# A prop is nearly always a one-metre box squashed into place. A collision
	# shape cannot carry that squash: a scaled box makes the physics engine
	# guess, and the result was a box that did not match the mesh it stood for
	# (the grow trays were the worst of it). So the size is baked into the shape
	# and the body keeps only the turn, which is exact for a box.
	var size := aabb.size * scale
	size.x = maxf(size.x, 0.02)
	size.y = maxf(size.y, 0.02)
	size.z = maxf(size.z, 0.02)

	var body := AnimatableBody3D.new()
	body.name = "Solid_" + String(mesh_node.name)
	body.sync_to_physics = true
	# Hung off the mesh's own parent, so it turns with the ship the way the
	# plates and the deck do.
	var host := mesh_node.get_parent() as Node3D
	if host == null:
		host = mesh_node
	host.add_child(body)
	body.transform = Transform3D(basis.orthonormalized(),
		mesh_node.transform.origin + basis * aabb.get_center())

	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	collider.shape = box
	body.add_child(collider)
	_added += 1
