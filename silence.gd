extends Node
## Random pure-silence moments. Now and then the whole ship goes quiet for a
## random length, then comes back. Every wait and every silence is picked fresh,
## so no two quiet moments have the same timing.
## The Master bus is muted, so nothing is heard at all: not the room drones,
## not the knocks, not the suit.

## Seconds of sound between silences.
@export var min_wait := 18.0
@export var max_wait := 50.0
## Seconds a silence can last.
@export var min_length := 2.5
@export var max_length := 9.0

var _timer := 0.0
var _wait := 0.0
var _silent := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Keep ticking while the tree pauses, so a silence can never freeze in place.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_wait = _rng.randf_range(min_wait, max(min_wait, max_wait))
	_timer = _wait


func _process(delta: float) -> void:
	if get_tree().paused or _pod_choice_active():
		# Menus, the cryo wake screen and the final pod choice: always sound, and
		# start the wait again after. The pod's cues must never be muted.
		if _silent:
			_set_silent(false)
		_wait = _rng.randf_range(min_wait, max(min_wait, max_wait))
		_timer = _wait
		return
	_timer -= delta
	if _timer > 0.0:
		return
	if _silent:
		_set_silent(false)
		_wait = _rng.randf_range(min_wait, max(min_wait, max_wait))
		_timer += _wait
	else:
		_set_silent(true)
		_timer += _rng.randf_range(min_length, max(min_length, max_length))


## The finished pod starts the last choice and never stops being finished.
## From then on no silence starts, and a silence already running ends at once.
func _pod_choice_active() -> bool:
	for node in get_tree().get_nodes_in_group("escape_pod"):
		if bool(node.get("done")):
			return true
	return false


func _set_silent(on: bool) -> void:
	_silent = on
	AudioServer.set_bus_mute(0, on)


func _exit_tree() -> void:
	if _silent:
		AudioServer.set_bus_mute(0, false)
