extends Node3D
## The last thing the suit sees.
##
## The pod seals and pushes off the ship, and for a while there is nothing out
## here but stars. Then the suit turns its helmet, and the thing is standing
## right behind it — no ship, no deck lights, a shape hung between the stars —
## and it is already looking back. It leans in.
##
## Built on the fly, like the rest of the ship's furniture. The pod is put four
## kilometres out, so the ship itself is out of frame and out of range: what the
## ending shows is stars, the thing, and nothing else.
##
## `begin()` takes the suit, the ship's camera (ignored: this node has its own)
## and what to call once the blackout has taken the screen. monster_director.gd
## calls it the moment the pod finishes, and shows the run card on that call.

const MONSTER := preload("res://monster_creature.tscn")

@export var stand_off := 4200.0      # metres from the ship: nothing but stars
@export var monster_distance := 3.4  # how far behind the suit it stands
@export var monster_drop := 1.25     # drops it until its face is at the visor
@export var look_sensitivity := 0.0025
@export var fade_in := 1.6
## How long it stands there looking back before it moves. Long enough to be a
## face and not a blink, short enough that the flinch comes late.
@export var reveal_delay := 0.55
@export var lunge_time := 0.5
@export var lunge_distance := 1.05
@export var blackout := 0.45
## A suit that will not turn its helmet is turned anyway, this many seconds in.
@export var patience := 16.0

var _cam: Camera3D
var _base := Vector3.ZERO
var _monster: Node3D
var _overlay: CanvasLayer
var _fade: ColorRect
var _line: Label
var _yaw := 0.0
var _pitch := 0.0
var _shake := 0.0
var _phase := "arrive"
var _seen := 0.0
var _lunge := 0.0
var _patience := 0.0
var _ground := 0.0
var _on_finished := Callable()


func begin(_player: Node3D, _ship_camera: Camera3D, on_finished: Callable) -> void:
	_on_finished = on_finished
	_build_view()
	_build_overlay()
	_hide_hud()
	_patience = patience


func _process(delta: float) -> void:
	if _cam == null:
		return

	_ground += delta
	_shake = maxf(0.0, _shake - delta * 1.4)
	_pose()

	match _phase:
		"watch":
			_tick_watch(delta)
		"seen":
			_seen -= delta
			if _seen <= 0.0:
				_start_lunge()
		"lunge":
			_lunge += delta
			if _lunge >= lunge_time + 0.4:
				_start_blackout()


func _unhandled_input(event: InputEvent) -> void:
	if _cam == null or _phase == "done":
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * look_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * look_sensitivity, -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ the view

func _build_view() -> void:
	_cam = Camera3D.new()
	_cam.name = "SpaceCamera"
	_cam.fov = 70.0
	_cam.near = 0.05
	_cam.far = 20000.0
	add_child(_cam)
	_base = Vector3(0.0, stand_off, 0.0)
	_cam.global_transform = Transform3D(Basis.IDENTITY, _base)
	_cam.current = true

	# The pod's own small flood. Without it the thing is a hole cut in the
	# stars, and a hole is not a face.
	var flood := OmniLight3D.new()
	flood.name = "PodFlood"
	flood.light_color = Color(0.62, 0.72, 0.92)
	flood.light_energy = 3.2
	flood.omni_range = 20.0
	add_child(flood)
	flood.global_position = _base + Vector3(0.0, 0.5, 0.0)

	# It is already there, the whole time. The suit just has not turned yet.
	_monster = MONSTER.instantiate() as Node3D
	add_child(_monster)
	var behind := _cam.global_transform.basis.z.normalized()
	_monster.global_position = _base + behind * monster_distance
	_monster.global_position.y -= monster_drop
	_monster.look_at(_base, Vector3.UP)

	_phase = "watch"


## The helmet, aimed by `_yaw` and `_pitch`, with the flinch of the lunge laid
## on top and taken off again next frame.
func _pose() -> void:
	var basis := Basis.from_euler(Vector3(_pitch, _yaw, 0.0), EULER_ORDER_YXZ)
	_cam.global_transform = Transform3D(basis, _base)
	if _shake > 0.0:
		_cam.rotate_x(randf_range(-1.0, 1.0) * 0.05 * _shake)
		_cam.rotate_y(randf_range(-1.0, 1.0) * 0.05 * _shake)
		_cam.rotate_z(randf_range(-1.0, 1.0) * 0.07 * _shake)
		_cam.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.06 * _shake


func _face_of_monster() -> Vector3:
	if _monster.has_method("face_point"):
		return _monster.call("face_point")
	if is_instance_valid(_monster):
		return _monster.global_position + Vector3(0, 2.0, 0)
	return _base - _cam.global_transform.basis.z


func _spots_monster() -> bool:
	if not is_instance_valid(_monster):
		return false
	var to := _face_of_monster() - _cam.global_position
	if to.length_squared() < 0.01:
		return true
	return (-_cam.global_transform.basis.z).dot(to.normalized()) > 0.78


# ------------------------------------------------------------------- the beat

func _tick_watch(delta: float) -> void:
	_patience -= delta
	if _spots_monster():
		_reveal()
		return
	if _patience <= 0.0:
		# It is tired of waiting to be looked at. The helmet is swung round for
		# the suit, and then it is the same as having turned.
		_patience = 1e9
		var to := _face_of_monster() - _cam.global_position
		to.y = 0.0
		if to.length() > 0.01:
			var tw := create_tween()
			tw.tween_property(self, "_yaw", atan2(-to.x, -to.z), 0.7).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(self, "_pitch", 0.0, 0.7)
			await tw.finished
		_reveal()


## It has been seen. Its eyes come up, which is the only light on it, and it
## stands there looking back for a heartbeat before it moves.
func _reveal() -> void:
	if _phase != "watch":
		return
	_phase = "seen"
	_seen = reveal_delay
	_shake = maxf(_shake, 0.25)
	# Nothing else is on screen once it is: the closing line goes before it does.
	if is_instance_valid(_line):
		_line.visible = false
	if is_instance_valid(_monster) and _monster.has_method("flare"):
		_monster.call("flare")


func _start_lunge() -> void:
	_phase = "lunge"
	_lunge = 0.0
	_shake = 1.0
	if is_instance_valid(_monster):
		if _monster.has_method("devour"):
			_monster.call("devour")
		var forward := -_cam.global_transform.basis.z
		forward.y = 0.0
		if forward.length() > 0.01:
			# Aimed by the face, not the feet: the last thing on screen has to be
			# its eyes at the visor, not its chest filling the frame.
			var head := _face_of_monster() - _monster.global_position
			var to := _base + forward.normalized() * lunge_distance
			to.y = _base.y - head.y
			var tw := create_tween()
			tw.tween_property(_monster, "global_position", to, lunge_time) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)


func _start_blackout() -> void:
	if _phase == "black" or _phase == "done":
		return
	_phase = "black"
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, blackout)
	tw.tween_callback(_finish)


func _finish() -> void:
	if _phase == "done":
		return
	_phase = "done"
	_shake = 0.0
	if _on_finished.is_valid():
		_on_finished.call()
	# The card fades up underneath this black, so the stars stay hidden until it
	# has its own floor to stand on.
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(_overlay):
		_overlay.visible = false
	set_process(false)
	set_process_unhandled_input(false)


# ------------------------------------------------------------------ overlay

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "EndingLayer"
	_overlay.layer = 6
	add_child(_overlay)

	_fade = ColorRect.new()
	_fade.name = "EndingFade"
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_fade)

	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	top.offset_top = -96
	top.offset_bottom = -60
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(top)

	_line = Label.new()
	_line.text = "ESCAPE POD     CLEAR OF THE HULL"
	_line.add_theme_font_size_override("font_size", 18)
	_line.add_theme_color_override("font_color", Color(0.72, 0.82, 0.98, 0.0))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_line.add_theme_constant_override("outline_size", 6)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_line)

	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, fade_in)
	tw.parallel().tween_property(_line, "theme_override_colors/font_color:a", 0.85, 1.2).set_delay(0.5)
	tw.tween_interval(2.4)
	tw.tween_property(_line, "theme_override_colors/font_color:a", 0.0, 1.0)


## The deck's panels have no place out here.
func _hide_hud() -> void:
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer == null or layer == _overlay:
			continue
		if layer.name == "RunOverlay" or layer.name == "GrabPrompt":
			continue
		layer.visible = false
