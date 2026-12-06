extends Node
## Something walks past, where nothing can be.
##
## Now and then, on a wall the suit can see but is not looking straight at, the
## shadow of somebody tall crosses the plating — head, shoulders, a stride — and
## is gone. Nothing casts it. There is nothing down there, and there never was.
##
## The shadow is a flat figure multiplied into the wall's lighting, so it only
## shows where light is falling and slides exactly as a real shadow would. It
## takes its wall, its direction and its timing at random, and it never repeats
## the same crossing twice.
##
## Nothing here can hurt the suit. It is a glimpse, and the only thing it costs
## is the certainty that the corridor was empty.

const FIGURE_SHADER := preload("res://shadow_figure.gdshader")

@export_group("Timing")
## Seconds into a shift before the first crossing.
@export var first_delay := 24.0
## Seconds between chances for another.
@export var gap_min := 38.0
@export var gap_max := 92.0
## Not every chance is taken.
@export var chance := 0.55

@export_group("The crossing")
## How near a wall has to be to be worth crossing, and how close is too close:
## it should be a shape in the background, not a poster by the helmet. Far off
## it is only a few pixels, so this stays short enough to read.
@export var near_range := 14.0
@export var min_distance := 4.0
## Metres per second it walks. Quicker than the suit, slower than a run.
@export var speed_min := 1.6
@export var speed_max := 2.6
## How far it crosses, at most.
@export var travel := 6.0
## How tall the figure is, in metres.
@export var figure_height := 1.9
## How dark the shadow goes at its heart.
@export var darkness := 0.85

var _timer := 0.0
var _walls: Array[MeshInstance3D] = []
var _shadow: MeshInstance3D
var _material: ShaderMaterial
var _from := Vector3.ZERO
var _along := Vector3.ZERO
var _basis := Basis()
var _walked := 0.0
var _length := 0.0
var _speed := 2.0
var _gait := 0.0


func _ready() -> void:
	_timer = first_delay


func _process(delta: float) -> void:
	if is_instance_valid(_shadow):
		_walk(delta)
		return

	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(gap_min, gap_max)
	if randf() > chance:
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var camera := get_viewport().get_camera_3d()
	if player == null or camera == null:
		return
	show_shadow(player, camera)


## Put a figure's shadow on a wall the suit can see, right now. Returns false
## when no wall is in view: a shadow nobody can catch is not worth the walk.
func show_shadow(player: Node3D, camera: Camera3D) -> bool:
	var spot := _pick(player, camera)
	if spot.is_empty():
		return false
	_start(spot, camera)
	return true


# ------------------------------------------------------------------ choosing

func _pick(player: Node3D, camera: Camera3D) -> Dictionary:
	if _walls.is_empty():
		_collect_walls()
	var seen: Array[Dictionary] = []
	for wall in _walls:
		if not is_instance_valid(wall):
			continue
		for spot in _faces_toward(wall, player.global_position):
			# How far the suit stands off that face, not how far its middle is:
			# a long wall is still close when its centre is far down the corridor.
			var normal := spot["normal"] as Vector3
			var foot := spot["foot"] as Vector3
			var distance := absf((player.global_position - foot).dot(normal))
			if distance < min_distance or distance > near_range:
				continue

			var near := spot["near"] as Vector3
			var to := near - camera.global_position
			if to.length_squared() < 0.01:
				continue
			# The face has to be turned towards the suit. A wall seen along its
			# own plane flattens the figure into a sliver nobody can read.
			if normal.dot(-to.normalized()) < 0.45:
				continue
			# And it has to be in the picture, and truly in sight: a shadow
			# behind a bulkhead is a shadow nobody will ever see.
			if not camera.is_position_in_frustum(near):
				continue
			if not _in_sight(camera, near, player):
				continue
			seen.append(spot)
	if seen.is_empty():
		return {}
	return seen[randi() % seen.size()]


func _in_sight(camera: Camera3D, point: Vector3, player: Node3D) -> bool:
	var space := camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point)
	query.collide_with_areas = false
	# The suit's own capsule sits around the camera and would catch every ray.
	if player is CollisionObject3D:
		query.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	return (hit["position"] as Vector3).distance_to(point) < 0.35


func _collect_walls() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node in scene.find_children("Wall_*", "MeshInstance3D", true, false):
		_walls.append(node as MeshInstance3D)


## Every tall face of a wall the suit is standing in front of, and therefore
## looking at: which way is out of it, which way runs along it, how long it is.
##
## All four upright sides are offered, not only the one facing the suit most
## squarely: a corridor wall is mostly seen at a glancing angle, and its narrow
## end cap must not disqualify it.
func _faces_toward(wall: MeshInstance3D, point: Vector3) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var ship := wall.get_parent_node_3d()
	if ship == null:
		return found
	# Every wall on this ship is a unit box scaled into place by its own
	# transform, so the box is measured in the ship's frame, where every face is
	# still square, and only the directions are carried out into the world.
	var box: AABB = wall.transform * wall.get_aabb()
	if box.size.y < figure_height * 1.1:
		return found
	var local: Vector3 = ship.to_local(point)
	var ship_basis := ship.global_transform.basis

	for i in [0, 2]:
		for side in [-1.0, 1.0]:
			var n := Vector3.ZERO
			var f := box.get_center()
			if i == 0:
				n.x = side
				f.x = box.position.x if side < 0.0 else box.end.x
			else:
				n.z = side
				f.z = box.position.z if side < 0.0 else box.end.z

			var length := box.size.z if i == 0 else box.size.x
			if length < 3.0:
				continue

			var outward := (ship_basis * n).normalized()
			var to_suit := local - f
			if to_suit.length_squared() < 0.01:
				continue
			if outward.dot((ship_basis * to_suit).normalized()) < 0.3:
				continue

			var along := Vector3(0.0, 0.0, 1.0) if i == 0 else Vector3(1.0, 0.0, 0.0)
			var along_world := (ship_basis * along).normalized()
			var run := clampf((local - f).dot(along), -length * 0.5, length * 0.5)
			found.append({
				"foot": ship.global_transform * Vector3(f.x, box.position.y, f.z),
				"near": ship.global_transform * (f + along * run),
				"normal": outward,
				"along": along_world,
				"length": length,
			})
	return found


# ---------------------------------------------------------------- the crossing

func _start(spot: Dictionary, camera: Camera3D) -> void:
	var height := figure_height
	var length := float(spot["length"])
	var along := spot["along"] as Vector3
	var foot := spot["foot"] as Vector3
	var normal := spot["normal"] as Vector3

	_length = minf(travel, maxf(length * 0.5, 1.0))
	var margin := maxf((length - _length) * 0.5, 0.0)
	var direction := 1.0 if randf() < 0.5 else -1.0
	_along = along * direction

	# Where along the wall it crosses: off to the side of what the suit is
	# looking at, so it is caught in passing and never stared at, but well
	# inside the picture where the dark edge of the visor has not eaten it.
	var centre := randf_range(-margin, margin)
	var forward := -camera.global_transform.basis.z
	var off_side: Array[float] = []
	var steps := 24
	for i in steps + 1:
		var at := lerpf(-margin, margin, float(i) / float(steps))
		var point := foot + normal * 0.07 + along * at + Vector3.UP * (height * 0.5)
		var to := point - camera.global_position
		if to.length_squared() < 0.01:
			continue
		var angle := rad_to_deg(forward.angle_to(to))
		if angle >= 18.0 and angle <= 38.0:
			off_side.append(at)
	if not off_side.is_empty():
		centre = off_side[randi() % off_side.size()]
	var start := centre - direction * _length * 0.5
	_walked = 0.0
	_gait = randf_range(0.0, TAU)
	_speed = randf_range(speed_min, speed_max)

	var quad := QuadMesh.new()
	quad.size = Vector2(height * 0.62, height)
	_shadow = MeshInstance3D.new()
	_shadow.name = "PassingShadow"
	_shadow.mesh = quad
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.extra_cull_margin = height

	_material = ShaderMaterial.new()
	_material.shader = FIGURE_SHADER
	# `darkness` is how much of the wall's light the figure takes away: the
	# figure multiplies the plating by what is left.
	_material.set_shader_parameter("shadow_color", Vector3.ONE * (1.0 - darkness))
	_material.set_shader_parameter("opacity", 0.0)
	_material.set_shader_parameter("gait", _gait)
	_shadow.material_override = _material

	add_child(_shadow)

	# Flat on the wall, a few centimetres proud of it so the plating never
	# swallows the figure.
	_basis = Basis(_along, Vector3.UP, _along.cross(Vector3.UP))
	_from = foot + normal * 0.07 + along * start + Vector3.UP * (height * 0.5)
	_shadow.global_transform = Transform3D(_basis, _from)


func _walk(delta: float) -> void:
	var step := _speed * delta
	_walked += step
	_gait += delta * 5.4

	# It comes out of the dark and goes back into it.
	var fade := clampf(minf(_walked, _length - _walked) / 0.7, 0.0, 1.0)
	_material.set_shader_parameter("opacity", fade)
	_material.set_shader_parameter("gait", _gait)

	var bob := sin(_gait) * 0.018
	_shadow.global_transform = Transform3D(_basis, _from + _along * _walked + Vector3.UP * bob)

	if _walked >= _length:
		_shadow.queue_free()
		_shadow = null
		_material = null
