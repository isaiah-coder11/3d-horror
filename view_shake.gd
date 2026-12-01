extends Camera3D
## Handheld view. The camera is never perfectly still: it drifts slowly, trembles
## faintly, lags a little behind a fast turn, and dips when the suit lands.
## Layered on top of the rig's pitch, so aiming is not affected.

@export var drift_amount := 2.4      # degrees of slow sway
@export var tremble_amount := 0.06    # degrees of fine jitter (keep small)
@export var walk_shake := 0.3         # how much moving adds to the shake
@export var turn_lag := 0.018         # counter-yaw when you flick the view
@export var step_amount := 0.0035     # metres of footstep rise and fall

var _player: CharacterBody3D
var _drift := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()
var _t := 0.0
var _step_phase := 0.0
var _impact := 0.0
var _impact_rot := 0.0
var _last_yaw := 0.0
var _lag := 0.0
var _base_pos := Vector3.ZERO


func _ready() -> void:
	_base_pos = position
	var node := get_parent()
	while node != null and not (node is CharacterBody3D):
		node = node.get_parent()
	_player = node as CharacterBody3D
	if _player != null:
		_last_yaw = _player.rotation.y

	_drift.seed = randi()
	_drift.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_drift.frequency = 0.13   # slower and wider: a heavy hand, not a twitch
	_jitter.seed = randi()
	_jitter.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_jitter.frequency = 0.9


## Called by the player when the suit hits the deck.
func land(strength: float) -> void:
	_impact = clampf(strength, 0.0, 1.0)
	_impact_rot = _impact


func _process(delta: float) -> void:
	_t += delta

	var speed := 0.0
	var grounded := false
	var yaw := 0.0
	if _player != null:
		speed = Vector2(_player.velocity.x, _player.velocity.z).length()
		grounded = _player.is_on_floor()
		yaw = _player.rotation.y

	var moving := clampf(speed / 4.0, 0.0, 1.3)
	var weight := 1.0 + moving * walk_shake

	# Slow drift, like a hand that cannot hold the helmet quite still.
	var dx := _drift.get_noise_2d(_t * 9.0, 0.0)
	var dy := _drift.get_noise_2d(0.0, _t * 9.0)
	# Fine tremble over the top of it.
	var tx := _jitter.get_noise_2d(_t * 26.0, 3.0)
	var ty := _jitter.get_noise_2d(7.0, _t * 26.0)

	# Footsteps: a small rise and fall, not a springy bob.
	var step := 0.0
	if grounded and speed > 0.8:
		_step_phase += delta * (5.0 + speed * 1.1)
		step = sin(_step_phase) * step_amount * moving
	else:
		_step_phase = 0.0

	# Turning lag: the view trails the body for a moment.
	if _player != null:
		var rate := wrapf(yaw - _last_yaw, -PI, PI) / maxf(delta, 0.001)
		_last_yaw = yaw
		_lag = lerpf(_lag, clampf(-rate * turn_lag, -0.075, 0.075), 1.0 - exp(-9.0 * delta))

	_impact = lerpf(_impact, 0.0, 1.0 - exp(-5.5 * delta))
	_impact_rot = lerpf(_impact_rot, 0.0, 1.0 - exp(-4.0 * delta))

	rotation.x = deg_to_rad((dx * drift_amount + tx * tremble_amount) * weight * 0.55) - _impact_rot * 0.004
	rotation.y = deg_to_rad((dy * drift_amount * 0.6 + ty * tremble_amount * 0.6) * weight) + _lag
	rotation.z = deg_to_rad((dx * 0.35 + tx * 0.5) * drift_amount * 0.8 * weight)

	position = _base_pos + Vector3(
		tx * 0.003 * weight,
		step + ty * 0.0025 * weight - _impact * 0.015,
		0.0)
