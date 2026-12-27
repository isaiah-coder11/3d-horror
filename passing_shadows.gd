extends Node
## Something stands where nothing can be.
##
## Now and then, by a wall the suit can see but is not looking straight at, the
## thing's own body is simply standing there — head, shoulders, one step caught
## mid-stride — and then it is not. It is a pop, not a walk-on: there for about
## a second, and gone.
##
## It never crosses the room and it never walks in. It is a sudden glimpse at the
## side of the visor, out where the eye catches movement but nothing is aimed.
## Turn towards it and it is already gone. Only a look that never arrives sees it
## hold.
##
## It takes its wall, its place on it and its timing at random, and it never
## repeats the same glimpse twice.
##
## With the suit lamp switched off the ship is much more willing to let one be
## seen: the wait is shorter, more chances are taken, and the body is bigger.
##
## Nothing here can hurt the suit. It is a glimpse, and the only thing it costs
## is the certainty that the corridor was empty.

const BODY := preload("res://monster_creature.tscn")

@export_group("Timing")
## Seconds into a shift before the first glimpse.
@export var first_delay := 24.0
## Seconds between chances for another.
@export var gap_min := 38.0
@export var gap_max := 92.0
## Not every chance is taken.
@export var chance := 0.55

@export_group("The glimpse")
## How near a wall has to be to be worth standing in, and how close is too
## close: it should be a shape in the background, not a poster by the helmet.
@export var near_range := 14.0
@export var min_distance := 4.0
## How far off the middle of the screen it appears, in degrees. Inside the visor
## the eye catches movement; the middle of the screen is where it must never be.
@export var edge_angle_min := 24.0
@export var edge_angle_max := 42.0
## How long the body stands before it is gone, if the suit never looks at it.
@export var hold_time := 1.1
## How far off the wall the body stands, so its back is not inside the metal.
@export var stand_off := 0.55
## What the view has to be pointed at it for it to vanish: about twenty
## degrees off the crosshair, so a turn towards it is enough.
@export var gaze_cos := 0.93
## How tall the figure is, in metres. Used to find a wall big enough to stand
## one against, never to draw one.
@export var figure_height := 1.9

@export_group("With the lamp off")
## Seconds into the dark before the first glimpse. Much shorter than the wait
## with the beam lit: the dark is when something is allowed to be seen.
@export var lamp_off_first_delay := 8.0
## The gap between chances is squeezed by this much.
@export var lamp_off_gap_scale := 0.3
## ...and this many of those chances are taken.
@export var lamp_off_chance := 0.9
## The figure is taller in the dark, so it reads at the end of a corridor.
@export var lamp_off_height := 2.25

var _dark := false
var _timer := 0.0
var _walls: Array[MeshInstance3D] = []
var _shadow: Node3D
var _at := Vector3.ZERO
var _life := 0.0
var _shown := 0.0


func _ready() -> void:
	_timer = first_delay


func _process(delta: float) -> void:
	if is_instance_valid(_shadow):
		_hold(delta)
		return

	var dark := _lamp_off()
	# The beam being out shortens the wait itself: the dark does not make the
	# suit stand about for half a minute before it shows anything.
	if dark:
		_timer = minf(_timer, lamp_off_first_delay)

	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(gap_min, gap_max) * (lamp_off_gap_scale if dark else 1.0)
	if randf() > (lamp_off_chance if dark else chance):
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var camera := get_viewport().get_camera_3d()
	if player == null or camera == null:
		return
	# Never while the thing itself is already out: one body on the deck at a time.
	if not _director_quiet():
		_timer = 2.0
		return
	if not show_shadow(player, camera):
		# No wall in sight for a shape to stand in. Try again soon rather than a
		# whole gap later, or a dark stretch yields nothing at all.
		_timer = 3.0 if dark else 6.0


## Put a figure's shadow on a wall the suit can see, right now. Returns false
## when no wall is in view: a shadow nobody can catch is not worth the cost.
func show_shadow(player: Node3D, camera: Camera3D) -> bool:
	_dark = _lamp_off()
	if not _director_quiet():
		return false
	var spot := _pick(player, camera)
	if spot.is_empty():
		return false
	_start(spot, camera)
	return true


## True while the suit has its lamp switched off, or the cell is dry. That is
## when the ship is at its most willing to let something be seen.
func _lamp_off() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	return not bool(player.get("lamp_on"))


# ------------------------------------------------------------------ the hold

## The shape stands exactly where it landed. It is gone the moment the suit
## turns its visor on it, and gone anyway after `hold_time`.
func _hold(delta: float) -> void:
	_shown += delta

	if _looked_at():
		_vanish()
		return

	_life -= delta
	if _life <= 0.0:
		_vanish()


func _looked_at() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var to := _at - camera.global_position
	if to.length_squared() < 0.01:
		return true
	return (-camera.global_transform.basis.z).dot(to.normalized()) > gaze_cos


func _vanish() -> void:
	if is_instance_valid(_shadow):
		_shadow.queue_free()
	_shadow = null


# ------------------------------------------------------------------ choosing

func _pick(player: Node3D, camera: Camera3D) -> Dictionary:
	if _walls.is_empty():
		_collect_walls()
	_dark = _lamp_off()
	var height := lamp_off_height if _dark else figure_height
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

			var point: Variant = _edge_point(spot, camera, height, player)
			if point == null:
				continue
			seen.append({"point": point as Vector3, "spot": spot})
	if seen.is_empty():
		return {}
	return seen[randi() % seen.size()]


## Where on this wall the shape stands: far enough off the middle of the screen
## to be caught out of the corner of the eye, never in the middle where it would
## be staring down the crosshair. Null means this wall has no such place.
func _edge_point(spot: Dictionary, camera: Camera3D, height: float,
		player: Node3D) -> Variant:
	var along := spot["along"] as Vector3
	var normal := spot["normal"] as Vector3
	var foot := spot["foot"] as Vector3
	var margin := maxf(float(spot["length"]) * 0.5 - height * 0.35, 0.3)
	var forward := -camera.global_transform.basis.z

	var choices: Array[Vector3] = []
	var steps := 32
	for i in steps + 1:
		var offset := lerpf(-margin, margin, float(i) / float(steps))
		var point := foot + normal * 0.07 + along * offset + Vector3.UP * (height * 0.5)
		var to := point - camera.global_position
		if to.length_squared() < 0.01:
			continue
		var angle := rad_to_deg(acos(clampf(forward.dot(to.normalized()), -1.0, 1.0)))
		if angle < edge_angle_min or angle > edge_angle_max:
			continue
		if not camera.is_position_in_frustum(point):
			continue
		if not _in_sight(camera, point, player):
			continue
		choices.append(point)
	if choices.is_empty():
		return null
	return choices[randi() % choices.size()]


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


# ---------------------------------------------------------------- the glimpse

func _start(chosen: Dictionary, camera: Camera3D) -> void:
	var spot := chosen["spot"] as Dictionary
	_at = chosen["point"] as Vector3

	# Its own body, on its feet in front of the wall, standing there for a second
	# and then not there. The flat shape that used to be drawn on the plating
	# read as a cut-out; this is the thing itself.
	_shadow = BODY.instantiate() as Node3D
	if _shadow == null:
		return
	_shadow.name = "PassingFigure"
	add_child(_shadow)

	# Exactly the place on the wall the glimpse was picked for, taken down to
	# the deck and out far enough that its back is not inside the plating.
	var normal := spot["normal"] as Vector3
	var foot := Vector3(_at.x, 0.0, _at.z) + normal * (stand_off - 0.1)
	foot.y = 0.0
	_shadow.global_position = foot
	if _dark:
		_shadow.scale = Vector3.ONE * 1.1

	var view := camera
	if view == null:
		view = get_viewport().get_camera_3d()
	if view != null:
		var to := view.global_position - foot
		to.y = 0.0
		if to.length() > 0.2:
			_shadow.look_at(foot + to.normalized(), Vector3.UP)

	_shown = 0.0
	_life = hold_time
	# Hold the director off while the figure stands there, and for a short
	# breath after, so two bodies never share the deck.
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("note_glimpse"):
		director.call("note_glimpse", hold_time + 1.5)


func _director_quiet() -> bool:
	var director := get_tree().get_first_node_in_group("director")
	if director == null:
		return true
	if not director.has_method("is_quiet"):
		return true
	return bool(director.call("is_quiet"))
