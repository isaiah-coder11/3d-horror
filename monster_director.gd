extends Node
## Monster director — the thing in the vents.
##
## Hull integrity is the control tier, exactly like the original:
##   above 80   it only watches through the vents (the vents already do this).
##   50 to 80   it watches from a vent across the room, and red answers it.
##   20 to 50   it leans out of a vent. Come close and it lashes out: -10 hull.
##   red (40 and below)  the last act: it steps out of a vent and runs the suit
##              down, faster the longer the chase lasts. Contact ends the run.
##   the amber stretch  every so often it is simply standing in a hall for a
##              moment, and then it is not.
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
## The two bar colours from day_manager.gd. At `red_integrity` the run is in its
## last act and the thing hunts for good; between red and `amber_integrity` the
## halls can produce a scare.
@export var red_integrity := 40
@export var amber_integrity := 70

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
@export var chase_accel := 0.45  # m/s it adds for every second of the chase
@export var chase_speed_cap := 5.55  # ...and it never quite matches a sprint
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

@export_group("Spawn distance")
## How far from the suit it appears, in metres. Close enough to be seen
## plainly through the fog, far enough that the whole shape is in frame.
@export var spawn_far_min := 6.0
@export var spawn_far_max := 11.0
## Where the point-blank hall scare lands, right out in front.
@export var close_scare_distance := 4.0

@export_group("Where it comes from")
## The thing does not only live in the vents. This often, it is simply
## already standing at the end of a corridor when the suit looks up.
@export var hallway_chance := 0.45

@export_group("Fog")
## How thick the air gets while the thing is out. It eases in and out, never
## snaps, because nothing on this ship strobes.
@export var fog_density := 0.06
@export var fog_fade := 1.6   # seconds to reach that thickness
## The fog always starts to come up this long before the thing itself appears,
## so the ship warns the suit before the jump-scare lands.
@export var fog_lead := 1.9
@export var scare_fog_lead := 1.1   # ...and this long before a hall scare

@export_group("Hall scares")
@export var scare_min := 24.0      # seconds between chances to see it in a hall
@export var scare_max := 58.0
@export var scare_chance := 0.6    # not every chance is taken: it is rare
@export var scare_length := 1.2    # how long the shape stands before it is gone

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
var _chase := 0.0

var _scare_timer := 16.0
var _scare_left := 0.0
var _scare_node: Node3D

var _fog_target := 0.0
var _preroll := -1.0   # >0 while the fog is rising ahead of a beat
var _scare_lead := -1.0 # >0 while the fog is rising ahead of a hall scare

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
	_tick_fog(delta)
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
			_tick_scares(delta)
			# A scare owns the moment: no beat starts while one is on screen.
			if not is_instance_valid(_scare_node) and _scare_lead < 0.0:
				# In the red the waiting is over: it comes out at the first chance.
				if _integrity() <= red_integrity:
					_grace = minf(_grace, 1.0)
				_grace -= delta
				if _grace <= 0.0:
					# The fog gets a head start: the air thickens and reddens, and
					# only then does the thing itself turn up.
					if _preroll < 0.0:
						# On a quiet night nothing is coming, so there is nothing to warn
						# about: the fog only leads a beat that will really happen.
						_preroll = fog_lead if _tier >= 1 else 0.0
						if _preroll > 0.0:
							_warm_fog()
					_preroll -= delta
					if _preroll <= 0.0:
						_preroll = -1.0
						_pick_beat()
						# A beat that never produced anything lets the air clear.
						if _state == "idle":
							_cool_fog()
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
	var real := float(_integrity())
	# Once the bar is red the run is in its last act: it stops watching and
	# comes out of the vents, whatever night it is.
	if real <= float(red_integrity):
		return 3
	# Before that the night's pressure is spent against the hull, so a clean run
	# still gets stalked harder as the ship is kept whole and the pod fills up.
	var hull := real - _pressure()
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
	var walk := hunt_speed + minf(hunt_speed_gain_cap, hunt_speed_gain * float(_night() - 1))
	# An unbroken chase winds it up, second by second, up to just under a sprint.
	return minf(chase_speed_cap, walk + chase_accel * _chase)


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
	var vent := _pick_vent(spawn_far_min + 1.0, 22.0)
	if vent == null:
		_grace = _beat(eye_beat_min, eye_beat_max)
		return
	if vent.has_method("force_eyes"):
		vent.call("force_eyes", 3.2)
	_set_presence(true)
	_state = "eyes"
	_timer = 3.2


## It leans out of a vent and stares — or it is already standing in the hall.
## Looking back drives it away; walking up to it is a mistake.
func _start_peek() -> void:
	var at: Variant = null
	if randf() < hallway_chance:
		at = _hall_spawn(spawn_far_min, spawn_far_max)
	if at == null:
		var vent := _pick_vent(spawn_far_min, spawn_far_max)
		if vent == null:
			vent = _pick_vent(spawn_far_min, spawn_far_max + 8.0)
		if vent == null:
			_start_eyes()
			return
		at = _vent_mouth(vent)
	_spawn_at(at)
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


## It comes for the suit down the room graph, out of a vent or out of a hall.
func _start_hunt() -> void:
	if is_instance_valid(_monster):
		return

	var spawn: Variant = null
	if randf() < hallway_chance:
		spawn = _hall_spawn(spawn_far_min, spawn_far_max)
	if spawn == null:
		var vent := _pick_vent(spawn_far_min, spawn_far_max)
		if vent == null:
			vent = _pick_vent(spawn_far_min, 45.0)
		if vent != null:
			spawn = _vent_mouth(vent)
	if spawn == null:
		# Never on top of the suit: the farthest bit of deck it can reach.
		spawn = _far_waypoint()

	_spawn_at(spawn)
	_chase = 0.0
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
		# The path starts with the waypoint it is standing on. Walking back to
		# that point after every repath made it pace in place just past the
		# first node, so start on the next one.
		_path_i = 1 if _path.size() > 1 else 0

	_chase += delta
	_move_along(delta)

	if _monster.global_position.distance_to(player.global_position) <= contact_radius:
		# In the red there is no struggle left to win: it has the suit and the
		# run is over. Above that a grab can still be broken off.
		if _integrity() <= red_integrity:
			_defeat()
			return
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
	# The suit is turned to stare at its eyes, tilted up to them, so the grab is
	# eyes and teeth rather than the middle of a chest.
	var stare: Vector3 = _monster.global_position + Vector3(0, 2.4, 0)
	if _monster.has_method("face_point"):
		stare = _monster.call("face_point")
	if player.has_method("force_look_at"):
		player.call("force_look_at", stare)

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

	var bar_center := CenterContainer.new()
	bar_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_center.add_child(_bar)
	col.add_child(bar_center)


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
	_monster = _creature_at(pos)


func _creature_at(pos: Vector3) -> Node3D:
	var node := MONSTER.instantiate() as Node3D
	if node == null:
		return null
	add_child(node)
	node.global_position = Vector3(pos.x, 0.0, pos.z)
	return node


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
	if on:
		_warm_fog()
	else:
		_cool_fog()


## The fog is started a little before anything shows, and put out again when
## nothing came of it, so the world never snaps between thick and clear.
func _warm_fog() -> void:
	_fog_target = fog_density
	if _env != null:
		_env.fog_enabled = true


func _cool_fog() -> void:
	_fog_target = 0.0


## The air thickens while it is out and thins again once it is back in the
## walls, a little at a time.
func _tick_fog(delta: float) -> void:
	if _env == null or not _env.fog_enabled:
		return
	var rate := fog_density / maxf(fog_fade, 0.01)
	_env.fog_density = move_toward(_env.fog_density, _fog_target, rate * delta)
	if _fog_target <= 0.0 and _env.fog_density <= 0.001:
		_env.fog_density = 0.0
		_env.fog_enabled = false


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
	_env.fog_density = 0.0
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.0
	_fog_target = 0.0


func _retreat(next_grace: float) -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_set_presence(false)
	_state = "idle"
	_grace = next_grace


# ------------------------------------------------------------ hall scares

## Only in the amber stretch of the bar, only while nothing else is going on,
## and only sometimes: a shape in a hall for a moment, then gone. It is a
## glimpse, never a threat — nothing here can hurt the suit.
func _tick_scares(delta: float) -> void:
	if is_instance_valid(_scare_node):
		_scare_left -= delta
		if _scare_left <= 0.0:
			_scare_node.queue_free()
			_scare_node = null
		return

	# Fog first, shape second: the suit gets a moment to feel it coming.
	if _scare_lead >= 0.0:
		_scare_lead -= delta
		if _scare_lead <= 0.0:
			_scare_lead = -1.0
			_hall_scare()
			if not is_instance_valid(_scare_node):
				_cool_fog()
		return

	if not _in_amber():
		return

	_scare_timer -= delta
	if _scare_timer > 0.0:
		return
	_scare_timer = randf_range(scare_min, scare_max)
	if randf() > scare_chance:
		return
	_scare_lead = scare_fog_lead
	_warm_fog()


func _in_amber() -> bool:
	var hull := _integrity()
	return hull > red_integrity and hull < amber_integrity


func _hall_scare() -> void:
	var player := _player()
	if player == null:
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return
	forward = forward.normalized()

	var at := Vector3.ZERO
	var far := true
	if randf() < 0.45:
		# Close: standing exactly where the suit is about to walk.
		at = player.global_position + forward * close_scare_distance
		far = false
	else:
		# Far: a shape at the end of the hall, there long enough to be sure of.
		var spot: Variant = _scare_spot(player, forward)
		if spot == null:
			return
		at = spot as Vector3

	_scare_node = _creature_at(at)
	if _scare_node == null:
		return
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if flat.distance_to(_scare_node.global_position) > 0.1:
		_scare_node.look_at(flat, Vector3.UP)
	_scare_left = scare_length if far else 0.55

	# One jolt of the view, no light show: nothing in the ship strobes.
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.55)


## Sometimes it is not in the vents at all: a hand-placed point down a corridor
## the suit is looking along, so it stands on open deck instead of inside a
## wall. Null means there is no such spot and a vent will have to do.
func _hall_spawn(min_d: float, max_d: float) -> Variant:
	var player := _player()
	if player == null:
		return null
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return null
	forward = forward.normalized()

	var found: Array[Vector3] = []
	for key in WAYPOINTS:
		var p: Vector3 = WAYPOINTS[key]
		var to := p - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < min_d or d > max_d:
			continue
		if forward.dot(to / maxf(d, 0.01)) < 0.35:
			continue
		found.append(p)
	if found.is_empty():
		return null
	return found[randi() % found.size()]


## The farthest hand-placed point from the suit, used when neither a corridor
## nor a vent is in range.
func _far_waypoint() -> Vector3:
	var player := _player()
	var best: Vector3 = WAYPOINTS["spine_mid"] as Vector3
	if player == null:
		return best
	var best_d := -1.0
	for key in WAYPOINTS:
		var p: Vector3 = WAYPOINTS[key]
		var d := p.distance_to(player.global_position)
		if d > best_d:
			best_d = d
			best = p
	return best


## A hand-placed waypoint down the hall in front of the suit, so the shape
## always lands on open deck instead of inside a wall.
func _scare_spot(player: CharacterBody3D, forward: Vector3) -> Variant:
	var best: Variant = null
	var best_score := 0.0
	for key in WAYPOINTS:
		var p: Vector3 = WAYPOINTS[key]
		var to := p - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < spawn_far_min or d > spawn_far_max + 3.0:
			continue
		var facing := forward.dot(to / maxf(d, 0.01))
		if facing < 0.55:
			continue
		var score := facing * (1.0 - absf(d - (spawn_far_min + spawn_far_max) * 0.5) / 9.0)
		if score > best_score:
			best_score = score
			best = p
	return best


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
