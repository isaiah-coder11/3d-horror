extends Node3D
## Dragged blood on the spine deck, built as streaks instead of boxes.
##
## Each mark is a flat ribbon a few millimetres over the plating: a ragged
## centreline that wanders down the hall, a width that pinches, widens and
## frays to nothing at both ends, thin finger drags beside it, a few irregular
## pools and a spray of droplets. All of it is merged into one mesh with one
## material, and the random numbers are seeded, so the deck looks the same
## every run.
##
## A second, shorter drag runs from the hatch of Cabin 1 across the walkway to
## the head of the long trail, and two handprints slide down the wall beside
## that hatch: whatever went down the spine came out of that cabin first.

@export var build_streaks := true
@export var blood_color := Color(0.16, 0.028, 0.024)
@export var blood_highlight := Color(0.30, 0.052, 0.042)
@export var wet_roughness := 0.2
@export var deck_y := 0.07

const SEED := 5507
## The spine's west wall face, and how far the handprints stand off it: the
## wall ribs and trim reach 6 cm, so the print sits just clear of both.
const SPINE_WEST_FACE := -4.0
const WALL_PROUD := 0.105

## The drag path in deck space (x, z), from the pool in the mid spine to the
## tail by the south hatch. A Catmull-Rom spline runs through these points.
var _path_points: Array[Vector2] = [
	Vector2(0.62, 7.6),
	Vector2(0.47, 9.6),
	Vector2(0.30, 11.7),
	Vector2(0.16, 13.8),
	Vector2(-0.02, 15.6),
	Vector2(-0.38, 17.4),
	Vector2(-0.74, 19.0),
	Vector2(-0.86, 20.2),
]

## From the threshold of Cabin 1's hatch (x = -4.0, z = 7.0) across the
## walkway, to the pool where the long drag starts.
var _spur_points: Array[Vector2] = [
	Vector2(-4.02, 7.02),
	Vector2(-3.15, 7.10),
	Vector2(-2.25, 7.20),
	Vector2(-1.30, 7.34),
	Vector2(-0.30, 7.48),
	Vector2(0.62, 7.6),
]

## The path being drawn: the long drag, or the spur while it is built.
var _pts: Array[Vector2] = []

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not build_streaks:
		return
	_rng.seed = SEED
	_build()
	_commit()
	print("blood_streaks: %d streak vertices" % _verts.size())


func _build() -> void:
	_pts = _path_points
	# The drag itself, and the finger marks that split off it.
	_ribbon(0.0, 1.0, 0.40, 0.0, 0.0, 0.45, 170)
	_ribbon(0.02, 0.72, 0.105, 0.34, 0.24, 0.28, 80)
	_ribbon(0.07, 0.86, 0.075, -0.30, -0.18, 0.16, 80)
	_ribbon(0.16, 0.58, 0.055, 0.58, 0.44, 0.06, 60)
	_ribbon(0.24, 0.68, 0.045, -0.54, -0.40, 0.06, 60)
	_ribbon(0.40, 0.90, 0.038, 0.20, 0.10, 0.10, 55)

	# Pools: where the drag started, where it caught and where it ended.
	var start := _path(0.015)
	var start_tan := _tangent(0.015)
	var angle := atan2(start_tan.y, start_tan.x)
	_blob(start, 0.36, 2.0, angle, 0.62)
	_blob(start + Vector2(-0.28, 0.34), 0.17, 1.3, 0.4, 0.45)
	_blob(start + Vector2(0.30, -0.22), 0.12, 1.5, angle, 0.38)
	_blob(_path(0.34), 0.20, 1.8, angle, 0.42)
	_blob(_path(0.70) + Vector2(0.14, 0.04), 0.14, 1.6, 0.2, 0.32)
	_blob(_path(0.985), 0.20, 1.5, angle, 0.35)

	# Droplets thrown off the drag, mostly beside it.
	for i in 52:
		var t := _rng.randf_range(0.0, 0.99)
		var p := _path(t)
		var along := _tangent(t)
		var normal := Vector2(-along.y, along.x)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var reach := _rng.randf_range(0.14, 0.70) * _rng.randf_range(0.4, 1.0)
		var q := p + normal * side * reach + along * _rng.randf_range(-0.3, 0.3)
		q.x = clampf(q.x, -2.0, 2.0)
		q.y = clampf(q.y, 7.0, 20.1)
		var radius := _rng.randf_range(0.016, 0.062)
		_blob(q, radius, _rng.randf_range(1.0, 1.9), angle + _rng.randf_range(-0.5, 0.5),
			_rng.randf_range(0.08, 0.75))

	# Built last so the seeded stream for the long drag above never changes.
	_build_spur()


## The shorter drag from Cabin 1's hatch across the walkway, with its own
## finger marks, its pool at the hatch, and the prints on the wall beside it.
func _build_spur() -> void:
	_pts = _spur_points
	_ribbon(0.0, 1.0, 0.24, 0.0, 0.0, 0.42, 90)
	_ribbon(0.04, 0.80, 0.060, 0.15, 0.07, 0.20, 60)
	_ribbon(0.10, 0.88, 0.045, -0.16, -0.09, 0.14, 60)
	var hatch := _path(0.02)
	_blob(hatch, 0.19, 1.5, 0.2, 0.40)
	_blob(hatch + Vector2(0.10, 0.26), 0.10, 1.3, 0.5, 0.30)
	_blob(_path(0.50), 0.13, 1.6, 0.1, 0.30)
	_blob(_path(0.97), 0.24, 1.6, 0.1, 0.34)
	for i in 30:
		var t := _rng.randf_range(0.0, 1.0)
		var p := _path(t)
		var along := _tangent(t)
		var normal := Vector2(-along.y, along.x)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var q := p + normal * side * _rng.randf_range(0.10, 0.38) + along * _rng.randf_range(-0.22, 0.22)
		if q.x < SPINE_WEST_FACE + 0.06:
			q.x = SPINE_WEST_FACE + 0.06
		_blob(q, _rng.randf_range(0.012, 0.048), _rng.randf_range(1.0, 1.8),
			_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.08, 0.6))
	# Two hands dragged down the plate either side of the hatch: one on each
	# stretch of wall, a little lower the further it got.
	_wall_hand(5.74, 1.34, 1.0, 0.0)
	_wall_hand(8.26, 1.18, 1.08, 0.14)


## The drag path at t in 0..1.
func _path(t: float) -> Vector2:
	var n := _pts.size() - 1
	var s := clampf(t, 0.0, 1.0) * float(n)
	var i := mini(int(floor(s)), n - 1)
	var u := s - float(i)
	var p0 := _pts[maxi(i - 1, 0)]
	var p1 := _pts[i]
	var p2 := _pts[i + 1]
	var p3 := _pts[mini(i + 2, n)]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)


func _tangent(t: float) -> Vector2:
	var a := _path(maxf(0.0, t - 0.005))
	var b := _path(minf(1.0, t + 0.005))
	var d := b - a
	if d.length_squared() < 0.000001:
		return Vector2(0.0, 1.0)
	return d.normalized()


## One streak: a flat ribbon that follows the drag path between t0 and t1,
## running beside it by off0..off1 and tapering to nothing at both ends.
func _ribbon(t0: float, t1: float, half_width: float, off0: float, off1: float,
		shade: float, samples: int) -> void:
	var prev_l := -1
	var prev_r := -1
	for i in samples + 1:
		var s := float(i) / float(samples)
		var t := lerpf(t0, t1, s)
		var here := _path(t)
		var along := _tangent(t)
		var normal := Vector2(-along.y, along.x)
		var offset := lerpf(off0, off1, s)
		var taper := pow(sin(PI * s), 0.62)
		var wide := half_width * (0.22 + 0.78 * taper)
		wide *= _rng.randf_range(0.72, 1.22)
		# Dry breaks, so the streak is not one unbroken stripe.
		if _rng.randf() < 0.09:
			wide *= 0.28
		var left := here + normal * (offset + wide) + along * _rng.randf_range(-0.02, 0.02)
		var right := here + normal * (offset - wide) + along * _rng.randf_range(-0.02, 0.02)
		var il := _add_vert(left, _shade(shade + _rng.randf_range(-0.28, 0.18)).darkened(_rng.randf_range(0.0, 0.2)))
		var ir := _add_vert(right, _shade(shade + _rng.randf_range(-0.28, 0.18)).darkened(_rng.randf_range(0.0, 0.2)))
		if i > 0:
			_tri(prev_l, prev_r, il)
			_tri(prev_r, ir, il)
		prev_l = il
		prev_r = ir


## An irregular filled blob: a pool or a droplet, squeezed along `stretch`.
func _blob(center: Vector2, radius: float, stretch: float, angle: float, shade: float) -> void:
	var ring := 12
	var radii: Array[float] = []
	for k in ring:
		radii.append(radius * _rng.randf_range(0.7, 1.3))
	var core := _add_vert(center, _shade(shade).darkened(0.18))
	var prev := -1
	for i in ring + 1:
		var a := TAU * float(i) / float(ring)
		var r: float = radii[i % ring]
		var local := Vector2(cos(a) * r * stretch, sin(a) * r).rotated(angle)
		var idx := _add_vert(center + local,
			_shade(shade + _rng.randf_range(-0.25, 0.2)).darkened(_rng.randf_range(0.0, 0.28)))
		if i > 0:
			_tri(core, prev, idx)
		prev = idx


func _shade(amount: float) -> Color:
	return blood_color.lerp(blood_highlight, clampf(amount, 0.0, 1.0))


func _add_vert(point: Vector2, color: Color) -> int:
	_verts.append(Vector3(point.x, _floor_y(point.x), point.y))
	_normals.append(Vector3.UP)
	_colors.append(color)
	return _verts.size() - 1


## How high the deck is under x: the walkway slab stands 6 cm proud of the
## deck, the guide strips on it 3 cm higher again, and the plating off the
## walkway only a few millimetres. Blood follows the floor it lies on.
func _floor_y(x: float) -> float:
	var ax := absf(x)
	if ax <= 2.113:
		return deck_y
	if ax < 2.153:
		return lerpf(deck_y, 0.015, (ax - 2.113) / 0.04)
	if ax > 2.28 and ax < 2.386:
		return 0.096
	if ax >= 2.386 and ax <= 2.426:
		return lerpf(0.096, 0.015, (ax - 2.386) / 0.04)
	return 0.015


## A vertex on the spine's west wall, in (z, y) deck coordinates.
func _add_wall_vert(point: Vector2, color: Color) -> int:
	_verts.append(Vector3(SPINE_WEST_FACE + WALL_PROUD, point.y, point.x))
	_normals.append(Vector3.RIGHT)
	_colors.append(color)
	return _verts.size() - 1


## A handprint on the wall: an irregular palm, four fingers and the heel of the
## hand dragged down the plate, tapering to nothing.
func _wall_hand(z: float, y: float, hand_scale: float, lean: float) -> void:
	var shade0 := 0.36
	_wall_blob(Vector2(z, y), 0.070 * hand_scale, 1.18, lean, shade0)
	var splay: Array[float] = [-0.62, -0.20, 0.20, 0.60]
	for k in splay.size():
		var a: float = splay[k]
		var base := Vector2(z + a * 0.060 * hand_scale, y + 0.105 * hand_scale)
		_wall_streak(base, Vector2(a * 0.34 + lean, 1.0), 0.15 * hand_scale, 0.014 * hand_scale,
			shade0 - 0.06)
	_wall_streak(Vector2(z - 0.01, y - 0.085 * hand_scale), Vector2(0.16 + lean, -1.0),
		0.46 * hand_scale, 0.036 * hand_scale, shade0)


## A tapered streak on the wall from `start` along `dir` (in z, y space).
func _wall_streak(start: Vector2, dir: Vector2, length: float, half_width: float,
		shade: float) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var samples := 10
	var prev_l := -1
	var prev_r := -1
	for i in samples + 1:
		var s := float(i) / float(samples)
		var wobble := _rng.randf_range(-0.006, 0.006)
		var c := start + d * (length * s) + n * wobble
		var wide := maxf(half_width * pow(1.0 - s, 0.7) * _rng.randf_range(0.8, 1.15), 0.0005)
		var col := _shade(shade + _rng.randf_range(-0.18, 0.12)).darkened(_rng.randf_range(0.0, 0.15))
		var il := _add_wall_vert(c + n * wide, col)
		var ir := _add_wall_vert(c - n * wide, col)
		if i > 0:
			_tri(prev_l, prev_r, il)
			_tri(prev_r, ir, il)
		prev_l = il
		prev_r = ir


## An irregular filled patch on the wall plane, for the palm of a handprint.
func _wall_blob(center: Vector2, radius: float, stretch: float, angle: float,
		shade: float) -> void:
	var ring := 12
	var radii: Array[float] = []
	for k in ring:
		radii.append(radius * _rng.randf_range(0.72, 1.28))
	var core := _add_wall_vert(center, _shade(shade).darkened(0.16))
	var prev := -1
	for i in ring + 1:
		var a := TAU * float(i) / float(ring)
		var r: float = radii[i % ring]
		var local := Vector2(cos(a) * r * stretch, sin(a) * r).rotated(angle)
		var idx := _add_wall_vert(center + local,
			_shade(shade + _rng.randf_range(-0.2, 0.15)).darkened(_rng.randf_range(0.0, 0.22)))
		if i > 0:
			_tri(core, prev, idx)
		prev = idx


func _tri(a: int, b: int, c: int) -> void:
	_indices.append(a)
	_indices.append(b)
	_indices.append(c)


func _commit() -> void:
	if _verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = 0.05
	mat.roughness = wet_roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)

	var node := MeshInstance3D.new()
	node.name = "BloodStreakMesh"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
