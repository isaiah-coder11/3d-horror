extends OmniLight3D
## Dying emergency lamp: mostly on, with random dropouts.

@export var base_energy := 2.2
@export var flicker_chance := 0.35
@export var min_factor := 0.12


var _timer := 0.0


func _ready() -> void:
	light_energy = base_energy


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return

	_timer = randf_range(0.05, 0.45)
	if randf() < flicker_chance:
		light_energy = base_energy * randf_range(min_factor, 0.6)
	else:
		light_energy = base_energy
