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
	# AnimatableBody3D behaves like a static body when nothing moves it, but it
	# pushes the player cleanly instead of jittering when its parent prop drifts
	# (e.g. the floating crate), which is what made those contacts shake.
	var body := AnimatableBody3D.new()
	body.name = "Solid_" + String(mesh_node.name)
	body.sync_to_physics = true
	mesh_node.add_child(body)

	var box := BoxShape3D.new()
	var aabb := mesh_node.mesh.get_aabb()
	box.size = aabb.size

	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	collider.shape = box
	collider.position = aabb.get_center()
	body.add_child(collider)
	_added += 1
