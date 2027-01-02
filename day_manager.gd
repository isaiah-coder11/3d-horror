extends Node
## Daily task loop. Every room has one job per day; when night falls, hull
## integrity drops by 10 for each night where any job was left undone.
##
## The deck itself is dealt out each shift: a room's lamps can fail and leave it
## to the suit lamp, and from the third day the hull can be torn open somewhere
## that bleeds integrity until it is welded. Faults also open on a timer: a wall
## panel that has to be cranked shut before its countdown runs out, or the hull
## pays. Rules of the ship, learned from the logs and the writing on the walls,
## land in the side panel and stay there.
##
## Controls: stand next to a task marker and press E; F on the suit lamp.

@export var starting_integrity := 100
@export var night_penalty := 10
@export var day_length := 180.0
## The first shift is longer: it carries the opening and the rules hints, so it
## gets more time to learn the deck.
@export var first_day_length := 270.0

## The rules of the ship, learned by playing. There is no manual card before the
## shift: each line comes up once the deck has shown the suit the thing it talks
## about, and stays until the suit has really done the thing it asks for. The
## first five ask for an action; from `TUTORIAL_RULES_FROM` on they are rules
## that wait for the deck to show them (a nightfall, a low hull, a fault, a new
## night, a nearly full pod). A rule never waits on an earlier rule: whichever
## rule the deck has shown comes up next, and a skipped one keeps its place
## until its own fact lands.
const TUTORIAL := [
	{"text": "W A S D  to walk   ·   mouse to look   ·   SHIFT to run\nRunning is loud: the thing in the walls hears your boots and comes sooner. Walk to stay quiet."},
	{"text": "F turns the suit lamp on and off. The cell drains while it burns and only a Battery Pack fills it — press B to fit one"},
	{"text": "Press  E  at a wall locker to take its material. Materials go to the job that needs them, or straight into the pod"},
	{"text": "Press  E  at the work station in this room to hand in the material it lists. Each finished job makes 3 pod parts"},
	{"text": "All 4 jobs in a shift make 1 Pod Pack. Load parts and packs at the ESCAPE POD in the DOCK with E"},
	{"text": "Press  Q  to throw a Bolt Pack. The clang pulls the thing over to look at it, so walk away while it does"},
	{"text": "Each job left undone costs 10 hull at nightfall. At 0 hull the run is over."},
	{"text": "At 80 hull and above the thing stays in the walls and only shows itself. Below 80 it shows itself in the halls, then chases, then hunts. If it grabs you, mash E to break free — each break costs 1 material, and with nothing to give the run is over."},
	{"text": "Now and then a fault opens somewhere on the deck. Walk to its flashing panel and press E on it until it is fixed: the fix pays 2 pod parts. Leave it too long and the hull pays."},
	{"text": "A Battery Pack also seals a hull breach. The lockers hold less spare stock every shift. With a flat cell the bulb keeps a faint, hard flicker, not enough to light a room."},
	{"text": "When the pod is full the thing comes for it: stay out and hide behind the pod. Climb in and it is already there."},
]
## Steps from here on are rules that wait for the deck to show them.
const TUTORIAL_RULES_FROM := 5
## Seconds a rule line stays up once it has come up.
const TUTORIAL_RULE_HOLD := 9.0

## The room nodes that carry the deck lamps, keyed by the name the HUD uses.
const ROOM_NODES := {
	"COCKPIT": "Cockpit",
	"BIO PLANT": "Bio",
	"DOCK": "Dock",
	"REACTOR": "Reactor",
	"SPINE": "Spine",
}

## Where a breach can tear through: on the inner face of a room's wall, and the
## way it faces into the room. They live in the room nodes' own space, so they
## stay on the plate while the ship turns under the stars.
const BREACH_SPOTS := {
	"SPINE": {"at": Vector3(-3.94, 0.0, -6.0), "yaw": 90.0},
	"COCKPIT": {"at": Vector3(-7.94, 0.0, -22.6), "yaw": 90.0},
	"BIO PLANT": {"at": Vector3(-27.94, 0.0, 2.0), "yaw": 90.0},
	"DOCK": {"at": Vector3(31.94, 0.0, 4.0), "yaw": -90.0},
	"REACTOR": {"at": Vector3(9.94, 0.0, 28.0), "yaw": -90.0},
}

## Where a ship fault can open: the same kind of wall face as a breach, in the
## room's own space. Each carries the panel's title, how long it stays open,
## what the hull pays if nobody fixes it, how many lever pulls it takes, and
## whether letting it run out also kills the room's lamps.
const FAULT_SPOTS := {
	"SPINE": {"at": Vector3(3.92, 0.0, 6.0), "yaw": -90.0, "title": "BREAKER TRIP",
		"seconds": 30.0, "hull": 5, "cranks": 3, "blackout": true},
	"COCKPIT": {"at": Vector3(7.92, 0.0, -24.0), "yaw": -90.0, "title": "SENSOR DRIFT",
		"seconds": 34.0, "hull": 4, "cranks": 2, "blackout": false},
	"BIO PLANT": {"at": Vector3(-19.25, 0.0, -6.92), "yaw": 0.0, "title": "O2 SCRUBBER STALL",
		"seconds": 30.0, "hull": 5, "cranks": 3, "blackout": false},
	"DOCK": {"at": Vector3(17.75, 0.0, -5.92), "yaw": 0.0, "title": "AIRLOCK SEAL FAULT",
		"seconds": 28.0, "hull": 6, "cranks": 4, "blackout": false},
	"REACTOR": {"at": Vector3(9.92, 0.0, 31.0), "yaw": -90.0, "title": "COOLANT LEAK",
		"seconds": 26.0, "hull": 7, "cranks": 4, "blackout": false},
}

const BREACH := preload("res://hull_breach.gd")
const FAULT := preload("res://ship_fault.gd")
const BLACKOUT := 0.16          # what is left of a lamp's light when a room goes dark
const BREACH_NIGHT_EVERY := 3   # from here on, every third night tears the hull
const FAULT_FIRST := 38.0       # seconds into a shift before the first fault
const FAULT_GAP_MIN := 34.0     # seconds between fault chances after it
const FAULT_GAP_MAX := 58.0
const FAULT_CHANCE := 0.7       # not every chance opens a fault

## Spare stock the fabricator puts back in the wall lockers, by the first day it
## applies. Job lockers always hold exactly the units their job spends; these
## are the units on top, and they shrink by one every two shifts. From day 9 on
## there is nothing past the job stock: a breach has to be paid for with a job's
## own parts, and the suit lamp runs on whatever cell it still holds.
const SPARE_STOCK := [
	[1, {"Battery Pack": 2, "Bolt Pack": 1, "Coolant Cell": 1, "O2 Canister": 1, "Panel Latch": 1}],
	[3, {"Battery Pack": 2, "Bolt Pack": 1, "O2 Canister": 1, "Panel Latch": 1}],
	[5, {"Battery Pack": 1, "Bolt Pack": 1, "Panel Latch": 1}],
	[7, {"Battery Pack": 1}],
	[9, {}],
]

## The best shift score of this run, kept for the whole session: a number to beat.
static var best_score := 0
static var best_day := 0

var integrity := 100
var day := 1
var time_left := 0.0

var _tasks: Array[Node] = []
var _spots: Array[Node] = []
var _bar: ProgressBar
var _pct: Label
var _fill: StyleBoxFlat
var _status: Label
var _prompt: Label
var _banner: Label
var _banner_queue: Array = []     # [text, colour] alerts waiting their turn
var _task_list: VBoxContainer
var _tool_list: VBoxContainer
var _side_sig := "<none>"
var _banner_timer := 0.0
var _nearest: Node = null
var _ending := false
var _room_label: Label
var _room_now := ""
var _hint: Label
var _tut_step := 0
var _tut_walked := 0.0
var _tut_wait := 0.0
var _tut_from := Vector3.ZERO
var _rule_facts: Dictionary = {}   # what the deck has already shown the suit
var _rule_shown: Dictionary = {}   # rule hints that have already been up
var _rule_on := false              # a rule line is on the hint bar now
var _systems: Label
var _title: Label
var _tasks_head: Label
var _tools_head: Label
var _rules: Array[String] = []
var _stock_rooms: Dictionary = {}     # material -> the rooms whose lockers hold it
var _lamps: Dictionary = {}           # HUD room -> that room's deck lamps
var _dark_room := ""
var _thing_dark_room := ""            # room whose breaker the thing in the walls pulled
var _thing_dark_t := 0.0              # seconds until those lamps come back
var _breach: Node = null
var _breach_bleed := 0.0
var _fault: Node = null
var _fault_timer := 0.0
var _last_fault_room := ""
var _pack_day := 0          # the last shift whose Pod Pack was handed over
var halted := false   # the shift clock stops while a grab or a run end is on screen


func _ready() -> void:
	add_to_group("day_manager")
	integrity = starting_integrity
	time_left = _shift_length()
	_build_hud()
	Lang.changed.connect(_retranslate)
	_hint.text = tutorial_line()
	await get_tree().process_frame
	_tasks = get_tree().get_nodes_in_group("task")
	_spots = get_tree().get_nodes_in_group("interactable")
	_index_stock()
	_index_lamps()
	_provision_lockers()
	_fault_timer = randf_range(FAULT_FIRST, FAULT_FIRST + 12.0)
	_refresh()


func _process(delta: float) -> void:
	_tick_banner(delta)
	_tick_thing_dark(delta)

	_update_room()

	if halted or _ending:
		return

	time_left = maxf(0.0, time_left - delta)
	_update_nearest()
	_tutorial_tick(delta)
	_award_pod_pack()
	_refresh()
	_tick_breach(delta)
	_tick_fault(delta)

	# A shift can be clocked off early, but not while the suit is still holding
	# what the pod takes: pod parts, or the Pod Pack a full shift of jobs leaves.
	# Ending the night the moment the last job finishes would make the pod
	# unreachable.
	var all_done := _tasks.size() > 0 and _completed() == _tasks.size() \
		and _carried() == 0 and _material_count("Pod Pack") == 0
	if time_left <= 0.0 or (all_done and time_left < _shift_length() - 5.0):
		_end_day()


func _unhandled_input(event: InputEvent) -> void:
	if halted or _ending:
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_E and _nearest != null:
		_nearest.interact()
		_nearest = null
		_prompt.text = ""
		_refresh()


## Called by the monster director: the clock and the E key stop while the thing
## has hold of the suit, and stay stopped once the run is over.
func halt() -> void:
	halted = true
	_prompt.text = ""


func resume() -> void:
	halted = false


## Called by the monster when it lashes out, or when a struggle is broken.
func damage(amount: int) -> void:
	integrity = maxi(0, integrity - amount)
	_refresh()


func _update_nearest() -> void:
	_nearest = null
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		_prompt.text = ""
		return

	# Tasks, the pod site and every wall locker answer to the same E press.
	var best := 1e9
	for spot in _spots:
		# A job that cannot be paid for yet still answers with its requirement,
		# so the player can see which material is missing. Anything with nothing
		# to say (an empty locker, the pod with no parts) is skipped.
		if not is_instance_valid(spot):
			continue
		if not spot.has_method("display_prompt"):
			continue
		if str(spot.display_prompt()).is_empty():
			continue
		var d: float = spot.global_position.distance_to(player.global_position)
		if d < float(spot.interact_radius) and d < best:
			best = d
			_nearest = spot

	if _nearest:
		_prompt.text = str(_nearest.display_prompt())
	else:
		_prompt.text = ""


func _refresh() -> void:
	_bar.value = integrity
	_fill.bg_color = _integrity_color()
	if _pct != null:
		var pct := roundi(100.0 * float(integrity) / float(maxi(1, starting_integrity)))
		_pct.text = "%d%%" % pct
		_pct.add_theme_color_override("font_color", _integrity_color())
	_status.text = Lang.t("DAY %d     %s     TASKS %d/%d     POD %d/%d     PARTS %d") \
		% [day, _clock(), _completed(), _tasks.size(), _pod_progress(), _pod_needed(), _carried()]
	if integrity <= 0:
		_status.text += Lang.t("     CRITICAL")
	_refresh_systems()
	_refresh_side()


func _integrity_color() -> Color:
	if integrity >= 70.0:
		return Color(0.3, 0.78, 0.42)
	if integrity >= 40.0:
		return Color(0.85, 0.62, 0.16)
	return Color(0.82, 0.19, 0.14)


func _clock() -> String:
	var t := int(ceil(time_left))
	# Whole minutes left, then the seconds on top of them.
	return "%02d:%02d" % [floori(t / 60.0), t % 60]


func _carried() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.get("parts"))


func _completed() -> int:
	var n := 0
	for task in _tasks:
		if task.is_done():
			n += 1
	return n


## How long the current shift lasts: the first one runs longer.
func _shift_length() -> float:
	return first_day_length if day <= 1 else day_length


func _end_day() -> void:
	_ending = true
	_prompt.text = ""
	# The night turning over is a safe beat: the thing waits in the walls until
	# the next shift has started.
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("pause_beats"):
		director.call("pause_beats", 3.6)
	var done := _completed()
	var total := _tasks.size()
	var lost := 0

	if done < total:
		lost = night_penalty
		integrity = maxi(0, integrity - lost)
	_refresh()

	if lost > 0:
		_show_banner(Lang.t("NIGHT %d  —  %d/%d tasks done.  Hull integrity -%d  (now %d)")
			% [day, done, total, lost, integrity], Color(1, 0.5, 0.4))
	else:
		_show_banner(Lang.t("NIGHT %d  —  all %d tasks done.  Hull integrity holds at %d")
			% [day, total, integrity], Color(0.6, 1, 0.7))

	# The shift is scored on the jobs done, the hull left and the pod filled: a
	# number to beat, so there is a reason to play the next shift better.
	var score := done * 100 + integrity + _pod_progress()
	if score > best_score:
		best_score = score
		best_day = day
		_show_banner(Lang.t("NEW BEST SHIFT   —   SCORE %d") % score, Color(0.62, 0.9, 1.0))
	else:
		_show_banner(Lang.t("SHIFT SCORE %d   —   BEST %d") % [score, best_score],
			Color(0.72, 0.82, 0.95))

	await get_tree().create_timer(3.5).timeout
	for task in _tasks:
		task.reset_task()
	day += 1
	_provision_lockers()
	time_left = _shift_length()
	_ending = false
	_start_day()


## Every job done in one shift puts one Pod Pack in the suit's kit: a single
## bundle worth a good slice of the pod when it is loaded at the dock. Handed
## over once per shift, the moment the last job closes.
func _award_pod_pack() -> void:
	if _tasks.is_empty() or _completed() < _tasks.size() or _pack_day == day:
		return
	_pack_day = day
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.call("add_material", "Pod Pack", 1)
	_show_banner(Lang.t("ALL JOBS DONE   —   1 x POD PACK added to your kit"), Color(0.62, 0.9, 1.0))
	_side_sig = "<none>"


## An alert never overwrites one already on screen: two alerts landing together
## (a breach and the nightfall line, a fault and a rule) used to lose the first
## one. It waits in line instead and gets its own full time on screen.
func _show_banner(text: String, color: Color) -> void:
	if text.is_empty():
		return
	if _banner.text == text:
		return
	for entry in _banner_queue:
		if String((entry as Array)[0]) == text:
			return
	if _banner_timer > 0.0 and not _banner.text.is_empty():
		_banner_queue.append([text, color])
		return
	_put_banner(text, color)


func _put_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_timer = 3.4


func _tick_banner(delta: float) -> void:
	if _banner_timer <= 0.0:
		return
	_banner_timer -= delta
	if _banner_timer > 0.0:
		return
	_banner.text = ""
	if not _banner_queue.is_empty():
		var next: Array = _banner_queue.pop_front()
		_put_banner(String(next[0]), next[1] as Color)


# --------------------------------------------------- the deck dealt each day

## A new shift is dealt out: the lamps are wired back up, then one room may lose
## them, and on breach nights a hole is torn in the hull somewhere.
func _start_day() -> void:
	_restore_lamps()
	# The suit lamp is not topped up between shifts: the cell keeps whatever the
	# last shift left in it, and only a Battery Pack fills it again.
	_dark_room = ""
	_thing_dark_room = ""
	_thing_dark_t = 0.0
	# A fault left open when the night turns over closes with the shift.
	if _fault != null and is_instance_valid(_fault):
		_fault.queue_free()
	_fault = null
	_fault_timer = randf_range(FAULT_FIRST, FAULT_FIRST + 12.0)
	_spawn_breach()

	var notes: Array[String] = []
	if day >= 2 and not _lamps.is_empty():
		var rooms: Array = _lamps.keys()
		_dark_room = String(rooms[randi() % rooms.size()])
		_dim_room(_dark_room)
		notes.append(Lang.t("%s LAMPS FAILED") % Lang.t(_dark_room))
	if not notes.is_empty():
		var line := "   ·   ".join(PackedStringArray(notes))
		if not _dark_room.is_empty():
			line += Lang.t("   —   the suit lamp is all that is left")
		_show_banner(line, Color(1, 0.74, 0.42))
	# The breach gets its own alert, queued behind the lamps line, so it is
	# never lost inside a long sentence or cut off at the screen edge.
	if _breach != null and is_instance_valid(_breach):
		_show_banner(Lang.t("HULL BREACH IN %s") % Lang.t(str(_breach.get("room"))),
			Color(1, 0.5, 0.4))
	_refresh()


## Refill every wall locker for the day being played: each job material at
## exactly what its jobs spend, and the day's spare stock on the rest.
func _provision_lockers() -> void:
	var jobs := _job_stock()
	var spare := _spare_stock(day)
	for locker in get_tree().get_nodes_in_group("locker"):
		if not is_instance_valid(locker):
			continue
		var material := str(locker.get("resource_name"))
		var count := int(jobs.get(material, spare.get(material, 0)))
		locker.restock(count)


## Called by the monster director: the thing in the walls pulls one room's
## breaker, and that room's deck lamps die for a few seconds. A room the shift
## already lost, or one the suit has no lamps in, answers false.
func thing_blackout(room: String, seconds: float) -> bool:
	if room.is_empty() or not _lamps.has(room) or room == _dark_room:
		return false
	if not _thing_dark_room.is_empty():
		return false
	_thing_dark_room = room
	_thing_dark_t = maxf(1.0, seconds)
	_set_room_level(room, BLACKOUT)
	return true


## The breaker the thing pulled closes on its own: the lamps come back unless
## the shift had already lost that room for good.
func _tick_thing_dark(delta: float) -> void:
	if _thing_dark_room.is_empty():
		return
	_thing_dark_t -= delta
	if _thing_dark_t > 0.0:
		return
	var room := _thing_dark_room
	_thing_dark_room = ""
	_thing_dark_t = 0.0
	if room == _dark_room:
		return
	_set_room_level(room, 1.0)


## What the day's spare stock is: the lockers hold one unit less every two
## shifts, and nothing past the job stock from day 9 on.
func _spare_stock(day_number: int) -> Dictionary:
	var stock := {}
	for entry in SPARE_STOCK:
		if day_number >= int(entry[0]):
			stock = entry[1]
	return stock


## What the job lockers must hold so every posted job can be paid for: the sum
## of the costs of the jobs that spend a material, material by material.
func _job_stock() -> Dictionary:
	var stock := {}
	for task in _tasks:
		if not is_instance_valid(task):
			continue
		var material := str(task.get("resource_name"))
		if material.is_empty():
			continue
		stock[material] = int(stock.get(material, 0)) + int(task.get("cost_amount"))
	return stock


## Deck lamps are found by name, room by room, so a room that goes dark goes
## dark wherever its fittings happen to hang.
func _index_lamps() -> void:
	_lamps.clear()
	var root := get_parent()
	if root == null:
		return
	for room in ROOM_NODES:
		var node := root.get_node_or_null(String(ROOM_NODES[room]))
		if node == null:
			continue
		var found: Array = []
		_gather_lamps(node, found)
		if not found.is_empty():
			_lamps[room] = found


func _gather_lamps(node: Node, found: Array) -> void:
	for child in node.get_children():
		if child is OmniLight3D and _is_room_lamp(child.name):
			found.append(child)
		if child.get_child_count() > 0:
			_gather_lamps(child, found)


## Only the deck lamps fail. The alarms keep their red: on this ship red is the
## thing's colour, and it must work when the lights do not.
func _is_room_lamp(light_name: String) -> bool:
	var lower := light_name.to_lower()
	if not lower.contains("lamp"):
		return false
	return not lower.contains("emergency") and not lower.contains("alarm")


func _dim_room(room: String) -> void:
	for key in _lamps:
		_set_room_level(String(key), BLACKOUT if String(key) == room else 1.0)


## One room's lamps at a share of their found brightness. The other rooms are
## left as they are, so a breaker pulled by the thing never relights a room
## the shift already lost.
func _set_room_level(room: String, level: float) -> void:
	if not _lamps.has(room):
		return
	for light in _lamps[room]:
		var lamp := light as OmniLight3D
		if not is_instance_valid(lamp):
			continue
		if not lamp.has_meta("base_energy"):
			lamp.set_meta("base_energy", lamp.light_energy)
		lamp.light_energy = float(lamp.get_meta("base_energy")) * level
		# A flicker lamp writes its own light_energy every frame from this
		# property, so the property has to be pulled down too.
		if lamp.get("base_energy") != null:
			if not lamp.has_meta("flicker_base"):
				lamp.set_meta("flicker_base", float(lamp.get("base_energy")))
			lamp.set("base_energy", float(lamp.get_meta("flicker_base")) * level)


func _restore_lamps() -> void:
	for key in _lamps:
		for light in _lamps[key]:
			var lamp := light as OmniLight3D
			if not is_instance_valid(lamp):
				continue
			if lamp.has_meta("base_energy"):
				lamp.light_energy = float(lamp.get_meta("base_energy"))
			if lamp.has_meta("flicker_base"):
				lamp.set("base_energy", float(lamp.get_meta("flicker_base")))


## Breach nights: a rent opens in one room's plate, and the deck loses air and
## hull until the suit has welded it shut.
func _spawn_breach() -> void:
	if _breach != null and is_instance_valid(_breach):
		_breach.queue_free()
	_breach = null
	_breach_bleed = 0.0
	if day < BREACH_NIGHT_EVERY or day % BREACH_NIGHT_EVERY != 0:
		return

	var rooms: Array = BREACH_SPOTS.keys()
	var room := String(rooms[randi() % rooms.size()])
	var host := get_parent().get_node_or_null(String(ROOM_NODES.get(room, "")))
	if host == null:
		return
	var spot: Dictionary = BREACH_SPOTS[room]
	var breach := Node3D.new()
	breach.name = "HullBreach"
	breach.set_script(BREACH)
	breach.set("room", room)
	breach.position = spot["at"]
	breach.rotation_degrees = Vector3(0, float(spot["yaw"]), 0)
	host.add_child(breach)
	_breach = breach
	# A repair point has to answer E the moment it exists. The list of things
	# the suit can use is collected once, so a rent spawned later was invisible
	# to the prompt and could never be welded; re-collect it here.
	_spots = get_tree().get_nodes_in_group("interactable")


## The open breach costs integrity in whole points, so the bar drops in visible
## steps rather than as a smooth slide nobody notices.
func _tick_breach(delta: float) -> void:
	if _breach == null or not is_instance_valid(_breach):
		return
	if not _breach.has_method("bleed_now"):
		return
	var rate := float(_breach.call("bleed_now"))
	if rate <= 0.0:
		return
	_breach_bleed += rate * delta
	var points := int(floorf(_breach_bleed))
	if points <= 0:
		return
	_breach_bleed -= float(points)
	integrity = maxi(0, integrity - points)


## Ship faults: one panel at a time opens on a timer, somewhere the suit can
## walk to. The timer only runs while no fault is open, so the next one waits
## its gap from the moment the last one closed.
func _tick_fault(delta: float) -> void:
	if _fault != null and is_instance_valid(_fault):
		_fault.tick(delta)
		return
	_fault_timer -= delta
	if _fault_timer > 0.0:
		return
	_fault_timer = randf_range(FAULT_GAP_MIN, FAULT_GAP_MAX)
	if randf() > FAULT_CHANCE:
		return
	_spawn_fault()


func _spawn_fault() -> void:
	if _fault != null and is_instance_valid(_fault):
		_fault.queue_free()
	_fault = null

	# Prefer a room whose lamps are still up, and never the last fault's room.
	var rooms: Array = FAULT_SPOTS.keys()
	var pool: Array = []
	for room in rooms:
		if String(room) != _last_fault_room and String(room) != _dark_room:
			pool.append(room)
	if pool.is_empty():
		for room in rooms:
			if String(room) != _last_fault_room:
				pool.append(room)
	if pool.is_empty():
		pool = rooms
	var room := String(pool[randi() % pool.size()])
	var host := get_parent().get_node_or_null(String(ROOM_NODES.get(room, "")))
	if host == null:
		return

	var spot: Dictionary = FAULT_SPOTS[room]
	var fault := Node3D.new()
	fault.name = "ShipFault"
	fault.set_script(FAULT)
	fault.set("room", room)
	fault.set("fault_title", String(spot["title"]))
	fault.set("seconds", float(spot["seconds"]))
	fault.set("hull_penalty", int(spot["hull"]))
	fault.set("cranks_needed", int(spot["cranks"]))
	fault.set("blackout", bool(spot["blackout"]))
	fault.position = spot["at"]
	fault.rotation_degrees = Vector3(0, float(spot["yaw"]), 0)
	host.add_child(fault)
	_fault = fault
	_last_fault_room = room
	# A new panel has to answer E at once: the list of things the suit can use
	# is collected once, so re-collect it here.
	_spots = get_tree().get_nodes_in_group("interactable")
	_show_banner(Lang.t("FAULT   —   %s in %s   —   repair it in %d s")
		% [Lang.t(String(spot["title"])), Lang.t(room), int(spot["seconds"])],
		Color(1.0, 0.66, 0.28))


## Called by the fault itself when it closes, fixed or expired. Only the first
## call counts, so a repair and a timeout can never pay twice.
func _fault_done(fault: Node) -> void:
	if fault != _fault:
		return
	_fault = null
	_fault_timer = randf_range(FAULT_GAP_MIN, FAULT_GAP_MAX)
	var room := str(fault.get("room"))
	var title := Lang.t(str(fault.get("fault_title")))

	if bool(fault.get("fixed")):
		var reward := int(fault.get("reward_parts"))
		var player := get_tree().get_first_node_in_group("player")
		if player != null and reward > 0:
			player.set("parts", int(player.get("parts")) + reward)
		_show_banner(Lang.t("FAULT CLEARED   —   %s in %s   —   +%d pod parts")
			% [title, Lang.t(room), reward], Color(0.6, 1.0, 0.7))
	else:
		var penalty := int(fault.get("hull_penalty"))
		integrity = maxi(0, integrity - penalty)
		var line := Lang.t("FAULT IGNORED   —   %s in %s   —   hull -%d") \
			% [title, Lang.t(room), penalty]
		if bool(fault.get("blackout")) and _lamps.has(room) and not _lamps[room].is_empty():
			_dark_room = room
			_dim_room(room)
			line += "   ·   " + Lang.t("%s LAMPS FAILED") % Lang.t(room)
		_show_banner(line, Color(1, 0.5, 0.4))
	_refresh()


# -------------------------------------------------------------- the rules

## A rule of the ship, learned by reading a log: it is called out once and then
## kept in the side panel for the rest of the run.
func unlock_rule(rule: String) -> void:
	if rule.is_empty() or _rules.has(rule):
		return
	_rules.append(rule)
	_show_banner(Lang.t("RULE LEARNED   —   %s") % Lang.t(rule), Color(0.72, 0.9, 1.0))
	_refresh()


## Where every material is kept, learned from the lockers themselves, so the job
## list can name the room to fetch a part from instead of leaving it to search.
func _index_stock() -> void:
	_stock_rooms.clear()
	for locker in get_tree().get_nodes_in_group("locker"):
		var material := str(locker.get("resource_name"))
		var where := str(locker.get("room"))
		if material.is_empty() or where.is_empty():
			continue
		var places: Array = _stock_rooms.get(material, [])
		if not places.has(where):
			places.append(where)
		_stock_rooms[material] = places


func _stock_line(material: String) -> String:
	if material.is_empty() or not _stock_rooms.has(material):
		return ""
	var rooms: Array[String] = []
	for room in _stock_rooms[material]:
		rooms.append(Lang.t(String(room)))
	return " / ".join(PackedStringArray(rooms))


## Lamp, boots and deck, on one line under the shift clock.
func _refresh_systems() -> void:
	if _systems == null:
		return
	var parts: Array[String] = []
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var charge := roundi(float(player.get("lamp_charge")))
		var lamp_line := Lang.t("LAMP %d%%") % charge
		if not bool(player.get("lamp_on")):
			lamp_line = Lang.t("LAMP OFF  (%d%%)") % charge
		parts.append(lamp_line)
		var packs := int(player.call("material_count", "Battery Pack"))
		if packs > 0 and charge < 100:
			parts.append(Lang.t("BATTERY PACKS %d   ·   [B] FIT ONE") % packs)
		else:
			parts.append(Lang.t("BATTERY PACKS %d") % packs)
		var bolts := int(player.call("material_count", "Bolt Pack"))
		if bolts > 0:
			parts.append(Lang.t("BOLT PACKS %d   ·   [Q] THROW ONE") % bolts)
		var noise := float(player.get("noise"))
		var word := "QUIET"
		if noise >= 0.8:
			word = "RUNNING"
		elif noise >= 0.45:
			word = "HEAVY"
		elif noise >= 0.15:
			word = "FOOTSTEPS"
		parts.append(Lang.t("NOISE %s") % Lang.t(word))

	var danger := _breach != null and is_instance_valid(_breach) \
		and not bool(_breach.get("sealed"))
	if danger:
		parts.append(Lang.t("HULL BREACH"))
	if _fault != null and is_instance_valid(_fault):
		danger = true
		parts.append(Lang.t("FAULT %s  %s  %ds") % [
			Lang.t(str(_fault.get("fault_title"))), Lang.t(str(_fault.get("room"))),
			int(ceil(float(_fault.get("time_left"))))])
	if not _dark_room.is_empty():
		parts.append(Lang.t("%s LIGHTS OUT") % Lang.t(_dark_room))

	_systems.text = "     ·     ".join(PackedStringArray(parts))
	_systems.add_theme_color_override("font_color",
		Color(0.94, 0.62, 0.5) if danger else Color(0.62, 0.72, 0.84))


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 96
	root.add_child(top)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(460, 0)
	col.add_theme_constant_override("separation", 3)
	top.add_child(col)

	# Which room the suit is standing in, right at the top of the screen: the
	# deck is a long spine of doors, and the job list is named by room.
	_room_label = _make_label("SPINE", 20, Color(0.93, 0.96, 1.0))
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_room_label)

	var head_row := HBoxContainer.new()
	head_row.alignment = BoxContainer.ALIGNMENT_CENTER
	head_row.add_theme_constant_override("separation", 10)
	col.add_child(head_row)

	_title = _make_label("HULL INTEGRITY", 13, Color(0.7, 0.79, 0.9))
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head_row.add_child(_title)

	# The number above the bar, so the hull never has to be judged by eye alone.
	_pct = _make_label("100%", 19, _integrity_color())
	_pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head_row.add_child(_pct)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(460, 18)
	_bar.max_value = starting_integrity
	_bar.value = integrity
	_bar.show_percentage = false

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.07, 0.09, 0.92)
	background.border_color = Color(0.32, 0.37, 0.45)
	background.set_border_width_all(1)
	background.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", background)

	_fill = StyleBoxFlat.new()
	_fill.bg_color = _integrity_color()
	_fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("fill", _fill)
	col.add_child(_bar)

	_status = _make_label("", 15, Color(0.88, 0.92, 1.0))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)

	# The suit's own systems: how much lamp is left, how loud the boots are, and
	# what the deck is doing to the suit right now.
	_systems = _make_label("", 13, Color(0.62, 0.72, 0.84))
	_systems.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_systems)

	var bottom := CenterContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -130
	root.add_child(bottom)

	var bcol := VBoxContainer.new()
	bcol.custom_minimum_size = Vector2(760, 0)
	bcol.add_theme_constant_override("separation", 6)
	bottom.add_child(bcol)

	_hint = _make_label("", 15, Color(1.0, 0.86, 0.55))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(_hint)

	_banner = _make_label("", 17, Color(1, 0.9, 0.6))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.custom_minimum_size = Vector2(760, 0)
	bcol.add_child(_banner)

	_prompt = _make_label("", 16, Color(1, 0.97, 0.86))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(_prompt)

	# Left: the day's jobs, each with the parts it hands over.
	var task_col := _make_side_panel(root, true, 300)
	_tasks_head = _make_label("TASKS", 14, Color(0.93, 0.71, 0.36))
	task_col.add_child(_tasks_head)
	_task_list = VBoxContainer.new()
	_task_list.add_theme_constant_override("separation", 9)
	_task_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_col.add_child(_task_list)

	# Right: what the suit is actually carrying right now — its tools and the
	# materials scavenged from the lockers.
	var tool_col := _make_side_panel(root, false, 200)
	_tools_head = _make_label("INVENTORY", 14, Color(0.55, 0.79, 1.0))
	tool_col.add_child(_tools_head)
	_tool_list = VBoxContainer.new()
	_tool_list.add_theme_constant_override("separation", 5)
	_tool_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tool_col.add_child(_tool_list)


# ------------------------------------------------- side panels: tasks + tools

## Left panel lists the day's jobs and the parts each one hands over, right
## panel lists the suit's inventory: the tools it holds and the materials it
## carries. Both are rebuilt only when something actually changed, so the
## per-frame HUD refresh stays cheap.
func _refresh_side() -> void:
	var sig := ""
	for task in _tasks:
		var material := str(task.get("resource_name"))
		sig += "%s:%d:%s:%d;" % [str(task.get("room")), 1 if task.is_done() else 0,
			material, _material_count(material)]
	for tool_name in _tools():
		sig += str(tool_name) + ","
	var carried := _carried_materials()
	for material in carried.keys():
		sig += "%s=%d;" % [str(material), int(carried[material])]
	for rule in _rules:
		sig += str(rule) + "|"
	if sig == _side_sig:
		return
	_side_sig = sig
	_rebuild_tasks()
	_rebuild_tools()


func _rebuild_tasks() -> void:
	_clear(_task_list)
	if _tasks.is_empty():
		_task_list.add_child(_make_label(Lang.t("no jobs posted"), 13, Color(0.5, 0.54, 0.62)))
		return

	for task in _tasks:
		var done: bool = task.is_done()
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE

		# The job is listed by the room it stands in, not by its work order name:
		# the deck is learned as rooms, and the station's plate says the same.
		var room_name := str(task.get("room"))
		if room_name.is_empty():
			room_name = str(task.get("task_title"))
		# The heading says plainly that this is the room to walk to: job in X.
		var title := _make_label("%s  %s" % ["[x]" if done else "[ ]", Lang.t("JOB IN %s") % Lang.t(room_name)],
			13, Color(0.55, 0.92, 0.62) if done else Color(0.95, 0.89, 0.79))
		row.add_child(title)

		var material := str(task.get("resource_name"))
		var want := int(task.get("cost_amount"))
		if not material.is_empty() and want > 0:
			var have := _material_count(material)
			var tint := Color(0.4, 0.52, 0.66)
			if not done:
				tint = Color(0.5, 0.88, 0.6) if have >= want else Color(1.0, 0.6, 0.45)
			row.add_child(_make_label(Lang.t("         %d x %s   (have %d)") % [want, Lang.t(material), have],
				12, tint))

			# Which rooms keep it, so the run is planned rather than searched for.
			var stores := _stock_line(material)
			if not done and not stores.is_empty():
				row.add_child(_make_label(Lang.t("         stowed in %s") % stores, 11,
					Color(0.46, 0.54, 0.62)))

		row.add_child(_make_label(Lang.t("         +%d pod parts") % int(task.get("reward_parts")), 12,
			Color(0.4, 0.52, 0.66) if done else Color(0.56, 0.76, 1.0)))

		_task_list.add_child(row)

	# What the whole job list is worth once every row is ticked.
	if _completed() == _tasks.size():
		_task_list.add_child(_make_label(Lang.t("all %d jobs done: +1 x Pod Pack") % _tasks.size(), 11,
			Color(0.55, 0.92, 0.62)))
	else:
		_task_list.add_child(_make_label(Lang.t("all %d jobs: +1 x Pod Pack") % _tasks.size(), 11,
			Color(0.46, 0.54, 0.62)))


func _rebuild_tools() -> void:
	_clear(_tool_list)
	var held := _tools()
	for tool_name in held:
		_tool_list.add_child(_make_label("-  %s" % Lang.t(str(tool_name)), 13, Color(0.63, 0.83, 1.0)))

	var any_material := false
	var carried := _carried_materials()
	for material in carried.keys():
		var count := int(carried[material])
		if count <= 0:
			continue
		any_material = true
		_tool_list.add_child(_make_label(Lang.t("-  %d x %s") % [count, Lang.t(str(material))], 13,
			Color(0.86, 0.8, 0.62)))

	if held.is_empty() and not any_material:
		_tool_list.add_child(_make_label(Lang.t("empty handed"), 13, Color(0.5, 0.54, 0.62)))

	# Rules of the ship, once read, are never forgotten.
	if not _rules.is_empty():
		_tool_list.add_child(_make_label(Lang.t("RULES"), 12, Color(0.72, 0.9, 1.0)))
		for rule in _rules:
			var note := _make_label("-  %s" % Lang.t(rule), 11, Color(0.62, 0.72, 0.84))
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.custom_minimum_size = Vector2(176, 0)
			_tool_list.add_child(note)


# ---------------------------------------------------------- room + tutorial

## The deck in the ship's own space: a long spine with the cockpit forward, the
## reactor aft and the two working rooms off each side. The halls count as the
## room they lead to, which is how the job list names them.
func _room_at(point: Vector3) -> String:
	# The crew cabins sit behind the spine wall on both sides, so they are named
	# before the rooms their neighbours belong to.
	if point.x < -4.2 and point.x > -11.4 and point.z > 4.3 and point.z < 17.5:
		return "CABIN 1" if point.z < 11.0 else "CABIN 2"
	if point.x > 4.2 and point.x < 11.4 and point.z > 12.3 and point.z < 17.7:
		return "CABIN 3"
	if point.z <= -18.0:
		return "COCKPIT"
	if point.z >= 17.0:
		return "REACTOR"
	if point.x <= -7.0:
		return "BIO PLANT"
	if point.x >= 7.0:
		return "DOCK"
	return "SPINE"


## Which room a point on the deck is in, named the way the HUD names it. The
## point is taken into the ship's own space, so her slow turn never slides a
## room name about.
func room_at_point(point: Vector3) -> String:
	var ship := get_parent().get_node_or_null("Ship") as Node3D
	if ship != null:
		point = ship.global_transform.affine_inverse() * point
	return _room_at(point)


func _update_room() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _room_label == null:
		return
	var here := room_at_point(player.global_position)
	if here == _room_now:
		return
	_room_now = here
	_room_label.text = Lang.t(here)


func tutorial_line() -> String:
	if _tut_step >= TUTORIAL.size():
		return ""
	if _tut_step >= TUTORIAL_RULES_FROM and not _rule_on:
		return ""
	return Lang.t(String((TUTORIAL[_tut_step] as Dictionary)["text"]))


## Whether the rule at `index` has been lived yet.
func _rule_ready(index: int) -> bool:
	match index:
		5: return _rule_facts.has("bolt")
		6: return _rule_facts.has("hull_drop")
		7: return _rule_facts.has("hull_tiers")
		8: return _rule_facts.has("fault")
		9: return _rule_facts.has("next_night")
		10: return _rule_facts.has("pod_near_full")
	return true


## Facts the rule hints wait for. Latched, so something that happened while an
## earlier hint was still up is not lost by the time its turn comes.
func _latch_rule_facts() -> void:
	if _material_count("Bolt Pack") > 0:
		_rule_facts["bolt"] = true
	if integrity < starting_integrity:
		_rule_facts["hull_drop"] = true
	if integrity <= 80:
		_rule_facts["hull_tiers"] = true
	if _fault != null and is_instance_valid(_fault):
		_rule_facts["fault"] = true
	if day >= 2:
		_rule_facts["next_night"] = true
	if _pod_needed() > 0 and _pod_progress() >= _pod_needed() - 12:
		_rule_facts["pod_near_full"] = true


## Put the current hint up, bright and settling, so a new line is noticed.
func _show_hint() -> void:
	_hint.text = tutorial_line()
	_hint.modulate.a = 0.35
	var tween := create_tween()
	tween.tween_property(_hint, "modulate:a", 1.0, 0.45)


## The language changed: the fixed labels are rewritten and the side panels are
## rebuilt, so no line is left in the old language.
func _retranslate() -> void:
	if _title != null:
		_title.text = Lang.t("HULL INTEGRITY")
	if _tasks_head != null:
		_tasks_head.text = Lang.t("TASKS")
	if _tools_head != null:
		_tools_head.text = Lang.t("INVENTORY")
	if _hint != null:
		_hint.text = tutorial_line()
	_room_now = ""
	_side_sig = "<none>"
	_refresh()


func _tutorial_tick(delta: float) -> void:
	if _hint == null or _tut_step >= TUTORIAL.size():
		return
	_latch_rule_facts()
	# A rule hint waits for the deck to show it; the action hints are up at once.
	if _tut_step >= TUTORIAL_RULES_FROM:
		if not _rule_on:
			_next_rule()
			return
		# A rule line is not a task: it stays up for a while on its own, then
		# the hint bar waits for the next rule to be lived.
		_tut_wait += delta
		if _tut_wait >= TUTORIAL_RULE_HOLD:
			_rule_shown[_tut_step] = true
			_rule_on = false
			_tut_wait = 0.0
			_hint.text = ""
			_next_rule()
		return
	var finished := false
	match _tut_step:
		0:
			var player := get_tree().get_first_node_in_group("player") as Node3D
			if player != null:
				if _tut_from == Vector3.ZERO:
					_tut_from = player.global_position
				_tut_walked += player.global_position.distance_to(_tut_from)
				_tut_from = player.global_position
			finished = _tut_walked >= 6.0
		1:
			# Done as soon as the lamp has either burned some cell or been shut:
			# the point is that the switch and the drain both get noticed.
			var suit := get_tree().get_first_node_in_group("player")
			if suit != null:
				finished = not bool(suit.get("lamp_on")) \
					or float(suit.get("lamp_charge")) < 96.0
		2:
			finished = _carried_total() > 0
		3:
			finished = _completed() > 0
		4:
			finished = _pod_progress() > 0
	if not finished:
		return
	_tut_step += 1
	_tut_wait = 0.0
	if _tut_step >= TUTORIAL.size():
		_hint.text = ""
		return
	if _tut_step >= TUTORIAL_RULES_FROM:
		_rule_on = false
		_next_rule()
		return
	_show_hint()


## Bring up the first rule hint the deck has shown and that has not been up yet.
## A rule does not wait on an earlier one: if the suit has already lived a later
## rule (a hull drop, a fault), that line comes up first. A skipped rule still
## comes up later, as soon as its own fact lands.
func _next_rule() -> void:
	for index in range(TUTORIAL_RULES_FROM, TUTORIAL.size()):
		if _rule_shown.has(index) or not _rule_ready(index):
			continue
		_tut_step = index
		_tut_wait = 0.0
		_rule_on = true
		_show_hint()
		return
	if not _hint.text.is_empty():
		_hint.text = ""


func _carried_total() -> int:
	var total := 0
	var carried := _carried_materials()
	for material in carried:
		total += int(carried[material])
	return total


func _pod_progress() -> int:
	var pod := get_tree().get_first_node_in_group("escape_pod")
	if pod == null:
		return 0
	return int(pod.get("progress"))


## How many parts the pod takes in total, so the HUD can show how far the
## build has come without a walk to the dock to read the hologram.
func _pod_needed() -> int:
	var pod := get_tree().get_first_node_in_group("escape_pod")
	if pod == null:
		return 0
	return int(pod.get("parts_needed"))


func _material_count(material: String) -> int:
	if material.is_empty():
		return 0
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.call("material_count", material))


func _carried_materials() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return {}
	var held: Variant = player.get("materials")
	if held is Dictionary:
		return held
	return {}


func _tools() -> Array:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return []
	var held: Variant = player.get("tools")
	if held is Array:
		return held
	return []


func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _make_side_panel(root: Control, on_left: bool, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = "TasksPanel" if on_left else "ToolsPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(width, 0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.07, 0.74)
	style.border_color = Color(0.3, 0.36, 0.44, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 10
	style.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", style)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	root.add_child(panel)

	if on_left:
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		panel.offset_left = 22
		panel.offset_right = 22 + width
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		panel.offset_left = -(22 + width)
		panel.offset_right = -22
	panel.offset_top = 26
	panel.offset_bottom = 26  # the panel grows downward to fit its rows
	return col


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
