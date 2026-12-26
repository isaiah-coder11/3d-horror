extends CanvasLayer
## The shift manual: the card the suit reads before the first shift starts.
##
## It holds the controls, the noise scale the thing in the walls listens to, and
## the hull rule, and it is where the language is chosen. The deck is held still
## while it is open, so nothing can reach the suit before the shift begins.
##
## Every line goes through `Lang.t()`, and the card is rebuilt when the language
## changes, so the two languages are the same card.

const WIDTH := 880

var _panel: PanelContainer
var _game_title: Label
var _title: Label
var _controls: Label
var _noise_head: Label
var _noise_note: Label
var _hull_head: Label
var _hull_note: Label
var _pod_head: Label
var _pod_note: Label
var _fault_head: Label
var _fault_note: Label
var _lamp_head: Label
var _lamp_note: Label
var _noise_rows: Array[Label] = []
var _start: Button
var _english: Button
var _spanish: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build()
	Lang.changed.connect(_retranslate)
	_retranslate()
	get_tree().paused = true
	call_deferred("_take_mouse")


func _take_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start.grab_focus()


func _start_shift() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pick(code: String) -> void:
	Lang.set_locale(code)


# ------------------------------------------------------------------- build

func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.015, 0.02, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(centre)

	_panel = PanelContainer.new()
	_panel.name = "ManualPanel"
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.06, 0.97)
	style.border_color = Color(0.34, 0.42, 0.52, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", style)
	centre.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	_panel.add_child(col)

	_game_title = _label("", 26, Color(0.92, 0.3, 0.24))
	_game_title.add_theme_constant_override("outline_size", 0)
	col.add_child(_game_title)

	_title = _label("", 20, Color(0.93, 0.96, 1.0))
	col.add_child(_title)

	_controls = _label("", 13, Color(0.72, 0.82, 0.94))
	_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_controls)

	col.add_child(_rule())

	_noise_head = _label("", 15, Color(0.93, 0.71, 0.36))
	col.add_child(_noise_head)

	_noise_note = _label("", 13, Color(0.82, 0.88, 0.95))
	_noise_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_noise_note)

	# The four steps of the noise scale, in the order the HUD shows them.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 2)
	col.add_child(grid)
	for i in 4:
		var word := _label("", 14, Color(0.62, 0.86, 1.0))
		word.custom_minimum_size = Vector2(150, 0)
		grid.add_child(word)
		var what := _label("", 13, Color(0.86, 0.9, 0.95))
		grid.add_child(what)
		_noise_rows.append(word)
		_noise_rows.append(what)

	col.add_child(_rule())

	_hull_head = _label("", 15, Color(0.93, 0.71, 0.36))
	col.add_child(_hull_head)

	_hull_note = _label("", 13, Color(0.82, 0.88, 0.95))
	_hull_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hull_note)

	col.add_child(_rule())

	_pod_head = _label("", 15, Color(0.93, 0.71, 0.36))
	col.add_child(_pod_head)

	_pod_note = _label("", 13, Color(0.82, 0.88, 0.95))
	_pod_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_pod_note)

	col.add_child(_rule())

	_fault_head = _label("", 15, Color(0.93, 0.71, 0.36))
	col.add_child(_fault_head)

	_fault_note = _label("", 13, Color(0.82, 0.88, 0.95))
	_fault_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_fault_note)

	col.add_child(_rule())

	_lamp_head = _label("", 15, Color(0.93, 0.71, 0.36))
	col.add_child(_lamp_head)

	_lamp_note = _label("", 13, Color(0.82, 0.88, 0.95))
	_lamp_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_lamp_note)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)

	_start = _button("", 16)
	_start.custom_minimum_size = Vector2(230, 32)
	_start.pressed.connect(_start_shift)
	buttons.add_child(_start)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)

	_english = _button("", 13)
	_english.custom_minimum_size = Vector2(120, 36)
	_english.pressed.connect(_pick.bind(Lang.EN))
	buttons.add_child(_english)

	_spanish = _button("", 13)
	_spanish.custom_minimum_size = Vector2(120, 36)
	_spanish.pressed.connect(_pick.bind(Lang.ES))
	buttons.add_child(_spanish)


func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.3, 0.36, 0.44, 0.9)
	line.custom_minimum_size = Vector2(0, 1)
	return line


# ------------------------------------------------------------------- words

func _retranslate() -> void:
	_game_title.text = Lang.t("DEAD SHIFT")
	_title.text = Lang.t("SHIFT MANUAL")
	_controls.text = Lang.t("MOVE   W A S D  walk   ·   mouse  look around   ·   SHIFT  run (loud)   ·   ESC  free the cursor\nUSE   F  suit lamp   ·   B  fit a Battery Pack   ·   E  use a locker, a job, the pod, a breach or a fault")
	_noise_head.text = Lang.t("NOISE")
	_noise_note.text = Lang.t("The thing in the walls hears your boots, not your eyes. Walking is quiet. Running brings it sooner. The line under the clock shows how loud you are now.")
	var words := ["QUIET", "FOOTSTEPS", "HEAVY", "RUNNING"]
	var what := ["standing still", "walking", "starting to run", "sprinting"]
	for i in 4:
		_noise_rows[i * 2].text = Lang.t(words[i])
		_noise_rows[i * 2 + 1].text = Lang.t(what[i])
	_hull_head.text = Lang.t("HULL")
	_hull_note.text = Lang.t("Hull integrity starts at 100 and only goes down. Leave any job undone and the hull loses 10 at nightfall. At 0 the run is over. At 80 and above the thing stays in the walls and only shows itself. Below 80 it shows itself in the halls, then chases, then hunts. If it grabs you, mash E to break free: each break costs 1 material, and with nothing to give the run is over.")
	_pod_head.text = Lang.t("POD")
	_pod_note.text = Lang.t("Each finished job makes 3 pod parts, and all 4 jobs in a shift make 1 Pod Pack. Load them at the ESCAPE POD in the dock with E. When the pod is full the thing comes for it: climb in and it is already inside, so stay out and hide behind the pod. Anywhere else, it takes you.")
	_fault_head.text = Lang.t("FAULTS")
	_fault_note.text = Lang.t("Now and then a fault opens somewhere on the deck. Walk to its flashing panel and press E on it until it is fixed: the fix pays 2 pod parts. Leave it too long and the hull pays.")
	_lamp_head.text = Lang.t("LAMP AND STOCK")
	_lamp_note.text = Lang.t("The suit lamp burns its cell down and does not recharge on its own: press B to fit a Battery Pack and fill it. A Battery Pack also seals a hull breach, and the lockers hold less spare stock every shift. With a flat cell the bulb keeps a faint, hard flicker, not enough to light a room.")
	_start.text = Lang.t("START SHIFT")
	_english.text = Lang.t("ENGLISH")
	_spanish.text = Lang.t("ESPAÑOL")
	_english.disabled = not Lang.is_spanish()
	_spanish.disabled = Lang.is_spanish()


# ----------------------------------------------------------------- helpers

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", size)
	button.focus_mode = Control.FOCUS_ALL
	return button
