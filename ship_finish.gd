extends Node
## Applies the ship's procedural surface finish to the hull boxes.
##
## The rooms are built from shared box meshes with flat materials, so this node
## swaps in the panelled-metal shader per surface type at load time: walls get
## plate seams, rivets and a darker band along the deck; ceilings get a heavier,
## grimier finish; decks get large worn plates; window sills and mullions get
## painted trim. `ship_detail.gd` uses the same shader for its structure, so
## walls, ribs and trim all read as one material family.
##
## Edit the colours here (or in the inspector) to repaint the ship. Set
## `finish_surfaces` off to go back to the flat scene materials.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")

@export_group("Finish")
@export var finish_surfaces := true
# Old ship paint: aged cream upper walls, a faded blue-green band along the
# deck, warm grey decks and mustard-painted trim. Everything is a little
# sun-stained, not clean grey steel any more.
@export var wall_tint := Color(0.24, 0.21, 0.17)
@export var wall_lower_tint := Color(0.115, 0.135, 0.125)
@export var ceiling_tint := Color(0.20, 0.18, 0.15)
@export var deck_tint := Color(0.135, 0.115, 0.095)
@export var trim_tint := Color(0.42, 0.31, 0.13)
@export_range(0.0, 1.0) var grime := 0.6
@export_range(0.0, 1.0) var wear := 0.72
@export var panel_size := 2.4
@export var frame_size := 6.4


func _ready() -> void:
	if not finish_surfaces:
		return
	var parent := get_parent()
	if parent == null:
		return
	var ship := parent.get_node_or_null("Ship")
	if not ship is Node3D:
		push_warning("ship_finish: no Ship node found, nothing finished")
		return

	var wall := _surface(wall_tint, wall_lower_tint, 0.58, 0.52, panel_size,
			frame_size, 1.0, 0.85, 1.05, 0.0, 0.28, 1.0)
	var ceiling := _surface(ceiling_tint, ceiling_tint, 0.5, 0.62, panel_size * 1.2,
			frame_size * 1.3, 0.9, 0.45, -10.0, 0.0, 0.04, 0.55)
	var deck := _surface(deck_tint, deck_tint, 0.45, 0.78, 1.75, 7.0,
			0.0, 0.6, -10.0, 0.0, 0.65, 0.40)
	var trim := _surface(trim_tint, trim_tint, 0.3, 0.36, 1.4, 5.0,
			0.7, 0.5, -10.0, 1.0, 0.12, 0.25)

	var dressed := 0
	for child in (ship as Node3D).get_children():
		if not child is MeshInstance3D:
			continue
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var part := String(mi.name)
		if part.ends_with("_Glass") or part.begins_with("Star_"):
			continue
		var surface: Material = null
		if part.ends_with("_Sill") or part.ends_with("_Mullion") or part.ends_with("_Frame"):
			surface = trim
		elif part.begins_with("Deck_") or part.begins_with("Catwalk") \
				or part.begins_with("Pit_Floor") or part.begins_with("Pit_Ramp"):
			surface = deck
		elif part.begins_with("Ceil_"):
			surface = ceiling
		elif part.begins_with("Wall_") or part.begins_with("Pit_"):
			surface = wall
		if surface == null:
			continue
		mi.material_override = surface
		dressed += 1

	print("ship_finish: %d surfaces finished" % dressed)


func _surface(top: Color, low: Color, metalness: float, grain: float,
		panel: float, frame: float, seams: float, rivets: float,
		lower_line: float, painted: float, wet := 0.0, variety := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HULL_SHADER
	mat.set_shader_parameter("upper_tint", top)
	mat.set_shader_parameter("lower_tint", low)
	mat.set_shader_parameter("lower_height", lower_line)
	mat.set_shader_parameter("lower_fade", 0.8 if lower_line > -1.0 else 0.0)
	mat.set_shader_parameter("metallic", metalness)
	mat.set_shader_parameter("roughness", grain)
	mat.set_shader_parameter("paint", painted)
	mat.set_shader_parameter("panel_size", panel)
	mat.set_shader_parameter("frame_size", frame)
	mat.set_shader_parameter("seam_width", 0.014)
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_spacing", 0.38)
	mat.set_shader_parameter("rivet_size", 0.028)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("grime_strength", grime)
	mat.set_shader_parameter("wear_strength", wear)
	mat.set_shader_parameter("wetness", wet)
	mat.set_shader_parameter("panel_variety", variety)
	return mat
