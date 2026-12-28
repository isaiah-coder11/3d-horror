extends Node3D
## The thing that comes out of the vents: a starved, wet-skinned thing with a
## long narrow skull, two small deep-set eyes and a mouth of thin needles. The
## body is built in the scene file so it can be nudged node by node in the
## editor; this script only animates it.
##
## It is never quite still. It breathes, its jaw keeps working, its head
## twitches now and then, and it tips its face down to keep its eyes on the
## suit's visor — so what you see is the eyes and the teeth, not a chest.
## Once it is moving it runs: arms and legs swinging off their own joints, head
## bobbing, body leaning into the chase.
##
## monster_director.gd calls flare() when it takes hold of the suit, devour()
## for the lunge that ends a run, and face_point() to point the suit's forced
## stare at its eyes.

@export var eye_glow := 2.0           # emission multiplier on the eye points
@export var eye_light_energy := 0.12  # the small white light between the eyes
@export var idle_motion := true
@export var look_at_visor := true     # the head tips to keep its eyes on you
@export var scan_yaw := 0.55          # how far the skull sweeps when it hunts around
@export var scan_speed := 1.5         # how fast that sweep goes
@export var hunch := 0.45             # how far it leans over the suit (radians)
@export var chomp := 0.05             # how far the lower jaw drops (metres)
@export var stride_swing := 0.62      # how far the arms and legs swing (radians)
@export var run_lean := 0.22          # how far it leans into a run (radians)
@export var run_bob := 0.045          # how hard each stride drops and lifts it
@export var hip_twist := 0.13         # the pelvis swinging under a run
@export var torso_twist := 0.18       # the chest turning against the hips
@export var torso_roll := 0.09        # ...and leaning side to side
@export var body_scale := 1.25        # how big it is: big enough to read in the dark
@export var crawl_bend := 1.45        # body tipped flat when it is on the ceiling
@export var crawl_limb := 1.1         # limbs bent up onto the ceiling (radians)
@export var eye_widen := 1.0          # how much bigger the eyes are
@export var eye_spread := 0.0         # ...and how much wider apart
@export var tooth_size := 1.0         # how much bigger the teeth are
@export var tooth_out := 0.0          # how far they poke out of the mouth
@export var wobble_strength := 0.16   # how hard the head shakes while it has you
@export var wobble_speed := 9.0
@export var leap_lean := 0.95         # body tipped head-first through a leap (radians)
@export var drop_lean := 0.16         # body tipped forward as it falls (radians)
@export var miss_crouch := 0.55       # how low it sits after a missed leap
@export var feast_tooth_scale := 2.1  # how much the teeth swell for the final bite
@export var feast_lean := 0.22        # how far it pushes its face into the visor
@export var feast_bend := 0.1         # a small head tip, so the face stays in view
@export var feast_open := 0.3         # share of the bite spent opening the maw
@export var feast_shut := 0.88        # ...and where the snap shut starts, so it lands on the cut

var _t := 0.0
var _flare := 0.0
var _gait := 0.0
var _stride := 0.0
var _twitch := 0.0
var _next_twitch := 2.0
var _look_pitch := 0.0
var _look_yaw := 0.0
var _devour_left := 0.0
var _feast_left := 0.0
var _feast_len := 0.0
var _held := false
var _scanning := false
var _scan_t := 0.0
var _wobble := 0.0
var _action := ""           # "" | leap | drop | miss
var _action_t := 0.0
var _action_len := 0.0
var _wall := false         # plastered to a wall, not the ceiling
var _neck: Node3D
var _neck_rest := Transform3D.IDENTITY

var _body: Node3D
var _head: Node3D
var _light: OmniLight3D
var _eye_mat: StandardMaterial3D

var _body_rest := Transform3D.IDENTITY
var _head_rest := Transform3D.IDENTITY
var _last_pos := Vector3.ZERO

var _jaw: Array[Node3D] = []
var _jaw_rest: Array[Vector3] = []
var _teeth: Array[MeshInstance3D] = []
var _teeth_rest: Array[Vector3] = []

var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D

const ARM_LIMB := ["UpperArm_%s", "Elbow_%s", "Forearm_%s", "Wrist_%s",
	"ForearmTendon_%s_0", "ForearmTendon_%s_1", "ForearmTendon_%s_2", "Hand_%s"]
const LEG_LIMB := ["Thigh_%s", "Knee_%s", "Shin_%s", "Ankle_%s", "Foot_%s"]


func _ready() -> void:
	_t = randf() * TAU
	# Every body the game puts on screen reports in, so the deck never carries
	# two of them at the same time.
	add_to_group("monster_body")
	_body = get_node_or_null("Body") as Node3D
	_head = get_node_or_null("Body/Neck/Head") as Node3D
	_neck = _head.get_parent() as Node3D
	if _neck != null:
		_neck_rest = _neck.transform
	_light = get_node_or_null("Body/Neck/Head/EyeGlow") as OmniLight3D
	if _body != null:
		_body_rest = _body.transform
		_body_rest.basis = _body_rest.basis.scaled(Vector3.ONE * body_scale)
		_body.transform = _body_rest
	if is_instance_valid(_head):
		_head_rest = _head.transform
		_sharpen_face()
		_collect_jaw()
	# The pupil is the only lit part of the eye: a point of light in a dark
	# socket, not a ring drawn round it.
	var pupil := get_node_or_null("Body/Neck/Head/Eye_L/Pupil") as MeshInstance3D
	if pupil and pupil.material_override is StandardMaterial3D:
		_eye_mat = pupil.material_override
	_last_pos = global_position
	_build_limbs()
	_apply_glow()


func _process(delta: float) -> void:
	_t += delta
	if _flare > 0.0:
		_flare = maxf(0.0, _flare - delta * 2.2)

	# How fast it is actually travelling, so a walk reads as a walk, a run as a
	# run, and a body standing in a doorway only breathes.
	var moved := global_position - _last_pos
	_last_pos = global_position
	var speed := moved.length() / maxf(delta, 0.0001)
	var walking := clampf(speed / 3.0, 0.0, 1.0)
	var run := clampf(speed / 4.0, 0.0, 1.0)
	_gait += speed * delta * 2.4
	_stride += speed * delta * 1.6

	var cam := get_viewport().get_camera_3d()
	var closeness := 0.0
	if cam != null:
		var to_cam := cam.global_position - global_position
		var flat := Vector2(to_cam.x, to_cam.z).length()
		closeness = clampf(1.0 - (flat - 1.2) / 4.5, 0.0, 1.0)

	# The short set-piece actions: the leap out of a vent, the drop off the
	# ceiling, and the crouch after a missed leap.
	if _action == "leap" or _action == "drop":
		_action_t += delta
		if _action_t >= _action_len:
			_action = ""

	# Upside down on the ceiling, or flat against a wall: body laid along the
	# metal, limbs bent onto it, which is what puts it on all fours.
	var up_axis := global_transform.basis.y.normalized()
	var on_ceiling := up_axis.dot(Vector3.DOWN) > 0.8
	var on_metal := on_ceiling or _wall or absf(up_axis.dot(Vector3.UP)) < 0.45

	# Arms and legs, swinging off their own joints.
	var swing := sin(_stride * 2.4) * stride_swing * run
	if _arm_l != null and _action == "leap":
		# Both arms thrown out in front, legs trailing: a thing coming at you
		# through the air, not a thing running.
		_arm_l.rotation = Vector3(1.35 + sin(_t * 23.0) * 0.08, 0.0, -0.18)
		_arm_r.rotation = Vector3(1.45 - sin(_t * 23.0) * 0.08, 0.0, 0.18)
		_leg_l.rotation = Vector3(-0.48, 0.0, -0.08)
		_leg_r.rotation = Vector3(-0.36, 0.0, 0.08)
	elif _arm_l != null and _action == "drop":
		# Falling: arms flung wide, legs hooked under, claws open.
		_arm_l.rotation = Vector3(-0.5, 0.0, -0.95)
		_arm_r.rotation = Vector3(-0.5, 0.0, 0.95)
		_leg_l.rotation = Vector3(0.42, 0.0, -0.22)
		_leg_r.rotation = Vector3(0.32, 0.0, 0.22)
	elif _arm_l != null and on_metal:
		var reach := sin(_stride * 2.4) * 0.25 * maxf(run, 0.35)
		_arm_l.rotation = Vector3(crawl_limb + reach, 0.0, 0.0)
		_arm_r.rotation = Vector3(crawl_limb - reach, 0.0, 0.0)
		_leg_l.rotation = Vector3(crawl_limb - reach, 0.0, 0.0)
		_leg_r.rotation = Vector3(crawl_limb + reach, 0.0, 0.0)
	elif _arm_l != null:
		_arm_l.rotation = Vector3(swing, 0.0, 0.0)
		_arm_r.rotation = Vector3(-swing, 0.0, 0.0)
		_leg_l.rotation = Vector3(-swing, 0.0, 0.0)
		_leg_r.rotation = Vector3(swing, 0.0, 0.0)

	if idle_motion and _body != null:
		# All of this is on Body, the one node every limb hangs from, so nothing
		# comes apart: breathing, a step lurch, a lean over or into the suit.
		_body.transform = _body_rest
		_body.position.y += sin(_t * 1.05) * 0.014 + sin(_stride * 4.8) * run_bob * run
		_body.position.z += sin(_gait) * 0.035 * walking
		# A run is not two arms and two legs on a board: the hips swing under
		# the stride and the whole trunk rolls and bobs with it.
		_body.rotate_y(sin(_stride * 2.4) * hip_twist * run)
		_body.rotate_z(sin(_gait * 0.5) * 0.05 * walking + sin(_t * 0.41) * 0.012
			+ sin(_stride * 2.4 + PI * 0.5) * torso_roll * run)
		if on_metal:
			_body.rotate_x(-crawl_bend)
		elif _action == "leap":
			_body.rotate_x(-leap_lean)
		elif _action == "drop":
			_body.rotate_x(-drop_lean)
		elif _action == "miss":
			_body.rotate_x(-0.85)
			_body.position.y = lerpf(_body.position.y, 0.55, miss_crouch)
		elif _feast_left > 0.0:
			pass   # the face is already square in the visor: no hunch into it
		else:
			_body.rotate_x(-hunch * closeness - run_lean * run)

	# The chest counter-turns against the hips, so the run is driven from the
	# shoulders down and the head arrives a beat late.
	if idle_motion and _neck != null:
		_neck.transform = _neck_rest
		_neck.position.y += sin(_stride * 4.8 + 0.6) * run_bob * 0.5 * run
		_neck.rotate_y(-sin(_stride * 2.4) * torso_twist * run)
		_neck.rotate_z(-sin(_stride * 2.4 + PI * 0.5) * torso_roll * 0.8 * run)
		_neck.rotate_x(sin(_stride * 4.8 + 0.6) * 0.07 * run)

	if idle_motion and is_instance_valid(_head):
		_head.transform = _head_rest

		# Slow, wrong breathing: the head sways, the eyes never blink.
		var sway_z := sin(_t * 0.63) * 0.035
		var sway_x := sin(_t * 0.47 + 1.3) * 0.03

		# Every few seconds a sharp, wrong little jerk of the skull.
		_next_twitch -= delta
		if _next_twitch <= 0.0:
			_next_twitch = randf_range(1.8, 4.6)
			_twitch = 1.0
		if _twitch > 0.0:
			_twitch = maxf(0.0, _twitch - delta * 5.5)
			sway_z += sin(_t * 34.0) * 0.1 * _twitch

		# Held by the suit's shoulders, the skull shakes: it cannot keep still
		# with its face this close to yours.
		if _held:
			_wobble += delta * wobble_speed
			sway_z += sin(_wobble) * wobble_strength
			sway_x += sin(_wobble * 0.7 + 1.1) * wobble_strength * 0.6

		# Keep the eyes on the suit's visor, wherever it is — unless it has lost
		# the suit and is hunting around, and then the skull sweeps the room.
		var pitch := 0.0
		var yaw := 0.0
		var neck := _head.get_parent() as Node3D
		if _scanning:
			_scan_t += delta
			pitch = -0.08 + sin(_scan_t * scan_speed * 0.7) * 0.16
			yaw = sin(_scan_t * scan_speed) * scan_yaw
		elif look_at_visor and cam != null and neck != null:
			var local := neck.global_transform.affine_inverse() * cam.global_position
			var to := local - _head_rest.origin
			var reach := Vector2(to.x, to.z).length()
			# Flat on the ceiling or a wall the head has to crane a long way to
			# keep its eyes on the visor.
			var low := -1.45 if on_metal else -1.15
			var high := 1.45 if on_metal else 0.35
			pitch = clampf(atan2(to.y, maxf(reach, 0.01)), low, high)
			yaw = clampf(-atan2(to.x, maxf(-to.z, 0.01)), -0.6, 0.6)
		_look_pitch = lerpf(_look_pitch, pitch, clampf(delta * 7.0, 0.0, 1.0))
		_look_yaw = lerpf(_look_yaw, yaw, clampf(delta * 5.0, 0.0, 1.0))
		_head.rotate_y(_look_yaw)
		_head.rotate_x(_look_pitch + sway_x)
		_head.rotate_z(sway_z)
		_head.position.y += sin(_t * 1.05) * 0.01 + sin(_stride * 4.8) * 0.02 * run

		# The jaw works, faster and wider the closer it gets. Through a leap or
		# a drop the maw is already wide open.
		var open := (sin(_t * (2.2 + closeness * 3.4)) * 0.5 + 0.5) * chomp * (0.35 + closeness)
		if _action == "leap" or _action == "drop":
			open = chomp * 4.5
		elif _action == "miss":
			open = chomp * (1.8 + 1.4 * absf(sin(_t * 15.0)))
		for i in _jaw.size():
			_jaw[i].position = _jaw_rest[i] + Vector3(0, -open, 0)

	# The lunge that ends the run.
	if _devour_left > 0.0:
		_devour_left = maxf(0.0, _devour_left - delta)
		var snap := 1.0 - absf(_devour_left / 0.75 - 0.5) * 2.0
		if _body != null:
			_body.position.z -= 0.32 * snap
		if is_instance_valid(_head):
			_head.rotate_x(-0.55 * snap)
		for i in _jaw.size():
			_jaw[i].position = _jaw_rest[i] + Vector3(0, -chomp * 3.0 * snap, 0)

	# The final bite: the maw opens far wider than the skull should allow, the
	# teeth swell, and then it snaps shut over the visor.
	if _feast_left > 0.0:
		_feast_left = maxf(0.0, _feast_left - delta)
		var done := 1.0 - clampf(_feast_left / maxf(_feast_len, 0.05), 0.0, 1.0)
		var open_t := smoothstep(0.0, 1.0, clampf(done / maxf(feast_open, 0.05), 0.0, 1.0))
		var shut := clampf((done - feast_shut) / 0.12, 0.0, 1.0)
		var gape := open_t * (1.0 - shut)
		var grow := lerpf(1.0, feast_tooth_scale, open_t)
		for i in _teeth.size():
			if is_instance_valid(_teeth[i]):
				_teeth[i].scale = _teeth_rest[i] * grow
		if _body != null:
			_body.position.z -= feast_lean * (open_t - shut * 0.5)
		if is_instance_valid(_head):
			_head.rotate_x(-feast_bend * open_t)
		for i in _jaw.size():
			_jaw[i].position = _jaw_rest[i] + Vector3(0, -chomp * 6.0 * gape, 0)

	_apply_glow()


## The arms and legs are separate meshes hanging off Body, so each chain is
## moved onto a pivot at its joint: that way the whole arm swings instead of
## the bones drifting apart.
func _build_limbs() -> void:
	if _body == null:
		return
	_arm_l = _limb("ArmSwing_L", ARM_LIMB, "L", "Shoulder_L")
	_arm_r = _limb("ArmSwing_R", ARM_LIMB, "R", "Shoulder_R")
	_leg_l = _limb("LegSwing_L", LEG_LIMB, "L", "Thigh_L")
	_leg_r = _limb("LegSwing_R", LEG_LIMB, "R", "Thigh_R")


func _limb(pivot_name: String, parts: Array, side: String, joint: String) -> Node3D:
	var joint_node := _body.get_node_or_null(joint) as Node3D
	if joint_node == null:
		return null
	var pivot := Node3D.new()
	pivot.name = pivot_name
	_body.add_child(pivot)
	# Local to Body, so the pivot is a clean joint with no scale of its own.
	pivot.transform = Transform3D(Basis.IDENTITY, joint_node.position)
	for part in parts:
		var node := _body.get_node_or_null(str(part).replace("%s", side)) as Node3D
		if node != null:
			node.reparent(pivot, true)
	return pivot


## Bigger eyes and bigger teeth: wide rings set further apart, and teeth that
## come out past the jaw. Both rows are found by their material, so the twin
## meshes under the skull are widened with the named ones.
func _sharpen_face() -> void:
	if not is_instance_valid(_head):
		return
	for side in ["L", "R"]:
		var eye := _head.get_node_or_null("Eye_%s" % side) as Node3D
		if eye == null:
			continue
		eye.scale = eye.scale * eye_widen
		eye.position.x += (1.0 if eye.position.x > 0.0 else -1.0) * eye_spread

	var sample := _head.get_node_or_null("Tooth_Upper_0") as MeshInstance3D
	if sample == null or sample.material_override == null:
		return
	for child in _head.get_children():
		var part := child as MeshInstance3D
		if part == null or part.material_override != sample.material_override:
			continue
		part.scale = part.scale * tooth_size
		part.position.z -= tooth_out
		_teeth.append(part)
		_teeth_rest.append(part.scale)


## The lower jaw is a row of separate meshes under the skull: dropping them
## together opens the maw without pulling the head apart.
func _collect_jaw() -> void:
	var chin := _head.get_node_or_null("Chin") as Node3D
	if chin != null:
		_jaw.append(chin)
	for i in 7:
		var tooth := _head.get_node_or_null("Tooth_Lower_%d" % i) as Node3D
		if tooth != null:
			_jaw.append(tooth)
	for node in _jaw:
		_jaw_rest.append(node.position)


## Where the suit's forced stare should land when the thing takes hold: its
## eyes, not the middle of its chest.
func face_point() -> Vector3:
	if is_instance_valid(_head):
		var eye := _head.get_node_or_null("Eye_L") as Node3D
		if eye != null:
			return eye.global_position
		return _head.global_position
	return global_position + Vector3(0, 2.0, 0)


## The middle of the face: partway between the eyes and the mouth. Used to put
## the whole face, not its chest or the underside of its jaw, in the visor.
func face_center() -> Vector3:
	if is_instance_valid(_head):
		return _head.global_transform * Vector3(0.0, 0.02, -0.13)
	return global_position + Vector3(0, 2.6, 0)


## It has the suit: the head starts to shake.
func hold() -> void:
	_held = true


## Look around. True sweeps the skull across the room instead of tracking the
## suit, which is what it does while it searches for a suit it has lost.
func scan(on: bool) -> void:
	_scanning = on
	_scan_t = 0.0


## Stuck to a vertical wall rather than the ceiling: the same flat, four-limbed
## crawl pose, turned onto the plate.
func climb(on: bool) -> void:
	_wall = on


## Airborne, thrown at the suit.
func leap(duration: float) -> void:
	_wall = false
	_action = "leap"
	_action_len = maxf(duration, 0.1)
	_action_t = 0.0


## Falling off the ceiling.
func drop(duration: float) -> void:
	_action = "drop"
	_action_len = maxf(duration, 0.1)
	_action_t = 0.0


## It landed on the deck where the suit used to be: crouched, jaw snapping.
func miss() -> void:
	_action = "miss"
	_action_t = 0.0


## Momentary flare, used when it takes hold of the suit.
func flare() -> void:
	_flare = 1.0
	_apply_glow()


## The last moment of a run: it shoves its face into the suit, mouth wide.
func devour() -> void:
	_flare = 1.0
	_devour_left = 0.75


## The end of the run: the teeth swell, the mouth opens wide enough to take
## the whole visor, and then it snaps shut in one quick bite, on the cut.
func feast(duration: float = 1.3) -> void:
	_flare = 1.0
	_held = true
	_feast_len = maxf(duration, 0.2)
	_feast_left = _feast_len
	_apply_glow()


func _apply_glow() -> void:
	var alive := 1.0 + sin(_t * 1.7) * 0.06
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = eye_glow * alive * (1.0 + _flare * 1.8)
	if is_instance_valid(_light):
		_light.light_energy = eye_light_energy * alive * (1.0 + _flare * 2.5)
