extends CharacterBody3D
## Heavy suit walk. The suit stays planted on the deck — no jumping — while the
## view itself is never steady (see view_shake.gd).
## WASD = walk, Shift = sprint, Mouse = look, F = suit lamp, B = fit a Battery
## Pack, Esc = free cursor.
##
## The suit also carries the two numbers the rest of the ship reads from it:
## `lamp_charge`, so the beam can be rationed, and `noise`, how far its boots
## carry — the thing in the walls listens for the second one.

## The material the suit lamp runs on. The hull breach takes the same pack as a
## sealant, so every cell fitted is one the hull does not get.
const BATTERY_PACK := "Battery Pack"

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

@export_group("Suit lamp")
## How many seconds of beam the cell holds. A clean shift walks about seventy
## seconds and a shift with one wrong turn walks about ninety-five, so this
## covers a detour with room to spare and still runs dry if the beam is left
## burning through a long night of searching the deck.
@export var lamp_seconds := 160.0
## What one Battery Pack puts back in the cell, in percent. A pack holds a whole
## cell, so fitting one into a cell that is already full is refused and the pack
## stays in the kit.
@export var battery_charge := 100.0

@export_group("Thrown bolt")
## How far the suit can throw a Bolt Pack, in metres.
@export var bolt_range := 8.0
## How long the bolt is in the air, in seconds.
@export var bolt_flight_time := 0.6
## How far the clang carries, in metres: the thing hears it inside this.
@export var bolt_noise_radius := 16.0

@onready var _rig: Node3D = $ViewRig
@onready var _view: Camera3D = $ViewRig/Camera3D

var _pitch := 0.0
var _spawn_point := Vector3.ZERO
var parts := 0                            # escape-pod parts carried to the dock
var materials: Dictionary = {}            # scavenged material name -> how many
var tools: Array[String] = ["Suit Lamp"]   # what the suit is carrying; jobs add more
var lamp_charge := 100.0                  # percent left in the suit lamp's cell
var lamp_on := true
var noise := 0.0                          # 0 standing still, 1 at a sprint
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
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_F:
		toggle_lamp()
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_B:
		fit_battery()
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_Q:
		throw_bolt()
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	_tick_lamp(delta)
	if frozen:
		velocity = Vector3.ZERO
		noise = move_toward(noise, 0.0, delta * 2.0)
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

	# The engine reads `velocity` along the world axes, while `rotation.y` is only
	# the suit's own turn inside the ship — and the ship swings slowly under it.
	# Aiming the walk with the local turn therefore pushed the suit to one side
	# of the visor by however far the ship had rolled so far. The heading comes
	# from the suit's place in the world, so forward always means forward.
	var heading := global_rotation.y
	var desired := Basis(Vector3.UP, heading) * direction * max_speed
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

	noise = lerpf(noise, _noise_target(), 1.0 - exp(-5.0 * delta))

	if global_position.y < respawn_height:
		_respawn()


## The lamp is a cell, not a switch left on: it only burns. Nothing fills it
## again by itself — a Battery Pack, fitted with `fit_battery`, is the only way
## back to a lit beam.
func _tick_lamp(delta: float) -> void:
	if not lamp_on:
		return
	lamp_charge = maxf(0.0, lamp_charge - 100.0 / maxf(lamp_seconds, 1.0) * delta)
	if lamp_charge <= 0.0:
		lamp_on = false


## Fit one Battery Pack: the cell fills and the beam comes back on. A pack is a
## whole cell, so a cell that is already full keeps the pack. The hull breach
## takes the same pack as a sealant, so this spends a repair as well.
func fit_battery() -> bool:
	if lamp_charge >= 100.0 or not take_material(BATTERY_PACK, 1):
		return false
	lamp_charge = minf(100.0, lamp_charge + battery_charge)
	lamp_on = true
	return true


func toggle_lamp() -> void:
	if not lamp_on and lamp_charge <= 1.0:
		return   # nothing left in the cell to light it with
	lamp_on = not lamp_on


## Throws one Bolt Pack ahead onto the deck. The clang pulls the thing over to
## look at where it lands, so the suit can slip away while it does.
func throw_bolt() -> bool:
	if frozen or not take_material("Bolt Pack", 1):
		return false
	var forward := -_view.global_transform.basis.z
	var from := _view.global_position + forward * 0.45
	var land := from + forward * bolt_range
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, land)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		land = Vector3(land.x, 0.06, land.z)
	else:
		land = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.06

	var bolt := MeshInstance3D.new()
	bolt.name = "ThrownBolt"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.05, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.58, 0.48)
	mat.metallic = 0.8
	mat.roughness = 0.35
	mesh.material = mat
	bolt.mesh = mesh
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(bolt)
	bolt.global_position = from

	var flight := create_tween()
	flight.tween_method(_move_bolt.bind(bolt, from, land), 0.0, 1.0, bolt_flight_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.finished.connect(_bolt_landed.bind(bolt, land))
	return true


func _move_bolt(t: float, bolt: Node3D, from: Vector3, land: Vector3) -> void:
	if not is_instance_valid(bolt):
		return
	var at := from.lerp(land, t)
	at.y += sin(t * PI) * 0.55
	bolt.global_position = at
	bolt.rotate_x(0.35)


func _bolt_landed(bolt: Node3D, land: Vector3) -> void:
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("hear_noise"):
		director.call("hear_noise", land, bolt_noise_radius)
	if not is_instance_valid(bolt):
		return
	# It lies on the deck a few seconds, so the suit can see where the clang is.
	var settle := bolt.create_tween()
	settle.tween_property(bolt, "rotation", Vector3.ZERO, 0.25)
	settle.tween_interval(4.0)
	settle.tween_callback(bolt.queue_free)


## How much of the deck the suit's boots are telling the ship about. Walking
## is quiet enough to be missed; a sprint is heard down the spine. Squared, so
## a plain walk stays a third of the way up the scale instead of nearly two
## thirds, and the noise only really climbs once the suit is running.
func _noise_target() -> float:
	var speed := Vector2(velocity.x, velocity.z).length()
	var top := max_speed * sprint_scale
	var lift := clampf((speed - 0.4) / maxf(top - 0.4, 0.1), 0.0, 1.0)
	return lift * lift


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
