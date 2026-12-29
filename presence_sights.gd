extends Node
## The deck changes when the thing comes out.
##
## While the director has the thing on the deck (the same red alert the strobes
## read), the ship itself can flicker with it. Each time it comes out, a few of
## these are rolled at random, and each one may not happen at all:
##
## - one room's deck lamps wash red;
## - one other room's lamps cut out to a bare glow;
## - the ambient fill drops and turns a dim red-brown;
## - the stars outside dim almost to nothing;
## - the dust in the air turns red and grows larger.
##
## The changes fade in over half a second, hold while the thing is out, and
## ease back out once it is gone. Anything not rolled is left exactly as it
## was, and everything rolled is put back the way it was found.

@export_group("Chance each time it comes out")
@export var red_room_chance := 0.45
@export var blackout_chance := 0.30
@export var dim_chance := 0.35
@export var stars_out_chance := 0.30
@export var dust_chance := 0.30

@export_group("Fades")
## Seconds to reach full strength after the thing shows up.
@export var fade_in := 0.5
## Seconds to settle back once it is gone.
@export var fade_out := 1.6

const RED_TINT := Color(1.0, 0.16, 0.10)
const DARK_LEVEL := 0.06
const AMBIENT_SCALE := 0.42
const AMBIENT_TINT := Color(0.42, 0.18, 0.13)
const STAR_SCALE := 0.08
const DUST_TINT := Color(1.0, 0.34, 0.24, 0.7)
const DUST_SCALE := 1.8

var _was_present := false
var _blend := 0.0
var _fx: Array[Dictionary] = []


func _process(delta: float) -> void:
	var present := _thing_out()
	if present != _was_present:
		_was_present = present
		if present:
			_roll()
	if _fx.is_empty():
		return

	var target := 1.0 if present else 0.0
	var seconds := fade_in if target > 0.0 else fade_out
	_blend = move_toward(_blend, target, delta / maxf(0.05, seconds))
	_apply(_blend)
	# Back at zero everything is already the value it was found with.
	if target <= 0.0 and _blend <= 0.0:
		_fx.clear()


# ------------------------------------------------------------- the roll

## True while a visit's light changes are still fading in or out. The rule
## scares read this so they never fight the deck lamps for the same room.
func is_active() -> bool:
	return not _fx.is_empty()


func _thing_out() -> bool:
	var director := get_tree().get_first_node_in_group("director")
	if director == null or not director.has_method("red_alert"):
		return false
	return bool(director.call("red_alert"))


## Rolls each change on its own, so any mix of them can land, including none.
func _roll() -> void:
	# Put back whatever an unfinished fade was still holding before new effects
	# take over, so nothing from the last visit is left behind.
	if not _fx.is_empty() and _blend > 0.0:
		_apply(0.0)
	_fx.clear()
	_blend = 0.0
	var scene := get_tree().current_scene
	if scene == null:
		return

	var rooms := _lamp_rooms(scene)
	var taken: Array[String] = []

	if randf() < red_room_chance and not rooms.is_empty():
		var room := _pick_room(rooms, taken)
		if not room.is_empty():
			taken.append(room)
			for light in rooms[room]:
				var lamp := light as OmniLight3D
				_fx.append({"kind": "color", "light": lamp,
					"from": lamp.light_color, "to": RED_TINT})

	if randf() < blackout_chance and not rooms.is_empty():
		var room := _pick_room(rooms, taken)
		if not room.is_empty():
			taken.append(room)
			for light in rooms[room]:
				var lamp := light as OmniLight3D
				if lamp.get("base_energy") != null:
					# A flicker lamp writes its own light_energy every frame from
					# `base_energy`, so that is the value to pull down.
					var base := float(lamp.get("base_energy"))
					_fx.append({"kind": "flicker_energy", "light": lamp,
						"from": base, "to": base * DARK_LEVEL})
				else:
					_fx.append({"kind": "energy", "light": lamp,
						"from": lamp.light_energy, "to": lamp.light_energy * DARK_LEVEL})

	if randf() < dim_chance:
		var env := _environment(scene)
		if env != null:
			_fx.append({"kind": "ambient_energy", "env": env,
				"from": env.ambient_light_energy,
				"to": env.ambient_light_energy * AMBIENT_SCALE})
			_fx.append({"kind": "ambient_color", "env": env,
				"from": env.ambient_light_color, "to": AMBIENT_TINT})

	if randf() < stars_out_chance:
		var star_mat := _star_material(scene)
		if star_mat != null:
			_fx.append({"kind": "star_energy", "mat": star_mat,
				"from": star_mat.emission_energy_multiplier,
				"to": star_mat.emission_energy_multiplier * STAR_SCALE})

	if randf() < dust_chance:
		var motes := _motes(scene)
		if motes != null:
			_fx.append({"kind": "dust_color", "motes": motes,
				"from": motes.color, "to": DUST_TINT})
			_fx.append({"kind": "dust_scale", "motes": motes,
				"from_min": motes.scale_amount_min,
				"from_max": motes.scale_amount_max, "scale": DUST_SCALE})


# ----------------------------------------------------------- apply + clear

func _apply(blend: float) -> void:
	for fx in _fx:
		match String(fx["kind"]):
			"color":
				var lamp_c := fx["light"] as OmniLight3D
				if is_instance_valid(lamp_c):
					lamp_c.light_color = (fx["from"] as Color).lerp(fx["to"] as Color, blend)
			"energy":
				var lamp_e := fx["light"] as OmniLight3D
				if is_instance_valid(lamp_e):
					lamp_e.light_energy = lerpf(float(fx["from"]), float(fx["to"]), blend)
			"flicker_energy":
				var lamp_f := fx["light"] as OmniLight3D
				if is_instance_valid(lamp_f):
					lamp_f.set("base_energy", lerpf(float(fx["from"]), float(fx["to"]), blend))
			"ambient_energy":
				var env_e := fx["env"] as Environment
				if env_e != null:
					env_e.ambient_light_energy = lerpf(float(fx["from"]), float(fx["to"]), blend)
			"ambient_color":
				var env_c := fx["env"] as Environment
				if env_c != null:
					env_c.ambient_light_color = (fx["from"] as Color).lerp(fx["to"] as Color, blend)
			"star_energy":
				var mat := fx["mat"] as StandardMaterial3D
				if mat != null:
					mat.emission_energy_multiplier = lerpf(float(fx["from"]), float(fx["to"]), blend)
			"dust_color":
				var motes_c := fx["motes"] as CPUParticles3D
				if is_instance_valid(motes_c):
					motes_c.color = (fx["from"] as Color).lerp(fx["to"] as Color, blend)
			"dust_scale":
				var motes_s := fx["motes"] as CPUParticles3D
				if is_instance_valid(motes_s):
					var grow := lerpf(1.0, float(fx["scale"]), blend)
					motes_s.scale_amount_min = float(fx["from_min"]) * grow
					motes_s.scale_amount_max = float(fx["from_max"]) * grow


# ------------------------------------------------------------- the deck

## Every deck lamp on the ship, grouped by the room it hangs in. Cabin lamps
## are in here too: they keep their own flicker, so only a colour change holds.
func _lamp_rooms(scene: Node) -> Dictionary:
	var out := {}
	for node in scene.find_children("*", "OmniLight3D", true, false):
		var lamp := node as OmniLight3D
		if lamp == null:
			continue
		var lower := String(lamp.name).to_lower()
		if not lower.contains("lamp"):
			continue
		if lower.contains("emergency") or lower.contains("alarm"):
			continue
		var top := _top_room(lamp, scene)
		if top == null:
			continue
		var key := String(top.name)
		if not out.has(key):
			out[key] = []
		(out[key] as Array).append(lamp)
	return out


## The room node a lamp hangs under: the top-level ancestor below the scene.
func _top_room(node: Node, scene: Node) -> Node:
	var cur: Node = node
	while cur.get_parent() != null and cur.get_parent() != scene:
		cur = cur.get_parent()
	return cur if cur != scene else null


func _pick_room(rooms: Dictionary, taken: Array[String]) -> String:
	var pool: Array[String] = []
	for key in rooms:
		if not taken.has(String(key)):
			pool.append(String(key))
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]


func _environment(scene: Node) -> Environment:
	var node := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if node == null:
		return null
	return node.environment


## The shared material the star field brightens its stars with.
func _star_material(scene: Node) -> StandardMaterial3D:
	for node in scene.find_children("Star_*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat != null and mat.emission_enabled:
			return mat
	return null


func _motes(scene: Node) -> CPUParticles3D:
	var dust := scene.get_node_or_null("AirDust")
	if dust == null:
		return null
	return dust.get_node_or_null("Motes") as CPUParticles3D
