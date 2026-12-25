extends Node3D
## A working wall locker. Stand next to it and press E: the door swings open,
## the interior strip light comes up and the stock is handed over, so the tools
## on the shelves are visible for a moment before it shuts again.
##
## The cupboard supplies the jobs, not the pod: only finished work makes a pod
## part. `day_manager` refills every locker through `restock(count)`, with how
## much stock the day's dwindling supply leaves for this unit.
##
## The sizes live in the constants below and the node's origin is the middle of
## the footprint on the deck, door facing local +Z. Colours, stock and the door
## timing are inspector properties, so a unit can be retuned without editing
## code.

const HULL_SHADER: Shader = preload("res://hull_surface.gdshader")
const HAZARD_SHADER: Shader = preload("res://hazard_stripes.gdshader")

const WIDTH := 0.86
const HEIGHT := 1.80
const DEPTH := 0.44
const PANEL := 0.045        # carcass panel thickness
const DOOR_W := 0.76
const DOOR_H := 1.62
const DOOR_T := 0.035
const DOOR_SLIDE := 0.70     # metres the door runs sideways on its track
const SOLID_PAD := 0.06      # how far the solid box stands off the front for the door
const GRAB_TIME := 0.40      # how long the stock takes to be pulled out

@export_group("Stock")
@export var resource_name := "Hull Plate"
@export var amount := 1
@export var interact_radius := 2.4
@export var room := "SPINE"

@export_group("Look")
@export var shell_color := Color(0.205, 0.225, 0.26)
@export var trim_color := Color(0.115, 0.13, 0.16)
@export var interior_color := Color(0.035, 0.04, 0.048)
@export_range(0.0, 1.0) var grime := 0.5

@export_group("Door")
@export var open_time := 0.30
@export var hold_time := 1.6
@export var close_time := 0.45

var left := 0

var _door: Node3D
var _door_z := 0.0
var _contents: Node3D
var _stock: Node3D
var _light: OmniLight3D
var _inner_light: OmniLight3D
var _label: Label3D
var _strip_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D

var _shell: ShaderMaterial
var _shell_panel: ShaderMaterial
var _trim: ShaderMaterial
var _interior: ShaderMaterial
var _steel: ShaderMaterial
var _copper: ShaderMaterial
var _cloth: ShaderMaterial
var _hazard: ShaderMaterial

var _open_tween: Tween = null
var _close_tween: Tween = null
var _grab_tween: Tween = null


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("locker")
	Lang.changed.connect(_refresh)
	left = amount
	_build_materials()
	_build_carcass()
	_build_door()
	_build_collision()
	_build_contents()
	_build_label()
	_refresh()
	_set_contents()


# ------------------------------------------------------------------ building

func _build_materials() -> void:
	_shell = _metal(shell_color, 0.30, 0.60, 0.44, 0.55, 0.35, 1.0)
	# Two-tone paint: the lower half of the unit is a darker band, like the
	# walls, so the locker sits in the ship's palette instead of glowing white.
	_shell.set_shader_parameter("lower_tint", shell_color.darkened(0.55))
	_shell.set_shader_parameter("lower_height", 0.58)
	_shell.set_shader_parameter("lower_fade", 1.0)
	_shell_panel = _metal(shell_color.darkened(0.22), 0.30, 0.58, 0.42, 0.5, 0.2, 1.0)
	_shell_panel.set_shader_parameter("lower_tint", shell_color.darkened(0.62))
	_shell_panel.set_shader_parameter("lower_height", 0.58)
	_shell_panel.set_shader_parameter("lower_fade", 1.0)
	_trim = _metal(trim_color, 0.40, 0.62, 0.34, 0.65, 0.45, 1.0)
	_interior = _metal(interior_color, 0.42, 0.70, 0.5, 0.18, 0.0, 0.0)
	_steel = _metal(Color(0.40, 0.38, 0.33), 0.90, 0.32, 0.25, 0.25, 0.2, 0.0)
	_copper = _metal(Color(0.33, 0.19, 0.10), 0.85, 0.40, 0.6, 0.0, 0.0, 0.0)
	_cloth = _metal(Color(0.105, 0.10, 0.085), 0.04, 0.95, 0.30, 0.0, 0.0, 1.0)

	_hazard = ShaderMaterial.new()
	_hazard.shader = HAZARD_SHADER
	_hazard.set_shader_parameter("stripe_width", 0.030)

	_strip_mat = _emissive(Color(0.10, 0.09, 0.075), Color(1.0, 0.86, 0.62), 0.0)
	_lamp_mat = _emissive(Color(0.35, 0.22, 0.06), Color(1.0, 0.62, 0.22), 2.2)

	var stock_glow := Color(1.0, 0.62, 0.22)
	match resource_name:
		"Coolant Cell":
			stock_glow = Color(0.36, 0.86, 1.0)
		"Sealant Foam":
			stock_glow = Color(1.0, 0.72, 0.32)
		"Wire Spool":
			stock_glow = Color(0.85, 0.60, 0.32)
		"Battery Pack":
			stock_glow = Color(0.62, 0.92, 0.38)
	_glow_mat = _emissive(stock_glow.darkened(0.55), stock_glow, 1.4)


func _build_carcass() -> void:
	var half := WIDTH * 0.5
	var inner := WIDTH - PANEL * 2.0
	var body := Node3D.new()
	body.name = "Carcass"
	add_child(body)

	# A real cabinet with an open front, not a solid block: sides, top, plinth
	# and back, so the shelves inside show up once the door swings away.
	_box(body, Vector3(PANEL, HEIGHT, DEPTH), Vector3(-half + PANEL * 0.5, HEIGHT * 0.5, 0.0), _shell, "SideL")
	_box(body, Vector3(PANEL, HEIGHT, DEPTH), Vector3(half - PANEL * 0.5, HEIGHT * 0.5, 0.0), _shell, "SideR")
	_box(body, Vector3(inner, PANEL, DEPTH), Vector3(0.0, HEIGHT - PANEL * 0.5, 0.0), _shell, "TopPanel")
	_box(body, Vector3(inner, 0.12, DEPTH), Vector3(0.0, 0.06, 0.0), _trim, "Plinth")
	_box(body, Vector3(inner, HEIGHT - 0.06, 0.03), Vector3(0.0, HEIGHT * 0.5 + 0.03, -DEPTH * 0.5 + 0.015), _shell, "BackPanel")
	_box(body, Vector3(inner - 0.02, HEIGHT - 0.24, 0.012), Vector3(0.0, HEIGHT * 0.5, -DEPTH * 0.5 + 0.035), _interior, "Liner")

	# Painted furniture: top cap, kick strip and the stiles framing the opening.
	_box(body, Vector3(WIDTH + 0.02, 0.03, DEPTH + 0.03), Vector3(0.0, HEIGHT + 0.015, 0.005), _trim, "Cap")
	_box(body, Vector3(WIDTH + 0.70, 0.05, 0.055), Vector3(-0.30, HEIGHT - 0.03, DEPTH * 0.5 - 0.005), _trim, "DoorTrack")
	var stile_x := half - 0.028
	_box(body, Vector3(0.056, HEIGHT - 0.02, 0.02), Vector3(-stile_x, HEIGHT * 0.5, DEPTH * 0.5 + 0.008), _trim, "StileL")
	_box(body, Vector3(0.056, HEIGHT - 0.02, 0.02), Vector3(stile_x, HEIGHT * 0.5, DEPTH * 0.5 + 0.008), _trim, "StileR")
	_box(body, Vector3(inner - 0.006, 0.05, 0.02), Vector3(0.0, 0.17, DEPTH * 0.5 + 0.008), _trim, "HeadRail")

	# Two shelves, each with a retention lip so the stock reads as stored kit.
	for i in 2:
		var shelf_y := 0.62 + float(i) * 0.43
		_box(body, Vector3(inner - 0.01, 0.016, DEPTH - 0.06), Vector3(0.0, shelf_y, -0.01), _trim, "Shelf%d" % i)
		_box(body, Vector3(inner - 0.01, 0.03, 0.012), Vector3(0.0, shelf_y + 0.018, DEPTH * 0.5 - 0.048), _steel, "ShelfLip%d" % i)

	# Strip light over the shelves, stock telltale on the cap, warm interior lamp.
	_box(body, Vector3(inner - 0.14, 0.012, 0.05), Vector3(0.0, HEIGHT - 0.085, 0.06), _strip_mat, "InnerStrip")
	_box(body, Vector3(0.055, 0.024, 0.014), Vector3(half - 0.11, HEIGHT + 0.015, DEPTH * 0.5 + 0.02), _lamp_mat, "Telltale")

	_inner_light = OmniLight3D.new()
	_inner_light.name = "InnerLight"
	_inner_light.light_color = Color(1.0, 0.84, 0.58)
	_inner_light.light_energy = 0.0
	_inner_light.omni_range = 1.6
	_inner_light.omni_attenuation = 1.3
	_inner_light.position = Vector3(0.0, HEIGHT - 0.16, 0.02)
	body.add_child(_inner_light)

	# The dim glow the cupboard gives the corridor while it still holds stock.
	_light = OmniLight3D.new()
	_light.name = "LockerLight"
	_light.light_color = Color(1.0, 0.6, 0.2)
	_light.light_energy = 0.07
	_light.omni_range = 2.8
	_light.position = Vector3(0.0, 1.5, 0.36)
	add_child(_light)


func _build_door() -> void:
	# The door runs sideways on a track above it rather than swinging out, so
	# opening it never puts a slab between the player and the shelves.
	_door = Node3D.new()
	_door.name = "DoorSlide"
	_door_z = DEPTH * 0.5 + 0.04
	_door.position = Vector3(0.0, 0.0, _door_z)
	add_child(_door)

	var face := DOOR_T * 0.5
	_box(_door, Vector3(DOOR_W, DOOR_H, DOOR_T), Vector3(0.0, 0.10 + DOOR_H * 0.5, 0.0), _shell, "Door")
	_box(_door, Vector3(DOOR_W - 0.18, 0.80, 0.012), Vector3(0.0, 0.94, face + 0.004), _shell_panel, "DoorPanel")

	# Vent louvres in the upper third.
	_box(_door, Vector3(0.44, 0.20, 0.010), Vector3(0.0, 1.50, face + 0.003), _interior, "VentWell")
	for i in 5:
		_box(_door, Vector3(0.44, 0.013, 0.012), Vector3(0.0, 1.435 + float(i) * 0.033, face + 0.008), _trim, "Louvre%d" % i)

	# Pull handle and latch tongue on the free edge.
	_box(_door, Vector3(0.07, 0.26, 0.012), Vector3(0.26, 1.02, face + 0.004), _shell_panel, "HandlePlate")
	_box(_door, Vector3(0.024, 0.17, 0.028), Vector3(0.26, 1.02, face + 0.022), _steel, "HandleBar")
	_box(_door, Vector3(0.032, 0.055, 0.02), Vector3(0.26, 0.86, face + 0.018), _steel, "Latch")
	# Carriage the panel hangs from, riding in the track above.
	_box(_door, Vector3(0.20, 0.06, 0.05), Vector3(0.0, 0.10 + DOOR_H + 0.025, 0.0), _trim, "Carriage")
	_cyl(_door, 0.016, 0.04, Vector3(-0.06, 0.10 + DOOR_H + 0.025, 0.0), _steel, "CarriageWheelA", true)
	_cyl(_door, 0.016, 0.04, Vector3(0.06, 0.10 + DOOR_H + 0.025, 0.0), _steel, "CarriageWheelB", true)

	# Worn hazard tape along the bottom edge of the door, and the unit code
	# stencilled above it.
	_box(_door, Vector3(DOOR_W - 0.10, 0.055, 0.006), Vector3(0.0, 0.20, face + 0.005), _hazard, "HazardBand")
	var code := Label3D.new()
	code.name = "DoorCode"
	code.text = _code()
	code.font_size = 36
	code.pixel_size = 0.0022
	code.outline_size = 0
	code.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	code.modulate = Color(0.72, 0.75, 0.79)
	code.position = Vector3(-0.16, 0.58, face + 0.012)
	_door.add_child(code)


## The cabinet is solid. The box is measured from the same constants the mesh
## is built from — carcass, cap and the door slab on its front — so the locker
## and its collision can never drift apart.
func _build_collision() -> void:
	var height := HEIGHT + 0.04
	var body := StaticBody3D.new()
	body.name = "Solid"
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, height, DEPTH + SOLID_PAD)
	collider.shape = box
	collider.position = Vector3(0.0, height * 0.5, SOLID_PAD * 0.5)
	body.add_child(collider)
	add_child(body)


func _build_contents() -> void:
	# Everything the cupboard holds: hidden once it has been emptied.
	_contents = Node3D.new()
	_contents.name = "Contents"
	add_child(_contents)

	# Tool rack on the back wall of the middle band.
	_box(_contents, Vector3(0.42, 0.018, 0.018), Vector3(0.0, 0.90, -0.18), _steel, "ToolRail")
	_box(_contents, Vector3(0.032, 0.20, 0.016), Vector3(0.12, 0.79, -0.176), _steel, "Spanner")
	_box(_contents, Vector3(0.062, 0.055, 0.016), Vector3(0.12, 0.885, -0.176), _steel, "SpannerHead")
	_box(_contents, Vector3(0.022, 0.16, 0.016), Vector3(-0.06, 0.80, -0.176), _steel, "Driver")
	_box(_contents, Vector3(0.040, 0.06, 0.028), Vector3(-0.06, 0.885, -0.170), _cloth, "DriverGrip")

	# A rag on the middle shelf and a parts bin on the bottom one.
	_box(_contents, Vector3(0.32, 0.045, 0.20), Vector3(0.06, 0.651, -0.03), _cloth, "Rag")
	_box(_contents, Vector3(0.32, 0.13, 0.21), Vector3(-0.02, 0.255, -0.03), _interior, "PartsBin")
	_box(_contents, Vector3(0.34, 0.018, 0.23), Vector3(-0.02, 0.322, -0.03), _trim, "PartsBinRim")

	# The cupboard's own stock, laid out on the upper shelf. Only this part
	# empties out, so the tools and the rag stay in a stripped locker.
	_stock = Node3D.new()
	_stock.name = "Stock"
	_contents.add_child(_stock)
	match resource_name:
		"Wire Spool":
			_stock_spool()
		"Bolt Pack":
			_stock_bolts()
		"Coolant Cell":
			_stock_cell()
		"Sealant Foam":
			_stock_foam()
		"Battery Pack":
			_stock_battery()
		_:
			_stock_plates()


func _stock_plates() -> void:
	for i in 3:
		var plate := _box(_stock, Vector3(0.30, 0.020, 0.26),
			Vector3(-0.02 + float(i) * 0.012, 1.068 + float(i) * 0.022, -0.03), _steel, "StockPlate%d" % i)
		plate.rotation_degrees.y = -9.0 + float(i) * 5.0


func _stock_spool() -> void:
	_cyl(_stock, 0.115, 0.15, Vector3(0.03, 1.203, -0.02), _copper, "SpoolWire", true)
	_cyl(_stock, 0.145, 0.014, Vector3(-0.05, 1.203, -0.02), _steel, "SpoolFlangeA", true)
	_cyl(_stock, 0.145, 0.014, Vector3(0.11, 1.203, -0.02), _steel, "SpoolFlangeB", true)


func _stock_bolts() -> void:
	_box(_stock, Vector3(0.24, 0.13, 0.20), Vector3(0.0, 1.123, -0.02), _trim, "BoltCrate")
	for i in 6:
		_cyl(_stock, 0.016, 0.055,
			Vector3(-0.07 + float(i % 3) * 0.05, 1.215, -0.06 + floorf(i / 3.0) * 0.06),
			_steel, "Bolt%d" % i)


func _stock_cell() -> void:
	_cyl(_stock, 0.075, 0.32, Vector3(0.02, 1.218, -0.02), _glow_mat, "CoolantCell")
	_box(_stock, Vector3(0.11, 0.03, 0.11), Vector3(0.02, 1.368, -0.02), _steel, "CoolantCollar")
	_cyl(_stock, 0.036, 0.05, Vector3(0.02, 1.392, -0.02), _steel, "CoolantCap")


func _stock_foam() -> void:
	_cyl(_stock, 0.072, 0.30, Vector3(-0.02, 1.208, -0.02), _glow_mat, "FoamCan")
	_cyl(_stock, 0.078, 0.025, Vector3(-0.02, 1.363, -0.02), _steel, "FoamCap")
	_cyl(_stock, 0.013, 0.09, Vector3(-0.02, 1.415, -0.05), _steel, "FoamNozzle")


func _stock_battery() -> void:
	# Two cells clamped in a tray: a spare for the suit lamp.
	_box(_stock, Vector3(0.20, 0.09, 0.14), Vector3(0.0, 1.095, -0.02), _trim, "BatteryTray")
	for i in 2:
		_cyl(_stock, 0.042, 0.16,
			Vector3(-0.048 + float(i) * 0.096, 1.215, -0.02), _glow_mat, "BatteryCell%d" % i)
		_cyl(_stock, 0.014, 0.03,
			Vector3(-0.048 + float(i) * 0.096, 1.31, -0.02), _steel, "BatteryCap%d" % i)
	_box(_stock, Vector3(0.21, 0.022, 0.11), Vector3(0.0, 1.17, -0.02), _steel, "BatteryStrap")


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "LockerLabel"
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.outline_size = 10
	_label.position = Vector3(0.0, HEIGHT + 0.25, 0.0)
	add_child(_label)


# ------------------------------------------------------------------ behaviour

func can_interact() -> bool:
	return left > 0


func interact() -> void:
	if left <= 0:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	player.call("add_material", resource_name, 1)
	left -= 1
	_refresh()
	# Open the door and leave it open for a moment, so the tools inside are
	# seen. The contents are only cleared once it has shut again.
	_cycle_door()


## The ship's fabricator refills every cupboard when the day turns over, so
## the jobs can be paid for again tomorrow. `count` is how many units the day
## deals this locker; a negative count keeps the authored `amount`.
func restock(count: int = -1) -> void:
	left = amount if count < 0 else count
	_refresh()
	_shut_door()
	_set_contents()


func display_prompt() -> String:
	if left <= 0:
		return ""
	return Lang.t("[E]  Open locker — %s  (%d left)      %s") % [Lang.t(resource_name), left, Lang.t(room)]


func _cycle_door() -> void:
	_stop_tweens()
	_door.position = Vector3(0.0, 0.0, _door_z)
	_reset_stock()
	_set_contents()
	# The unit being taken out still sits on the shelf even when it is the last
	# one, so the grab below always has something to hand over.
	_stock.visible = true

	# A short pop off the frame, then the panel runs along its track while the
	# interior comes up to light.
	_open_tween = create_tween()
	_open_tween.tween_property(_door, "position:z", _door_z + 0.02, 0.07)
	_open_tween.parallel().tween_property(_inner_light, "light_energy", 1.0, 0.30)
	_open_tween.parallel().tween_property(_strip_mat, "emission_energy_multiplier", 3.4, 0.30)
	_open_tween.tween_property(_door, "position:x", -DOOR_SLIDE, open_time) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	# The grab: once the doorway has cleared, the stock lifts off the shelf,
	# turns toward the suit and is drawn out through the opening, then gone.
	_grab_tween = create_tween()
	_grab_tween.tween_interval(0.07 + open_time * 0.7)
	_grab_tween.tween_property(_stock, "position", Vector3(0.0, 0.20, 0.34), GRAB_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_grab_tween.parallel().tween_property(_stock, "rotation", Vector3(0.1, 0.5, 0.15), GRAB_TIME)
	_grab_tween.tween_property(_stock, "scale", Vector3.ONE * 0.02, 0.14) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_grab_tween.tween_callback(_hide_stock)

	_close_tween = create_tween()
	_close_tween.tween_interval(0.07 + open_time + GRAB_TIME + 0.14 + hold_time)
	_close_tween.tween_callback(_close_door)


func _close_door() -> void:
	if not is_inside_tree():
		return
	_stop_tweens()
	_open_tween = create_tween()
	_open_tween.tween_property(_door, "position:x", 0.0, close_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_open_tween.parallel().tween_property(_inner_light, "light_energy", 0.0, close_time)
	_open_tween.parallel().tween_property(_strip_mat, "emission_energy_multiplier", 0.0, close_time)
	_open_tween.tween_property(_door, "position:z", _door_z, 0.10)

	_close_tween = create_tween()
	_close_tween.tween_interval(close_time + 0.12)
	_close_tween.tween_callback(_on_closed)


func _on_closed() -> void:
	_door.position = Vector3(0.0, 0.0, _door_z)
	_reset_stock()
	_set_contents()


## Snap the door shut with no animation: used when a locker is emptied or
## refilled by the day turning over.
func _shut_door() -> void:
	_stop_tweens()
	_door.position = Vector3(0.0, 0.0, _door_z)
	_reset_stock()
	_inner_light.light_energy = 0.0
	_strip_mat.emission_energy_multiplier = 0.0


func _stop_tweens() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	if _close_tween != null and _close_tween.is_valid():
		_close_tween.kill()
	if _grab_tween != null and _grab_tween.is_valid():
		_grab_tween.kill()
	_open_tween = null
	_close_tween = null
	_grab_tween = null


func _set_contents() -> void:
	_stock.visible = left > 0


## Put the stock back on the shelf at full size after a grab.
func _reset_stock() -> void:
	_stock.position = Vector3.ZERO
	_stock.rotation = Vector3.ZERO
	_stock.scale = Vector3.ONE


func _hide_stock() -> void:
	if is_inside_tree():
		_stock.visible = false


func _refresh() -> void:
	if left > 0:
		_label.text = Lang.t("%s  x%d") % [Lang.t(resource_name), left]
		_label.modulate = Color(1.0, 0.75, 0.35)
		_lamp_mat.albedo_color = Color(0.35, 0.22, 0.06)
		_lamp_mat.emission = Color(1.0, 0.62, 0.22)
		_lamp_mat.emission_energy_multiplier = 2.2
		_light.light_energy = 0.07
		_light.light_color = Color(1.0, 0.6, 0.2)
	else:
		_label.text = Lang.t("%s — empty") % Lang.t(resource_name)
		_label.modulate = Color(0.5, 0.5, 0.52)
		_lamp_mat.albedo_color = Color(0.18, 0.06, 0.05)
		_lamp_mat.emission = Color(0.7, 0.09, 0.06)
		_lamp_mat.emission_energy_multiplier = 0.9
		_light.light_energy = 0.0


# ------------------------------------------------------------------- helpers

func _code() -> String:
	var code := ""
	for word in resource_name.to_upper().split(" ", false):
		if not word.is_empty():
			code += word.substr(0, 1)
	if code.is_empty():
		code = "LK"
	return "%s-%02d" % [code, absi(int(round(position.z))) % 100]


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, part_name: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, radius: float, height: float, at: Vector3, mat: Material,
		part_name: String, along_x := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	if along_x:
		mi.rotation_degrees.z = 90.0
	parent.add_child(mi)
	return mi


func _metal(color: Color, metalness: float, grain: float, panel := 2.0,
		seams := 0.3, rivets := 0.0, painted := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HULL_SHADER
	mat.set_shader_parameter("upper_tint", color)
	mat.set_shader_parameter("lower_tint", color)
	mat.set_shader_parameter("lower_fade", 0.0)
	mat.set_shader_parameter("metallic", metalness)
	mat.set_shader_parameter("roughness", grain)
	mat.set_shader_parameter("panel_size", panel)
	mat.set_shader_parameter("seam_width", 0.006)
	mat.set_shader_parameter("seam_strength", seams)
	mat.set_shader_parameter("rivet_spacing", 0.11)
	mat.set_shader_parameter("rivet_size", 0.007)
	mat.set_shader_parameter("rivet_strength", rivets)
	mat.set_shader_parameter("paint", painted)
	mat.set_shader_parameter("grime_strength", grime * 0.8)
	mat.set_shader_parameter("wear_strength", 0.45)
	mat.set_shader_parameter("streak_strength", 0.7)
	return mat


func _emissive(albedo: Color, glow: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.5
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = energy
	return mat
