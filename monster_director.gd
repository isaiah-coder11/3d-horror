extends Node
## Monster director — the thing in the vents.
##
## Hull integrity is the control tier, exactly like the original:
##   above 80   it only watches through the vents (the vents already do this).
##   45 to 80   it shows itself standing upright: in a doorway, in a hall, or
##              leaning out of a vent. Come close and it lashes out: -10 hull.
##   25 to 45   the close stretch: scares come sooner, it climbs the walls and
##              hangs off the ceiling, and if the suit comes within
##              `chase_distance` it drops down and runs it down, faster for as
##              long as the chase lasts.
##   25 and below  the hunt, every time.
##   the grab   it holds the suit up and stares at it. Mashing [E] breaks the
##              hold, and costs one material. With nothing left to spend, the
##              hold is the end of the run.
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
## Above 80 it stays in the walls. 80 down to 45 it simply stands there and
## stares. 45 down to 25 is the close stretch: scares come twice as often, it
## spends its time on the walls and the ceiling, and if the suit comes near it
## drops down and comes for it. Below 25 it hunts outright.
@export var eye_integrity := 80
@export var close_integrity := 45
@export var hunt_integrity := 25
## The two bar colours from day_manager.gd.
@export var red_integrity := 40
@export var amber_integrity := 70

@export_group("The close stretch")
## 45 to 25 gets its beats this much sooner than the stage above.
@export var close_pace := 0.45
## How near the suit can come before a showing turns into a chase.
@export var chase_distance := 5.0

@export_group("Taking things")
## Walking away, it sometimes takes a part or a material out of the suit's hands.
@export_range(0.0, 1.0) var steal_chance := 0.35
## Breaking its hold costs this many units of a material. With none left in the
## suit, the hold is the end of the run.
@export var escape_cost := 1

@export_group("Beats")
@export var eye_beat_min := 18.0
@export var eye_beat_max := 32.0
@export var peek_beat_min := 30.0
@export var peek_beat_max := 55.0
@export var peek_time := 7.0
@export var gaze_despawn := 0.7
@export var lash_radius := 3.4
@export var lash_damage := 10

@export_group("Leaving")
## When it loses the suit it does not blink out of the room: it hunts around the
## deck for a moment, then opens a vent and pulls itself back into the walls.
@export var leave_wander_time := 2.8
@export var leave_wander_speed := 1.5
@export var leave_search_radius := 4.5
## How near a vent has to be before it will use it to get away.
@export var leave_vent_range := 22.0
## How long it takes to drag itself through the slats.
@export var leave_climb_time := 0.9

@export_group("The hunt")
@export var hunt_timeout := 75.0
@export var hunt_speed := 4.6   # faster than a walk, slower than a sprint
@export var chase_accel := 0.45  # m/s it adds for every second of the chase
@export var chase_speed_cap := 5.55  # ...and it never quite matches a sprint
@export var contact_radius := 1.35
@export var grab_time := 3.6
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

@export_group("Poses")
## Where it can stick itself when it shows: a wall beside a doorway, a corridor
## wall, or the ceiling over the suit.
@export var wall_height := 1.2   # how high on the wall it clings
@export var wall_inset := 0.12   # keeps the body just off the metal
@export var ceiling_gap := 0.6   # drops the flat body until its limbs meet the ceiling
## How much clear air a showing needs around it. A spot with racks and pipes
## in it hides the thing instead of showing it, so those are passed over.
@export var show_clearance := 1.5

@export_group("Spawn distance")
## How far from the suit it appears, in metres. Close enough to be seen
## plainly through the fog, far enough that the whole shape is in frame.
@export var spawn_far_min := 6.0
@export var spawn_far_max := 11.0
## Where the point-blank hall scare lands, right out in front.
@export var close_scare_distance := 4.0

@export_group("Where it comes from")
## This often a hunt starts in a corridor instead of climbing out of a vent.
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
var _monster_up := Vector3.UP   # which way is "up" for the pose it is in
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
				# It hears the boots before it sees the suit: a sprint brings the
				# next beat on far quicker than standing still does.
				_grace -= delta * (1.0 + 1.2 * _noise())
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
		"leave":
			_run_leave(delta)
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


## True when nothing at all is on screen: no body standing in the ship, no fog
## rising, no hunt, no grab. window_scares.gd waits for this, so the thing is
## never in two places at once.
func is_quiet() -> bool:
	if _state != "idle":
		return false
	if _presence or _preroll >= 0.0 or _scare_lead >= 0.0:
		return false
	return not is_instance_valid(_monster) and not is_instance_valid(_scare_node)


## A glimpse at the glass uses up one of the quiet moments: hold the next beat
## off for a while so two scares never land on top of each other.
func pause_beats(seconds: float) -> void:
	_grace = maxf(_grace, seconds)


# ---------------------------------------------------------------- the tiers

func _tier_now() -> int:
	# The night's pressure is spent against the hull, so a clean run still gets
	# stalked harder as the ship is kept whole and the pod fills up.
	var hull := float(_integrity()) - _pressure()
	if hull <= float(hunt_integrity):
		return 3
	if hull <= float(close_integrity):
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
		1, 2:
			# The 80 to 50 stretch: this is the stage where it shows itself.
			_start_peek()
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


## It shows itself: past a doorway frame, standing in a hall, leaning out of a
## vent, or hanging off the ceiling with its body stuck to the metal. Looking
## back drives it away; walking up to it is a mistake.
func _start_peek() -> void:
	var spot: Variant = _pick_showing()
	if spot == null:
		_start_eyes()
		return
	var showing := spot as Dictionary
	_spawn_at(showing["pos"], showing["up"])
	_face_player()
	_state = "peek"
	_timer = peek_time
	_gaze = 0.0
	_set_presence(true)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.25)


## Rolls for where it shows itself. Above the close stretch it is always on its
## feet; inside it, most of the time it is on the metal. Every spot is found by
## a ray, never a guess, and none of them is on top of the suit.
func _pick_showing() -> Variant:
	if _tier_now() >= 2:
		var roll := randf()
		if roll < 0.34:
			var up: Variant = _ceiling_spot()
			if up != null:
				return up
		elif roll < 0.68:
			var flat: Variant = _wall_spot()
			if flat != null:
				return flat
		elif roll < 0.82:
			var frame: Variant = _door_spot()
			if frame != null:
				return frame
	# Upright, which is all it does in the 80 to 45 stretch.
	return _upright_spot()


func _upright_spot() -> Variant:
	var roll := randf()
	if roll < 0.4:
		var door: Variant = _door_standing()
		if door != null:
			return door
	if roll < 0.72:
		var hall: Variant = _hall_spawn(spawn_far_min, spawn_far_max)
		if hall != null:
			return {"pos": hall as Vector3, "up": Vector3.UP}

	# A vent mouth, then the best of what is left.
	var vent := _pick_vent(spawn_far_min, spawn_far_max)
	if vent == null:
		vent = _pick_vent(spawn_far_min, spawn_far_max + 4.0)
	if vent != null:
		return {"pos": _vent_mouth(vent), "up": Vector3.UP}
	var again: Variant = _hall_spawn(spawn_far_min, spawn_far_max)
	if again != null:
		return {"pos": again as Vector3, "up": Vector3.UP}
	return null


## A doorway the suit is looking at, if there is one in reach.
func _pick_door_point() -> Variant:
	var player := _player()
	if player == null:
		return null
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return null
	forward = forward.normalized()

	var doors := ["cockpit_door", "reactor_door", "bio_door", "dock_door"]
	var near: Array[Vector3] = []
	for key in doors:
		var p: Vector3 = WAYPOINTS[key]
		var to := p - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < spawn_far_min or d > spawn_far_max + 6.0:
			continue
		if forward.dot(to / maxf(d, 0.01)) < 0.3:
			continue
		near.append(p)
	if near.is_empty():
		return null
	return near[randi() % near.size()]


## Stuck flat to the wall beside a doorway, so the frame cuts its body in half.
func _door_spot() -> Variant:
	var door: Variant = _pick_door_point()
	if door == null:
		return null
	var spot: Variant = _wall_near(door as Vector3, 0.8, false)
	if spot == null or not _in_band((spot as Dictionary)["pos"], 6.0):
		return null
	return spot


## Standing in the doorway itself, feet on the deck, half cut off by the frame.
func _door_standing() -> Variant:
	var door: Variant = _pick_door_point()
	if door == null:
		return null
	var at: Vector3 = door as Vector3
	if not _in_band(at, 6.0):
		return null
	return {"pos": at, "up": Vector3.UP}


## Any corridor wall near a point the suit can see, body sticking out of it.
func _wall_spot() -> Variant:
	var anchor: Variant = _sight_anchor()
	if anchor == null:
		return null
	var spot: Variant = _wall_near(anchor as Vector3, 2.0)
	if spot == null or not _in_band((spot as Dictionary)["pos"]):
		return null
	return spot


## A point in front of the suit it can actually see, stopped short of whatever
## the corridor ends at. That is where the metal is hung off.
func _sight_anchor() -> Variant:
	var player := _player()
	var space := _space()
	if player == null or space == null:
		return null
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return null
	forward = forward.normalized()
	var from := player.global_position + Vector3(0, 1.2, 0)
	var reach := spawn_far_max
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + forward * reach))
	var dist := reach
	if not hit.is_empty() and (hit["collider"] is StaticBody3D):
		dist = from.distance_to(hit["position"]) - 0.9
		# Facing a bulkhead at point-blank range is no place to hang a body.
		if dist < 3.5:
			return null
	return Vector3(from.x, 0.0, from.z) + forward * clampf(dist, spawn_far_min, reach)


## A showing has to land inside the band the suit can see, never at its feet
## and never three rooms over.
func _in_band(at: Vector3, extra: float = 3.0) -> bool:
	var player := _player()
	if player == null:
		return false
	var d := player.global_position.distance_to(at)
	return d >= spawn_far_min and d <= spawn_far_max + extra


## The nearest wall around a point. `min_d` keeps it off props and out of
## doorways: a corridor wall is metres away, a frame jamb is not. The side
## walls of the walkway are preferred, so the body is not pinned to whatever
## lone bulkhead happens to be closer.
func _wall_near(anchor: Vector3, min_d: float, prefer_side: bool = true) -> Variant:
	var space := _space()
	if space == null:
		return null
	var all_dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	if not prefer_side:
		# A doorway frame is as good as a wall, whichever way it turns.
		return _wall_ray(space, anchor, all_dirs, min_d)
	for dirs in [[Vector3.RIGHT, Vector3.LEFT], [Vector3.FORWARD, Vector3.BACK]]:
		var found: Variant = _wall_ray(space, anchor, dirs, min_d)
		if found != null:
			return found
	return null


func _wall_ray(space: PhysicsDirectSpaceState3D, anchor: Vector3, dirs: Array, min_d: float) -> Variant:
	var best: Variant = null
	var best_d := 9.0
	var from := Vector3(anchor.x, wall_height, anchor.z)
	for dir in dirs:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + dir * best_d))
		if hit.is_empty():
			continue
		# Only the ship itself: never the suit, never a prop.
		if not (hit["collider"] is StaticBody3D):
			continue
		var at: Vector3 = hit["position"]
		var d := from.distance_to(at)
		if d < min_d or d > best_d:
			continue
		# The body reaches out of the wall, so the room in front has to be clear.
		if not _clear_path(at - dir * 0.2, -dir, 2.6, show_clearance * 0.9):
			continue
		best_d = d
		# Up on the wall means out of it: the body lies against the metal and
		# reaches into the room.
		best = {"pos": at - dir * wall_inset, "up": -dir}
	return best


## Hanging off the ceiling over a point the suit can see, head down.
func _ceiling_spot() -> Variant:
	var anchor: Variant = _sight_anchor()
	if anchor == null:
		return null
	var space := _space()
	if space == null:
		return null
	var p := anchor as Vector3
	var from := Vector3(p.x, wall_height, p.z)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + Vector3.UP * 9.0))
	if hit.is_empty() or not (hit["collider"] is StaticBody3D):
		return null
	var at: Vector3 = hit["position"]
	if at.y - from.y < 2.2:
		return null
	var mount := Vector3(p.x, at.y - ceiling_gap, p.z)
	# It lies flat along the ceiling toward the suit, so that run has to be clear.
	var player := _player()
	if player != null:
		var toward := player.global_position - mount
		toward.y = 0.0
		if toward.length() > 0.1 and not _clear_path(mount, toward, 2.8, show_clearance):
			return null
	return {"pos": mount, "up": Vector3.DOWN}


## Is the air around a spot free of metal for `need` metres along `dir`?
func _clear_path(from: Vector3, dir: Vector3, length: float, need: float) -> bool:
	var space := _space()
	if space == null or dir.length() < 0.01:
		return false
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + dir.normalized() * length))
	if hit.is_empty():
		return true
	return from.distance_to(hit["position"]) >= need


func _space() -> PhysicsDirectSpaceState3D:
	var player := _player()
	if player == null:
		return null
	return player.get_world_3d().direct_space_state


func _run_peek(delta: float) -> void:
	var player := _player()
	if not is_instance_valid(_monster):
		_retreat(_beat(peek_beat_min, peek_beat_max))
		return

	_face_player()

	# Stare at it and it slips back into the wall.
	var face := _monster.global_position + Vector3(0, 1.9, 0)
	if _monster.has_method("face_point"):
		face = _monster.call("face_point")
	if _is_gazed(face):
		_gaze += delta
		if _gaze >= gaze_despawn:
			_retreat(_beat(peek_beat_min, peek_beat_max))
			return
	else:
		_gaze = 0.0

	# Step into reach: in the close stretch it drops off the wall and comes for
	# the suit. Above that it lashes out once and is gone.
	var reach := chase_distance if _tier_now() >= 2 else lash_radius
	if player.global_position.distance_to(_monster.global_position) <= reach:
		if _tier_now() >= 2:
			_start_chase()
		else:
			_lash()
		return

	_timer -= delta
	if _timer <= 0.0:
		_retreat(_beat(peek_beat_min, peek_beat_max))


## Off the wall and after the suit, from wherever it was showing itself.
func _start_chase() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return
	# Back onto its feet first: a body that was flat on the ceiling cannot run.
	_monster_up = Vector3.UP
	_monster.global_position = Vector3(_monster.global_position.x, 0.0, _monster.global_position.z)
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if flat.distance_to(_monster.global_position) > 0.1:
		_monster.look_at(flat, Vector3.UP)
	_state = "hunt"
	_chase = 0.0
	_hunt_time = hunt_timeout
	_path = PackedVector3Array()
	_repath = 0.0
	_set_presence(true)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.7)


func _lash() -> void:
	var day := _day()
	if day and day.has_method("damage"):
		day.call("damage", lash_damage)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.9)
	_retreat(_beat(peek_beat_min, peek_beat_max), false)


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
		# It has the suit: a hold to break, never a cutscene.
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
	if _monster.has_method("hold"):
		_monster.call("hold")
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
	# The hold only breaks if the suit has something to tear loose.
	if not _spend_resource(player):
		_devour()
		return

	if player != null:
		player.frozen = false
	var day := _day()
	if day and day.has_method("resume"):
		day.call("resume")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.75)

	_retreat(_beat(grace_after_peek, grace_after_hunt), false)


## Breaking its hold spends one unit of whatever the suit is carrying most of.
## An empty suit has nothing to tear loose with.
func _spend_resource(player: Node) -> bool:
	if player == null:
		return false
	var carried: Dictionary = player.get("materials")
	var pick := ""
	var most := 0
	for material in carried:
		var count := int(carried[material])
		if count > most:
			most = count
			pick = str(material)
	if pick.is_empty():
		return false
	if not bool(player.call("take_material", pick, escape_cost)):
		return false

	var day := _day()
	if day != null and day.has_method("_show_banner"):
		day.call("_show_banner", "TORN FREE   —   %d x %s spent" % [escape_cost, pick],
			Color(1, 0.72, 0.42))
	return true


## The last thing the suit sees: it leans in with its mouth wide, and the run
## is over. The card comes up a beat later so the lunge is visible.
func _devour() -> void:
	if _state == "over" or _state == "dying":
		return
	_state = "dying"
	_hide_prompt()
	_set_presence(true)
	if is_instance_valid(_monster):
		_monster_up = Vector3.UP
		if _monster.has_method("devour"):
			_monster.call("devour")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 1.0)
	await get_tree().create_timer(0.9).timeout
	if _state == "dying":
		_defeat()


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

	_prompt = _label("IT HAS YOU     —     MASH  [E]     (costs 1 material)", 20,
		Color(1, 0.92, 0.84))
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


func _spawn_at(pos: Vector3, up: Vector3 = Vector3.UP) -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster_up = up
	_monster = _creature_at(pos)


func _creature_at(pos: Vector3) -> Node3D:
	var node := MONSTER.instantiate() as Node3D
	if node == null:
		return null
	add_child(node)
	node.global_position = pos
	return node


## Turned to the suit, keeping whichever way is up for the pose it is in, so a
## body stuck to a wall or hanging from the ceiling stays stuck.
func _face_player() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return
	var aim := player.global_position + Vector3(0, 1.2, 0)
	var to := aim - _monster.global_position
	if to.length() <= 0.1:
		return
	# look_at has no answer when the aim is straight along its up axis.
	if absf(to.normalized().dot(_monster_up)) > 0.97:
		return
	_monster.look_at(aim, _monster_up)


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


## Called when the beat is over. A body that is still standing on the deck is
## not blinked out of it: it walks off and climbs back into the walls. Pass
## `leave` false for the moments where it should be gone at once (a lash, a
## hold torn off), where there is nothing to see it walk away.
func _retreat(next_grace: float, leave := true) -> void:
	# On its way out it takes what it can reach: a coil out of the hand, a part
	# off the rack. Nothing doing on a clean hull, where it is only watching.
	if leave and is_instance_valid(_monster) and _tier_now() >= 1:
		_maybe_steal()
	if is_instance_valid(_monster) and leave:
		_begin_leave(next_grace)
		return
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_set_presence(false)
	_state = "idle"
	# In the close stretch it comes back sooner.
	_grace = next_grace if _tier_now() < 2 else next_grace * close_pace


## How loud the suit is right now, 0 to 1, straight off the player's boots.
func _noise() -> float:
	var player := _player()
	if player == null:
		return 0.0
	return clampf(float(player.get("noise")), 0.0, 1.0)


func _maybe_steal() -> void:
	if randf() > steal_chance:
		return
	var player := _player()
	if player == null:
		return

	var took := ""
	var carried: Variant = player.get("materials")
	var pool: Array[String] = []
	if carried is Dictionary:
		for material in (carried as Dictionary):
			if int((carried as Dictionary)[material]) > 0:
				pool.append(str(material))
	if not pool.is_empty():
		var pick := pool[randi() % pool.size()]
		if bool(player.call("take_material", pick, 1)):
			took = "1 x " + pick
	elif int(player.get("parts")) > 0:
		player.set("parts", int(player.get("parts")) - 1)
		took = "1 pod part"
	if took.is_empty():
		return

	var day := _day()
	if day != null and day.has_method("_show_banner"):
		day.call("_show_banner", "IT TOOK SOMETHING   —   %s" % took,
			Color(0.95, 0.64, 0.5))


# --------------------------------------------------------------- leaving

var _leave_phase := ""       # "wander", then "vent", then "climb"
var _leave_t := 0.0          # time left of the search
var _leave_wait := 0.0       # time left before it picks the next place to look
var _leave_guard := 0.0      # a walk to a vent that never arrives has to end
var _leave_grace := 0.0      # what it waits once it is back inside the walls
var _leave_from := Vector3.ZERO
var _leave_to := Vector3.ZERO
var _leave_vent: Node3D = null


## It lost the suit. A shape that simply vanishes reads as a bug, so it looks
## around for a moment first, then goes back through a vent.
func _begin_leave(next_grace: float) -> void:
	_leave_grace = next_grace if _tier_now() < 2 else next_grace * close_pace
	_leave_phase = "wander"
	_leave_t = randf_range(leave_wander_time * 0.6, leave_wander_time * 1.4)
	_leave_wait = 0.3
	_leave_vent = null
	_leave_from = _monster.global_position
	_leave_to = _leave_from
	_state = "leave"
	_path = PackedVector3Array()


func _run_leave(delta: float) -> void:
	if not is_instance_valid(_monster) or _leave_phase.is_empty():
		_finish_leave()
		return

	match _leave_phase:
		"wander":
			_leave_t -= delta
			_leave_wait -= delta
			if _leave_wait <= 0.0:
				_leave_wait = randf_range(0.9, 1.7)
				_leave_to = _search_point()
			if _leave_t <= 0.0:
				_begin_vent()
				return
			_leave_walk(delta, _leave_to, leave_wander_speed)
		"vent":
			if _leave_vent == null or not is_instance_valid(_leave_vent):
				_finish_leave()
				return
			_leave_guard -= delta
			if _leave_guard <= 0.0 or _leave_walk(delta, _leave_to, leave_wander_speed * 1.4):
				_begin_climb()
		"climb":
			_leave_t += delta
			var t := clampf(_leave_t / maxf(leave_climb_time, 0.05), 0.0, 1.0)
			# Pulled in: it goes to the slats and shrinks through them.
			_monster.global_position = _leave_from.lerp(_leave_to, t)
			_monster.scale = Vector3.ONE * (0.12 + 0.88 * pow(1.0 - t, 1.7))
			if t >= 1.0:
				_finish_leave()


## Picks the vent it goes back through: the nearest one it can walk to from
## here. Null means nowhere close enough, and then it is simply gone.
func _begin_vent() -> void:
	var vent := _nearest_vent(leave_vent_range)
	if vent == null:
		_finish_leave()
		return
	_leave_vent = vent
	_leave_to = _vent_mouth(vent)
	_leave_phase = "vent"
	_leave_guard = 7.0


## The slats part, the red comes up behind them, and it drags itself through.
func _begin_climb() -> void:
	_leave_phase = "climb"
	_leave_t = 0.0
	_leave_from = _monster.global_position
	if _leave_vent != null and is_instance_valid(_leave_vent):
		if _leave_vent.has_method("force_eyes"):
			_leave_vent.call("force_eyes", leave_climb_time + 1.2)
		# Into the wall, not just up to it.
		var mouth := _vent_mouth(_leave_vent)
		var into := _leave_vent.global_position - mouth
		into.y = 0.0
		if into.length() > 0.01:
			_leave_to = mouth + into.normalized() * 0.45
		_leave_to.y = maxf(0.0, _leave_vent.global_position.y - 0.6)


func _finish_leave() -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_leave_vent = null
	_leave_phase = ""
	_set_presence(false)
	_state = "idle"
	_grace = _leave_grace


## Walks to a point in the deck plane, keeping whatever height it is at, so a
## body that was stuck to the ceiling creeps along the metal instead of
## dropping onto the floor. True once it has arrived.
func _leave_walk(delta: float, target: Vector3, speed: float) -> bool:
	var here := _monster.global_position
	var to := Vector3(target.x - here.x, 0.0, target.z - here.z)
	var dist := to.length()
	if dist < 0.4:
		return true
	var dir := to / dist
	_monster.global_position = here + dir * minf(speed * delta, dist)
	# Turned into the walk, keeping its own idea of up, so a ceiling body
	# turns about the ceiling rather than about the world.
	if absf(dir.dot(_monster_up)) < 0.95:
		_monster.look_at(_monster.global_position + dir, _monster_up)
	return false


## Where it looks next: a point a few metres off, in a direction a ray says is
## open, so it does not walk into a bulkhead while it searches.
func _search_point() -> Vector3:
	var here := _monster.global_position
	for i in 6:
		var angle := randf() * TAU
		var dist := randf_range(leave_search_radius * 0.35, leave_search_radius)
		var at := here + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var dir := Vector3(at.x - here.x, 0.0, at.z - here.z)
		if _clear_path(here + Vector3(0, 0.9, 0), dir, dir.length(), dir.length()):
			return at
	return here


func _nearest_vent(max_d: float) -> Node3D:
	if not is_instance_valid(_monster):
		return null
	var best: Node3D = null
	var best_d := max_d
	for node in get_tree().get_nodes_in_group("vent"):
		var vent := node as Node3D
		if vent == null:
			continue
		var d := vent.global_position.distance_to(_monster.global_position)
		if d <= best_d:
			best_d = d
			best = vent
	return best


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
	if _tier_now() >= 2:
		_scare_timer *= close_pace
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
		at.y = 0.0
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
