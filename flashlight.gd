extends SpotLight3D
## Suit lamp held in the hand: the beam sways a little behind the view and the
## bulb is not perfectly steady, so the pool of light drifts across the room.
##
## It burns off the suit's lamp cell, which player.gd owns. As the cell runs
## down the beam dims and starts to stutter, so the dark arrives before the
## light does; switched off, there is no beam at all.
##
## The beam is weak on purpose: it picks out the deck a few metres ahead and
## leaves the rest of the corridor to the room lamps. What it does not reach is
## where the ship keeps its shapes.

@export var sway := 1.8                # degrees of beam wander
@export var base_energy := 26.0
@export var flicker := 0.035           # fraction of energy that dips (keep low)
## A dead-flat cell still gives this much of the beam, so the last seconds are
## usable rather than a cliff.
@export_range(0.0, 0.5) var floor_power := 0.12

var _base_rot := Vector3.ZERO
var _t := 0.0
var _drift := FastNoiseLite.new()
var _buzz := FastNoiseLite.new()
var _player: Node = null


func _ready() -> void:
	_base_rot = rotation
	_t = randf() * 100.0
	_drift.seed = randi()
	_drift.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_drift.frequency = 0.2   # slow wander, so the pool of light creeps
	_buzz.seed = randi()
	_buzz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_buzz.frequency = 1.4
	light_energy = base_energy


func _process(delta: float) -> void:
	_t += delta
	var sx := _drift.get_noise_2d(_t * 6.0, 0.0)
	var sy := _drift.get_noise_2d(0.0, _t * 6.0)
	var b := _buzz.get_noise_2d(_t * 6.0, 5.0)

	rotation.y = _base_rot.y + deg_to_rad(sx * sway)
	rotation.x = _base_rot.x + deg_to_rad(sy * sway * 0.7)
	light_energy = base_energy * _power() * (1.0 - flicker * absf(b))


## How much of the beam the cell can still pay for. Read from the suit every
## frame, so the lamp and the HUD can never disagree about the charge.
func _power() -> float:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return 1.0
	if not bool(_player.get("lamp_on")):
		return 0.0
	var level := clampf(float(_player.get("lamp_charge")) / 100.0, 0.0, 1.0)
	var power := floor_power + (1.0 - floor_power) * level
	if level < 0.22:
		# The last of the cell: the bulb stutters, which is the warning that the
		# next dark stretch will be walked without it.
		power *= 0.55 + 0.45 * absf(sin(_t * 11.0))
	return power
