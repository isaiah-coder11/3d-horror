extends OmniLight3D
## Staggered lamp flicker. Give each lamp in a chain a different `phase` so they
## strobe in rhythm instead of pulsing individually.

@export var base_energy := 1.4
@export var phase := 0.0
@export var flicker_rate := 5.5
@export var depth := 0.25
@export var dropout_chance := 0.02

var _time := 0.0
var _drop := 1.0
var _drop_target := 1.0
var _timer := 0.0


func _ready() -> void:
	_time = phase
	light_energy = base_energy


func _process(delta: float) -> void:
	_time += delta

	# Two out-of-step sines: a slow rolling beat with a fast tremble on top.
	var beat := sin(_time * flicker_rate) * sin(_time * flicker_rate * 0.37 + 0.8)
	var factor := 1.0 - depth * clampf(-beat, 0.0, 1.0)

	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(0.12, 0.5)
		_drop_target = randf_range(0.4, 0.7) if randf() < dropout_chance else 1.0

	# Ease the dip instead of snapping: instant brightness jumps strobe every lit
	# surface in the room, which reads as the whole scene shuddering.
	_drop = lerpf(_drop, _drop_target, 1.0 - exp(-10.0 * delta))

	light_energy = base_energy * factor * _drop
