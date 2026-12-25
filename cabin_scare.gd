extends Node
## One special scare, once in a run.
##
## When the run starts, one of the three crew cabins is picked at random. The
## first time the suit steps out of that cabin, the thing is already in the
## corridor in front of the visor: it screams, the suit cannot look away for a
## breath, and then it is gone. Nothing here can hurt the suit, and it never
## happens again in the same run, whichever cabin was picked.
##
## If the director is busy when the suit leaves the cabin, the scare waits for
## the first quiet moment, so two scares never land on top of each other.
##
## The cabin regions are the same ones `day_manager` uses for the room label,
## measured in the ship's own space, so her slow turn never moves a cabin out
## from under the suit.

const CABINS := [
	{"id": 1, "box": AABB(Vector3(-11.4, -1.0, 4.3), Vector3(7.2, 6.0, 6.7))},
	{"id": 2, "box": AABB(Vector3(-11.4, -1.0, 11.0), Vector3(7.2, 6.0, 6.5))},
	{"id": 3, "box": AABB(Vector3(4.2, -1.0, 12.3), Vector3(7.2, 6.0, 5.4))},
]

var _cabin: Dictionary = {}
var _was_inside := false
var _armed := false
var _fired := false


func _ready() -> void:
	_cabin = CABINS[randi() % CABINS.size()]


func _process(_delta: float) -> void:
	if _fired:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var inside := _box().has_point(_ship_point(player.global_position))
	if inside:
		_was_inside = true
		return
	if not _was_inside:
		return
	# The suit just stepped out of the chosen cabin. From here the scare is
	# owed; it waits only while the night is turning over or the director has
	# something else on the deck.
	_armed = true
	if _day_ending():
		return
	var director := get_tree().get_first_node_in_group("director")
	if director == null or not director.has_method("cabin_jumpscare"):
		return
	if bool(director.call("cabin_jumpscare")):
		_fired = true
		_armed = false


## Which cabin this run chose, 1 to 3. Read by probes and the HUD if needed.
func cabin_id() -> int:
	return int(_cabin.get("id", 0))


## True once the scare has been spent for this run.
func has_fired() -> bool:
	return _fired


func _box() -> AABB:
	return _cabin["box"] as AABB


func _ship_point(world_pos: Vector3) -> Vector3:
	var ship := get_parent().get_node_or_null("Ship") as Node3D
	if ship != null:
		return ship.global_transform.affine_inverse() * world_pos
	return world_pos


func _day_ending() -> bool:
	var day := get_tree().get_first_node_in_group("day_manager")
	if day == null:
		return false
	return bool(day.get("_ending"))
