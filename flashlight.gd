extends SpotLight3D
## Suit lamp held in the hand: the beam sways a little behind the view and the
## bulb is not perfectly steady, so the pool of light drifts across the room.

@export var sway := 1.8                # degrees of beam wander
@export var base_energy := 18.0
@export var flicker := 0.035           # fraction of energy that dips (keep low)

var _base_rot := Vector3.ZERO
var _t := 0.0
var _drift := FastNoiseLite.new()
var _buzz := FastNoiseLite.new()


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
	light_energy = base_energy * (1.0 - flicker * absf(b))
