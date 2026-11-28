extends Node3D
## Spark burst: every few seconds the particles fire and the light flashes.

@export var interval_min := 2.0
@export var interval_max := 5.0
@export var flash_energy := 2.5
@export var particles_path: NodePath
@export var light_path: NodePath

var _particles: CPUParticles3D
var _light: OmniLight3D
var _wait := 0.0
var _flash := 0.0


func _ready() -> void:
	_particles = get_node_or_null(particles_path) as CPUParticles3D
	_light = get_node_or_null(light_path) as OmniLight3D
	_wait = randf_range(interval_min, interval_max)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 6.0)
		if _light:
			_light.light_energy = flash_energy * _flash

	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(interval_min, interval_max)
		_flash = 1.0
		if _particles:
			_particles.restart()
