extends Node3D
## A note left on a desk: one page lying on top of the mess, readable with E.
##
## The sheet is built here (a bright page, a second page under it and a few
## uneven lines of ink), and the reading panel is a sheet of paper on screen.
## Press E again, or walk away from the desk, to put it down.
##
## The cabin answers while a note is held open: the lamp overhead sinks and
## stutters harder, and whatever is breathing or moving in the room gets a
## little louder. Both settle back the moment the page is put down.

@export var note_title := "NOTE — CABIN 1"
@export var note_body := ""
@export var room := "CABIN 1"
@export var interact_radius := 2.3
@export var paper_size := Vector2(0.23, 0.31)
@export var read_lamp_scale := 0.44
@export var read_lamp_dropout := 0.24
@export var read_lamp_depth := 0.52
@export var read_sound_boost := 5.0

const INK := Color(0.10, 0.08, 0.07)

var _read := false
var _open := false
var _lamp: Node
var _lamp_base := 0.0
var _lamp_dropout := 0.0
var _lamp_depth := 0.0
var _sound: AudioStreamPlayer3D
var _sound_db := 0.0

var _panel: PanelContainer
var _title: Label
var _body: Label
var _hint: Label


func _ready() -> void:
	add_to_group("interactable")
	_build_paper()
	_build_panel()
	_find_room_mood()


func _exit_tree() -> void:
	_mood(false)


func _process(_delta: float) -> void:
	if not _open:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or global_position.distance_to(player.global_position) > interact_radius + 1.0:
		_close()


# ------------------------------------------------------------- interaction

func display_prompt() -> String:
	if _open:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null and global_position.distance_to(player.global_position) > interact_radius + 1.0:
			return ""
		return Lang.t("[E]  Close note      %s") % Lang.t(room)
	var state := "read" if _read else "new"
	return Lang.t("[E]  Read %s  (%s)      %s") % [Lang.t(note_title).to_lower(), Lang.t(state), Lang.t(room)]


func interact() -> void:
	if _open:
		_close()
		return
	_open = true
	_read = true
	_title.text = Lang.t(note_title)
	_body.text = Lang.t(note_body)
	_hint.text = Lang.t("[E]  put the note down")
	_panel.visible = true
	_mood(true)


func _close() -> void:
	if not _open:
		return
	_open = false
	_panel.visible = false
	_mood(false)


## Find the cabin's own lamp and sound so reading can lean on them. Both are
## siblings under the same cabin frame; a note without them still reads fine.
func _find_room_mood() -> void:
	var room_node := get_parent()
	if room_node == null:
		return
	for child in room_node.get_children():
		if child is OmniLight3D and child.get("base_energy") != null and _lamp == null:
			_lamp = child
			_lamp_base = float(child.get("base_energy"))
			_lamp_dropout = float(child.get("dropout_chance"))
			_lamp_depth = float(child.get("depth"))
		elif child is AudioStreamPlayer3D and _sound == null:
			_sound = child as AudioStreamPlayer3D
			_sound_db = _sound.volume_db


## While a page is held open the lamp overhead sinks and stutters more, and
## the room sound rises a little.
func _mood(tense: bool) -> void:
	if _lamp != null and is_instance_valid(_lamp):
		_lamp.set("base_energy", _lamp_base * (read_lamp_scale if tense else 1.0))
		_lamp.set("dropout_chance", read_lamp_dropout if tense else _lamp_dropout)
		_lamp.set("depth", read_lamp_depth if tense else _lamp_depth)
	if _sound != null and is_instance_valid(_sound):
		_sound.volume_db = _sound_db + (read_sound_boost if tense else 0.0)


# ------------------------------------------------------------------- build

func _build_paper() -> void:
	var page_mat := _sheet_material(Color(0.92, 0.88, 0.78), 0.14)
	var under_mat := _sheet_material(Color(0.78, 0.75, 0.67), 0.0)
	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = INK
	ink_mat.roughness = 0.85

	var under := MeshInstance3D.new()
	under.name = "UnderPage"
	var under_mesh := BoxMesh.new()
	under_mesh.size = Vector3(paper_size.x * 0.96, 0.004, paper_size.y * 0.94)
	under_mesh.material = under_mat
	under.mesh = under_mesh
	under.position = Vector3(-0.012, -0.006, 0.01)
	under.rotation_degrees = Vector3(0, 9, 0)
	add_child(under)

	var page := MeshInstance3D.new()
	page.name = "Page"
	var page_mesh := BoxMesh.new()
	page_mesh.size = Vector3(paper_size.x, 0.005, paper_size.y)
	page_mesh.material = page_mat
	page.mesh = page_mesh
	add_child(page)

	# Handwriting: uneven lines of ink across the page.
	var rng := RandomNumberGenerator.new()
	rng.seed = 812 + int(round(absf(global_position.x) * 37.0 + absf(global_position.z) * 91.0))
	var rows := 6
	for i in rows:
		var line := MeshInstance3D.new()
		line.name = "InkLine_%d" % i
		var ink := BoxMesh.new()
		var width := rng.randf_range(0.55, 0.94) * paper_size.x
		ink.size = Vector3(width, 0.0012, 0.008)
		ink.material = ink_mat
		line.mesh = ink
		line.position = Vector3((rng.randf() - 0.5) * (paper_size.x - width) * 0.85,
			0.0035, lerpf(-paper_size.y * 0.34, paper_size.y * 0.34, float(i) / float(rows - 1)))
		line.rotation_degrees = Vector3(0, rng.randf_range(-3.0, 3.0), 0)
		add_child(line)

	# A dark thumbprint by the corner.
	var smudge := MeshInstance3D.new()
	smudge.name = "Smudge"
	var smudge_mesh := BoxMesh.new()
	smudge_mesh.size = Vector3(0.026, 0.001, 0.034)
	var smudge_mat := StandardMaterial3D.new()
	smudge_mat.albedo_color = Color(0.32, 0.06, 0.05)
	smudge_mat.roughness = 0.4
	smudge_mesh.material = smudge_mat
	smudge.mesh = smudge_mesh
	smudge.position = Vector3(paper_size.x * 0.34, 0.0035, paper_size.y * 0.28)
	smudge.rotation_degrees = Vector3(0, 24, 0)
	add_child(smudge)


func _sheet_material(color: Color, glow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(0.75, 0.68, 0.52)
		mat.emission_energy_multiplier = glow
	return mat


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "NoteLayer"
	layer.layer = 1
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_panel = PanelContainer.new()
	_panel.name = "NotePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -330
	_panel.offset_right = 330
	_panel.offset_top = -185
	_panel.offset_bottom = 185
	_panel.pivot_offset = Vector2(330, 185)
	_panel.rotation_degrees = -1.2

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.86, 0.82, 0.72, 0.97)
	style.border_color = Color(0.33, 0.10, 0.08, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)

	_title = _label("", 19, Color(0.34, 0.08, 0.06))
	col.add_child(_title)

	_body = _label("", 17, Color(0.11, 0.08, 0.06))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body)

	_hint = _label("", 13, Color(0.38, 0.29, 0.22))
	col.add_child(_hint)

	_panel.visible = false


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
