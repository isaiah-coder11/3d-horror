extends Node3D
## The navigation room's log readers: three little terminals standing on the
## console, each holding one entry from the ship's log. Stand at the console and
## press E to read the one nearest the suit; press E again (or walk away) to put
## it down.
##
## The bodies are the ship's history: the salvage job, the thing outside, the
## crew that was here before. Edit them here.

## Reach from this node's own spot on the console, which has to span the whole
## bank of terminals: the outer two stand three metres off the middle.
@export var interact_radius := 3.6
@export var room := "NAVIGATION"

const SCREEN_ON := Color(0.42, 0.82, 1.0)
const SCREEN_IDLE := 0.5
const SCREEN_READING := 2.6

## `at` is local to this node, which sits on the console top in the cockpit.
const LOGS := [
	{
		"title": "NAV LOG 01 — ARRIVAL",
		"at": Vector3(-3.0, 0.0, 0.0),
		"rule": "The suit lamp burns its cell while it is lit. Only a Battery Pack fills it again.",
		"body": "HAULER BEZALEEL. TOWED IN OFF A DERELICT TAGGED UNLISTED, "
			+ "0.4 AU SPINWARD OF THE ANOMALY.\n"
			+ "CONTRACT SAYS SALVE THE HULL AND GO. CONTRACT SAYS NOTHING ABOUT "
			+ "THE CREW THAT WAS ALREADY ABOARD.\n"
			+ "MANIFEST LISTS ONE ESCAPE POD KIT AND NINETY-SIX PARTS. NOBODY "
			+ "LOADS A POD ONTO A SHIP THAT STILL FLIES.\n"
			+ "— NAV, SHIFT 1",
	},
	{
		"title": "NAV LOG 02 — THE ANOMALY",
		"at": Vector3(0.0, 0.0, 0.0),
		"rule": "It hears boots, not eyes. A sprint carries down the spine.",
		"body": "SECOND PLOT. SAME NUMBER AS THE FIRST.\n"
			+ "THE ANOMALY HAS MASS AND NO SPECTRUM. TULLY CALLS IT A HOLE. IT "
			+ "IS NOT A HOLE. A HOLE DOES NOT TURN TO LOOK AT YOU.\n"
			+ "WE ARE THREE DAYS OUT AND IT IS THREE DAYS CLOSER. RECOMPUTE. "
			+ "EVERY SHIFT, RECOMPUTE.\n"
			+ "— NAV, SHIFT 4",
	},
	{
		"title": "NAV LOG 03 — THE BOOK",
		"at": Vector3(1.0, 0.0, 0.0),
		"rule": "Keep the hull above forty. Below that it stops pretending.",
		"body": "FOUND THE OLD CREW'S LOGBOOK TAPED UNDER THIS DESK. TWELVE "
			+ "NAMES, TWELVE SHIFTS.\n"
			+ "THE LAST ENTRY IS NOT IN A HAND I KNOW: 'THE HULL COUNTS FOR US "
			+ "NOW. KEEP IT ABOVE FORTY.'\n"
			+ "FILED UNDER PROTEST, BECAUSE THE ALTERNATIVE IS FILING NOTHING.\n"
			+ "— NAV, SHIFT 9",
	},
	{
		"title": "NAV LOG 04 — LAST HAND",
		"at": Vector3(3.0, 0.0, 0.0),
		"rule": "A breach bleeds the hull dry. Two units of sealant weld it shut.",
		"body": "POD NEEDS NINETY-SIX. EVERY NIGHT THE HULL LOSES TEN AND THE "
			+ "LOCKERS FILL BACK UP.\n"
			+ "I STOPPED ASKING WHO REFILLS THEM ON THE THIRD NIGHT.\n"
			+ "IF YOU ARE READING THIS AND THE LIGHTS ARE AMBER: FINISH THE POD. "
			+ "DO NOT LOOK INTO THE VENTS.\n"
			+ "— NAV, SHIFT 11 (LAST HAND)",
	},
]

var _stations: Array[Node3D] = []
var _screens: Array[StandardMaterial3D] = []
var _read: Array[bool] = []
var _rule_shown: Array[bool] = []
var _open := -1

var _panel: PanelContainer
var _title: Label
var _body: Label
var _hint: Label

var _body_mat: StandardMaterial3D
var _edge_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("interactable")
	_body_mat = _metal(Color(0.15, 0.16, 0.19), 0.55, 0.55)
	_edge_mat = _metal(Color(0.09, 0.10, 0.12), 0.4, 0.6)
	_read.resize(LOGS.size())
	_rule_shown.resize(LOGS.size())
	_build_terminals()
	_build_panel()


func _process(_delta: float) -> void:
	if _open < 0:
		return
	# Putting a log down is just walking away from the terminal you opened.
	if _station_distance(_open) > interact_radius + 1.0:
		_close()


## How far the suit stands from one terminal, not from the middle of the bank:
## a reader at the end of the console is reading, however far the others are.
func _station_distance(index: int) -> float:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or index < 0 or index >= _stations.size():
		return 1e9
	return _stations[index].global_position.distance_to(player.global_position)


# ------------------------------------------------------------- interaction

func display_prompt() -> String:
	if _open >= 0:
		if _station_distance(_open) > interact_radius + 1.0:
			return ""
		return Lang.t("[E]  Close log      %s") % Lang.t(room)
	var i := _nearest_log()
	if i < 0 or _station_distance(i) > interact_radius:
		return ""
	var state := "read" if _read[i] else "new"
	return Lang.t("[E]  Read %s  (%s)      %s") % [Lang.t(str(LOGS[i]["title"])).to_lower(), Lang.t(state), Lang.t(room)]


func interact() -> void:
	if _open >= 0:
		_close()
		return
	var i := _nearest_log()
	if i >= 0:
		_show(i)


func _nearest_log() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return -1
	var best := -1
	var best_d := 1e9
	for i in _stations.size():
		var d: float = _stations[i].global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = i
	return best


func _show(index: int) -> void:
	_open = index
	_read[index] = true
	# Some entries carry a rule of the ship. The first read of one hands it to
	# the shift HUD, which keeps it for the rest of the run.
	if not _rule_shown[index]:
		_rule_shown[index] = true
		var rule := str(LOGS[index].get("rule", ""))
		if not rule.is_empty():
			var day := get_tree().get_first_node_in_group("day_manager")
			if day != null and day.has_method("unlock_rule"):
				day.call("unlock_rule", rule)
	_title.text = Lang.t(str(LOGS[index]["title"]))
	_body.text = Lang.t(str(LOGS[index]["body"]))
	_hint.text = Lang.t("[E]  put the log down")
	_panel.visible = true
	for i in _screens.size():
		_screens[i].emission_energy_multiplier = SCREEN_READING if i == index else SCREEN_IDLE


func _close() -> void:
	_open = -1
	_panel.visible = false
	for screen in _screens:
		screen.emission_energy_multiplier = SCREEN_IDLE


# ------------------------------------------------------------------- build

func _build_terminals() -> void:
	for i in LOGS.size():
		var station := Node3D.new()
		station.name = "NavLog_%02d" % (i + 1)
		station.position = LOGS[i]["at"]
		add_child(station)
		_stations.append(station)

		# A shallow plinth on the console top with a screen leaning back out of
		# it, so the reader can be seen from standing height.
		_box(station, Vector3(0.38, 0.09, 0.28), Vector3(0.0, 0.045, 0.0), _body_mat, "Base")
		_box(station, Vector3(0.30, 0.035, 0.02), Vector3(0.0, 0.10, 0.12), _edge_mat, "Lip")

		var screen_mat := StandardMaterial3D.new()
		screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		screen_mat.albedo_color = Color(0.05, 0.09, 0.12)
		screen_mat.emission_enabled = true
		screen_mat.emission = SCREEN_ON
		screen_mat.emission_energy_multiplier = SCREEN_IDLE
		_screens.append(screen_mat)

		var screen := _box(station, Vector3(0.32, 0.19, 0.012), Vector3(0.0, 0.20, 0.02),
			screen_mat, "Screen")
		screen.rotation_degrees.x = -20.0

		var tag := Label3D.new()
		tag.name = "Tag"
		tag.text = "NAV %02d" % (i + 1)
		tag.font_size = 48
		tag.pixel_size = 0.0017
		tag.outline_size = 0
		tag.modulate = Color(0.60, 0.68, 0.76)
		tag.position = Vector3(0.0, 0.045, 0.145)
		station.add_child(tag)


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "NavLogLayer"
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_panel = PanelContainer.new()
	_panel.name = "NavLogPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -340
	_panel.offset_right = 340
	_panel.offset_top = -175
	_panel.offset_bottom = 175

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.045, 0.06, 0.94)
	style.border_color = Color(0.30, 0.62, 0.80, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 13)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)

	_title = _label("", 19, Color(0.62, 0.86, 1.0))
	col.add_child(_title)

	_body = _label("", 15, Color(0.86, 0.90, 0.95))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body)

	_hint = _label("[E]  put the log down", 13, Color(0.45, 0.62, 0.75))
	col.add_child(_hint)

	_panel.visible = false


# ----------------------------------------------------------------- helpers

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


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


func _metal(color: Color, metalness: float, grain: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metalness
	mat.roughness = grain
	return mat
