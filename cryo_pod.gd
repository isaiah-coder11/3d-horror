extends Node3D
## The cryo pod the shift starts in: berth 06, off the spine.
##
## The suit wakes inside it with the hatch shut. `open()` slides the two hatch
## leaves out along their rail, brings the pod light up and plays the release
## hiss. The shell is built in code from the same panelled metal as the cabins,
## and the back, the sides, the posts, the header and the roof carry colliders
## measured from the same numbers as their meshes. Those colliders sit in the
## `prop_solid` group, so the thing in the walls never takes the pod for the
## ship's own metal. The front is left open once the hatch has gone: that is
## the way out.
##
## Local frame: the hatch faces -Z, the way the suit faces when it wakes.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")

@export var room := "SPINE"
## Seconds each hatch leaf takes to slide open.
@export var open_time := 0.9
## How far from the middle each hatch leaf slides out.
@export var slide := 1.30
## The release hiss, played once when the hatch lets go.
@export var hiss_path := "res://audio/radio_static.wav"
@export var hiss_db := -8.0
@export var hiss_pitch := 0.62

var opened := false

var _mat_panel: ShaderMaterial
var _mat_frame: ShaderMaterial
var _mat_door: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _strip: StandardMaterial3D
var _door_l: Node3D
var _door_r: Node3D
var _light: OmniLight3D
var _hiss: AudioStreamPlayer3D
var _inside_label: Label3D
var _outside_label: Label3D


func _ready() -> void:
	add_to_group("cryo_pod")
	# The hatch opens while the deck is still held still, so this node and its
	# tweens keep running through the pause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_materials()
	_build()
	Lang.changed.connect(_retranslate)


func _retranslate() -> void:
	if _inside_label != null:
		_inside_label.text = Lang.t("BERTH 06")


## The hatch lets go: both leaves slide out along the rail, the pod light comes
## up and the release hiss plays once.
func open() -> void:
	if opened:
		return
	opened = true
	if _hiss != null and _hiss.stream != null:
		_hiss.play()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_door_l, "position:x", -slide, open_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_door_r, "position:x", slide, open_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_light, "light_energy", 1.15, open_time * 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_strip, "emission_energy_multiplier", 3.0, open_time * 0.8)


# ------------------------------------------------------------------- build

func _make_materials() -> void:
	_mat_panel = _hull_mat(Color(0.20, 0.22, 0.26), 0.55, 0.62, 0.9, 0.45, 0.4, 0.55, 0.7)
	_mat_frame = _hull_mat(Color(0.11, 0.12, 0.15), 0.5, 0.55, 0.7, 0.3, 0.25, 0.5, 0.6)
	_mat_door = _mat(Color(0.27, 0.30, 0.35), 0.55, 0.45)
	_mat_dark = _mat(Color(0.055, 0.06, 0.075), 0.3, 0.6)
	_mat_glass = StandardMaterial3D.new()
	_mat_glass.albedo_color = Color(0.62, 0.78, 0.92, 0.42)
	_mat_glass.metallic = 0.1
	_mat_glass.roughness = 0.18
	_mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_glass.emission_enabled = true
	_mat_glass.emission = Color(0.35, 0.55, 0.75)
	_mat_glass.emission_energy_multiplier = 0.35
	_strip = StandardMaterial3D.new()
	_strip.albedo_color = Color(0.62, 0.84, 1.0)
	_strip.emission_enabled = true
	_strip.emission = Color(0.55, 0.82, 1.0)
	_strip.emission_energy_multiplier = 1.6


func _build() -> void:
	# Deck mat inside the pod.
	_box(self, "PodMat", Vector3(1.62, 0.02, 1.62), Vector3(0, 0.012, 0), _mat_dark)

	# Shell: back, sides, hatch posts, header and roof. Solid, so the suit can
	# walk in and out of the open front and never through the walls.
	_box(self, "PodBack", Vector3(1.76, 2.55, 0.10), Vector3(0, 1.275, 0.88), _mat_panel, true)
	_box(self, "PodSide_L", Vector3(0.10, 2.55, 1.76), Vector3(-0.83, 1.275, 0), _mat_panel, true)
	_box(self, "PodSide_R", Vector3(0.10, 2.55, 1.76), Vector3(0.83, 1.275, 0), _mat_panel, true)
	_box(self, "PodPost_L", Vector3(0.16, 2.55, 0.18), Vector3(-0.80, 1.275, -0.85), _mat_frame, true)
	_box(self, "PodPost_R", Vector3(0.16, 2.55, 0.18), Vector3(0.80, 1.275, -0.85), _mat_frame, true)
	_box(self, "PodHeader", Vector3(1.76, 0.26, 0.18), Vector3(0, 2.42, -0.85), _mat_frame, true)
	_box(self, "PodRoof", Vector3(1.78, 0.10, 1.90), Vector3(0, 2.60, 0), _mat_frame, true)
	# The rail the hatch leaves hang from and slide along.
	_box(self, "PodRail", Vector3(3.30, 0.05, 0.06), Vector3(0, 2.42, -0.955), _mat_dark)

	# The cold light strips on the back wall: what is left of the pod power.
	_box(self, "PodStripA", Vector3(0.90, 0.05, 0.03), Vector3(0, 2.15, 0.82), _strip)
	_box(self, "PodStripB", Vector3(0.04, 1.65, 0.03), Vector3(-0.70, 1.25, 0.82), _strip)
	_box(self, "PodStripC", Vector3(0.04, 1.65, 0.03), Vector3(0.70, 1.25, 0.82), _strip)

	_light = OmniLight3D.new()
	_light.name = "PodLight"
	_light.position = Vector3(0, 1.95, 0.35)
	_light.light_color = Color(0.52, 0.76, 1.0)
	_light.light_energy = 0.5
	_light.omni_range = 3.4
	_light.omni_attenuation = 1.4
	add_child(_light)

	# Berth plate over the hatch, inside: the suit reads where it slept.
	_inside_label = _plate("BERTH 06", Vector3(0, 2.42, -0.75), 0.0)
	# The same plate on the roof edge, facing the deck.
	_outside_label = _plate("CRYO 06", Vector3(0, 2.60, -0.96), 180.0)

	# The two hatch leaves, shut. They meet in the middle and slide out along
	# the rail when the pod lets the suit go.
	_door_l = Node3D.new()
	_door_l.name = "Hatch_L"
	_door_l.position = Vector3(-0.385, 0.0, -1.02)
	add_child(_door_l)
	_hatch_leaf(_door_l, "L", -1.0)
	_door_r = Node3D.new()
	_door_r.name = "Hatch_R"
	_door_r.position = Vector3(0.385, 0.0, -1.02)
	add_child(_door_r)
	_hatch_leaf(_door_r, "R", 1.0)

	_hiss = AudioStreamPlayer3D.new()
	_hiss.name = "HatchHiss"
	_hiss.position = Vector3(0, 1.6, -0.9)
	_hiss.unit_size = 3.0
	_hiss.max_distance = 14.0
	_hiss.volume_db = hiss_db
	_hiss.pitch_scale = hiss_pitch
	if ResourceLoader.exists(hiss_path):
		_hiss.stream = load(hiss_path)
	add_child(_hiss)


func _hatch_leaf(leaf: Node3D, tag: String, seam_sign: float) -> void:
	_box(leaf, "LeafPanel_" + tag, Vector3(0.76, 2.22, 0.06), Vector3(0, 1.11, 0), _mat_door)
	_box(leaf, "LeafGlass_" + tag, Vector3(0.40, 0.26, 0.02), Vector3(0, 1.72, 0.04), _mat_glass)
	_box(leaf, "LeafHandle_" + tag, Vector3(0.05, 0.62, 0.04), Vector3(seam_sign * 0.30, 1.18, 0.05), _mat_dark)
	_box(leaf, "LeafKick_" + tag, Vector3(0.76, 0.22, 0.02), Vector3(0, 0.16, 0.04), _mat_dark)


func _plate(text: String, pos: Vector3, yaw: float) -> Label3D:
	var label := Label3D.new()
	label.name = "Plate"
	label.font_size = 56
	label.pixel_size = 0.0018
	label.outline_size = 0
	label.modulate = Color(0.62, 0.80, 1.0)
	label.text = text
	label.position = pos
	label.rotation_degrees = Vector3(0, yaw, 0)
	add_child(label)
	return label


# ----------------------------------------------------------------- helpers

func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3,
		mat: Material, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	if solid:
		_solid_box(parent, node_name, size, pos)
	return mi


## A collider that copies the mesh it stands for: same parent, same place, same
## size, so the box can never sit outside the thing it is meant to be.
func _solid_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Solid_" + node_name
	body.position = pos
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.add_to_group("prop_solid")
	parent.add_child(body)


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


## The hull's own panelled-metal finish, the same shader the walls, ribs and
## ship fittings wear.
func _hull_mat(color: Color, metalness: float, grain: float, panel: float,
		seams: float, rivets: float, grime: float, wear: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HULL_SHADER
	mat.set_shader_parameter("upper_tint", color)
	mat.set_shader_parameter("lower_tint", color)
	mat.set_shader_parameter("lower_fade", 0.0)
	mat.set_shader_parameter("metallic", metalness)
	mat.set_shader_parameter("roughness", grain)
	mat.set_shader_parameter("panel_size", panel)
	mat.set_shader_parameter("frame_size", 4.0)
	mat.set_shader_parameter("seam_width", 0.012)
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_spacing", 0.3)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("grime_strength", grime)
	mat.set_shader_parameter("wear_strength", wear)
	return mat
