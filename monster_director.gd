extends Node
## Monster director — the thing in the vents.
##
## Hull integrity is the control tier, exactly like the original:
##   80 and above  it is only ever a jumpscare: the eyes glare out of a vent, or a
##              body pops into a corridor for a second. It never gets onto the
##              deck and it never comes out of a vent.
##   45 to 80   it shows itself standing upright: in a doorway, or out in a
##              hall. Come close and it lashes out: -10 hull.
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
## The run has one way to be won. When the pod is finished the suit can press E
## and climb in, and the thing is already inside: that is a jumpscare and the
## end of the run. If the suit does not get in and hides behind the pod instead,
## the thing walks past it, climbs into the pod, and the pod leaves with the
## thing aboard. Anywhere else on the deck, it comes for the suit and eats it.
## Every end freezes the suit, halts the shift clock and shows a card until R is
## pressed.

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

@export_group("Staying inside")
## Above this hull the thing is never out on the deck. A beat is a jumpscare and
## nothing more: the eyes glare out of a vent, or a body pops into a corridor
## and is gone. It never stands in a vent mouth, never walks off, and is never
## seen climbing out of the walls.
@export var inside_integrity := 80
## How often such a beat is a body popping into view rather than only the eyes.
@export_range(0.0, 1.0) var pop_chance := 0.5
@export_group("The close stretch")
## 45 to 25 gets its beats this much sooner than the stage above.
@export var close_pace := 0.45
## How near the suit can come before a showing turns into a chase.
@export var chase_distance := 5.0

@export_group("The early shifts")
## The first shift of a run is the easiest it ever gets: the thing watches and
## shows itself, and that is all. The hunt only starts from this night on.
@export var hunt_from_night := 4
## Ceiling of the tier on the very first night...
@export var night_one_cap := 1
## ...and on the nights after it, until the hunt is allowed.
@export var later_cap := 2
## Seconds of shift before it dares to show anything at all.
@export var opening_grace := 26.0

@export_group("The sighting")
## How far it can pick the suit out down an open corridor.
@export var sight_range := 16.0
## How long the head takes to come round after it has seen the suit. It keeps
## creeping in while it turns: it never stops to look.
@export var sight_time := 0.5
## How fast it crosses the deck while it is following the suit's noise.
@export var track_speed := 2.6
## Seconds without a sight of the suit before it gives up the chase. It then
## walks the deck looking around, and goes back through a vent.
@export var lost_time := 3.0

@export_group("Taking things")
## Walking away, it sometimes takes a part or a material out of the suit's hands.
@export_range(0.0, 1.0) var steal_chance := 0.25
## Breaking its hold costs this many units of a material. With none left in the
## suit, the hold is the end of the run.
@export var escape_cost := 1

@export_group("Beats")
@export var eye_beat_min := 18.0
@export var eye_beat_max := 32.0
@export var peek_beat_min := 30.0
@export var peek_beat_max := 55.0
@export var peek_time := 2.0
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
## On its way out, this near the suit and it gives up leaving and comes instead.
## Checked every frame, including while it is already pulling itself in.
@export var turn_back_radius := 6.0

@export_group("Stalking")
## Hull at or below which it comes onto the deck to stalk between beats.
@export var stalk_integrity := 45
## In the close stretch the thing sometimes comes onto the deck and walks it
## quietly, looking for the suit. A sprint is heard from this far, in metres.
@export var stalk_hear_range := 16.0
## How loud the boots have to be for the stalk to turn into a chase.
@export_range(0.0, 1.0) var sprint_noise := 0.55
## How fast it walks the deck while it stalks: slower than a walking suit.
@export var stalk_speed := 1.5
## Seconds it stalks before it goes back into the walls.
@export var stalk_time := 24.0
## Chance that a close-stretch beat is a stalk instead of a showing.
@export_range(0.0, 1.0) var stalk_chance := 0.45
## Seconds a thrown bolt holds its attention: it walks to the clang to look.
@export var lure_time := 5.0

@export_group("Rule scares")
## Scares that use the ship's own rules. In the close stretch the thing in the
## walls pulls a room's breaker as the suit walks in: that room's deck lamps die
## for a few seconds and only the suit lamp is left.
@export_range(0.0, 1.0) var breaker_chance := 0.35
@export var breaker_seconds := 5.5
## Seconds before it may pull another breaker.
@export var breaker_cooldown_min := 30.0
@export var breaker_cooldown_max := 55.0
## Chance that a new sprint is copied back from behind the suit.
@export_range(0.0, 1.0) var echo_chance := 0.4
## Seconds after the suit starts to run before its steps come back.
@export var echo_delay := 0.45
## Metres behind the suit the copied steps sound.
@export var echo_distance := 5.0
@export var echo_cooldown_min := 12.0
@export var echo_cooldown_max := 22.0
@export var echo_volume_db := -3.0
@export_file("*.wav", "*.ogg") var echo_path := "res://audio/footsteps.wav"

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

@export_group("Cabin jumpscare")
## The special one: the first time the suit leaves the cabin picked for this
## run, the thing is already in the corridor, in the visor. How long it stays.
@export var cabin_scare_time := 0.85
## How far in front of the suit it lands.
@export var cabin_scare_distance := 1.2
## Seconds of calm after the scare, so the next beat waits its turn.
@export var cabin_scare_grace := 14.0
## The scream it lands with.
@export_file("*.wav", "*.ogg") var cabin_screech_path := "res://audio/cabin_screech.wav"

@export_group("The calling")
## The warped, distorted copy of the ship's bird whistle. It plays the moment
## a monster body jumps out at the suit, and only then: the call is the cue,
## and there is no wait between the sound and the monster. The vent eyes on
## their own stay silent. A clean whistle is the ambience; this broken version
## always means it is already there.
@export_file("*.wav", "*.ogg") var calling_path := "res://audio/bird_whistle_warped.wav"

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

@export_group("Vent lunge and ceiling drop")
## Share of close-stretch showings that start on the wall of a vent: it crawls
## along the plate and leaps at the suit. Sprint far enough and it misses.
@export var lunge_chance := 0.4
## Share that start on the ceiling: it hangs there, drops, and runs the suit down.
@export var ceiling_chance := 0.35
## On the hunt tier, the chance that it opens from the ceiling instead of the deck.
@export_range(0.0, 1.0) var hunt_ceiling_chance := 0.45
## Seconds it crawls along the vent wall before it leaps.
@export var vent_crawl_time := 1.15
## Metres it creeps along the wall while it crawls.
@export var vent_crawl_distance := 1.1
## Seconds the leap through the air lasts.
@export var vent_leap_time := 0.5
## How high the leap arcs, in metres.
@export var vent_leap_arc := 0.85
## If the suit is still this close where the leap lands, it has the suit.
@export var vent_lunge_hit_radius := 2.0
## Beat it lies there after the miss before it is gone.
@export var vent_miss_time := 0.55
## Keeps the flat body just off the wall plate.
@export var wall_gap := 0.42
## Seconds it hangs on the ceiling before it drops.
@export var ceiling_hang_time := 1.15
## How fast it creeps along the ceiling while it hangs.
@export var ceiling_crawl_speed := 1.6
## Seconds the drop from the ceiling lasts.
@export var ceiling_drop_time := 0.4

@export_group("Standing still")
## Seconds the suit has to stand in one place before the thing starts to walk
## it down. Moving at all breaks the count.
@export var still_time := 15.0
## How fast the suit counts as moving, in metres per second.
@export var still_move_speed := 0.25
## Seconds it runs at the suit before it vanishes again.
@export var still_run_time := 1.0
## Seconds of empty deck between two runs.
@export var still_gap_time := 2.0
## How fast it closes the gap while it runs. Slow enough that the gap closes
## over several showings instead of in two or three.
@export var still_approach_speed := 1.8
## Each reappearance is at least this much closer than the last.
@export var still_min_hop := 0.8
## How near it gets before it has the suit.
@export var still_grab_distance := 1.5
## Seconds the final bite lasts before the end card comes up: one quick gape
## and the snap, over almost at once.
@export var still_feast_time := 0.6
## Seconds of quiet after the suit moves and breaks the count.
@export var still_break_grace := 6.0

@export_group("Spawn distance")
## How far from the suit it appears, in metres. Close enough to be seen
## plainly through the fog, far enough that the whole shape is in frame.
@export var spawn_far_min := 6.0
@export var spawn_far_max := 11.0
## Where the point-blank hall scare lands, right out in front.
@export var close_scare_distance := 4.0

@export_group("Fog")
## How thick the air gets while the thing is out. It eases in and out, never
## snaps, because nothing on this ship strobes.
@export var fog_density := 0.06
@export var fog_fade := 1.6   # seconds to reach that thickness
## The fog comes up this long before a beat where the thing will stand and walk.
## Jumpscares do not wait for it: the warped bird call is the calling.
@export var fog_lead := 1.9
@export var scare_fog_lead := 1.1   # ...and this long before a hall scare

@export_group("Hall scares")
@export var scare_min := 24.0      # seconds between chances to see it in a hall
@export var scare_max := 58.0
@export var scare_chance := 0.6    # not every chance is taken: it is rare
@export var scare_length := 1.2    # how long the shape stands before it is gone

@export_group("The last choice")
## Seconds the suit has to decide once the pod is finished, before the thing
## comes looking for it. Walking away from the pod, or getting behind it, makes
## the choice for the suit at once.
@export var choose_time := 9.0
## How near the pod the suit must stand for E to climb in.
@export var enter_radius := 3.4
## How fast it comes down the dock corridor for the pod.
@export var final_walk_speed := 3.4
## How long it takes to pull itself through the pod's hatch.
@export var board_time := 1.2
## How long the pod climbs away before the card comes up.
@export var launch_time := 1.7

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

var _state := "idle"     # idle | eyes | peek | hunt | leave | grapple | finale | dying | over
var _tier := 0
var _presence := false
var _grace := 12.0
var _timer := 0.0
var _hunt_time := 0.0
var _chase := 0.0

var _hunt_phase := "track"   # track | sight | run
var _stalk_t := 0.0          # seconds left of a stalk
var _lure_pos := Vector3.ZERO
var _lure_time := 0.0        # >0 while a thrown bolt is pulling it over
var _last_room := ""         # the room the suit stood in last frame
var _breaker_cd := 0.0       # seconds before it may pull a breaker again
var _echo_cd := 0.0          # seconds before a sprint may be copied again
var _echo_t := 0.0           # >0 while the copied steps are about to sound
var _echo_loud := false      # the suit was sprinting last frame
var _pop_only := false       # a confined hull gets jumpscares, never a walk-off
var _show_mode := ""         # "" | crawl | leap | miss | hang | drop
var _show_t := 0.0
var _show_from := Vector3.ZERO
var _show_to := Vector3.ZERO
var _show_along := Vector3.ZERO
var _show_vent: Node3D = null
var _glimpse := 0.0          # seconds another glimpse owns the deck (window, passing shadow)
var _still := 0.0            # seconds the suit has stood in one place
var _still_mode := ""        # "" | run | gone | feast
var _still_t := 0.0
var _still_dir := Vector3(0, 0, -1)   # where the first showing stood, from the suit
var _still_dist := 0.0       # how far the next showing lands from the suit
var _sight_left := 0.0
var _lost := 0.0
var _seen := false
var _saw_any := false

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
var _cabin_t := 0.0

var _finale := ""            # "" | choice | coming | board | launch | eat
var _finale_t := 0.0
var _finale_path := PackedVector3Array()
var _finale_i := 0
var _board_from := Vector3.ZERO
var _board_to := Vector3.ZERO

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
	# The first stretch of a shift is quiet on purpose: the deck is learned
	# before anything is allowed to come looking for the suit.
	_grace = opening_grace


func _process(delta: float) -> void:
	var player := _player()
	_tick_fog(delta)
	_glimpse = maxf(0.0, _glimpse - delta)
	if player == null:
		return
	if _state == "over" or _state == "dying":
		return

	# A finished pod is not the end by itself: the last choice takes over.
	if _pod_done() or _state == "finale":
		if _state != "finale":
			_start_finale()
		_run_finale(delta)
		return

	_tier = _tier_now()
	if _integrity() <= 0:
		_defeat()
		return
	_tick_still(delta, player)
	_tick_rule_scares(delta, player)

	match _state:
		"idle":
			# Standing still for long enough is its own mistake: the thing walks
			# the suit down in plain sight.
			if _still >= still_time and _can_watch_still():
				_start_still_watch()
				return
			_tick_scares(delta)
			# A scare owns the moment: no beat starts while one is on screen.
			if not is_instance_valid(_scare_node) and _scare_lead < 0.0 \
					and _glimpse <= 0.0 and not _other_body_on_screen():
				# In the red the waiting is over: it comes out at the first chance.
				if _integrity() <= red_integrity:
					_grace = minf(_grace, 1.0)
				# It hears the boots before it sees the suit: a sprint brings the
				# next beat on far quicker than standing still does.
				_grace -= delta * (1.0 + 1.2 * _noise())
				if _grace <= 0.0:
					# A jumpscare gets no fog wait. The warped bird call is the
					# calling, and the thing is already there when it sounds. Only
					# the beats where it will stand and walk use the fog lead.
					if _preroll < 0.0:
						# On a quiet night nothing is coming, so there is nothing to warn
						# about: the fog only leads a beat that will really happen.
						_preroll = fog_lead if (_tier >= 2 and not _confined()) else 0.0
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
		"stalk":
			_run_stalk(delta)
		"grapple":
			_run_grapple(delta)
		"cabin_scare":
			_run_cabin_scare(delta)
		"still":
			_run_still(delta)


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

	if _state == "finale" and key.physical_keycode == KEY_E:
		_try_enter_pod()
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
	if _glimpse > 0.0 or _other_body_on_screen():
		return false
	return not is_instance_valid(_monster) and not is_instance_valid(_scare_node)


## Another glimpse (a window visit, a passing figure) is on the deck: hold the
## beats back for this long so the ship never carries two bodies at once.
func note_glimpse(seconds: float) -> void:
	_glimpse = maxf(_glimpse, seconds)
	_grace = maxf(_grace, seconds)


## True while a monster body that is not this director's own showing is on
## screen: the passing figure, the face at the window, the hall scare.
func _other_body_on_screen() -> bool:
	for node in get_tree().get_nodes_in_group("monster_body"):
		if node != _monster and node != _scare_node:
			return true
	return false


## A glimpse at the glass uses up one of the quiet moments: hold the next beat
## off for a while so two scares never land on top of each other.
func pause_beats(seconds: float) -> void:
	_grace = maxf(_grace, seconds)


# ---------------------------------------------------------------- the tiers

func _tier_now() -> int:
	# The night's pressure is spent against the hull, so a clean run still gets
	# stalked harder as the ship is kept whole and the pod fills up.
	var hull := float(_integrity()) - _pressure()
	var tier := 0
	if hull <= float(hunt_integrity):
		tier = 3
	elif hull <= float(close_integrity):
		tier = 2
	elif hull <= float(eye_integrity):
		tier = 1
	return mini(tier, _tier_cap())


## How hard the thing is allowed to come on this night. A run opens with
## shifts where it only watches and shows itself, so the deck is learned before
## anything is hunting through it.
func _tier_cap() -> int:
	var night := _night()
	if night < 2:
		return night_one_cap
	if night < hunt_from_night:
		return later_cap
	return 3


func _night() -> int:
	var day := _day()
	if day == null:
		return 1
	return maxi(1, int(day.get("day")))


func _pressure() -> float:
	return minf(escalation_cap, escalation_per_night * float(_night() - 1))


## A beat gap, shortened a little each night so the thing keeps coming back,
## and stretched on the early nights while it is still only watching.
func _beat(gap_min: float, gap_max: float) -> float:
	var night := _night()
	var factor := 1.0 - minf(beat_shorten_cap, beat_shorten_per_night * float(night - 1))
	if night < hunt_from_night:
		factor *= 1.0 + 0.35 * float(hunt_from_night - night)
	return randf_range(gap_min * factor, gap_max * factor)


func _hunt_speed_now() -> float:
	var walk := hunt_speed + minf(hunt_speed_gain_cap, hunt_speed_gain * float(_night() - 1))
	# An unbroken chase winds it up, second by second, up to just under a sprint.
	return minf(chase_speed_cap, walk + chase_accel * _chase)


func _pick_beat() -> void:
	if _other_body_on_screen() or _glimpse > 0.0:
		_grace = 1.0
		return
	var tier := _tier_now()
	# On a whole hull it is a jumpscare and nothing else: the eyes in a vent, or
	# a body that pops into view and is gone. Nothing of it gets onto the deck.
	if _confined() or tier <= 0:
		if randf() < pop_chance:
			_start_peek()
		else:
			_start_eyes()
		return
	if tier >= 3:
		if randf() < stalk_chance and _integrity() <= stalk_integrity:
			_start_stalk()
			return
		_start_hunt()
		return
	# The 80 to 45 stretch: this is the stage where it shows itself. Once the
	# hull is down to the close stretch it also walks the deck between showings.
	if randf() < stalk_chance and _integrity() <= stalk_integrity:
		_start_stalk()
		return
	_start_peek()


## Is the hull whole enough that the thing may not get out of the walls at all?
## Above the line there is no body on the deck and no climb out of a vent: the
## only thing it does is jump out at the suit for a second.
func _confined() -> bool:
	return _integrity() >= inside_integrity


## Just the eyes: a vent somewhere across the room opens its eyes and the red
## comes up with them. The body never leaves the wall.
func _start_eyes() -> void:
	var vent := _pick_vent(spawn_far_min + 1.0, 22.0)
	if vent == null:
		_grace = _beat(eye_beat_min, eye_beat_max)
		return
	if vent.has_method("force_eyes"):
		vent.call("force_eyes", 3.2)
	# No body leaves the wall here, so the distorted call stays quiet: that
	# sound is only for the moment the thing really comes.
	_set_presence(true)
	_state = "eyes"
	_timer = 3.2


## It shows itself: past a doorway frame, standing in a hall, or, in the close
## stretch, crawling along the wall of a vent or hanging off the ceiling.
## Looking back drives it away; walking up to it is a mistake.
func _start_peek() -> void:
	_show_mode = ""
	_show_vent = null
	var tier := _tier_now()
	# In the close stretch it comes out of the metal itself: down the wall of a
	# vent, or off the ceiling over the suit.
	if tier >= 2 and not _confined():
		var roll := randf()
		if roll < lunge_chance and _start_vent_lunge():
			return
		if roll < lunge_chance + ceiling_chance and _start_ceiling_hang():
			return
	var spot: Variant = _pick_showing()
	if spot == null:
		_start_eyes()
		return
	var showing := spot as Dictionary
	_pop_only = _confined()
	_spawn_at(showing["pos"], showing["up"])
	if not is_instance_valid(_monster):
		_grace = _beat(peek_beat_min, peek_beat_max)
		return
	_play_calling((showing["pos"] as Vector3) + Vector3(0.0, 1.8, 0.0))
	_face_player()
	_scan(false)
	# A ceiling showing in the close stretch does not stare and leave: it hangs
	# there, drops, and comes for the suit.
	if tier >= 2 and (showing["up"] as Vector3).dot(Vector3.DOWN) > 0.8:
		_begin_ceiling_hang()
		return
	_state = "peek"
	_timer = peek_time
	_gaze = 0.0
	_set_presence(true)
	_land_cam(0.25)


## It comes down the wall of a vent: plastered flat to the plate beside the
## slats, it crawls along the metal, then throws itself at the suit. Running
## far enough makes it miss, and then it is gone.
func _start_vent_lunge() -> bool:
	var vent := _pick_lunge_vent()
	if vent == null:
		return false
	var setup := _wall_crawl_spot(vent)
	if setup.is_empty():
		return false
	_show_vent = vent
	_show_along = setup["along"]
	_show_from = setup["from"]
	_monster_up = setup["normal"]
	_spawn_at(_show_from, _monster_up)
	if not is_instance_valid(_monster):
		return false
	# Local +Y straight out of the plate, the body lying along it.
	var aim := _show_from + _show_along
	if aim.distance_to(_show_from) > 0.05:
		_monster.look_at(aim, _monster_up)
	if _monster.has_method("climb"):
		_monster.call("climb", true)
	if _monster.has_method("flare"):
		_monster.call("flare")
	if vent.has_method("force_eyes"):
		vent.call("force_eyes", vent_crawl_time + 1.8)
	_play_calling(_show_from + (setup["normal"] as Vector3) * 0.6)
	_pop_only = false
	_state = "peek"
	_show_mode = "crawl"
	_show_t = 0.0
	_show_to = _show_from + _show_along * vent_crawl_distance
	_set_presence(true)
	_land_cam(0.3)
	return true


## A vent the suit can see down the room: near enough to read, far enough that
## the crawl and the leap both fit in frame.
func _pick_lunge_vent() -> Node3D:
	var player := _player()
	if player == null:
		return null
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return null
	forward = forward.normalized()
	var best: Node3D = null
	var best_score := 0.0
	for node in get_tree().get_nodes_in_group("vent"):
		var vent := node as Node3D
		if vent == null:
			continue
		var flat := Vector3(vent.global_position.x - player.global_position.x, 0.0,
			vent.global_position.z - player.global_position.z)
		var d := flat.length()
		if d < spawn_far_min or d > spawn_far_max + 5.0:
			continue
		var facing := forward.dot(flat / maxf(d, 0.01))
		if facing < 0.45:
			continue
		if not _clear_sight(player.global_position + Vector3(0, 1.3, 0), vent.global_position):
			continue
		var score := facing * (1.0 + 1.0 / (1.0 + absf(d - (spawn_far_min + spawn_far_max) * 0.5)))
		if score > best_score:
			best_score = score
			best = vent
	return best


## Where the flat body lies on the wall around a vent. `from` is the tail end
## of the crawl, `along` runs down the plate, `normal` points into the room.
func _wall_crawl_spot(vent: Node3D) -> Dictionary:
	# The vent's own front is the wall normal, so the crawl stays square to the
	# plate instead of drifting off it.
	var normal := vent.global_transform.basis.z
	normal.y = 0.0
	if normal.length() < 0.05:
		var key := _nearest_node(vent.global_position)
		normal = (WAYPOINTS[key] as Vector3) - vent.global_position
		normal.y = 0.0
	if normal.length() < 0.05:
		return {}
	normal = normal.normalized()
	var along := Vector3(-normal.z, 0.0, normal.x)
	var height := clampf(vent.global_position.y, 1.3, 2.6)
	var face := Vector3(vent.global_position.x, height, vent.global_position.z) + normal * wall_gap
	var from := face - along * (vent_crawl_distance + 0.6)
	var space := _space()
	if space == null:
		return {}
	# The plate past the vent has to be ship metal, and the air in front of it
	# has to be open enough to leap from.
	var probe := face + along * (vent_crawl_distance + 1.8)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe - normal * 1.3))
	if hit.is_empty() or not _is_ship_metal(hit["collider"]):
		return {}
	if not _clear_path(face, normal, 2.2, 1.2):
		return {}
	return {"from": from, "along": along, "normal": normal}


## Straight-line check from the suit's chest to a point, the suit itself left
## out of the test. Metal right at the target is the wall behind it, not a block.
func _clear_sight(from: Vector3, to: Vector3) -> bool:
	var space := _space()
	if space == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var player := _player()
	if player is CollisionObject3D:
		query.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	return from.distance_to(hit["position"]) >= from.distance_to(to) - 0.7


## Ceiling showing: it sticks to the metal over the suit, hangs there a beat,
## then drops and runs.
func _start_ceiling_hang() -> bool:
	if _confined():
		return false
	var spot: Variant = _ceiling_spot()
	if spot == null:
		return false
	var hanging := spot as Dictionary
	_spawn_at(hanging["pos"], hanging["up"])
	if not is_instance_valid(_monster):
		return false
	_play_calling((hanging["pos"] as Vector3) + Vector3(0.0, -1.2, 0.0))
	_begin_ceiling_hang()
	return true


func _begin_ceiling_hang() -> void:
	_state = "peek"
	_show_mode = "hang"
	_show_t = ceiling_hang_time
	_scan(false)
	_face_player()
	_set_presence(true)
	_land_cam(0.25)


func _land_cam(amount: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", amount)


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
	# Out on open deck, never in a vent mouth: the body is never seen coming out
	# of the walls. It is simply there, and then it is not.
	var hall: Variant = _hall_spawn(spawn_far_min, spawn_far_max)
	if hall != null:
		return {"pos": hall as Vector3, "up": Vector3.UP}
	var again: Variant = _hall_spawn(spawn_far_min, spawn_far_max + 6.0)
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
	if not hit.is_empty() and _is_ship_metal(hit["collider"]):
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
		if not _is_ship_metal(hit["collider"]):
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
	if hit.is_empty() or not _is_ship_metal(hit["collider"]):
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


## True when a ray hit the ship's own metal (deck, walls, ceiling, hatches) and
## not a prop. Prop colliders are static bodies too, but the thing never hangs
## itself off a crate, a locker prop or a grow tray.
func _is_ship_metal(collider: Variant) -> bool:
	if not (collider is StaticBody3D):
		return false
	return not (collider as Node).is_in_group("prop_solid")


func _run_peek(delta: float) -> void:
	var player := _player()
	if not is_instance_valid(_monster):
		_retreat(_beat(peek_beat_min, peek_beat_max))
		return

	# The crawl, the leap, the miss and the drop each drive their own body and
	# pose, so they never fall into the stare-and-leave rules below.
	if not _show_mode.is_empty():
		_run_show_anim(delta)
		return

	_face_player()

	# Stare at it and it slips back into the wall.
	var face := _monster.global_position + Vector3(0, 1.9, 0)
	if _monster.has_method("face_point"):
		face = _monster.call("face_point")
	if _is_gazed(face):
		_gaze += delta
		if _gaze >= gaze_despawn:
			# A confined hull does not get a walk off the deck: it pops out.
			_retreat(_beat(peek_beat_min, peek_beat_max), not _pop_only)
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
		_retreat(_beat(peek_beat_min, peek_beat_max), not _pop_only)


## The show animations of the close stretch: crawl along the vent wall, leap,
## miss; or hang on the ceiling, then drop.
func _run_show_anim(delta: float) -> void:
	var player := _player()
	if not is_instance_valid(_monster):
		_finish_show_miss()
		return
	match _show_mode:
		"crawl":
			_show_t += delta
			var crawl_t := clampf(_show_t / maxf(vent_crawl_time, 0.05), 0.0, 1.0)
			# It creeps along the plate toward the slats, head first.
			_monster.global_position = _show_from.lerp(_show_to, smoothstep(0.0, 1.0, crawl_t))
			if crawl_t >= 1.0:
				_begin_leap()
		"leap":
			_show_t += delta
			var leap_t := clampf(_show_t / maxf(vent_leap_time, 0.05), 0.0, 1.0)
			var flight := _show_from.lerp(_show_to, leap_t)
			flight.y = lerpf(_show_from.y, 0.0, leap_t) + sin(leap_t * PI) * vent_leap_arc
			_monster.global_position = flight
			var path := Vector3(_show_to.x - _show_from.x, 0.0, _show_to.z - _show_from.z)
			if path.length() > 0.2:
				_monster.look_at(flight + path.normalized(), Vector3.UP)
			if leap_t >= 1.0:
				_land_lunge()
		"miss":
			_show_t += delta
			if player != null:
				var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
				var here := Vector3(_monster.global_position.x, 0.0, _monster.global_position.z)
				if flat.distance_to(here) > 0.2:
					_monster.look_at(flat, Vector3.UP)
			if _show_t >= vent_miss_time:
				_finish_show_miss()
		"hang":
			_show_t -= delta
			var gap := 99.0
			if player != null:
				var here := _monster.global_position
				var flat := Vector3(player.global_position.x, here.y, player.global_position.z)
				gap = Vector2(player.global_position.x - here.x, player.global_position.z - here.z).length()
				# It creeps along the ceiling over the suit while it hangs.
				if gap > 1.8:
					_monster.global_position = here.move_toward(flat, ceiling_crawl_speed * delta)
			_face_player()
			if _show_t <= 0.0 or gap <= chase_distance:
				_begin_drop()
		"drop":
			_show_t += delta
			var drop_t := clampf(_show_t / maxf(ceiling_drop_time, 0.05), 0.0, 1.0)
			var fall := _show_from.lerp(_show_to, drop_t * drop_t)
			_monster.global_position = fall
			if player != null:
				var aim := Vector3(player.global_position.x, fall.y, player.global_position.z)
				if Vector2(aim.x - fall.x, aim.z - fall.z).length() > 0.2:
					_monster.look_at(aim, Vector3.UP)
			if drop_t >= 1.0:
				_land_cam(0.9)
				_start_chase()


## The crawl is done. It throws itself at where the suit is now.
func _begin_leap() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		_finish_show_miss()
		return
	_monster_up = Vector3.UP
	_show_from = _monster.global_position
	_show_to = Vector3(player.global_position.x, 0.0, player.global_position.z)
	_show_t = 0.0
	_show_mode = "leap"
	if _monster.has_method("climb"):
		_monster.call("climb", false)
	if _monster.has_method("flare"):
		_monster.call("flare")
	if _monster.has_method("leap"):
		_monster.call("leap", vent_leap_time)


## Where the leap comes down. Close enough and it takes the suit; a suit that
## ran far enough sees it hit the deck and miss, and then it is gone.
func _land_lunge() -> void:
	var player := _player()
	_land_cam(0.85)
	if player == null or not is_instance_valid(_monster):
		_finish_show_miss()
		return
	var here := Vector3(_monster.global_position.x, 0.0, _monster.global_position.z)
	_monster.global_position = here
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	if flat.distance_to(here) > 0.15:
		_monster.look_at(flat, Vector3.UP)
	if here.distance_to(flat) <= vent_lunge_hit_radius:
		_start_grapple()
		return
	_show_mode = "miss"
	_show_t = 0.0
	if _monster.has_method("miss"):
		_monster.call("miss")


func _finish_show_miss() -> void:
	var next := _beat(peek_beat_min, peek_beat_max)
	if _tier_now() >= 2:
		next *= close_pace
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_show_mode = ""
	_show_vent = null
	_set_presence(false)
	_state = "idle"
	_grace = next


# ------------------------------------------------------------ rule scares

## The two scares that use the ship's own rules. In the close stretch the thing
## in the walls pulls a room's breaker as the suit walks in, so that room's
## deck lamps die for a few seconds and the suit lamp and its cell are all that
## is left. And a sprint is copied: a moment after the suit starts to run, the
## same boots sound again from behind it. Neither one puts a body on the deck.
func _tick_rule_scares(delta: float, player: CharacterBody3D) -> void:
	_breaker_cd = maxf(0.0, _breaker_cd - delta)
	_echo_cd = maxf(0.0, _echo_cd - delta)
	if _echo_t > 0.0:
		_echo_t -= delta
		if _echo_t <= 0.0:
			_play_echo(player)

	var day := _day()
	var room := ""
	if day != null and day.has_method("room_at_point"):
		room = String(day.call("room_at_point", player.global_position))
	# The room the suit woke up in is not a room it walked into.
	var entered := not _last_room.is_empty() and room != _last_room
	_last_room = room

	var loud := _noise() >= sprint_noise
	var started_run := loud and not _echo_loud
	_echo_loud = loud
	if not _rule_scares_allowed():
		return

	# It pulled the breaker in the walls as the suit walked in.
	if entered and day != null and _breaker_cd <= 0.0 and randf() < breaker_chance:
		if bool(day.call("thing_blackout", room, breaker_seconds)):
			_breaker_cd = randf_range(breaker_cooldown_min, breaker_cooldown_max)

	# The suit's own sprint comes back a moment later from behind it.
	if started_run and _echo_cd <= 0.0:
		if randf() < echo_chance:
			_echo_t = echo_delay
		_echo_cd = randf_range(echo_cooldown_min, echo_cooldown_max)


## Rule scares only run in the close stretch, on a real hull drop, while the
## deck is quiet: no body, no fog lead, no other glimpse, no shift change.
func _rule_scares_allowed() -> bool:
	if _state != "idle" or _tier_now() < 2 or _integrity() > stalk_integrity:
		return false
	if _pod_done() or _integrity() <= 0:
		return false
	if not is_quiet():
		return false
	var day := _day()
	if day != null and bool(day.get("_ending")):
		return false
	# The deck-change effects own the deck lamps while they fade: leave them be.
	var sights := get_parent().get_node_or_null("PresenceSights")
	if sights != null and sights.has_method("is_active") and bool(sights.call("is_active")):
		return false
	return true


## The suit's own boots, copied: the same steps sound a few metres behind it.
func _play_echo(player: Node3D) -> void:
	if player == null or echo_path.is_empty() or not ResourceLoader.exists(echo_path):
		return
	var res: Resource = load(echo_path)
	if not (res is AudioStream):
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return
	var back := -forward.normalized()
	var at := player.global_position + back * echo_distance
	# Keep the copy in the same corridor: stop it short of whatever plate is
	# behind the suit, so it never sounds through a bulkhead.
	var space := _space()
	if space != null:
		var from := player.global_position + Vector3(0.0, 1.2, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, from + back * echo_distance)
		if player is CollisionObject3D:
			query.exclude = [(player as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			at = (hit["position"] as Vector3) - back * 0.45
	at.y = player.global_position.y + 1.1
	var steps := AudioStreamPlayer3D.new()
	steps.name = "EchoSteps"
	steps.stream = res as AudioStream
	steps.volume_db = echo_volume_db
	steps.pitch_scale = randf_range(0.86, 0.95)
	steps.max_distance = 40.0
	steps.unit_size = 6.0
	add_child(steps)
	steps.global_position = at
	steps.finished.connect(steps.queue_free)
	steps.play()


# ------------------------------------------------------------ standing still

## Counts how long the suit has stood in one place. Only a frozen suit (in a
## hold, the finale) or its own boots moving reset the count.
func _tick_still(delta: float, player: CharacterBody3D) -> void:
	if _state == "still":
		return
	var day := _day()
	if day != null and bool(day.get("_ending")):
		_still = 0.0
		return
	if player == null:
		return
	var vel := player.velocity
	if bool(player.get("frozen")) or Vector2(vel.x, vel.z).length() > still_move_speed:
		_still = 0.0
		return
	_still += delta


## Nothing else of the thing is out or about to come out.
func _can_watch_still() -> bool:
	if _state != "idle" or _integrity() <= 0 or _pod_done():
		return false
	if is_instance_valid(_monster) or is_instance_valid(_scare_node):
		return false
	if _preroll >= 0.0 or _scare_lead >= 0.0 or _glimpse > 0.0:
		return false
	return not _other_body_on_screen()


## A suit that will not move. It starts far down the corridor in plain sight,
## creeps closer for as long as the suit stands still, vanishes, and then is
## already in the visor. Step away before the grab and it is gone.
func _start_still_watch() -> void:
	var player := _player()
	if player == null:
		return
	var spot: Variant = _hall_spawn(spawn_far_min + 4.0, spawn_far_max + 4.0)
	if spot == null:
		spot = _hall_spawn(spawn_far_min, spawn_far_max + 8.0)
	if spot == null:
		_still = 0.0
		_grace = maxf(_grace, 4.0)
		return
	_preroll = -1.0
	_scare_lead = -1.0
	_pop_only = false
	_show_mode = ""
	_show_vent = null
	var far: Vector3 = spot as Vector3
	var dir := Vector3(far.x - player.global_position.x, 0.0, far.z - player.global_position.z)
	_still_dist = dir.length()
	_still_dir = dir.normalized() if _still_dist > 0.1 else Vector3(0, 0, -1)
	_spawn_at(far)
	if not is_instance_valid(_monster):
		_still = 0.0
		return
	_monster_up = Vector3.UP
	_scan(false)
	if _monster.has_method("flare"):
		_monster.call("flare")
	_face_player()
	_play_calling(far + Vector3(0.0, 1.8, 0.0))
	_state = "still"
	_still_mode = "run"
	_still_t = still_run_time
	_set_presence(true)
	_land_cam(0.25)


## Broken into hops: each time it runs at the suit for a second, is gone for
## `still_gap_time`, and comes back closer than before, until it is in front.
func _run_still(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	if _still_mode != "feast":
		# One step is enough: the count is broken and it is simply not there.
		var vel := player.velocity
		if Vector2(vel.x, vel.z).length() > still_move_speed:
			_still_break()
			return
	if not is_instance_valid(_monster) and _still_mode != "gone" and _still_mode != "feast":
		_still_break()
		return
	match _still_mode:
		"run":
			_still_t -= delta
			var here := _monster.global_position
			var to := Vector3(player.global_position.x - here.x, 0.0, player.global_position.z - here.z)
			var gap := to.length()
			if gap <= still_grab_distance:
				_still_grab()
				return
			var step := minf(still_approach_speed * delta, gap - still_grab_distance)
			if step > 0.0:
				var ahead := to / maxf(gap, 0.01) * step
				if _clear_path(here + Vector3(0, 1.2, 0), ahead, ahead.length(), ahead.length() - 0.06):
					_monster.global_position = here + ahead
					if gap - step > 0.3:
						_monster.look_at(Vector3(player.global_position.x, 0.0,
							player.global_position.z), Vector3.UP)
			if _still_t <= 0.0:
				_still_vanish(gap)
		"gone":
			_still_t -= delta
			if _still_t <= 0.0:
				_still_reappear()
		"feast":
			_still_t -= delta
			if _still_t <= 0.0:
				_defeat()


func _still_vanish(gap: float) -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_still_mode = "gone"
	_still_t = still_gap_time
	# The next showing lands closer than this one: at least a short hop, and
	# never further than the spot it just left.
	var floor_gap := still_grab_distance + 0.2
	_still_dist = clampf(gap - still_min_hop, floor_gap, maxf(_still_dist, floor_gap))


## It is back, closer than it was a moment ago, in front of the suit if the
## corridor allows it.
func _still_reappear() -> void:
	var player := _player()
	if player == null:
		_still_break()
		return
	var gap := maxf(_still_dist, still_grab_distance + 0.2)
	var at := _still_spot(gap)
	_spawn_at(at)
	if not is_instance_valid(_monster):
		_still_break()
		return
	_monster_up = Vector3.UP
	_scan(false)
	if _monster.has_method("flare"):
		_monster.call("flare")
	_face_player()
	_play_calling(at + Vector3(0.0, 1.8, 0.0))
	_land_cam(0.15)
	_still_mode = "run"
	_still_t = still_run_time


## A point `gap` metres in front of where the suit is looking now, or along the
## line of the first showing when the corridor is shut that way.
func _still_spot(gap: float) -> Vector3:
	var player := _player()
	if player == null:
		return Vector3.ZERO
	var base := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	for cand in [forward, _still_dir]:
		var dir: Vector3 = cand
		dir.y = 0.0
		if dir.length() < 0.01:
			continue
		var at := base + dir.normalized() * gap
		if _clear_sight(player.global_position + Vector3(0, 1.3, 0), at + Vector3(0, 1.3, 0)):
			return at
	return base + forward * gap


## The suit moved: it is gone before it can reach the suit, and the place is
## quiet for a while so the count starts again from zero.
func _still_break() -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_show_mode = ""
	_show_vent = null
	_still_mode = ""
	_set_presence(false)
	_state = "idle"
	_still = 0.0
	_grace = maxf(_grace, still_break_grace)


## It is already in the visor. The suit locks up, and the maw opens.
func _still_grab() -> void:
	var player := _player()
	if player == null:
		_still_break()
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	var at := player.global_position + forward * 1.0
	at.y = 0.0
	_spawn_at(at)
	if not is_instance_valid(_monster):
		_still_break()
		return
	_monster_up = Vector3.UP
	_scan(false)
	if _monster.has_method("flare"):
		_monster.call("flare")
	if _monster.has_method("hold"):
		_monster.call("hold")
	_face_player()
	player.frozen = true
	_face_in_visor(player, 0.95)
	var stare: Vector3 = _visor_stare()
	if player.has_method("force_look_at"):
		player.call("force_look_at", stare)
	var day := _day()
	if day != null and day.has_method("halt"):
		day.call("halt")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 1.0)
	_play_screech(at)
	_play_calling(at + Vector3(0.0, 2.0, 0.0))
	if _monster.has_method("feast"):
		_monster.call("feast", still_feast_time)
	_still_mode = "feast"
	_still_t = still_feast_time
	_set_presence(true)


## Slides the thing so its face - eyes and teeth - sits square in the visor at
## eye level, a short gap in front of the suit. The body hangs below the view.
func _face_in_visor(player: CharacterBody3D, gap: float) -> void:
	if player == null or not is_instance_valid(_monster):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	var want := cam.global_position + forward * gap
	# Turn it upright to look straight back at the suit first, so the face
	# point is measured in the pose it will hold. A hunched or tilted body puts
	# the head somewhere else entirely.
	var to_cam := Vector3(cam.global_position.x - _monster.global_position.x, 0.0,
		cam.global_position.z - _monster.global_position.z)
	if to_cam.length() > 0.05:
		_monster.look_at(_monster.global_position + to_cam.normalized(), Vector3.UP)
	var face: Vector3 = _monster.global_position + Vector3(0.0, 2.7, 0.0)
	if _monster.has_method("face_center"):
		face = _monster.call("face_center")
	_monster.global_position += want - face


## Where the forced stare lands: the face, slightly low so the open maw and its
## teeth are in frame with the eyes.
func _visor_stare() -> Vector3:
	if not is_instance_valid(_monster):
		return Vector3.ZERO
	var point: Vector3 = _monster.global_position + Vector3(0.0, 2.6, 0.0)
	if _monster.has_method("face_center"):
		point = _monster.call("face_center")
	return point + Vector3(0.0, -0.22, 0.0)


## It has been hanging over the suit. It lets go of the ceiling.
func _begin_drop() -> void:
	if not is_instance_valid(_monster):
		_finish_show_miss()
		return
	_monster_up = Vector3.UP
	_show_from = _monster.global_position
	_show_to = Vector3(_show_from.x, 0.0, _show_from.z)
	_show_t = 0.0
	_show_mode = "drop"
	if _monster.has_method("flare"):
		_monster.call("flare")
	if _monster.has_method("drop"):
		_monster.call("drop", ceiling_drop_time)


## Off the wall and after the suit, from wherever it was showing itself.
func _start_chase() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return
	# A whole hull only ever gets a jumpscare: it never drops down and runs.
	if _confined():
		return
	_show_mode = ""
	_show_vent = null
	_pop_only = false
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
	# It has the suit in plain view: the head is already round, so it runs.
	_hunt_phase = "run"
	_seen = true
	_saw_any = true
	_lost = 0.0
	_scan(false)
	_set_presence(true)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.7)


# ------------------------------------------------------------ cabin jumpscare

## The special one, once in a run: the first time the suit leaves the cabin
## picked for this run, the thing is already in the corridor, in the visor.
## Mouth wide, eyes flared, one scream, and then it is gone. It cannot hurt the
## suit and it does not chase. False while anything else is on the deck, so the
## caller can try again on the next quiet frame.
func cabin_jumpscare() -> bool:
	if _state != "idle" or not is_quiet() or _pod_done() or _integrity() <= 0:
		return false
	var player := _player()
	if player == null:
		return false
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	var at := player.global_position + forward * cabin_scare_distance
	at.y = 0.0
	_pop_only = false
	_spawn_at(at)
	if not is_instance_valid(_monster):
		return false
	_monster_up = Vector3.UP
	_scan(false)
	if _monster.has_method("flare"):
		_monster.call("flare")
	if _monster.has_method("devour"):
		_monster.call("devour")
	_face_player()
	# The suit cannot look away for a breath.
	player.frozen = true
	var stare: Vector3 = _monster.global_position + Vector3(0, 2.4, 0)
	if _monster.has_method("face_point"):
		stare = _monster.call("face_point")
	if player.has_method("force_look_at"):
		player.call("force_look_at", stare)
	var day := _day()
	if day != null and day.has_method("halt"):
		day.call("halt")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 1.0)
	_state = "cabin_scare"
	_cabin_t = cabin_scare_time
	_preroll = -1.0
	_scare_lead = -1.0
	_set_presence(true)
	_play_screech(at)
	_play_calling(at + Vector3(0.0, 2.0, 0.0))
	return true


func _run_cabin_scare(delta: float) -> void:
	_cabin_t -= delta
	if is_instance_valid(_monster):
		_face_player()
	if _cabin_t > 0.0:
		return
	# It was never really there. The suit gets its hands back and the room stays.
	var player := _player()
	if player != null:
		player.frozen = false
	var day := _day()
	if day != null and day.has_method("resume"):
		day.call("resume")
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	_set_presence(false)
	_state = "idle"
	_grace = maxf(_grace, cabin_scare_grace)


## The warped bird call. It starts on the same frame as the jumpscare, right
## where the thing lands on the suit.
func _play_calling(at: Vector3) -> void:
	if calling_path.is_empty() or not ResourceLoader.exists(calling_path):
		return
	var res: Resource = load(calling_path)
	if not (res is AudioStream):
		return
	var call_sound := AudioStreamPlayer3D.new()
	call_sound.name = "BirdCall"
	call_sound.stream = res as AudioStream
	call_sound.volume_db = 0.0
	call_sound.max_distance = 40.0
	call_sound.unit_size = 8.0
	add_child(call_sound)
	call_sound.global_position = at
	call_sound.finished.connect(call_sound.queue_free)
	call_sound.play()


func _play_screech(at: Vector3) -> void:
	if cabin_screech_path.is_empty() or not ResourceLoader.exists(cabin_screech_path):
		return
	var res: Resource = load(cabin_screech_path)
	if not (res is AudioStream):
		return
	var scream := AudioStreamPlayer3D.new()
	scream.name = "CabinScream"
	scream.stream = res as AudioStream
	scream.volume_db = 2.0
	scream.max_distance = 34.0
	scream.unit_size = 6.0
	add_child(scream)
	scream.global_position = at + Vector3(0.0, 2.0, 0.0)
	scream.finished.connect(scream.queue_free)
	scream.play()


func _lash() -> void:
	var day := _day()
	if day and day.has_method("damage"):
		day.call("damage", lash_damage)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.9)
	_retreat(_beat(peek_beat_min, peek_beat_max), false)


## The stalk: it is on the deck between beats, walking it quietly after the
## suit. It does not run at a walking suit, but a sprint is heard down the
## spine and turns the stalk straight into a chase.
func _start_stalk() -> void:
	if is_instance_valid(_monster):
		return
	_show_mode = ""
	_show_vent = null
	var spawn: Variant = _hall_spawn(spawn_far_min + 5.0, spawn_far_max + 8.0)
	if spawn == null:
		spawn = _hall_spawn(spawn_far_min, spawn_far_max + 10.0)
	if spawn == null:
		spawn = _far_waypoint()
	_pop_only = false
	_spawn_at(spawn as Vector3)
	if not is_instance_valid(_monster):
		_grace = _beat(peek_beat_min, peek_beat_max)
		return
	_chase = 0.0
	_hunt_time = hunt_timeout
	_path = PackedVector3Array()
	_repath = 0.0
	_hunt_phase = "track"
	_seen = false
	_saw_any = false
	_lost = 0.0
	_stalk_t = stalk_time
	_lure_time = 0.0
	_scan(true)
	_state = "stalk"
	_set_presence(true)


func _run_stalk(delta: float) -> void:
	if not is_instance_valid(_monster):
		_retreat(_beat(grace_after_peek, grace_after_hunt))
		return
	var player := _player()
	if player == null:
		return
	_stalk_t -= delta
	var here := _monster.global_position
	var gap := here.distance_to(player.global_position)

	# A sprint is heard down the spine: it comes for the suit at once. A bolt it
	# is walking to keeps its attention, so only a close sprint turns it then.
	var hear := stalk_hear_range
	if _lure_time > 0.0:
		hear *= 0.35
	if _noise() >= sprint_noise and gap <= hear:
		_lure_time = 0.0
		_start_chase()
		return
	# Walk right up to it and it has the suit.
	if gap <= chase_distance:
		_lure_time = 0.0
		_start_chase()
		return

	# A thrown bolt is a clang on the deck: it walks over to look while it lasts.
	if _lure_time > 0.0:
		_lure_time -= delta
		_follow_to(delta, stalk_speed, _lure_pos)
		if Vector2(here.x - _lure_pos.x, here.z - _lure_pos.z).length() <= 1.4:
			_lure_time = 0.0
			_scan(true)
	else:
		_scan(true)
		_follow(delta, stalk_speed)

	if _stalk_t <= 0.0:
		_lure_time = 0.0
		_retreat(_beat(grace_after_peek, grace_after_hunt))


## A clang on the deck: a bolt the suit threw. Anything already out on the
## deck goes to look at it, so the suit can walk away while it does.
func hear_noise(at: Vector3, radius: float = 16.0) -> void:
	if _state == "over" or _state == "dying" or _state == "finale":
		return
	if not is_instance_valid(_monster):
		return
	var player := _player()
	if player == null:
		return
	if player.global_position.distance_to(at) > radius:
		return
	if _state != "stalk" and _state != "hunt":
		return
	_lure_pos = at
	_lure_time = lure_time
	_repath = 0.0


## It comes for the suit down the room graph, out of a vent or out of a hall.
func _start_hunt() -> void:
	if is_instance_valid(_monster):
		return
	_show_mode = ""
	_show_vent = null

	# On the hunt tier it sometimes comes off the ceiling over the suit instead
	# of walking the deck: it hangs, drops, and the run is on.
	if _tier_now() >= 3 and not _confined() and randf() < hunt_ceiling_chance:
		var spot: Variant = _ceiling_spot()
		if spot != null:
			var hanging := spot as Dictionary
			_spawn_at(hanging["pos"], hanging["up"])
			if is_instance_valid(_monster):
				_chase = 0.0
				_hunt_time = hunt_timeout
				_play_calling((hanging["pos"] as Vector3) + Vector3(0.0, -1.2, 0.0))
				_begin_ceiling_hang()
				return

	# It walks in on its own feet, never out of a vent mouth: first choice is
	# down the corridor in front of the suit, then further off, and the far end
	# of the deck if the ship gives it nothing. Never on top of the suit.
	var spawn: Variant = _hall_spawn(spawn_far_min, spawn_far_max)
	if spawn == null:
		spawn = _hall_spawn(spawn_far_min * 0.8, spawn_far_max + 7.0)
	if spawn == null:
		spawn = _far_waypoint()

	_pop_only = false
	_spawn_at(spawn as Vector3)
	_chase = 0.0
	_hunt_time = hunt_timeout
	_path = PackedVector3Array()
	_repath = 0.0
	_hunt_phase = "track"
	_seen = false
	_saw_any = false
	_lost = 0.0
	_scan(false)
	_face_player()
	_state = "hunt"
	_set_presence(true)


## It comes for the suit, and it does not stand about while it does. Three
## beats: it walks the deck after the suit, it catches sight and the head comes
## round, and then it runs. Lose it and it walks on, sweeping the room, until
## the deck gives it nothing and it goes back through a vent.
func _run_hunt(delta: float) -> void:
	if not is_instance_valid(_monster):
		_retreat(_beat(grace_after_peek, grace_after_hunt))
		return

	var player := _player()
	if player == null:
		return

	_seen = _can_see(player)
	if _seen:
		_saw_any = true
		_lost = 0.0
	else:
		_lost += delta

	match _hunt_phase:
		"track":
			# Walking the deck after the noise. The head turns as it goes. A
			# thrown bolt pulls it over to look for as long as the clang lasts.
			if _lure_time > 0.0:
				_lure_time -= delta
				_follow_to(delta, track_speed, _lure_pos)
			else:
				_follow(delta, track_speed)
			if _seen and _lure_time <= 0.0:
				_begin_sight()
		"sight":
			# Caught. It keeps creeping in while the skull comes round to the
			# suit, and then it runs. A beat, not a stop.
			_sight_left -= delta
			_follow(delta, track_speed * 0.4)
			if _sight_left <= 0.0:
				_hunt_phase = "run"
		"run":
			if _seen and _step_toward(delta, player.global_position):
				pass
			else:
				# A corridor took the suit out of sight: back to walking the deck
				# after it, still moving the whole time.
				_hunt_phase = "track"
				_follow(delta, track_speed)

	_chase += delta

	if _monster.global_position.distance_to(player.global_position) <= contact_radius:
		# It has the suit: a hold to break, never a cutscene.
		_start_grapple()
		return

	_hunt_time -= delta
	# A chase it cannot finish turns into the search: it walks the deck looking
	# around, and then leaves through a vent. It never stops to think about it.
	var blind := _lost >= lost_time * 2.0
	var nothing := not _saw_any and _hunt_time <= hunt_timeout * 0.55
	if _hunt_time <= 0.0 or blind or nothing:
		_hunt_phase = "track"
		_retreat(_beat(grace_after_peek, grace_after_hunt))


## Walks the deck after the suit. The waypoint path is re-planned every few
## frames against where the suit is now, so it keeps up with a suit that moves.
func _follow(delta: float, speed: float) -> void:
	var player := _player()
	if player == null:
		return
	_follow_to(delta, speed, player.global_position)


## Walks the deck toward a point. The waypoint path is re-planned every few
## frames against where the target is now, so it keeps up with a suit that moves.
func _follow_to(delta: float, speed: float, target: Vector3) -> void:
	if not is_instance_valid(_monster):
		return
	_repath -= delta
	if _repath <= 0.0 or _path.is_empty():
		_repath = 0.45
		var from := _nearest_node(_monster.global_position)
		var to := _nearest_node(target)
		_path = _astar.get_point_path(int(_ids[from]), int(_ids[to]))
		# The path starts with the waypoint it is standing on. Walking back to
		# that point after every repath made it pace in place just past the
		# first node, so start on the next one.
		_path_i = 1 if _path.size() > 1 else 0
	var pace := minf(chase_speed_cap, speed + chase_accel * _chase)
	_move_along(delta, pace)


func _move_along(delta: float, speed: float) -> void:
	if _path.is_empty():
		return

	var step := speed * delta
	var target: Vector3 = _path[_path_i]
	var to := target - _monster.global_position
	to.y = 0.0

	while to.length() <= step and _path_i < _path.size() - 1:
		_path_i += 1
		step -= to.length()
		target = _path[_path_i]
		to = target - _monster.global_position
		to.y = 0.0

	var room := to.length()
	if room > 0.001:
		var travel := minf(step, room)
		room -= travel
		_monster.global_position += to.normalized() * travel
		# Only turn while there is deck left to cross: landing exactly on the
		# waypoint and then looking at it is a same-position look_at error.
		if room > 0.05:
			_monster.look_at(Vector3(target.x, 0.0, target.z), Vector3.UP)

	# The last point of the path is where the suit was standing. Arriving there
	# means planning again at once, so it crosses the deck instead of pacing on
	# the one spot it has reached.
	if _path_i >= _path.size() - 1 and room <= 0.45:
		_repath = 0.0


## Straight at the suit, once it really has been seen. A short ray ahead keeps
## it out of the plating; if the way is shut it says so, and the caller falls
## back on the deck path.
func _step_toward(delta: float, target: Vector3) -> bool:
	var here := _monster.global_position
	var to := Vector3(target.x - here.x, 0.0, target.z - here.z)
	var dist := to.length()
	if dist < 0.01:
		return true
	var dir := to / dist
	var step := _hunt_speed_now() * delta
	var ahead := dir * (step + 0.65)
	if not _clear_path(here + Vector3(0, 1.2, 0), ahead, ahead.length(), ahead.length() - 0.06):
		return false
	_monster.global_position = here + dir * minf(step, dist)
	if dist > 0.25 and absf(dir.dot(Vector3.UP)) < 0.9:
		_monster.look_at(Vector3(target.x, 0.0, target.z), Vector3.UP)
	return true


## It has seen the suit: the body turns square to it, and the head comes round
## on top of that. The walk carries on while it happens.
func _begin_sight() -> void:
	_hunt_phase = "sight"
	_sight_left = sight_time
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return
	var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var here := Vector3(_monster.global_position.x, 0.0, _monster.global_position.z)
	if flat.distance_to(here) > 0.2:
		_monster.look_at(flat, Vector3.UP)


## Can it see the suit from where it stands? A straight line at chest height,
## with the suit's own body left out of the test.
func _can_see(player: Node3D) -> bool:
	if not is_instance_valid(_monster) or player == null:
		return false
	var space := _space()
	if space == null:
		return false
	var from := _monster.global_position + Vector3(0, 1.7, 0)
	var to := player.global_position + Vector3(0, 1.1, 0)
	if from.distance_to(to) > sight_range:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to)
	if player is CollisionObject3D:
		query.exclude = [(player as CollisionObject3D).get_rid()]
	return space.intersect_ray(query).is_empty()


## True while the skull is sweeping the room instead of tracking the suit.
func _scan(on: bool) -> void:
	if is_instance_valid(_monster) and _monster.has_method("scan"):
		_monster.call("scan", on)


# ------------------------------------------------------------------- grab

func _start_grapple() -> void:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return

	_show_mode = ""
	_show_vent = null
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
		day.call("_show_banner", Lang.t("TORN FREE   —   %d x %s spent") % [escape_cost, Lang.t(pick)],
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
	var player := _player()
	if is_instance_valid(_monster):
		_monster_up = Vector3.UP
		_face_in_visor(player, 0.95)
		if _monster.has_method("feast"):
			_monster.call("feast", 1.25)
		elif _monster.has_method("devour"):
			_monster.call("devour")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 1.0)
	await get_tree().create_timer(1.25).timeout
	if _state == "dying":
		_defeat()


# ------------------------------------------------------------- the last choice

## The pod is finished. The suit gets a moment to decide: press E and climb in,
## or get out of sight behind the pod. Either way the thing is on its way, and
## the shift clock is stopped while it comes.
func _start_finale() -> void:
	_state = "finale"
	_finale = "choice"
	_finale_t = choose_time
	_preroll = -1.0
	_scare_lead = -1.0
	_grace = 9999.0
	_hide_prompt()
	if is_instance_valid(_scare_node):
		_scare_node.queue_free()
	_scare_node = null
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	var day := _day()
	if day != null and day.has_method("halt"):
		day.call("halt")
	if day != null and day.has_method("_show_banner"):
		day.call("_show_banner", Lang.t("ESCAPE POD READY   —   [E] ENTER, OR HIDE BEHIND IT"),
			Color(0.72, 0.85, 1.0))
	_set_presence(true)


func _run_finale(delta: float) -> void:
	var player := _player()
	var pod := _pod()
	if player == null or pod == null:
		return
	_update_finale_prompt(player, pod)

	match _finale:
		"choice":
			_finale_t -= delta
			var dist := Vector2(player.global_position.x - pod.global_position.x,
				player.global_position.z - pod.global_position.z).length()
			# Hiding or walking away is the answer "not entering": the thing
			# starts for the pod at once. Standing on the spot, the time runs out.
			if _hidden(player, pod) or dist > enter_radius + 1.2 or _finale_t <= 0.0:
				_start_coming(pod)
		"coming":
			_advance_finale_walk(delta, player, pod)
		"board":
			_run_board(delta, player, pod)
		"launch":
			_finale_t -= delta
			if _finale_t <= 0.0:
				_win_finale()


## The thing comes in through the dock door, around the pod, and stops at the
## hatch. It is not looking for the suit: it is looking for the pod.
func _start_coming(pod: Node3D) -> void:
	_finale = "coming"
	var hatch := pod.global_position + pod.global_transform.basis.z.normalized() * 1.9
	hatch.y = 0.0
	_finale_path = PackedVector3Array([
		Vector3(9.0, 0.0, 2.0),     # the dock corridor
		Vector3(14.0, 0.0, 2.0),    # the dock door
		Vector3(16.9, 0.0, 2.0),
		Vector3(16.9, 0.0, 5.2),
		hatch,
	])
	_finale_i = 1
	_spawn_at(_finale_path[0])
	_scan(true)
	if is_instance_valid(_monster):
		_monster.look_at(_finale_path[1], Vector3.UP)


func _advance_finale_walk(delta: float, player: Node3D, pod: Node3D) -> void:
	if not is_instance_valid(_monster):
		_defeat()
		return
	var step := final_walk_speed * delta
	while step > 0.0 and _finale_i < _finale_path.size():
		var target: Vector3 = _finale_path[_finale_i]
		var to := target - _monster.global_position
		to.y = 0.0
		var dist := to.length()
		if dist <= step:
			_monster.global_position = target
			step -= dist
			_finale_i += 1
		else:
			_monster.global_position += to / dist * step
			if dist > 0.15:
				_monster.look_at(target, Vector3.UP)
			step = 0.0

	if _finale_i >= _finale_path.size():
		# At the hatch. A suit out of sight behind the pod was never seen, so
		# the pod is what it takes. Anywhere else, it takes the suit.
		if _hidden(player, pod):
			_start_board(pod)
		else:
			_start_finale_eat()


## It pulls itself through the hatch and is gone inside. Leave cover before it
## is in and it gives up the pod for the suit instead.
func _start_board(pod: Node3D) -> void:
	_finale = "board"
	_finale_t = board_time
	_scan(false)
	if not is_instance_valid(_monster):
		_start_launch(pod)
		return
	_board_from = _monster.global_position
	_board_to = Vector3(pod.global_position.x, 0.0, pod.global_position.z)
	if Vector2(_board_to.x - _board_from.x, _board_to.z - _board_from.z).length() > 0.15:
		_monster.look_at(_board_to, Vector3.UP)


func _run_board(delta: float, player: Node3D, pod: Node3D) -> void:
	if not is_instance_valid(_monster):
		_start_launch(pod)
		return
	_finale_t -= delta
	var t := clampf(1.0 - _finale_t / maxf(board_time, 0.05), 0.0, 1.0)
	if t < 0.7 and not _hidden(player, pod):
		_start_finale_eat()
		return
	_monster.global_position = _board_from.lerp(_board_to, t) + Vector3(0.0, 1.1 * ease(t, 0.5), 0.0)
	_monster.scale = Vector3.ONE * lerpf(1.0, 0.08, smoothstep(0.55, 1.0, t))
	if t >= 1.0:
		_monster.queue_free()
		_monster = null
		_start_launch(pod)


func _start_launch(pod: Node3D) -> void:
	_finale = "launch"
	_finale_t = launch_time
	if pod.has_method("launch_away"):
		pod.call("launch_away")
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.85)


## The one way a run is won: the thing is in the pod, the pod leaves with it,
## and the suit is still on the deck, alive.
func _win_finale() -> void:
	if _state == "over":
		return
	_state = "over"
	_finale = ""
	_hide_prompt()
	_set_presence(false)
	var player := _player()
	if player != null:
		player.frozen = true
	_hold()
	_card(Lang.t("IT LEFT IN THE POD"), _run_line(), Lang.t("[R]  RUN IT AGAIN"))


## The suit chose to enter the pod. The thing was already inside it.
func enter_pod() -> void:
	if _state != "finale" or _finale == "eat" or _finale == "board" or _finale == "launch":
		return
	_finale = "eat"
	_hide_prompt()
	var player := _player()
	if player == null:
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	var at := player.global_position + forward * 1.05
	at.y = 0.0
	_spawn_at(at)
	_face_player()
	if is_instance_valid(_monster):
		_play_calling(at + Vector3(0.0, 2.0, 0.0))
	_final_hold()


## It was at the hatch and the suit was not behind the pod. It crosses the dock
## in one bound and is on the suit before it can turn.
func _start_finale_eat() -> void:
	_finale = "eat"
	_hide_prompt()
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		_defeat()
		return
	_scan(false)
	_face_player()
	if _monster.has_method("flare"):
		_monster.call("flare")
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, 1)
	forward = forward.normalized()
	var to := player.global_position + forward * 1.05
	to.y = 0.0
	_play_calling(to + Vector3(0.0, 2.0, 0.0))
	var tw := create_tween()
	tw.tween_property(_monster, "global_position", to, 0.35) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(_final_hold)


func _final_hold() -> void:
	if _state != "finale" or _finale != "eat":
		return
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		_defeat()
		return
	_monster_up = Vector3.UP
	_face_in_visor(player, 0.95)
	if _monster.has_method("flare"):
		_monster.call("flare")
	if _monster.has_method("feast"):
		_monster.call("feast", 1.25)
	elif _monster.has_method("devour"):
		_monster.call("devour")
	player.frozen = true
	var stare: Vector3 = _visor_stare()
	if player.has_method("force_look_at"):
		player.call("force_look_at", stare)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 1.0)
	_set_presence(true)
	await get_tree().create_timer(1.25).timeout
	if _state == "finale" and _finale == "eat":
		_defeat()


## True when the suit is in the pocket of deck behind the pod, out of sight of
## the dock door and the hatch.
func _hidden(player: Node3D, pod: Node3D) -> bool:
	if player == null or pod == null:
		return false
	if pod.has_method("is_behind"):
		return bool(pod.call("is_behind", player.global_position))
	return false


func _near_pod(player: Node3D, pod: Node3D) -> bool:
	return Vector2(player.global_position.x - pod.global_position.x,
		player.global_position.z - pod.global_position.z).length() <= enter_radius


func _update_finale_prompt(player: Node3D, pod: Node3D) -> void:
	if _finale == "eat" or _finale == "launch":
		_hide_prompt()
		return
	if _hidden(player, pod):
		_show_line(Lang.t("HIDDEN BEHIND THE POD     —     STAY STILL"))
	elif _finale != "board" and _near_pod(player, pod):
		_show_line(Lang.t("[E]  Enter the pod"))
	else:
		_hide_prompt()


func _try_enter_pod() -> void:
	if _finale == "eat" or _finale == "board" or _finale == "launch":
		return
	var player := _player()
	var pod := _pod()
	if player == null or pod == null:
		return
	if _near_pod(player, pod) and not _hidden(player, pod):
		enter_pod()

# ----------------------------------------------------------- defeat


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

	_card(Lang.t("SUIT SIGNAL LOST"), _run_line(), Lang.t("[R]  RUN IT AGAIN"))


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
	return Lang.t("DAY %d     HULL %d     %d/%d JOBS") % [d, integrity, done, total]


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

	_prompt = _label(Lang.t("IT HAS YOU     —     MASH  [E]     (costs 1 material)"), 20,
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
	_prompt.text = Lang.t("IT HAS YOU     —     MASH  [E]     (costs 1 material)")
	_bar.value = 0
	_bar.visible = true
	_prompt_layer.visible = true


## One line of text in the grab prompt's place, with the mash bar hidden.
func _show_line(text: String) -> void:
	_prompt.text = text
	_bar.visible = false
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
		day.call("_show_banner", Lang.t("IT TOOK SOMETHING   —   %s") % Lang.t(took),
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
	# On a whole hull it never came onto the deck, so there is nothing to walk
	# off it: it is gone as soon as the glimpse ends.
	if _confined():
		_finish_leave()
		return
	_leave_phase = "wander"
	_leave_t = randf_range(leave_wander_time * 0.6, leave_wander_time * 1.4)
	_leave_wait = 0.3
	_leave_vent = null
	_leave_from = _monster.global_position
	_leave_to = _leave_from
	# Hunting around rather than staring at the suit: the skull sweeps the room.
	_scan(true)
	_state = "leave"
	_path = PackedVector3Array()


func _run_leave(delta: float) -> void:
	if not is_instance_valid(_monster) or _leave_phase.is_empty():
		_finish_leave()
		return

	# The suit walks in on it while it is on its way out. Walking away is worth
	# nothing next to a suit in reach: it drops the retreat and comes.
	if _leave_turn_back():
		return

	match _leave_phase:
		"wander":
			# It looks around while it walks: the body turns to each new place it
			# wants to check, the skull sweeps the room, and it never stands still.
			_leave_t -= delta
			_leave_wait -= delta
			var arrived := _leave_walk(delta, _leave_to, leave_wander_speed)
			if arrived or _leave_wait <= 0.0:
				_leave_wait = randf_range(0.7, 1.4)
				_leave_to = _search_point()
			if _leave_t <= 0.0:
				_begin_vent()
				return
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


## It is on its way out and the suit comes close. Every frame of the search and
## every frame of the climb checks this, so a body already pulling itself
## through the slats drops back down and runs instead.
func _leave_turn_back() -> bool:
	var player := _player()
	if player == null or not is_instance_valid(_monster):
		return false
	var here := _monster.global_position
	var to := Vector3(player.global_position.x - here.x, 0.0, player.global_position.z - here.z)
	if to.length() > turn_back_radius:
		return false

	# Whole again and on its feet: a body that was shrinking into the vent has
	# to be full size to run.
	_monster.scale = Vector3.ONE
	_monster_up = Vector3.UP
	if _leave_phase == "climb" and _leave_vent != null and is_instance_valid(_leave_vent):
		here = _vent_mouth(_leave_vent)
	_monster.global_position = Vector3(here.x, 0.0, here.z)
	_leave_vent = null
	_leave_phase = ""
	_scan(false)

	_state = "hunt"
	_hunt_phase = "run"
	_hunt_time = hunt_timeout
	_seen = true
	_saw_any = true
	_lost = 0.0
	_repath = 0.0
	_path = PackedVector3Array()
	_set_presence(true)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("land"):
		cam.call("land", 0.6)
	return true


## Picks the vent it goes back through: the nearest one it can walk to from
## here. Null means nowhere close enough, and then it is simply gone.
func _begin_vent() -> void:
	_scan(false)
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
	_scan(false)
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
	for i in 8:
		var angle := randf() * TAU
		var dist := randf_range(leave_search_radius * 0.35, leave_search_radius)
		var at := here + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var dir := Vector3(at.x - here.x, 0.0, at.z - here.z)
		if _clear_path(here + Vector3(0, 0.9, 0), dir, dir.length(), dir.length()):
			return at
	# Nothing open around it: walk to the middle of the room it is standing in,
	# which it can always reach from a wall. It still never stands still.
	return WAYPOINTS[_nearest_node(here)] as Vector3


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

	if _glimpse > 0.0 or _other_body_on_screen():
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
	if _other_body_on_screen() or _glimpse > 0.0:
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


func _pod() -> Node3D:
	return get_tree().get_first_node_in_group("escape_pod") as Node3D


func _pod_done() -> bool:
	var pod := _pod()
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
