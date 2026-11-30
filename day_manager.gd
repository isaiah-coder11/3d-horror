extends Node
## Daily task loop. Every room has one job per day; when night falls, hull
## integrity drops by 10 for each night where any job was left undone.
##
## Controls: stand next to a task marker and press E.

@export var starting_integrity := 100
@export var night_penalty := 10
@export var day_length := 300.0

var integrity := 100
var day := 1
var time_left := 0.0

var _tasks: Array[Node] = []
var _spots: Array[Node] = []
var _bar: ProgressBar
var _fill: StyleBoxFlat
var _status: Label
var _prompt: Label
var _banner: Label
var _banner_timer := 0.0
var _nearest: Node = null
var _ending := false


func _ready() -> void:
	integrity = starting_integrity
	time_left = day_length
	_build_hud()
	await get_tree().process_frame
	_tasks = get_tree().get_nodes_in_group("task")
	_spots = get_tree().get_nodes_in_group("interactable")
	_refresh()


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner.text = ""

	if _ending:
		return

	time_left = maxf(0.0, time_left - delta)
	_update_nearest()
	_refresh()

	var all_done := _tasks.size() > 0 and _completed() == _tasks.size()
	if time_left <= 0.0 or (all_done and time_left < day_length - 5.0):
		_end_day()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_E and _nearest != null:
		_nearest.interact()
		_nearest = null
		_prompt.text = ""
		_refresh()


func _update_nearest() -> void:
	_nearest = null
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		_prompt.text = ""
		return

	# Tasks, the pod site and every wall locker answer to the same E press.
	var best := 1e9
	for spot in _spots:
		if spot.has_method("can_interact") and not spot.can_interact():
			continue
		var d: float = spot.global_position.distance_to(player.global_position)
		if d < float(spot.interact_radius) and d < best:
			best = d
			_nearest = spot

	if _nearest:
		_prompt.text = str(_nearest.display_prompt())
	else:
		_prompt.text = ""


func _refresh() -> void:
	_bar.value = integrity
	_fill.bg_color = _integrity_color()
	_status.text = "DAY %d     %s     TASKS %d/%d     PARTS %d" % [day, _clock(), _completed(), _tasks.size(), _carried()]
	if integrity <= 0:
		_status.text += "     CRITICAL"


func _integrity_color() -> Color:
	if integrity >= 70.0:
		return Color(0.3, 0.78, 0.42)
	if integrity >= 40.0:
		return Color(0.85, 0.62, 0.16)
	return Color(0.82, 0.19, 0.14)


func _clock() -> String:
	var t := int(ceil(time_left))
	return "%02d:%02d" % [t / 60, t % 60]


func _carried() -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0
	return int(player.get("parts"))


func _completed() -> int:
	var n := 0
	for task in _tasks:
		if task.is_done():
			n += 1
	return n


func _end_day() -> void:
	_ending = true
	var done := _completed()
	var total := _tasks.size()
	var lost := 0

	if done < total:
		lost = night_penalty
		integrity = maxi(0, integrity - lost)
	_refresh()

	if lost > 0:
		_show_banner("NIGHT %d  —  %d/%d tasks done.  Hull integrity -%d  (now %d)"
			% [day, done, total, lost, integrity], Color(1, 0.5, 0.4))
	else:
		_show_banner("NIGHT %d  —  all %d tasks done.  Hull integrity holds at %d"
			% [day, total, integrity], Color(0.6, 1, 0.7))

	await get_tree().create_timer(3.5).timeout
	for task in _tasks:
		task.reset_task()
	day += 1
	time_left = day_length
	_ending = false
	_refresh()


func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_timer = 3.4


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 96
	root.add_child(top)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(460, 0)
	col.add_theme_constant_override("separation", 3)
	top.add_child(col)

	var title := _make_label("HULL INTEGRITY", 13, Color(0.7, 0.79, 0.9))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(460, 18)
	_bar.max_value = starting_integrity
	_bar.value = integrity
	_bar.show_percentage = false

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.07, 0.09, 0.92)
	background.border_color = Color(0.32, 0.37, 0.45)
	background.set_border_width_all(1)
	background.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", background)

	_fill = StyleBoxFlat.new()
	_fill.bg_color = _integrity_color()
	_fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("fill", _fill)
	col.add_child(_bar)

	_status = _make_label("", 15, Color(0.88, 0.92, 1.0))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)

	var bottom := CenterContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -130
	root.add_child(bottom)

	var bcol := VBoxContainer.new()
	bcol.custom_minimum_size = Vector2(760, 0)
	bcol.add_theme_constant_override("separation", 6)
	bottom.add_child(bcol)

	_banner = _make_label("", 17, Color(1, 0.9, 0.6))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(_banner)

	_prompt = _make_label("", 16, Color(1, 0.97, 0.86))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(_prompt)


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
