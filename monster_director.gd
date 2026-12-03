extends Node
## Monster director — the thing in the vents.
##
## Hull integrity is the control tier, exactly like the original:
##   above 80   it only watches through the vents (the vents already do this).
##   50 to 80   it watches from a vent across the room, and red answers it.
##   20 to 50   it leans out of a vent. Come close and it lashes out: -10 hull.
##   20 and lower  it leaves the vents and walks the ship. Contact ends the run.
##
## Those thresholds are the baseline for night one. From the second night on the
## ship carries `escalation_per_night` extra points of pressure per night, and
## the tier is picked against the hull minus that pressure: a spotless hull still
## reads lower every shift, so it peeks by mid-run and walks the decks by night
## eight. Pressure only chooses the tier; defeat still comes from the real hull.
##
## The walk is AStar3D over hand-placed points through the seven rooms, so it
## never needs a baked navmesh in these thin corridors.
##
## The run ends in one of two ways: the escape pod seals (win), or the thing
## gets hold of the suit and the struggle is lost (defeat). Both freeze the
## suit, halt the shift clock and show a card until R is pressed.

const MONSTER := preload("res://monster_creature.tscn")

@export_group("Tiers")
@export var hunt_integrity := 20
@export var peek_integrity := 50
@export var eye_integrity := 80

@export_group("Beats")
@export var eye_beat_min := 18.0
@export var eye_beat_max := 32.0
@export var peek_beat_min := 30.0
@export var peek_beat_max := 55.0
@export var peek_time := 7.0
@export var gaze_despawn := 0.7
@export var lash_radius := 3.4
@export var lash_damage := 10

@export_group("The hunt")
@export var hunt_timeout := 75.0
@export var hunt_speed := 4.6   # faster than a walk, slower than a sprint
@export var contact_radius := 1.35
@export var grab_time := 3.6
@export var grab_drain := 10
@export var mash_presses := 9

@export_group("Aftermath")
@export var grace_after_hunt := 34.0
@export var grace_after_peek := 24.0

@export_group("Night escalation")
@export var escalation_per_night := 12.0   # hull points of pressure added each night
@export var escalation_cap := 90.0         # pressure stops climbing here
@export var beat_shorten_per_night := 0.04 # beats get this much shorter per night
@export var beat_shorten_cap := 0.45       # ...but never shorter than this
@export var hunt_speed_gain := 0.06        # the walk speeds up this much per night
@export var hunt_speed_gain_cap := 0.6     # ...and stops here, still under a sprint

## The room graph. Hand-placed on the deck (y = 0), joined through the doorways.
const WAYPOINTS := {
	"spine_mid": Vector3(0, 0, 2),
	"spine_n": Vector3(0, 0, -10),
	"spine_s": Vector3(0, 0, 14),
	"cockpit_door": Vector3(0, 0, -20.4),
	"cockpit": Vector3(0, 0, -22.8),
	"reactor_door": Vector3(0, 0, 19.6),
	"reactor_s": Vector3(0, 0, 22.5),
	"reactor_w": Vector3(-6.5, 0, 28),   # around the open reactor pit
	"reactor_n": Vector3(0, 0, 33.5),
	"bio_hall": Vector3(-9, 0, 2),
	"bio_door": Vector3(-14, 0, 2),
	"bio": Vector3(-21, 0, 2),
	"bio_back": Vector3(-25, 0, 4),
	"dock_hall": Vector3(9, 0, 2),
	"dock_door": Vector3(14, 0, 2),
	"dock": Vector3(20, 0, 1),
	"dock_back": Vector3(26, 0, 1),
}

const LINKS := [
	["spine_mid", "spine_n"],
	["spine_n", "cockpit_door"],
	["cockpit_door", "cockpit"],
	["spine_mid", "spine_s"],
	["spine_s", "reactor_door"],
	["reactor_door", "reactor_s"],
	["reactor_s", "reactor_w"],
	["reactor_w", "reactor_n"],
	["spine_mid", "bio_hall"],
	["bio_hall", "bio_door"],
	["bio_door", "bio"],
	["bio", "bio_back"],
	["spine_mid", "dock_hall"],
	["dock_hall", "dock_door"],
	["dock_door", "dock"],
	["dock", "dock_back"],
]

const GAZE_COS := 0.86   # about a 30 degree cone

var _astar := AStar3D.new()
var _ids: Dictionary = {}

var _state := "idle"     # idle | eyes | peek | hunt | grapple | over
var _tier := 0
var _presence := false
var _grace := 12.0
var _timer := 0.0
var _hunt_time := 0.0

var _monster: Node3D
var _path := PackedVector3Array()
var _path_i := 0
var _repath := 0.0

var _mashed := 0
var _grab_left := 0.0
var _gaze := 0.0

var _player_node: CharacterBody3D
var _day_node: Node
var _env: Environment

var _overlay: CanvasLayer
var _fade: ColorRect
var _card_col: VBoxContainer
var _title: Label
var _sub: Label
var _hint: Label

var _prompt_layer: CanvasLayer
var _prompt: Label
var _bar: ProgressBar


func _ready() -> void:
	_build_graph()
	_build_overlay()
	_build_prompt()
	_cache_env()


func _process(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	if _state == "over":
		return

	if _pod_done():
		_finish_run()
		return

	_tier = _tier_now()
	if _integrity() <= 0:
		_defeat()
		return

	match _state:
		"idle":
			_grace -= delta
			if _grace <= 0.0:
				_pick_beat()
		"eyes":
			_timer -= delta
			if _timer <= 0.0:
				_retreat(_beat(eye_beat_min, eye_beat_max))
		"peek":
			_run_peek(delta)
		"hunt":
			_run_hunt(delta)
		"grapple":
			_run_grapple(delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return

	if _state == "over":
		if key.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		return

	if _state == "grapple" and key.physical_keycode == KEY_E:
		_mashed += 1
		get_viewport().set_input_as_handled()


## Read by the emergency strobes: red on this ship means "it is here", never
## "alarm". Nothing is red while the thing is back in the walls.
func red_alert() -> bool:
	return _presence


# ---------------------------------------------------------------- the tiers

func _tier_now() -> int:
	# The night's pressure is spent against the hull, so a clean run still gets
	# stalked harder as the ship is kept whole and the pod fills up.
	var hull := float(_integrity()) - _pressure()
	if hull <= float(hunt_integrity):
		return 3
	if hull <= float(peek_integrity):
		return 2
	if hull <= float(eye_integrity):
		return 1
	return 0


func _night() -> int:
	var day := _day()
	if day == null:
		return 1
	return maxi(1, int(day.get("day")))


func _pressure() -> float:
	return minf(escalation_cap, escalation_per_night * float(_night() - 1))


## A beat gap, shortened a little each night so the thing keeps coming back.
func _beat(gap_min: float, gap_max: float) -> float:
	var scale := 1.0 - minf(beat_shorten_cap, beat_shorten_per_night * float(_night() - 1))
	return randf_range(gap_min * scale, gap_max * scale)


func _hunt_speed_now() -> float:
	return hunt_speed + minf(hunt_speed_gain_cap, hunt_speed_gain * float(_night() - 1))


func _pick_beat() -> void:
	match _tier_now():
		3:
			_start_hunt()
		2:
			_start_peek()
		1:
			_start_eyes()
		_:
			_grace = _beat(eye_beat_min, eye_beat_max)


## Just the eyes: a vent somewhere across the room opens its eyes and the red
## comes up with them. The body never leaves the wall.
func _start_eyes() -> void:
	var vent := _pick_vent(7.0, 22.0)
	if vent == null:
		_grace = _beat(eye_beat_min, eye_beat_max)
		return
	if vent.has_method("force_eyes"):
		vent.call("force_eyes", 3.2)
	_set_presence(true)
	_state = "eyes"
	_timer = 3.2


## It leans out of a vent and stares. Looking back drives it in; walking up to
## it is a mistake.
func _start_peek() -> void:
	var vent := _pick_vent(7.0, 18.0)
	if vent == null:
		_start_eyes()
		return
	_spawn_at(_vent_mouth(vent))
	_face_player()
	_state = "peek"
	_timer = peek_time
	_gaze = 0.0
	_set_presence(true)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.25)


func _run_peek(delta: float) -> void:
	var player := _player()
	if not is_instance_valid(_monster):
		_retreat(_beat(peek_beat_min, peek_beat_max))
		return

	_face_player()

	# Stare at it and it slips back into the wall.
	if _is_gazed(_monster.global_position + Vector3(0, 1.9, 0)):
		_gaze += delta
		if _gaze >= gaze_despawn:
			_retreat(_beat(peek_beat_min, peek_beat_max))
			return
	else:
		_gaze = 0.0

	# Step into reach and it lashes out once, then it is gone.
	if player.global_position.distance_to(_monster.global_position) <= lash_radius:
		_lash()
		return

	_timer -= delta
	if _timer <= 0.0:
		_retreat(_beat(peek_beat_min, peek_beat_max))


func _lash() -> void:
	var day := _day()
	if day and day.has_method("damage"):
		day.call("damage", lash_damage)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.9)
	_retreat(_beat(peek_beat_min, peek_beat_max))


## It leaves the vents and comes for the suit, down the room graph.
func _start_hunt() -> void:
	if is_instance_valid(_monster):
		return

	var vent := _pick_vent(12.0, 45.0)
	var spawn := WAYPOINTS["spine_mid"] as Vector3
	if vent != null:
		spawn = _vent_mouth(vent)

	_spawn_at(spawn)
	_hunt_time = hunt_timeout
	_path = PackedVector3Array()
	_repath = 0.0
	_state = "hunt"
	_set_presence(true)


func _run_hunt(delta: float) -> void:
	if not is_instance_valid(_monster):
		_retreat(_beat(grace_after_peek, grace_after_hunt))
		return

	var player := _player()

	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.6
		var from := _nearest_node(_monster.global_position)
		var to := _nearest_node(player.global_position)
		_path = _astar.get_point_path(int(_ids[from]), int(_ids[to]))
		_path_i = 0

	_move_along(delta)

	if _monster.global_position.distance_to(player.global_position) <= contact_radius:
		_start_grapple()
		return

	_hunt_time -= delta
	if _hunt_time <= 0.0:
		_retreat(_beat(grace_after_peek, grace_after_hunt))


func _move_along(delta: float) -> void:
	if _path.size() == 0:
		return

	var step := _hunt_speed_now() * delta
	var target: Vector3 = _path[_path_i]
	var to := target - _monster.global_position
	to.y = 0.0

	while to.length() <= step and _path_i < _path.size() - 1:
		_path_i += 1
		step -= to.length()
		target = _path[_path_i]
		to = target - _monster.global_position
		to.y = 0.0

	if to.length() > 0.001:
		_monster.global_position += to.normalized() * minf(step, to.length())
		if to.length() > 0.05:
			_monster.look_at(Vector3(target.x, 0.0, target.z), Vector3.UP)


# ------------------------------------------------------------------- grab

func _start_grapple() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return

	_state = "grapple"
	_mashed = 0
	_grab_left = grab_time

	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	_monster.global_position = player.global_position + forward * 1.15
	_monster.global_position.y = 0.0
	if _monster.has_method("flare"):
		_monster.call("flare")
	_face_player()

	player.frozen = true
	if player.has_method("force_look_at"):
		player.call("force_look_at", _monster.global_position + Vector3(0, 2.4, 0))

	var day := _day()
	if day and day.has_method("halt"):
		day.call("halt")

	_set_presence(true)
	_show_prompt()


func _run_grapple(delta: float) -> void:
	_grab_left -= delta
	_bar.value = clampf(float(_mashed) / float(maxi(1, mash_presses)) * 100.0, 0.0, 100.0)

	if _mashed >= mash_presses:
		_escape()
		return
	if _grab_left <= 0.0:
		_defeat()


func _escape() -> void:
	_hide_prompt()

	var player := _player()
	if player != null:
		player.frozen = false
	var day := _day()
	if day:
		if day.has_method("damage"):
			day.call("damage", grab_drain)
		if day.has_method("resume"):
			day.call("resume")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.75)

	_retreat(_beat(grace_after_peek, grace_after_hunt))


# ----------------------------------------------------------- win and lose

func _finish_run() -> void:
	if _state == "over":
		return
	_state = "over"
	_hide_prompt()
	_set_presence(false)

	var player := _player()
	if player != null:
		player.frozen = true
	_hold()

	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null

	# The camera pulls back and up off the sealed pod.
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		cam.set_process(false)
		var tween := create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_SINE)
		tween.tween_property(cam, "position", cam.position + Vector3(0, 0.5, 0.85), 2.6)
		tween.tween_property(cam, "rotation", cam.rotation + Vector3(-0.14, 0, 0), 2.6)

	_card("ESCAPE POD SEALED", _run_line(), "[R]  RUN IT AGAIN")


func _defeat() -> void:
	if _state == "over":
		return
	_state = "over"
	_hide_prompt()
	_set_presence(false)

	var player := _player()
	if player != null:
		player.frozen = true
	_hold()

	_card("SUIT SIGNAL LOST", _run_line(), "[R]  RUN IT AGAIN")


func _hold() -> void:
	var day := _day()
	if day and day.has_method("halt"):
		day.call("halt")


func _run_line() -> String:
	var day := _day()
	var d := 1
	var integrity := 0
	var done := 0
	var total := 0
	if day != null:
		d = int(day.get("day"))
		integrity = int(day.get("integrity"))
		done = int(day.call("_completed"))
		var tasks: Variant = day.get("_tasks")
		if tasks is Array:
			total = (tasks as Array).size()
	return "DAY %d     HULL %d     %d/%d JOBS" % [d, integrity, done, total]


# ---------------------------------------------------------------- overlay

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "RunOverlay"
	_overlay.layer = 4
	_overlay.visible = false
	add_child(_overlay)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_fade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)

	_card_col = VBoxContainer.new()
	_card_col.add_theme_constant_override("separation", 12)
	_card_col.modulate = Color(1, 1, 1, 0)
	center.add_child(_card_col)

	_title = _label("", 46, Color(1, 0.86, 0.8))
	_sub = _label("", 18, Color(0.82, 0.88, 1.0))
	_hint = _label("", 14, Color(0.6, 0.65, 0.74))
	_card_col.add_child(_title)
	_card_col.add_child(_sub)
	_card_col.add_child(_hint)


func _card(title: String, sub: String, hint: String) -> void:
	_overlay.visible = true
	_title.text = title
	_sub.text = sub
	_hint.text = hint
	_card_col.modulate = Color(1, 1, 1, 0)
	_fade.color = Color(0, 0, 0, 0)

	var tween := create_tween()
	tween.tween_property(_fade, "color", Color(0, 0, 0, 0.94), 1.8)
	tween.parallel().tween_property(_card_col, "modulate:a", 1.0, 1.1).set_delay(0.9)


func _build_prompt() -> void:
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "GrabPrompt"
	_prompt_layer.layer = 4
	_prompt_layer.visible = false
	add_child(_prompt_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -190
	center.offset_bottom = -90
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_layer.add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)

	_prompt = _label("IT HAS YOU     —     MASH  [E]", 20, Color(1, 0.92, 0.84))
	col.add_child(_prompt)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(360, 12)
	_bar.max_value = 100
	_bar.value = 0
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.06, 0.85)
	bg.border_color = Color(0.45, 0.14, 0.12)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.78, 0.2, 0.16)
	fill.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("fill", fill)

	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_bar)
	col.add_child(wrap)


func _show_prompt() -> void:
	_bar.value = 0
	_prompt_layer.visible = true


func _hide_prompt() -> void:
	_prompt_layer.visible = false


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# ------------------------------------------------------------------ world

func _build_graph() -> void:
	for key in WAYPOINTS:
		var id := _astar.get_available_point_id()
		_ids[key] = id
		_astar.add_point(id, WAYPOINTS[key])
	for link in LINKS:
		_astar.connect_points(int(_ids[String(link[0])]), int(_ids[String(link[1])]))


func _nearest_node(pos: Vector3) -> String:
	var best := "spine_mid"
	var best_d := 1e12
	for key in WAYPOINTS:
		var p: Vector3 = WAYPOINTS[key]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = key
	return best


## A vent is a door: the thing steps out of the grate into the room, on the
## nearest patch of deck.
func _vent_mouth(vent: Node3D) -> Vector3:
	var key := _nearest_node(vent.global_position)
	var inward: Vector3 = (WAYPOINTS[key] as Vector3) - vent.global_position
	inward.y = 0.0
	if inward.length() < 0.01:
		inward = Vector3(0, 0, 1)
	var mouth := vent.global_position + inward.normalized() * 0.85
	mouth.y = 0.0
	return mouth


func _spawn_at(pos: Vector3) -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = MONSTER.instantiate() as Node3D
	add_child(_monster)
	_monster.global_position = Vector3(pos.x, 0.0, pos.z)


func _face_player() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if flat.distance_to(_monster.global_position) > 0.1:
		_monster.look_at(flat, Vector3.UP)


func _is_gazed(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := at - cam.global_position
	if to.length_squared() < 0.01:
		return true
	return (-cam.global_transform.basis.z).dot(to.normalized()) > GAZE_COS


func _set_presence(on: bool) -> void:
	_presence = on
	if _env != null:
		_env.fog_enabled = on


func _cache_env() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var world := parent.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world == null or world.environment == null:
		return
	_env = world.environment
	_env.fog_enabled = false
	_env.fog_light_color = Color(0.55, 0.05, 0.04)
	_env.fog_light_energy = 0.8
	_env.fog_density = 0.02
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.0


func _retreat(next_grace: float) -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_set_presence(false)
	_state = "idle"
	_grace = next_grace


# ------------------------------------------------------------------ refs

func _player() -> CharacterBody3D:
	if _player_node == null or not is_instance_valid(_player_node):
		_player_node = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _player_node


func _day() -> Node:
	if _day_node == null or not is_instance_valid(_day_node):
		_day_node = get_tree().get_first_node_in_group("day_manager")
	return _day_node


func _integrity() -> int:
	var day := _day()
	if day == null:
		return 100
	return int(day.get("integrity"))


func _pod_done() -> bool:
	var pod := get_tree().get_first_node_in_group("escape_pod")
	return pod != null and bool(pod.get("done"))


func _pick_vent(min_d: float, max_d: float) -> Node3D:
	var player := _player()
	if player == null:
		return null
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("vent"):
		var vent := node as Node3D
		if vent == null:
			continue
		var d := vent.global_position.distance_to(player.global_position)
		if d >= min_d and d <= max_d:
			found.append(vent)
	if found.is_empty():
		return null
	return found[randi() % found.size()]
