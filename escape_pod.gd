extends Node3D
## Escape pod construction site. The finished pod stands here as a blue
## hologram; every part loaded into it turns one section of it real.
##
## The pod takes whatever the suit is carrying and press E hands all of it over:
## pod parts from finished jobs, any Pod Packs won by clearing every job in a
## shift, and any materials pulled from the lockers. A material is worth
## `resource_parts` part, a Pod Pack `pod_pack_parts`. So the pod can be filled
## by working the jobs or by feeding it the ship's own stock, whichever the
## suit chooses.
##
## Controls: stand next to it with something to give and press E. A finished pod
## is entered with E as well; the pocket of deck behind it is where the suit can
## hide while the thing comes for the pod.

@export var parts_needed := 96   # 24 parts on a perfect shift of jobs: four of them to finish
## What one unit of any material is worth once it is in the pod.
@export var resource_parts := 1
## What one Pod Pack is worth: the reward for clearing every job in a shift.
@export var pod_pack_parts := 12
@export var interact_radius := 3.4
@export var room := "ESCAPE DOCK"

## The item a full shift of jobs leaves in the suit's kit.
const POD_PACK := "Pod Pack"

@export_group("Hiding")
## The pocket of deck behind the pod, measured from its centre in the pod's own
## axes: local +X is away from the dock door, the side the door cannot see.
@export var hide_near := 1.8
@export var hide_far := 4.3
@export var hide_z_min := -2.0
@export var hide_z_max := 0.4

@export_group("Launch")
@export var launch_shake := 0.5      # seconds of shuddering before it lifts
@export var launch_fly_time := 1.1   # seconds to climb off the deck

var progress := 0
var done := false
var _launching := false

## Only the projection turns. The node itself stays square to the dock, so the
## hiding pocket and the hatch keep the same place on the deck whatever angle
## the hologram happened to be turning at.
var _spin: Node3D
var _parts: Array[MeshInstance3D] = []
var _stages: Array[int] = []
var _holo: StandardMaterial3D
var _solid: StandardMaterial3D
var _label: Label3D
var _glow: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("escape_pod")
	_holo = _make_holo()
	_solid = _make_solid()
	_build_pod()
	_build_label()


func _process(delta: float) -> void:
	_t += delta
	if not done:
		_spin.rotate_y(delta * 0.15)  # still only a projection: let it turn
		_glow.light_energy = 0.12 + sin(_t * 2.0) * 0.03


# ------------------------------------------------------------- interaction

func can_interact() -> bool:
	if _launching:
		return false
	if done:
		# Behind the pod the suit is hiding, not boarding.
		return not is_behind(_player_pos())
	return _load_gain() > 0


func interact() -> void:
	if not can_interact():
		return
	if done:
		var director := get_tree().get_first_node_in_group("director")
		if director != null and director.has_method("enter_pod"):
			director.call("enter_pod")
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var gained := 0
	# Pod parts first: they only have one place to go.
	var carried := int(player.get("parts"))
	if carried > 0:
		player.set("parts", 0)
		gained += carried
	# Then everything in the kit: Pod Packs are worth more, every material is
	# worth its own share. Taken by name from a snapshot, so the kit changing
	# underneath is not a problem.
	var held := _player_materials()
	for material in held.keys():
		var mat_name := str(material)
		var count := int(held[material])
		if count <= 0:
			continue
		var each := pod_pack_parts if mat_name == POD_PACK else resource_parts
		if bool(player.call("take_material", mat_name, count)):
			gained += count * each
	if gained <= 0:
		return
	add_parts(gained)
	var day := get_tree().get_first_node_in_group("day_manager")
	if day != null and day.has_method("_show_banner"):
		day.call("_show_banner", Lang.t("POD LOADED   —   +%d parts") % gained,
			Color(0.62, 0.86, 1.0))


func add_parts(count: int) -> void:
	if done or count <= 0:
		return
	progress = mini(parts_needed, progress + count)
	for i in _parts.size():
		_parts[i].material_override = _solid if progress >= _stages[i] else _holo
	_update_label()
	if progress >= parts_needed:
		_finish()


func display_prompt() -> String:
	# A finished pod says nothing here: the last choice has its own prompt.
	if _launching or done:
		return ""
	var gain := _load_gain()
	if gain <= 0:
		return ""
	return Lang.t("[E]  Load into the pod: %s   (+%d)      %s") % [_load_summary(), gain, Lang.t(room)]


## What the kit would put into the pod right now, in pod parts.
func _load_gain() -> int:
	var gain := int(_player_parts())
	var held := _player_materials()
	for material in held:
		var count := int(held[material])
		if count <= 0:
			continue
		gain += count * (pod_pack_parts if str(material) == POD_PACK else resource_parts)
	return gain


## What the kit holds that the pod would take, worded for the prompt.
func _load_summary() -> String:
	var bits: Array[String] = []
	var parts := int(_player_parts())
	if parts > 0:
		bits.append(Lang.t("%d pod parts") % parts)
	var packs := _player_count(POD_PACK)
	if packs > 0:
		bits.append("%d x %s" % [packs, Lang.t(POD_PACK)])
	var names: Array[String] = []
	var held := _player_materials()
	for material in held:
		if str(material) != POD_PACK and int(held[material]) > 0:
			names.append(str(material))
	names.sort()
	for material in names:
		bits.append("%d x %s" % [_player_count(material), Lang.t(material)])
	return ", ".join(PackedStringArray(bits))


func _player_materials() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return {}
	var held: Variant = player.get("materials")
	if held is Dictionary:
		return held
	return {}


func _player_count(material: String) -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.call("material_count", material))


## True when a point is on the deck behind the pod: the side away from the dock
## door, out of sight of anything coming in. Only a finished pod has a back.
func is_behind(world_pos: Vector3) -> bool:
	if not done:
		return false
	var local := to_local(world_pos)
	if local.y < -0.8 or local.y > 2.5:
		return false
	return local.x >= hide_near and local.x <= hide_far \
		and local.z >= hide_z_min and local.z <= hide_z_max


func _player_pos() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return Vector3.INF
	return player.global_position


func _player_parts() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.get("parts"))


# ---------------------------------------------------------------- the pod

func _build_pod() -> void:
	_spin = Node3D.new()
	_spin.name = "Projection"
	add_child(_spin)

	# Floor pad: the projection stays on the deck even when the pod is finished.
	var pad := CylinderMesh.new()
	pad.top_radius = 2.1
	pad.bottom_radius = 2.1
	pad.height = 0.04
	pad.radial_segments = 32
	var pad_node := MeshInstance3D.new()
	pad_node.name = "PodPad"
	pad_node.mesh = pad
	pad_node.material_override = _holo
	pad_node.position = Vector3(0, 0.02, 0)
	_spin.add_child(pad_node)

	var base := CylinderMesh.new()
	base.top_radius = 1.55
	base.bottom_radius = 1.55
	base.height = 0.32
	base.radial_segments = 24
	_add_part(base, Vector3(0, 0.18, 0), 0.17)

	var lower := CylinderMesh.new()
	lower.top_radius = 1.4
	lower.bottom_radius = 1.4
	lower.height = 1.5
	lower.radial_segments = 24
	_add_part(lower, Vector3(0, 1.1, 0), 0.33)

	var upper := CylinderMesh.new()
	upper.top_radius = 1.05
	upper.bottom_radius = 1.4
	upper.height = 1.3
	upper.radial_segments = 24
	_add_part(upper, Vector3(0, 2.5, 0), 0.5)

	var nose := CylinderMesh.new()
	nose.top_radius = 0.12
	nose.bottom_radius = 1.05
	nose.height = 1.1
	nose.radial_segments = 20
	_add_part(nose, Vector3(0, 3.7, 0), 0.67)

	for i in 3:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.14, 1.1, 1.0)
		var angle := TAU * i / 3.0
		var fin_node := _add_part(fin, Vector3(cos(angle) * 1.5, 0.75, sin(angle) * 1.5), 0.83)
		fin_node.rotation.y = -angle

	var hatch := BoxMesh.new()
	hatch.size = Vector3(0.9, 1.3, 0.1)
	_add_part(hatch, Vector3(0, 1.15, 1.38), 1.0)

	var window := SphereMesh.new()
	window.radius = 0.34
	window.height = 0.68
	_add_part(window, Vector3(0, 2.75, 1.1), 1.0)

	_glow = OmniLight3D.new()
	_glow.name = "PodGlow"
	_glow.light_color = Color(0.35, 0.7, 1.0)
	_glow.light_energy = 0.12
	_glow.omni_range = 7.0
	_glow.position = Vector3(0, 2.0, 0)
	add_child(_glow)


func _add_part(mesh: Mesh, local_position: Vector3, share: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "PodPart_%d" % _parts.size()
	node.mesh = mesh
	node.material_override = _holo
	node.position = local_position
	_spin.add_child(node)
	_parts.append(node)
	# `share` is where this section turns solid within the whole build, so the
	# pod keeps filling in evenly whatever `parts_needed` is set to.
	_stages.append(clampi(roundi(parts_needed * share), 1, parts_needed))
	return node


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "PodLabel"
	_label.text = Lang.t("ESCAPE POD   0 / %d") % parts_needed
	_label.font_size = 64
	_label.pixel_size = 0.005
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.outline_size = 12
	_label.modulate = Color(0.55, 0.8, 1.0)
	_label.position = Vector3(0, 5.0, 0)
	add_child(_label)


func _finish() -> void:
	done = true
	# The finished pod locks to its home facing: settle the projection to the
	# nearest full turn so the hatch and the hiding pocket end where they were
	# built, square to the dock.
	var home := roundf(_spin.rotation.y / TAU) * TAU
	var settle := create_tween()
	settle.tween_property(_spin, "rotation:y", home, 0.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_glow.light_color = Color(0.45, 1.0, 0.55)
	_glow.light_energy = 0.14
	_label.text = Lang.t("ESCAPE POD   READY")
	_label.modulate = Color(0.55, 1.0, 0.65)

	# The finished pod is solid: the crew can no longer walk through it.
	var body := StaticBody3D.new()
	body.name = "PodBody"
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 1.45
	cylinder.height = 4.3
	shape.shape = cylinder
	shape.position = Vector3(0, 2.15, 0)
	body.add_child(shape)
	add_child(body)


func _update_label() -> void:
	_label.text = Lang.t("ESCAPE POD   %d / %d") % [progress, parts_needed]


## The thing is aboard. The pod shudders, its light turns red, and it climbs
## off the deck with the thing inside.
func launch_away() -> void:
	if _launching:
		return
	_launching = true
	set_process(false)
	_label.text = Lang.t("ESCAPE POD   LAUNCH")
	_label.modulate = Color(1.0, 0.55, 0.42)
	_glow.light_color = Color(1.0, 0.32, 0.22)
	_glow.light_energy = 2.6
	var home := position
	var tw := create_tween()
	var steps := 8
	for i in steps:
		var shake := Vector3(randf_range(-0.07, 0.07), randf_range(-0.02, 0.05), randf_range(-0.07, 0.07))
		tw.tween_property(self, "position", home + shake, launch_shake / float(steps))
	tw.tween_property(self, "position", home + Vector3(0.0, 42.0, 0.0), launch_fly_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


# ------------------------------------------------------------- materials

func _make_holo() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.35, 0.7, 1.0, 0.2)
	m.emission_enabled = true
	m.emission = Color(0.3, 0.65, 1.0)
	m.emission_energy_multiplier = 1.6
	return m


func _make_solid() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.48, 0.43, 0.34)
	m.metallic = 0.45
	m.roughness = 0.5
	return m
