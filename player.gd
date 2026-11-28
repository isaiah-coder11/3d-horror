extends CharacterBody3D
## Moon walk: real gravity, but only lunar strength (1.62 m/s^2). Jumps arc high
## and hang a long time, and the dust gives you almost no grip, so you skid.
## WASD = walk, Space = jump, Shift = sprint, Mouse = look, Esc = free cursor.

@export var gravity := 3.0                # heavier than the Moon, still floaty
@export var max_speed := 4.0
@export var sprint_scale := 1.8
@export var ground_accel := 4.0
@export var air_accel := 1.2              # little steering control once airborne
@export var ground_damping := 1.8         # low = long skid on the dust
@export var air_damping := 0.2
@export var jump_velocity := 3.8          # ~2.4 m high, ~2.5 s of hang time
@export var mouse_sensitivity := 0.0025
@export var pitch_limit := 1.45
@export var respawn_height := -50.0       # fall off the slab and you get put back

@onready var _camera: Camera3D = $Camera3D

var _pitch := 0.0
var _spawn_point := Vector3.ZERO


func _ready() -> void:
	_spawn_point = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -pitch_limit, pitch_limit)
		_camera.rotation.x = _pitch
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	if on_floor:
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta

	# Walk direction, camera-relative, flat on the ground plane.
	var direction := Vector3(_axis(KEY_A, KEY_D), 0.0, _axis(KEY_W, KEY_S))
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var desired := Basis(Vector3.UP, rotation.y) * direction * max_speed
	if Input.is_physical_key_pressed(KEY_SHIFT):
		desired *= sprint_scale

	# Ease toward the target instead of snapping: heavy suit, dusty footing.
	var rate: float
	if direction == Vector3.ZERO:
		rate = ground_damping if on_floor else air_damping
	else:
		rate = ground_accel if on_floor else air_accel

	var blend := 1.0 - exp(-rate * delta)
	velocity.x = lerpf(velocity.x, desired.x, blend)
	velocity.z = lerpf(velocity.z, desired.z, blend)

	move_and_slide()

	if global_position.y < respawn_height:
		_respawn()


func _respawn() -> void:
	global_position = _spawn_point
	velocity = Vector3.ZERO


func _axis(negative_key: int, positive_key: int) -> float:
	var value := 0.0
	if Input.is_physical_key_pressed(negative_key):
		value -= 1.0
	if Input.is_physical_key_pressed(positive_key):
		value += 1.0
	return value
