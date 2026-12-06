extends CharacterBody3D
## Heavy suit walk. The suit stays planted on the deck — no jumping — while the
## view itself is never steady (see view_shake.gd).
## WASD = walk, Shift = sprint, Mouse = look, Esc = free cursor.

@export var gravity := 12.0               # real-ish gravity: the suit has weight
@export var max_speed := 3.6
@export var sprint_scale := 1.6
@export var ground_accel := 12.0
@export var air_accel := 3.5               # little steering once airborne
@export var ground_damping := 10.0         # stops when you stop, no skidding
@export var air_damping := 0.5
@export var mouse_sensitivity := 0.0025
@export var pitch_limit := 1.45
@export var respawn_height := -50.0        # fall off the slab and you get put back

@onready var _rig: Node3D = $ViewRig
@onready var _view: Camera3D = $ViewRig/Camera3D

var _pitch := 0.0
var _spawn_point := Vector3.ZERO
var parts := 0                            # escape-pod parts carried to the dock
var materials: Dictionary = {}            # scavenged material name -> how many
var tools: Array[String] = ["Suit Lamp"]   # what the suit is carrying; jobs add more
var _was_on_floor := true
var frozen := false   # true while the thing has hold of the suit, or the run is over


func _ready() -> void:
	# Kept in the ship's own space: she turns slowly, and the suit turns with
	# her, so a respawn must not be aimed at a place the ship has left behind.
	_spawn_point = position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -pitch_limit, pitch_limit)
		_rig.rotation.x = _pitch
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	var on_floor := is_on_floor()
	var fall_speed := velocity.y

	if not on_floor:
		velocity.y -= gravity * delta

	# Walk direction, camera-relative, flat on the ground plane.
	var direction := Vector3(_axis(KEY_A, KEY_D), 0.0, _axis(KEY_W, KEY_S))
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var desired := Basis(Vector3.UP, rotation.y) * direction * max_speed
	if Input.is_physical_key_pressed(KEY_SHIFT):
		desired *= sprint_scale

	var rate: float
	if direction == Vector3.ZERO:
		rate = ground_damping if on_floor else air_damping
	else:
		rate = ground_accel if on_floor else air_accel

	var blend := 1.0 - exp(-rate * delta)
	velocity.x = lerpf(velocity.x, desired.x, blend)
	velocity.z = lerpf(velocity.z, desired.z, blend)

	move_and_slide()

	if is_on_floor() and not _was_on_floor and fall_speed < -2.5:
		_view.land(clampf(-fall_speed / 9.0, 0.15, 1.0))
	_was_on_floor = is_on_floor()

	if global_position.y < respawn_height:
		_respawn()


## Called by the monster: all control stops and the suit is turned to face it,
## tipped up or down so the thing's face lands in the middle of the visor.
func force_look_at(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)
	var to := point - _view.global_position
	var level := Vector2(to.x, to.z).length()
	_pitch = clampf(atan2(to.y, maxf(level, 0.05)), -pitch_limit, pitch_limit)
	_rig.rotation.x = _pitch


func add_tool(tool_name: String) -> void:
	if tool_name.is_empty() or tools.has(tool_name):
		return
	tools.append(tool_name)


func add_material(material: String, count: int = 1) -> void:
	if material.is_empty() or count <= 0:
		return
	materials[material] = int(materials.get(material, 0)) + count


func material_count(material: String) -> int:
	return int(materials.get(material, 0))


func take_material(material: String, count: int) -> bool:
	var held := material_count(material)
	if held < count:
		return false
	materials[material] = held - count
	return true


func _respawn() -> void:
	position = _spawn_point
	velocity = Vector3.ZERO


func _axis(negative_key: int, positive_key: int) -> float:
	var value := 0.0
	if Input.is_physical_key_pressed(negative_key):
		value -= 1.0
	if Input.is_physical_key_pressed(positive_key):
		value += 1.0
	return value
