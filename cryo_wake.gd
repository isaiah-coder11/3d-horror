extends CanvasLayer
## The opening: the salvager wakes inside cryo berth 06 on the hauler Bezaleel.
##
## This replaces the old shift-manual card. There is no rules panel any more:
## the backstory shows over the closed pod lid, a click or SPACE releases the
## hatch, and the rules of the ship are learned by playing, one hint at a time
## (see the tutorial hints in `day_manager.gd`). The deck is held still until
## the hatch is open, so nothing can reach the suit while it is still in the pod.
##
## The language is picked here, on the one screen that shows before the shift.
## Every line goes through `Lang.t()`, so the two languages are the same opening.

const LINES := [
	"You wake up in the cryo pod. Your breath fogs the lid.",
	"The contract was salvage: cut the derelict, load what pays, leave. The crew sleeps in the pods for the run.",
	"The pod timer says the shift has started. No one else has woken up.",
	"The deck lights are on. The manifest says five crew. Someone has set out six plates.",
	"The escape pod in the dock is in pieces: ninety-six parts. The thing in the walls does not want you to leave.",
	"The lid unlocks. Get up. Finish the pod before the hull gives out.",
]

## Seconds from the start of the wake until the first line, and between lines.
const FIRST_LINE_AT := 1.4
const LINE_GAP := 2.7
## Seconds the pod stays black before the lid starts to clear.
const DARK_HOLD := 0.7
## Seconds the black takes to lift off the pod.
const DARK_FADE := 2.4
## Seconds the hatch takes to slide open before the suit can move.
const HATCH_WAIT := 1.0
## Seconds the story takes to clear off the screen when the hatch is released.
const CLEAR_FADE := 0.55

var _root: Control
var _shade: ColorRect
var _frost: TextureRect
var _title: Label
var _sub: Label
var _story: VBoxContainer
var _prompt: Label
var _english: Button
var _spanish: Button

var _clock := 0.0
var _due := FIRST_LINE_AT
var _shown := 0
var _opening := false
var _open_t := 0.0
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build()
	Lang.changed.connect(_retranslate)
	_retranslate()
	_set_hud(false)
	get_tree().paused = true
	call_deferred("_take_mouse")


func _take_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The shift HUD belongs to the deck, not to the pod: it stays dark until the
## suit is out.
func _set_hud(on: bool) -> void:
	var day := get_tree().get_first_node_in_group("day_manager")
	if day == null:
		return
	var hud := day.get_node_or_null("HUD")
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = on


func _pick(code: String) -> void:
	Lang.set_locale(code)


# ------------------------------------------------------------------ the wake

func _process(delta: float) -> void:
	if _done:
		return
	_clock += delta
	if _opening:
		_open_t += delta
		_root.modulate.a = clampf(1.0 - _open_t / CLEAR_FADE, 0.0, 1.0)
		if _open_t >= HATCH_WAIT:
			_finish()
		return
	# The lid clears from black as the suit comes round, and the frost on the
	# visor melts off over the first seconds.
	_shade.color.a = clampf(1.0 - (_clock - DARK_HOLD) / DARK_FADE, 0.0, 1.0)
	_frost.modulate.a = clampf(1.0 - _clock / 9.0, 0.2, 1.0)
	if _shown < LINES.size() and _clock >= _due:
		_show_next()


func _unhandled_input(event: InputEvent) -> void:
	if _done or _opening:
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		go = key == KEY_SPACE or key == KEY_ENTER
	elif event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		go = true
	if not go:
		return
	get_viewport().set_input_as_handled()
	_advance()


## A click or SPACE brings the next line up early; once every line is up, the
## same press releases the hatch.
func _advance() -> void:
	if _shown < LINES.size():
		_show_next()
		return
	_open_pod()


func _show_next() -> void:
	if _shown >= LINES.size():
		return
	var line := _label(Lang.t(String(LINES[_shown])), 16, Color(0.88, 0.93, 1.0))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(820, 0)
	line.modulate.a = 0.0
	_story.add_child(line)
	_shown += 1
	_due = _clock + LINE_GAP
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(line, "modulate:a", 1.0, 0.55)
	if _shown >= LINES.size():
		_prompt.text = Lang.t("CLICK  or  SPACE   —   release the pod hatch")


## The hatch lets go. The deck stays held still for the short slide, so the
## suit never walks through a hatch that is still opening.
func _open_pod() -> void:
	if _opening:
		return
	_opening = true
	_open_t = 0.0
	_prompt.text = ""
	var pod := get_tree().get_first_node_in_group("cryo_pod")
	if pod != null and pod.has_method("open"):
		pod.call("open")


func _finish() -> void:
	_done = true
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
	if Lang.changed.is_connected(_retranslate):
		Lang.changed.disconnect(_retranslate)
	_set_hud(true)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------- build

func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_shade = ColorRect.new()
	_shade.name = "Shade"
	_shade.color = Color(0.004, 0.008, 0.014, 1.0)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_shade)

	# Frost on the inside of the lid: clear in the middle, iced round the edge.
	_frost = TextureRect.new()
	_frost.name = "Frost"
	_frost.texture = _frost_texture()
	_frost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frost.stretch_mode = TextureRect.STRETCH_SCALE
	_frost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frost)

	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 112
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(head)

	_title = _label("", 26, Color(0.92, 0.3, 0.24))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_title)

	_sub = _label("", 13, Color(0.62, 0.78, 0.95))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_sub)

	var bottom := CenterContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -210
	bottom.offset_bottom = -26
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(820, 0)
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(col)

	_story = VBoxContainer.new()
	_story.add_theme_constant_override("separation", 3)
	_story.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_story)

	_prompt = _label("", 15, Color(0.55, 0.86, 1.0))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_prompt)

	var langs := HBoxContainer.new()
	langs.add_theme_constant_override("separation", 10)
	langs.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	langs.offset_left = -266
	langs.offset_right = -18
	langs.offset_top = 16
	langs.offset_bottom = 54
	_root.add_child(langs)

	_english = _button("", 13)
	_english.custom_minimum_size = Vector2(116, 34)
	_english.pressed.connect(_pick.bind(Lang.EN))
	langs.add_child(_english)

	_spanish = _button("", 13)
	_spanish.custom_minimum_size = Vector2(116, 34)
	_spanish.pressed.connect(_pick.bind(Lang.ES))
	langs.add_child(_spanish)


func _frost_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray([
		Color(0.70, 0.86, 1.0, 0.0),
		Color(0.70, 0.86, 1.0, 0.0),
		Color(0.80, 0.90, 1.0, 0.82),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 256
	tex.height = 256
	return tex


# ------------------------------------------------------------------- words

func _retranslate() -> void:
	_title.text = Lang.t("DEAD SHIFT")
	_sub.text = Lang.t("HAULER BEZALEEL   ·   CRYO BERTH 06")
	for i in _story.get_child_count():
		var line := _story.get_child(i) as Label
		if line != null and i < LINES.size():
			line.text = Lang.t(String(LINES[i]))
	if _shown >= LINES.size() and not _opening:
		_prompt.text = Lang.t("CLICK  or  SPACE   —   release the pod hatch")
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
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", size)
	button.focus_mode = Control.FOCUS_ALL
	return button
