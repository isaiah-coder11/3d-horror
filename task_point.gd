extends Node3D
## A work order bolted to a hunk of wreckage: a scrap panel with one big button
## and a feed port, dropped on a small pile of debris. Walk up to it and press E.
##
## The housing, its paint and its ID plate are cut to match the room the job is
## in — a nav shoulder in the cockpit, a grow rack in the bio plant, a striped
## cargo clamp in the dock, a coolant valve in the reactor — so a station reads
## as part of its room rather than the same prop dropped four times.
##
## Pressing E first feeds the materials in: the port flap swings open, the parts
## go in one after another, the flap shuts and the button is pressed. The job
## only counts as done when that finishes.

const HAZARD: Shader = preload("res://hazard_stripes.gdshader")

@export var task_title := "Task"
@export var room := "ROOM"
@export var prompt := "Do the job"
@export var interact_radius := 2.8
@export var reward_parts := 3   # escape-pod parts handed over when the job is done (four jobs = 12 a shift, plus one Pod Pack)
@export var resource_name := "Hull Plate"   # material the job spends (from the lockers)
@export var cost_amount := 3   # units of that material the job needs before it can be done
@export var tool_reward := ""   # tool the job leaves in your hands (blank = none)
@export var face_yaw := 0.0     # turn the pile so the button faces into the room

var done := false

## What each room's station looks like: the paint and glow it carries, which
## housing it gets, and the line stamped under the room name on its plate.
## The keys are the room names the HUD and the door signs use.
const STYLES := {
	"COCKPIT": {"accent": Color(0.45, 0.72, 1.0), "mount": "console", "plate": "NAV STATION"},
	"BIO PLANT": {"accent": Color(0.62, 1.0, 0.35), "mount": "planter", "plate": "GROW RACK"},
	"DOCK": {"accent": Color(1.0, 0.72, 0.2), "mount": "cargo", "plate": "CARGO CLAMP"},
	"REACTOR": {"accent": Color(1.0, 0.45, 0.16), "mount": "valve", "plate": "COOLANT LOOP"},
}
const FALLBACK := {"accent": Color(1.0, 0.6, 0.18), "mount": "plain", "plate": "WORK ORDER"}

const DONE_GREEN := Color(0.35, 1.0, 0.5)
const SLOT_OPEN := -1.25   # how far the feed-port flap swings out

var _pile: Node3D
var _panel: Node3D
var _button: MeshInstance3D
var _button_z := 0.0
var _led: MeshInstance3D
var _light: OmniLight3D
var _flap_pivot: Node3D
var _port: Node3D
var _mat_button: StandardMaterial3D
var _mat_led: StandardMaterial3D
var _mat_part: StandardMaterial3D
var _room_label: Label3D
var _marker: Label3D
var _shown_have := -1
var _accent := Color(1.0, 0.6, 0.18)
var _t := 0.0
var _feeding := false
var _feed_id := 0


func _ready() -> void:
	add_to_group("task")
	add_to_group("interactable")

	var style := _style()
	_accent = style["accent"]
	_mat_part = _metal(Color(0.58, 0.54, 0.46), 0.75, 0.38)

	_pile = Node3D.new()
	_pile.name = "Pile"
	_pile.rotation.y = face_yaw
	add_child(_pile)

	_build_debris()
	_build_panel(style)
	_build_mount(String(style["mount"]))
	_build_id_plate(style)
	_build_marker()
	Lang.changed.connect(_refresh_labels)

	_light = OmniLight3D.new()
	_light.name = "ButtonLight"
	_light.light_color = _accent
	_light.light_energy = 0.09
	_light.omni_range = 3.2
	_light.position = Vector3(0, 0.8, 0.4)
	_pile.add_child(_light)

	_t = randf() * TAU


func _process(delta: float) -> void:
	if done:
		return
	# The marker counts what the suit is carrying, so the line "you have N"
	# keeps up as materials are pulled from the lockers.
	if _have() != _shown_have:
		_refresh_labels()
	# Slow, gentle breathing rather than a fast blink.
	_t += delta
	var pulse := sin(_t * 2.0) * 0.35
	_mat_button.emission_energy_multiplier = 1.7 + pulse
	_mat_led.emission_energy_multiplier = 1.5 + pulse * 1.4


func _style() -> Dictionary:
	var key := room.strip_edges().to_upper()
	if STYLES.has(key):
		return STYLES[key]
	return FALLBACK


# ------------------------------------------------------------------- build

## A small heap of torn hull plate the panel is resting on. The arrangement is
## seeded from the node position, so every room's pile is laid out differently.
func _build_debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(global_position.x) * 173.0 + abs(global_position.z) * 613.0) + 11

	var steel := _steel_material()
	var sizes := [
		Vector3(0.92, 0.14, 0.62),
		Vector3(0.70, 0.12, 0.84),
		Vector3(0.58, 0.10, 0.54),
		Vector3(0.84, 0.08, 0.42),
		Vector3(0.50, 0.09, 0.68),
	]

	var height := 0.05
	for i in sizes.size():
		var chunk := MeshInstance3D.new()
		chunk.name = "Debris_%d" % i
		var mesh := BoxMesh.new()
		var base: Vector3 = sizes[i]
		mesh.size = Vector3(base.x * rng.randf_range(0.85, 1.2),
			base.y, base.z * rng.randf_range(0.85, 1.2))
		mesh.material = steel
		chunk.mesh = mesh
		chunk.position = Vector3(rng.randf_range(-0.28, 0.28), height,
			rng.randf_range(-0.30, 0.10))
		chunk.rotation = Vector3(rng.randf_range(-0.1, 0.1),
			rng.randf_range(-PI, PI), rng.randf_range(-0.1, 0.1))
		_pile.add_child(chunk)
		height += base.y * 0.55


func _build_panel(style: Dictionary) -> void:
	_panel = Node3D.new()
	_panel.name = "WorkPanel"
	_panel.position = Vector3(0, 0.40, 0.02)
	_panel.rotation = Vector3(-0.34, 0, 0)   # leaning back on the heap
	_pile.add_child(_panel)

	var metal := _steel_material()
	var body := MeshInstance3D.new()
	body.name = "Panel"
	var plate := BoxMesh.new()
	plate.size = Vector3(0.56, 0.70, 0.06)
	plate.material = metal
	body.mesh = plate
	body.position = Vector3(0, 0.33, 0)
	_panel.add_child(body)

	# collar + the one big button, both standing proud of the panel face
	var collar := MeshInstance3D.new()
	collar.name = "ButtonCollar"
	var ring := CylinderMesh.new()
	ring.top_radius = 0.105
	ring.bottom_radius = 0.105
	ring.height = 0.03
	ring.material = metal
	collar.mesh = ring
	collar.rotation = Vector3(PI * 0.5, 0, 0)
	collar.position = Vector3(0, 0.42, 0.045)
	_panel.add_child(collar)

	_mat_button = _glow_material(style["accent"], 1.7)
	_button = MeshInstance3D.new()
	_button.name = "Button"
	var cap := CylinderMesh.new()
	cap.top_radius = 0.075
	cap.bottom_radius = 0.075
	cap.height = 0.05
	cap.material = _mat_button
	_button.mesh = cap
	_button.rotation = Vector3(PI * 0.5, 0, 0)
	_button.position = Vector3(0, 0.42, 0.075)
	_button_z = _button.position.z
	_panel.add_child(_button)

	_build_feed_port(metal)

	_mat_led = _glow_material(style["accent"], 1.5)
	_led = MeshInstance3D.new()
	_led.name = "StatusLED"
	var led := BoxMesh.new()
	led.size = Vector3(0.18, 0.03, 0.02)
	led.material = _mat_led
	_led.mesh = led
	_led.position = Vector3(0, 0.585, 0.035)
	_panel.add_child(_led)

	# two rails, so it reads as a hatch control rather than a floating cube
	for i in 2:
		var rail := MeshInstance3D.new()
		rail.name = "Rail_%d" % i
		var bar := BoxMesh.new()
		bar.size = Vector3(0.60, 0.04, 0.08)
		bar.material = metal
		rail.mesh = bar
		rail.position = Vector3(0, 0.045 + i * 0.60, 0.03)
		_panel.add_child(rail)


## The slot the materials go into: a recessed mouth with a flap hanging over it,
## hinged along its top edge so it swings out and down when the port opens.
func _build_feed_port(metal: StandardMaterial3D) -> void:
	var frame := MeshInstance3D.new()
	frame.name = "PortFrame"
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(0.22, 0.15, 0.035)
	frame_mesh.material = metal
	frame.mesh = frame_mesh
	frame.position = Vector3(0, 0.155, 0.042)
	_panel.add_child(frame)

	var mouth := MeshInstance3D.new()
	mouth.name = "PortMouth"
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(0.14, 0.09, 0.02)
	mouth_mesh.material = _metal(Color(0.02, 0.022, 0.028), 0.1, 0.9)
	mouth.mesh = mouth_mesh
	mouth.position = Vector3(0, 0.155, 0.052)
	_panel.add_child(mouth)

	_flap_pivot = Node3D.new()
	_flap_pivot.name = "FlapPivot"
	_flap_pivot.position = Vector3(0, 0.196, 0.048)
	_panel.add_child(_flap_pivot)

	var flap := MeshInstance3D.new()
	flap.name = "PortFlap"
	var flap_mesh := BoxMesh.new()
	flap_mesh.size = Vector3(0.16, 0.085, 0.012)
	flap_mesh.material = metal
	flap.mesh = flap_mesh
	flap.position = Vector3(0, -0.043, 0.012)
	_flap_pivot.add_child(flap)

	# where the parts vanish; children of the panel, so this is panel space
	_port = Node3D.new()
	_port.name = "FeedTarget"
	_port.position = Vector3(0, 0.152, 0.058)
	_panel.add_child(_port)


## The housing behind the panel, one shape per room.
func _build_mount(kind: String) -> void:
	var metal := _steel_material()
	var dark := _metal(Color(0.10, 0.11, 0.13), 0.6, 0.55)
	var accent := _glow_material(_accent, 1.0)

	match kind:
		"console":
			# Navigation shoulder: a small screen on a post beside the panel, so
			# the station reads as a console rather than a bare button box.
			var post := _box(Vector3(0.09, 0.42, 0.09), metal)
			post.name = "MountPost"
			post.position = Vector3(-0.42, 0.24, -0.06)
			var screen := _box(Vector3(0.32, 0.24, 0.02), accent)
			screen.name = "MountScreen"
			screen.position = Vector3(-0.42, 0.56, -0.05)
			screen.rotation = Vector3(-0.15, 0.45, 0)
			var bezel := _box(Vector3(0.36, 0.28, 0.04), dark)
			bezel.name = "MountBezel"
			bezel.position = Vector3(-0.42, 0.56, -0.075)
			bezel.rotation = Vector3(-0.15, 0.45, 0)
		"planter":
			# A grow rack: a tray of soil beside the panel with seedlings in it,
			# and a drip pipe running up the side.
			var tray := _box(Vector3(0.52, 0.15, 0.30), metal)
			tray.name = "MountTray"
			tray.position = Vector3(0.06, 0.10, -0.18)
			var soil := _box(Vector3(0.44, 0.06, 0.23), _metal(Color(0.12, 0.09, 0.07), 0.0, 0.95))
			soil.name = "MountSoil"
			soil.position = Vector3(0.06, 0.17, -0.18)
			for i in 4:
				var sprout := _box(Vector3(0.02, 0.17 + 0.04 * float(i % 2), 0.02), accent)
				sprout.name = "MountSprout_%d" % i
				sprout.position = Vector3(-0.10 + 0.11 * float(i), 0.27, -0.18 + 0.05 * float(i % 2))
				sprout.rotation = Vector3(0.16 * float(i % 3) - 0.16, 0.4 * float(i), 0.12)
			var drip := _cyl(0.022, 0.72, metal)
			drip.name = "MountDrip"
			drip.position = Vector3(0.36, 0.42, -0.16)
		"cargo":
			# A striped cargo clamp block and its locking bar.
			var crate := _box(Vector3(0.34, 0.34, 0.30), _hazard_material())
			crate.name = "MountCrate"
			crate.position = Vector3(-0.40, 0.17, -0.20)
			var bar := _box(Vector3(0.07, 0.46, 0.34), dark)
			bar.name = "MountClamp"
			bar.position = Vector3(-0.13, 0.23, -0.20)
			var hook := _box(Vector3(0.24, 0.06, 0.10), metal)
			hook.name = "MountHook"
			hook.position = Vector3(-0.13, 0.47, -0.20)
		"valve":
			# A coolant standpipe with its hand wheel, off the panel's right edge.
			var pipe := _cyl(0.045, 1.05, metal)
			pipe.name = "MountPipe"
			pipe.position = Vector3(0.42, 0.50, -0.20)
			var stem := _cyl(0.018, 0.14, dark)
			stem.name = "MountStem"
			stem.position = Vector3(0.42, 0.68, -0.20)
			stem.rotation = Vector3(PI * 0.5, 0, 0)
			var wheel := _torus(0.10, 0.14, dark)
			wheel.name = "MountWheel"
			wheel.position = Vector3(0.42, 0.68, -0.14)
			wheel.rotation = Vector3(PI * 0.5, 0, 0)
			for i in 3:
				var spoke := _box(Vector3(0.24, 0.02, 0.02), dark)
				spoke.name = "MountSpoke_%d" % i
				spoke.position = Vector3(0.42, 0.68, -0.14)
				spoke.rotation = Vector3(0, 0, PI * float(i) / 3.0)
		_:
			for i in 2:
				var rail := _box(Vector3(0.62, 0.05, 0.10), metal)
				rail.name = "MountRail_%d" % i
				rail.position = Vector3(0, 0.20 + float(i) * 0.34, -0.14)


## A plate over the panel carrying the room's name, so the station is labelled
## with where it stands rather than only in the HUD prompt.
func _build_id_plate(style: Dictionary) -> void:
	# It hangs off the panel's top edge, so it leans with the panel and cannot
	# cover the button, the feed port or the status strip.
	var plate := _panel_box(Vector3(0.44, 0.16, 0.02), _metal(Color(0.09, 0.10, 0.12), 0.5, 0.6))
	plate.name = "RoomPlate"
	plate.position = Vector3(0, 0.765, 0.005)

	_room_label = Label3D.new()
	_room_label.name = "RoomLabel"
	_room_label.font_size = 40
	_room_label.pixel_size = 0.0012
	_room_label.modulate = _accent
	_room_label.outline_size = 10
	_room_label.outline_modulate = Color(0, 0, 0, 0.85)
	_room_label.position = Vector3(0, 0.765, 0.018)
	_panel.add_child(_room_label)
	_refresh_labels()


## A name that floats over the station, big enough to read across the room and
## in the dark, so the job on the HUD is found by sight. It always faces the
## suit, says which room this is, and turns green when the job is done.
func _build_marker() -> void:
	_marker = Label3D.new()
	_marker.name = "StationMarker"
	_marker.font_size = 72
	_marker.pixel_size = 0.0024
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.outline_size = 18
	_marker.outline_modulate = Color(0, 0, 0, 0.9)
	_marker.position = Vector3(0, 1.78, 0)
	add_child(_marker)
	_refresh_labels()


## Rewrites both station labels in the current language and state. The marker
## over the station names the room, the job, and the material the job takes, so
## the suit knows what to bring just by reading the station from the doorway.
func _refresh_labels() -> void:
	if _room_label != null:
		_room_label.text = "%s\n%s" % [Lang.t(room), Lang.t(String(_style()["plate"]))]
	if _marker != null:
		if done:
			_marker.text = "%s  —  %s" % [Lang.t(room), Lang.t("DONE")]
		else:
			_shown_have = _have()
			var need := Lang.t("NEEDS  %d x %s  (you have %d)") % [cost_amount, Lang.t(resource_name), _shown_have]
			_marker.text = "%s  —  %s\n%s\n%s" % [Lang.t("GO TO %s") % Lang.t(room), Lang.t(String(_style()["plate"])), Lang.t(task_title), need]
		_marker.modulate = DONE_GREEN if done else _accent


# ------------------------------------------------------------------ tasks

func is_done() -> bool:
	return done


func can_interact() -> bool:
	return not done and not _feeding and _have() >= cost_amount


func display_prompt() -> String:
	if done or _feeding:
		return ""
	var have := _have()
	if have < cost_amount:
		return Lang.t("%s   —   needs %d x %s  (you have %d)      %s") % [Lang.t(prompt), cost_amount, Lang.t(resource_name), have, Lang.t(room)]
	return Lang.t("[E]  %s   (+%d pod parts)      %s") % [Lang.t(prompt), reward_parts, Lang.t(room)]


func interact() -> void:
	if not can_interact():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if not bool(player.call("take_material", resource_name, cost_amount)):
		return
	_feeding = true
	_feed_id += 1
	_feed(player, _feed_id)


## The hand-over itself: open the port, drop the parts in one at a time, shut it
## and press the button. The reward lands at the end, so the job does not count
## as done while the parts are still in the air.
func _feed(player: Node, ticket: int) -> void:
	_swing_flap(true)
	var count := clampi(cost_amount, 2, 5)
	for i in count:
		if ticket != _feed_id or not is_inside_tree():
			return
		_insert_part(i)
		await get_tree().create_timer(0.11).timeout
	await get_tree().create_timer(0.14).timeout
	if ticket != _feed_id or not is_inside_tree():
		return

	_swing_flap(false)
	_press_button()
	await get_tree().create_timer(0.28).timeout
	if ticket != _feed_id or not is_inside_tree():
		return

	_feeding = false
	complete()
	if not is_instance_valid(player):
		return
	if reward_parts > 0:
		player.set("parts", int(player.get("parts")) + reward_parts)
	if not tool_reward.is_empty():
		player.call("add_tool", tool_reward)


func _insert_part(index: int) -> void:
	if _panel == null:
		return
	var part := MeshInstance3D.new()
	part.name = "Feed_%d" % index
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.075, 0.05, 0.075)
	mesh.material = _mat_part
	part.mesh = mesh
	part.position = _port.position + Vector3(randf_range(-0.06, 0.06), 0.16, 0.13)
	part.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	_panel.add_child(part)

	var tween := part.create_tween()
	tween.set_parallel(true)
	tween.tween_property(part, "position", _port.position, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(part, "rotation", Vector3.ZERO, 0.24)
	tween.tween_property(part, "scale", Vector3(0.25, 0.25, 0.25), 0.24)
	tween.chain().tween_callback(part.queue_free)


func _swing_flap(open: bool) -> void:
	if _flap_pivot == null:
		return
	var target := SLOT_OPEN if open else 0.0
	var tween := create_tween()
	tween.tween_property(_flap_pivot, "rotation:x", target, 0.16)


func _press_button() -> void:
	if _button == null:
		return
	var tween := create_tween()
	tween.tween_property(_button, "position:z", _button_z - 0.022, 0.07)
	tween.tween_property(_button, "position:z", _button_z, 0.14)


func _have() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.call("material_count", resource_name))


func complete() -> void:
	if done:
		return
	done = true
	_mat_button.albedo_color = Color(0.55, 0.95, 0.65)
	_mat_button.emission = DONE_GREEN
	_mat_button.emission_energy_multiplier = 0.9
	_mat_led.emission = DONE_GREEN
	_mat_led.emission_energy_multiplier = 1.0
	_light.light_color = DONE_GREEN
	_light.light_energy = 0.045
	_refresh_labels()


func reset_task() -> void:
	var was_feeding := _feeding
	_feed_id += 1
	_feeding = false
	done = false
	# The night can fall while the parts are still in the air. The job reopens
	# tomorrow, so hand the materials back instead of charging for a shift that
	# never finished the job.
	if was_feeding:
		_refund()
	if _mat_button != null:
		_mat_button.albedo_color = _accent.lightened(0.35)
		_mat_button.emission = _accent
		_mat_button.emission_energy_multiplier = 1.7
	if _mat_led != null:
		_mat_led.emission = _accent
		_mat_led.emission_energy_multiplier = 1.5
	if _light != null:
		_light.light_color = _accent
		_light.light_energy = 0.09
	if _flap_pivot != null:
		_flap_pivot.rotation.x = 0.0
	if _button != null:
		_button.position.z = _button_z
	if _panel != null:
		for child in _panel.get_children():
			if String(child.name).begins_with("Feed_"):
				child.queue_free()
	_refresh_labels()


## Give back what the interrupted hand-over took.
func _refund() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	player.call("add_material", resource_name, cost_amount)


# ---------------------------------------------------------------- materials

func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	_pile.add_child(mi)
	return mi


func _panel_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	_panel.add_child(mi)
	return mi


func _cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.material = mat
	mi.mesh = mesh
	_pile.add_child(mi)
	return mi


func _torus(inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 24
	mesh.ring_segments = 6
	mesh.material = mat
	mi.mesh = mesh
	_pile.add_child(mi)
	return mi


func _steel_material() -> StandardMaterial3D:
	return _metal(Color(0.19, 0.20, 0.23), 0.55, 0.85)


func _metal(tint: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = rough
	return mat


func _glow_material(albedo: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo.lightened(0.35)
	mat.emission_enabled = true
	mat.emission = albedo
	mat.emission_energy_multiplier = energy
	return mat


func _hazard_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HAZARD
	return mat
