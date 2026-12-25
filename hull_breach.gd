extends Node3D
## A rent torn through the plating: a black mouth in the wall with torn plate
## curled around it, sparks coming off the live edge and the deck's air going
## out of it. While it is open the hull bleeds, one point at a time.
##
## Stand at it and press E with two units of sealant to weld it shut. The repair
## spends the material and lays plate over the mouth. `day_manager` spawns one
## on breach nights and lets it go when the shift turns over.

## Which room this rent is in, stamped on its plate and in the prompt.
@export var room := "SPINE"
@export var interact_radius := 3.2
## Hull points lost each second the breach is open. A whole shift of it is
## about twenty-five points, enough to matter and not enough to end a run.
@export var bleed_rate := 0.15
## One unit, so the weld costs a single part rather than a whole job's stock:
## every job locker holds just enough for its own job, and a rent that could
## only be paid for by failing a job was a rent nobody ever welded.
@export var cost_amount := 1

## What the suit can weld it with, in the order it will reach for. Sealant is
## the right answer; plate and bolts will do in a pinch; a Battery Pack closes
## the rent too, at the cost of the cell the suit lamp runs on.
const SEALANTS := ["Sealant Foam", "Hull Plate", "Bolt Pack", "Battery Pack"]

const RIM_COLOR := Color(0.16, 0.17, 0.20)
const MOUTH_COLOR := Color(0.01, 0.01, 0.015)
const SPARK_COLOR := Color(1.0, 0.62, 0.2)

var sealed := false

var _glow: StandardMaterial3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _patch: Node3D
var _label: Label3D
var _t := 0.0
var _flash := 0.0
var _wait := 1.4


func _ready() -> void:
	add_to_group("interactable")
	_build_rent()
	_build_repair()
	_t = randf() * TAU
	_wait = randf_range(1.0, 3.4)


func _process(delta: float) -> void:
	if sealed:
		return
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 1.7)

	_flash = maxf(0.0, _flash - delta * 4.0)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(1.6, 4.2)
		_flash = 1.0
		if _sparks != null:
			_sparks.restart()

	_glow.emission_energy_multiplier = 1.5 + pulse * 0.7
	if _light != null:
		_light.light_energy = 0.22 + pulse * 0.12 + _flash * 0.9


# ------------------------------------------------------------- interaction

func bleed_now() -> float:
	return 0.0 if sealed else bleed_rate


func can_interact() -> bool:
	return not sealed and not _seal_with().is_empty()


func display_prompt() -> String:
	if sealed:
		return ""
	var pick := _seal_with()
	if pick.is_empty():
		# Say what it needs and what the suit actually has, so the run to a
		# locker is a decision rather than a guess.
		var best := String(SEALANTS[0])
		var have := -1
		for material in SEALANTS:
			if _have(String(material)) > have:
				have = _have(String(material))
				best = String(material)
		return Lang.t("HULL BREACH   —   needs %d x %s  (you have %d)      %s") % [
			cost_amount, Lang.t(best), have, Lang.t(room)]
	return Lang.t("[E]  Weld the breach  —  %d x %s      %s") % [cost_amount, Lang.t(pick), Lang.t(room)]


func interact() -> void:
	if sealed:
		return
	var pick := _seal_with()
	if pick.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if not bool(player.call("take_material", pick, cost_amount)):
		return
	sealed = true
	_seal_visual()
	var day := get_tree().get_first_node_in_group("day_manager")
	if day != null and day.has_method("_show_banner"):
		day.call("_show_banner", "BREACH SEALED   —   %d x %s spent" % [cost_amount, pick],
			Color(0.6, 1, 0.7))


func _seal_with() -> String:
	for material in SEALANTS:
		if _have(String(material)) >= cost_amount:
			return String(material)
	return ""


func _have(material: String) -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.call("material_count", material))


# ------------------------------------------------------------------- build

## The tear itself, built in local space with +Z facing into the room. The node
## sits on the inner face of a wall, so nothing here reaches past z = 0.
func _build_rent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x) * 97.0 + absf(position.z) * 311.0) + 7

	var rim := _metal(RIM_COLOR, 0.65, 0.55)
	var steel := _metal(Color(0.24, 0.25, 0.28), 0.8, 0.4)

	# The hole: a recessed mouth in the plate, backed by nothing at all.
	_box(self, Vector3(0.92, 1.10, 0.06), Vector3(0, 1.28, -0.05), rim, "Rim")
	_box(self, Vector3(0.66, 0.82, 0.04), Vector3(0.01, 1.26, -0.015),
		_unlit(MOUTH_COLOR), "Mouth")

	# Torn plate curled back around the mouth, each shard leaning out of the wall.
	for i in 7:
		var angle := TAU * float(i) / 7.0 + rng.randf_range(-0.2, 0.2)
		var shard := _box(self,
			Vector3(rng.randf_range(0.16, 0.30), rng.randf_range(0.10, 0.22), 0.03),
			Vector3(cos(angle) * 0.48, 1.28 + sin(angle) * 0.62, 0.03), steel,
			"Shard_%d" % i)
		shard.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5),
			angle + rng.randf_range(-0.4, 0.4))

	# A live edge still glowing along one side of the rent.
	_glow = _glow_mat(SPARK_COLOR, 1.6)
	var edge := _box(self, Vector3(0.05, 0.62, 0.015), Vector3(-0.26, 1.24, 0.015),
		_glow, "LiveEdge")
	edge.rotation.z = 0.16

	_light = OmniLight3D.new()
	_light.name = "BreachLight"
	_light.light_color = SPARK_COLOR
	_light.light_energy = 0.3
	_light.omni_range = 4.6
	_light.position = Vector3(0, 1.25, 0.55)
	add_child(_light)

	_sparks = CPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 14
	_sparks.lifetime = 0.75
	_sparks.emitting = true
	_sparks.one_shot = false
	_sparks.explosiveness = 0.9
	_sparks.direction = Vector3(0, 0.3, 1)
	_sparks.spread = 46.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 3.4
	_sparks.gravity = Vector3(0, -9.0, 1.5)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.2
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.018, 0.018, 0.018)
	spark_mesh.material = _unlit(SPARK_COLOR)
	_sparks.mesh = spark_mesh
	_sparks.position = Vector3(-0.24, 1.24, 0.03)
	add_child(_sparks)

	_label = Label3D.new()
	_label.name = "BreachLabel"
	_label.text = Lang.t("HULL BREACH")
	_label.font_size = 48
	_label.pixel_size = 0.0026
	_label.modulate = SPARK_COLOR
	_label.outline_size = 10
	_label.outline_modulate = Color(0, 0, 0, 0.9)
	_label.position = Vector3(0, 2.05, 0.06)
	add_child(_label)


## The weld: plate laid over the mouth and beads run along its seams. It is
## built hidden and scaled up when the repair lands.
func _build_repair() -> void:
	_patch = Node3D.new()
	_patch.name = "Repair"
	_patch.scale = Vector3(0.01, 0.01, 0.01)
	add_child(_patch)

	var plate := _metal(Color(0.30, 0.32, 0.35), 0.8, 0.38)
	_box(_patch, Vector3(0.80, 0.96, 0.05), Vector3(0, 1.27, 0.02), plate, "WeldPlate")
	_box(_patch, Vector3(0.54, 0.30, 0.05), Vector3(0.10, 1.40, 0.05), plate, "WeldPlateB")
	_box(_patch, Vector3(0.44, 0.24, 0.05), Vector3(-0.12, 1.06, 0.05), plate, "WeldPlateC")

	var bead := _glow_mat(Color(0.55, 0.62, 0.70), 0.15)
	for i in 2:
		var weld := _box(_patch, Vector3(0.72, 0.022, 0.02),
			Vector3(0, 1.27 + (0.40 if i == 0 else -0.40), 0.055), bead, "WeldBead_%d" % i)
		weld.rotation.z = 0.03 * float(i * 2 - 1)


func _seal_visual() -> void:
	_label.text = Lang.t("SEALED")
	_label.modulate = Color(0.55, 1.0, 0.65)
	if _sparks != null:
		_sparks.emitting = false
	if _light != null:
		_light.light_color = Color(0.5, 1.0, 0.7)
		_light.light_energy = 0.35
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_patch, "scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_glow, "emission_energy_multiplier", 0.0, 0.6)
	tween.tween_property(_light, "light_energy", 0.0, 1.4).set_delay(0.5)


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


func _glow_mat(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	return mat
