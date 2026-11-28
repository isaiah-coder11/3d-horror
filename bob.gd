extends Node3D
## Slow drift: glides the node on Y and optionally turns it.
## Driven from _physics_process so the motion is stepped with the physics tick
## instead of the render frame (render-frame drift on a moving prop reads as
## vibration/stutter when the camera or physics timing varies).

@export var amplitude := 0.25
@export var speed := 0.5
@export var spin_speed := 0.0

var _base := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_base = position
	_t = randf() * TAU
	set_physics_process(true)
	set_process(false)


func _physics_process(delta: float) -> void:
	_t += delta
	position = _base + Vector3(0.0, sin(_t * speed) * amplitude, 0.0)
	if not is_zero_approx(spin_speed):
		rotate_y(spin_speed * delta)
