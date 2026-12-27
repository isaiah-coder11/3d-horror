extends Node
## It comes to the glass.
##
## Every so often, while the director has nothing of its own on screen, the thing
## outside finds a window the suit is standing near and looking at. It stands
## out there on the far side of the pane — a shape against the stars, lit only by
## its own eyes — holds long enough to be sure of, and is gone. Sometimes it does
## not stop at all: it walks across the outside of the hull, past the whole pane.
##
## Nothing here can hurt the suit. It is a glimpse, and the only thing it costs
## is the nerve to keep looking out of the windows.

const MONSTER := preload("res://monster_creature.tscn")

@export_group("Timing")
## Seconds into a shift before the first visit.
@export var first_delay := 30.0
## Seconds between chances to see it at a window.
@export var gap_min := 45.0
@export var gap_max := 95.0
## Not every chance is taken.
@export var chance := 0.7
## After a visit, the director holds its own beats off this long, so two scares
## never land on top of each other.
@export var quiet_after := 18.0

@export_group("The visit")
## How near the suit has to be to a window for it to be worth the trip.
@export var near_range := 14.0
## Metres outside the glass the shape stands. It has to stay clear of the frame.
@export var outside_offset := 0.5
## Seconds it stares in before it is gone.
@export var hold_time := 1.9
## Metres per second it walks across the outside of the hull.
@export var crawl_speed := 1.8
## How often it crosses the whole pane instead of just standing there.
@export var crawl_chance := 0.5

@export_group("Sound")
@export_file("*.wav", "*.ogg") var knock_path := "res://audio/metal_knock.wav"
@export_file("*.wav", "*.ogg") var slide_path := "res://audio/scurry.wav"

var _windows: Array[Dictionary] = []
var _timer := 0.0
var _monster: Node3D
var _start := Vector3.ZERO
var _outward := Vector3.FORWARD
var _across := Vector3.RIGHT
var _travel := 0.0
var _t := 0.0
var _crawling := false


func _ready() -> void:
	_timer = first_delay
	var root := get_tree().current_scene
	if root == null:
		return
	for node in root.find_children("Window_*_Glass", "MeshInstance3D", true, false):
		_add_window(node as MeshInstance3D)
	for node in root.find_children("Cockpit_Window*", "MeshInstance3D", true, false):
		_add_window(node as MeshInstance3D)


func _process(delta: float) -> void:
	if is_instance_valid(_monster):
		_run_visit(delta)
		return

	_timer -= delta
	if _timer > 0.0:
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null or not _director_quiet():
		_timer = 4.0
		return

	_timer = randf_range(gap_min, gap_max)
	if randf() > chance:
		return
	var window := _pick_window(player, cam)
	if window.is_empty():
		return
	_start_visit(window, cam)


# ------------------------------------------------------------- the windows

## A pane is kept as everything needed to hang something off its far side: which
## way is out, which way is up it, its long direction, and how wide it is.
func _add_window(glass: MeshInstance3D) -> void:
	if glass == null or glass.mesh == null:
		return
	var pane := String(glass.name)
	if pane.contains("Frame") or pane.contains("Sill"):
		return
	var outward := _outward_of(glass)
	if outward.length_squared() < 0.5:
		return
	var up := glass.global_transform.basis.y.normalized()
	var across := up.cross(outward).normalized()
	if across.length_squared() < 0.5:
		return
	_windows.append({
		"glass": glass,
		"outward": outward,
		"up": up,
		"across": across,
		"extent": _pane_extent(glass, across),
	})


## Every pane on this ship is a thin slab: the shortest side of its footprint is
## the way it faces, and it always faces away from the ship's centreline.
func _outward_of(glass: MeshInstance3D) -> Vector3:
	var basis := glass.global_transform.basis
	var axes: Array[Vector3] = [basis.x, basis.y, basis.z]
	var thin := 0
	for i in axes.size():
		if axes[i].length() < axes[thin].length():
			thin = i
	var normal := axes[thin].normalized()
	if normal.dot(glass.global_position) < 0.0:
		normal = -normal
	return normal


## Half the pane's width, measured along the glass itself.
func _pane_extent(glass: MeshInstance3D, across: Vector3) -> float:
	var box: AABB = glass.global_transform * glass.get_aabb()
	var half := 0.0
	for i in 8:
		var corner := box.get_endpoint(i)
		half = maxf(half, absf((corner - glass.global_position).dot(across)))
	return maxf(half, 0.4)


## Only pans the suit is near and looking at: a scare nobody sees is a waste of
## one. Null means nothing is in view and the chance is passed over.
func _pick_window(player: Node3D, cam: Camera3D) -> Dictionary:
	var forward := -cam.global_transform.basis.z
	var seen: Array[Dictionary] = []
	for window in _windows:
		var glass := window["glass"] as MeshInstance3D
		if not is_instance_valid(glass):
			continue
		if glass.global_position.distance_to(player.global_position) > near_range:
			continue
		var to := glass.global_position - cam.global_position
		if to.length_squared() < 0.01:
			continue
		if forward.dot(to.normalized()) < 0.15:
			continue
		seen.append(window)
	if seen.is_empty():
		return {}
	return seen[randi() % seen.size()]


# --------------------------------------------------------------- the visit

func _start_visit(window: Dictionary, cam: Camera3D) -> void:
	var glass := window["glass"] as MeshInstance3D
	var outward := window["outward"] as Vector3
	_outward = outward
	_across = window["across"] as Vector3
	var extent := float(window["extent"])
	var pane_centre := glass.global_position
	_crawling = randf() < crawl_chance
	_t = 0.0

	# One edge of the pane to the other, or standing at its middle.
	var along := 0.0
	if _crawling:
		along = -extent
	else:
		along = randf_range(-extent * 0.45, extent * 0.45)

	_start = pane_centre + outward * outside_offset + _across * along
	# Feet on the ship's hull line, so the head and its eyes sit in the glass.
	_start.y = 0.0
	_travel = extent * 2.0 if _crawling else 0.0

	_monster = MONSTER.instantiate() as Node3D
	if _monster == null:
		return
	add_child(_monster)
	_monster.global_position = _start
	_look_into(cam)

	var sound := knock_path
	if _crawling and randf() < 0.6:
		sound = slide_path
	_play(sound, _start, -3.0)
	# Hold the director off for the whole visit, so its own body never steps
	# onto the deck while this one is at the glass.
	var visit := hold_time if not _crawling else _travel / maxf(crawl_speed, 0.1)
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("note_glimpse"):
		director.call("note_glimpse", visit + 0.4)


func _run_visit(delta: float) -> void:
	_t += delta
	if _crawling:
		var walked := crawl_speed * _t
		if walked >= _travel:
			_end_visit()
			return
		_monster.global_position = _start + _across * walked
		return

	if _t >= hold_time:
		_end_visit()
		return
	# The last beat of the visit is a lean into the glass, close enough to see
	# that it has been looking back the whole time.
	if _t > hold_time - 0.35:
		var lean := (_t - (hold_time - 0.35)) / 0.35
		_monster.global_position = _start - _outward * 0.28 * lean


## Turned to the suit, never so flat that `look_at` has no answer.
func _look_into(cam: Camera3D) -> void:
	if not is_instance_valid(_monster):
		return
	var aim := cam.global_position
	var to := aim - _monster.global_position
	if to.length() < 0.2:
		return
	_monster.look_at(aim, Vector3.UP)
	if is_instance_valid(_monster) and _monster.has_method("flare"):
		_monster.call("flare")


func _end_visit() -> void:
	if is_instance_valid(_monster):
		_monster.queue_free()
	_monster = null
	# Give the director a moment: the ship should be quiet after a scare, not
	# immediately full of something else.
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("pause_beats"):
		director.call("pause_beats", quiet_after)


func _director_quiet() -> bool:
	var director := get_tree().get_first_node_in_group("director")
	if director == null:
		return true
	if not director.has_method("is_quiet"):
		return true
	return bool(director.call("is_quiet"))


func _play(path: String, at: Vector3, db: float) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var res: Resource = load(path)
	if not (res is AudioStream):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = res as AudioStream
	player.volume_db = db
	player.max_distance = 30.0
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
