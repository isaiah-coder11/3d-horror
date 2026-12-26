extends Node3D
## A ship system on the blink: a wall panel that opens somewhere on the deck
## with a fault title, a countdown and a lever that has to be cranked to clear
## it.
##
## Stand at the panel and press E once for each pull the fault needs. Every
## pull turns the lever one notch and lights another bulb. When the lever has
## gone all the way round the fault is fixed and the suit is paid in pod parts.
## Left alone until the countdown runs out, the hull pays the fault's penalty,
## and a breaker trip takes that room's lamps down with it.
##
## `day_manager` opens one fault at a time on a timer and drives `tick()`.

const HAZARD: Shader = preload("res://hazard_stripes.gdshader")

## Which room the panel stands in; named on the panel and in the prompt.
@export var room := "SPINE"
@export var fault_title := "BREAKER TRIP"
@export var interact_radius := 2.6
## How many times E has to be pressed on the panel before it is fixed.
@export var cranks_needed := 3
## Seconds the fault stays open before it gives up and charges the hull.
@export var seconds := 30.0
## Hull points lost when the countdown runs out.
@export var hull_penalty := 5
## Pod parts paid to the suit when the fault is fixed in time.
@export var reward_parts := 2
## True when letting this fault run out also kills the room's lamps for the shift.
@export var blackout := false

const ACTIVE := Color(1.0, 0.55, 0.14)
const DONE := Color(0.35, 1.0, 0.5)
const DEAD := Color(0.85, 0.14, 0.1)

var time_left := 30.0
var cranks := 0
var fixed := false
var expired := false
var active := true

var _pivot: Node3D
var _strip_mat: StandardMaterial3D
var _grip_mat: StandardMaterial3D
var _bulb_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _label: Label3D
var _shown_secs := -1
var _t := 0.0
var _flash := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("fault")
	time_left = seconds
	_build_panel()
	_refresh_label()
	Lang.changed.connect(_refresh_label)
	_t = randf() * TAU


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	var pulse := 0.5 + 0.5 * sin(_t * 3.4)
	if _strip_mat != null:
		_strip_mat.emission_energy_multiplier = 1.2 + pulse * 1.1 + _flash * 1.6
	if _light != null:
		_light.light_energy = 0.34 + pulse * 0.16 + _flash * 0.5
	var secs := int(ceil(time_left))
	if secs != _shown_secs:
		_refresh_label()


# ------------------------------------------------------------- interaction

## Advances the countdown. Called by `day_manager` only while the shift runs,
## so a halt freezes the fault too. Returns false once the fault is closed.
func tick(delta: float) -> bool:
	if not active:
		return false
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		expired = true
		_finish(false)
		return false
	return true


func can_interact() -> bool:
	return active


func display_prompt() -> String:
	if not active:
		return ""
	return Lang.t("[E]  Repair %s  —  %d of %d      %s") % [
		Lang.t(fault_title), cranks, cranks_needed, Lang.t(room)]


func interact() -> void:
	if not active:
		return
	cranks = mini(cranks_needed, cranks + 1)
	_flash = 1.0
	_turn_lever()
	_light_bulb(cranks - 1)
	_refresh_label()
	if cranks >= cranks_needed:
		fixed = true
		_finish(true)


## Closes the panel for good: amber turns green when fixed, red when expired.
## The panel stays up for a moment so the result is seen, then clears itself.
func _finish(ok: bool) -> void:
	if not active:
		return
	active = false
	var color := DONE if ok else DEAD
	if _strip_mat != null:
		_strip_mat.albedo_color = color
		_strip_mat.emission = color
		_strip_mat.emission_energy_multiplier = 1.4
	if _grip_mat != null:
		_grip_mat.emission = color
	if _sparks != null:
		_sparks.emitting = false
	for mat in _bulb_mats:
		mat.emission = color
		mat.emission_energy_multiplier = 1.1
	if _light != null:
		_light.light_color = color
		_light.light_energy = 0.5 if ok else 0.3
		var fade := create_tween()
		fade.tween_interval(0.9)
		fade.tween_property(_light, "light_energy", 0.0, 1.4)
	if _label != null:
		_label.modulate = color
		_label.text = Lang.t("FAULT FIXED") if ok else Lang.t("FAULT EXPIRED")
	_remove_later()
	var day := get_tree().get_first_node_in_group("day_manager")
	if day != null and day.has_method("_fault_done"):
		day.call("_fault_done", self)


func _remove_later() -> void:
	await get_tree().create_timer(2.6).timeout
	if is_instance_valid(self) and is_inside_tree():
		queue_free()


func _refresh_label() -> void:
	if _label == null or not active:
		return
	_shown_secs = int(ceil(time_left))
	_label.text = "%s\n%s\n%s" % [
		Lang.t("FAULT IN %s") % Lang.t(room),
		Lang.t(fault_title),
		Lang.t("REPAIR  [E]  %d/%d   ·   %ds") % [cranks, cranks_needed, maxi(0, _shown_secs)],
	]


func _turn_lever() -> void:
	if _pivot == null:
		return
	var target := -TAU * float(cranks) / float(maxi(1, cranks_needed))
	var tween := create_tween()
	tween.tween_property(_pivot, "rotation:z", target, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _light_bulb(index: int) -> void:
	if index < 0 or index >= _bulb_mats.size():
		return
	var mat := _bulb_mats[index]
	mat.albedo_color = DONE.lightened(0.35)
	mat.emission = DONE
	mat.emission_energy_multiplier = 1.6


# ------------------------------------------------------------------- build

## The panel itself, built in local space with +Z facing into the room. The
## node sits on the inner face of a wall, so nothing here reaches past z = 0.
func _build_panel() -> void:
	var steel := _metal(Color(0.20, 0.21, 0.24), 0.6, 0.55)
	var dark := _metal(Color(0.11, 0.12, 0.14), 0.55, 0.6)
	var plate := _metal(Color(0.28, 0.30, 0.33), 0.7, 0.42)

	_box(self, Vector3(0.74, 1.08, 0.06), Vector3(0, 1.28, 0.03), steel, "Backplate")
	for i in 2:
		_box(self, Vector3(0.82, 0.05, 0.11), Vector3(0, 1.83 - float(i) * 1.10, 0.055),
			dark, "Rail_%d" % i)
	_box(self, Vector3(0.56, 0.60, 0.03), Vector3(0, 1.16, 0.075), plate, "Door")

	# Hazard band over the top edge of the door.
	_box(self, Vector3(0.56, 0.09, 0.014), Vector3(0, 1.72, 0.064), _hazard(), "HazardBand")

	# The status strip: amber while the fault is open, green or red once closed.
	_strip_mat = _glow(ACTIVE, 1.4)
	_box(self, Vector3(0.44, 0.05, 0.02), Vector3(0, 1.615, 0.085), _strip_mat, "StatusStrip")

	# One bulb per pull the lever needs, lit green as each pull lands.
	for i in cranks_needed:
		var mat := _glow(Color(0.42, 0.24, 0.08), 0.25)
		_bulb_mats.append(mat)
		var x := (float(i) - float(cranks_needed - 1) * 0.5) * 0.11
		var bulb := _cyl(self, 0.022, 0.02, mat, "Bulb_%d" % i)
		bulb.rotation = Vector3(PI * 0.5, 0, 0)
		bulb.position = Vector3(x, 1.535, 0.095)

	# Hub and lever on the left of the door. The lever turns about Z, so each
	# pull is one notch of a full circle in the face of the panel.
	_pivot = Node3D.new()
	_pivot.name = "LeverPivot"
	_pivot.position = Vector3(-0.13, 1.16, 0.105)
	add_child(_pivot)
	var hub := _cyl(_pivot, 0.075, 0.05, dark, "Hub")
	hub.rotation = Vector3(PI * 0.5, 0, 0)
	hub.position = Vector3(0, 0, 0.005)
	_box(_pivot, Vector3(0.055, 0.30, 0.035), Vector3(0, 0.15, 0.02), steel, "LeverArm")
	_grip_mat = _glow(ACTIVE, 0.8)
	var grip := _cyl(_pivot, 0.045, 0.07, _grip_mat, "LeverGrip")
	grip.rotation = Vector3(PI * 0.5, 0, 0)
	grip.position = Vector3(0, 0.30, 0.06)

	# A short vent grille on the right of the door, so the panel reads as a
	# piece of ship machinery rather than a bare plate.
	for i in 3:
		_box(self, Vector3(0.20, 0.025, 0.03), Vector3(0.13, 1.30 - float(i) * 0.07, 0.088),
			dark, "Grille_%d" % i)

	# Bolts at the corners of the backplate.
	for i in 4:
		var bx := -0.31 if i % 2 == 0 else 0.31
		var by := 0.81 if i < 2 else 1.76
		_box(self, Vector3(0.05, 0.05, 0.03), Vector3(bx, by, 0.062), dark, "Bolt_%d" % i)

	_light = OmniLight3D.new()
	_light.name = "FaultLight"
	_light.light_color = ACTIVE
	_light.light_energy = 0.4
	_light.omni_range = 5.2
	_light.position = Vector3(0, 1.55, 0.6)
	add_child(_light)

	_sparks = CPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 12
	_sparks.lifetime = 0.6
	_sparks.emitting = true
	_sparks.one_shot = false
	_sparks.explosiveness = 0.9
	_sparks.direction = Vector3(0, 0.4, 1)
	_sparks.spread = 40.0
	_sparks.initial_velocity_min = 0.8
	_sparks.initial_velocity_max = 2.6
	_sparks.gravity = Vector3(0, -8.0, 1.2)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.1
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.016, 0.016, 0.016)
	spark_mesh.material = _unlit(ACTIVE)
	_sparks.mesh = spark_mesh
	_sparks.position = Vector3(0.27, 1.20, 0.10)
	add_child(_sparks)

	_label = Label3D.new()
	_label.name = "FaultLabel"
	_label.font_size = 56
	_label.pixel_size = 0.0026
	_label.modulate = ACTIVE
	_label.outline_size = 12
	_label.outline_modulate = Color(0, 0, 0, 0.9)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, 2.12, 0.1)
	add_child(_label)


# ----------------------------------------------------------------- helpers

func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material,
		part_name: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, radius: float, height: float, mat: Material,
		part_name: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _hazard() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HAZARD
	return mat


func _metal(tint: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = rough
	return mat


func _unlit(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	return mat


func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint.lightened(0.25)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	return mat
