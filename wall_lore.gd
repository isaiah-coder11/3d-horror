extends Node3D
## Lore painted straight onto the ship's bulkheads: stencilled department signs,
## maintenance reminders, and the crews' own warnings scrawled or chalked over
## them.
##
## Every entry is one label laid flat on a wall face and stood `proud` metres
## clear of the plating. It has to clear the ship's own dressing — the ribs and
## stringers stand 6 cm off the plate and the trim 5 cm — or the letters sink
## inside them and flicker as the suit walks past. The placements below are
## world-space and follow the ship's rooms; they are kept here rather than in the
## scene so the writing can be rewritten in one place. Set `build_lore` off to
## strip it.

@export var build_lore := true

## How far the writing stands off the plate, in metres. Anything under about
## 0.08 leaves the letters caught inside the wall's ribs.
@export var proud := 0.10

## The labels and the lines they carry, so the writing can be repainted when the
## language is switched after the deck has already been built.
var _labels: Array[Label3D] = []
var _lines: Array[String] = []

## How each kind of writing looks: paint colour, letter height in metres, and
## how far the hand-written ones drift off level.
const PAINT := {
	"stencil": {"color": Color(0.52, 0.56, 0.61), "height": 0.140, "tilt": 0.0},
	"scrawl": {"color": Color(0.70, 0.68, 0.59), "height": 0.072, "tilt": 2.4},
	"blood": {"color": Color(0.34, 0.08, 0.07), "height": 0.082, "tilt": 3.6},
}

## `at` is the middle of the text block on the wall's inner face, `yaw` turns
## the label to face into the room (0 = +Z, 90 = +X, 180 = -Z, -90 = -X).
const WRITING := [
	# SPINE — the deck the crew lives on.
	{
		"paint": "stencil", "at": Vector3(-4.0, 2.10, -17.2), "yaw": 90.0,
		"text": "SPINE · DECK C\nSUITS REQUIRED",
	},
	{
		"paint": "scrawl", "at": Vector3(4.0, 1.95, -5.0), "yaw": -90.0,
		"text": "WHO FILLS THE LOCKERS?\nI COUNTED EIGHT AT SHIFT START.",
	},
	{
		"paint": "blood", "at": Vector3(4.0, 2.20, -17.5), "yaw": -90.0,
		"text": "DO NOT OPEN THE VENTS.\nTHEY ARE NOT VENTS.",
	},

	# BIO PLANT — water reclaim, and whatever came up with it.
	{
		"paint": "stencil", "at": Vector3(-18.0, 2.35, -7.0), "yaw": 0.0,
		"text": "BIO PLANT · WATER RECLAIM\nCONTAINMENT RATING: FALLING",
	},
	{
		"paint": "scrawl", "at": Vector3(-28.0, 1.90, 3.0), "yaw": 90.0,
		"text": "IT GREW BACK FASTER\nTHAN WE COULD CUT IT OUT.",
	},

	# ESCAPE DOCK — the only way off, ninety-six parts away.
	{
		"paint": "stencil", "at": Vector3(17.0, 2.40, 8.0), "yaw": 180.0,
		"text": "ESCAPE POD ASSEMBLY\n96 PARTS · 12 A NIGHT",
	},
	{
		"paint": "scrawl", "at": Vector3(14.0, 1.85, -3.2), "yaw": 90.0,
		"text": "TWELVE A NIGHT. DO THE MATHS.\nTWELVE A NIGHT.",
	},
	{
		"paint": "blood", "at": Vector3(32.0, 2.10, -2.0), "yaw": -90.0,
		"text": "WELD TEAM 3 WENT OUT THE HOLE.\nNOBODY CAME BACK IN.",
	},

	# REACTOR — what keeps the lights on, and what it costs.
	{
		"paint": "stencil", "at": Vector3(-10.0, 1.65, 30.0), "yaw": 90.0,
		"text": "REACTOR · DO NOT BLEED THE CORE\nCORE 4100 K",
	},
	{
		"paint": "scrawl", "at": Vector3(10.0, 1.90, 26.0), "yaw": -90.0,
		"text": "IT DRINKS THE HEAT INSTEAD OF US.\nNINE NIGHTS AND COUNTING.",
	},

	# COCKPIT — navigation, where the plot stopped making sense.
	{
		"paint": "stencil", "at": Vector3(-8.0, 2.20, -21.8), "yaw": 90.0,
		"text": "NAVIGATION · PLOT ROOM\nFILE EVERY PLOT BEFORE SHIFT END",
	},
	{
		"paint": "scrawl", "at": Vector3(8.0, 2.00, -22.6), "yaw": -90.0,
		"text": "THE STARS ARE WRONG.\nI PLOTTED THE SAME STAR TWICE.",
	},

	# CREW CABINS — what the crew wrote where nobody else would read it.
	{
		"paint": "scrawl", "at": Vector3(-5.7, 1.92, 4.8), "yaw": 0.0,
		"text": "SHE SETS SIX.\nTHERE ARE FIVE OF US.",
	},
	{
		"paint": "scrawl", "at": Vector3(-5.75, 1.92, 12.8), "yaw": 0.0,
		"text": "IT WEARS MY FACE\nWHEN I SLEEP.",
	},
	{
		"paint": "blood", "at": Vector3(7.85, 1.90, 17.2), "yaw": 180.0,
		"text": "IT KNOCKS WITH MY HAND.",
	},
]


func _ready() -> void:
	if not build_lore:
		return
	# Seeded, so the hand-written entries always lean the same way.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	for i in WRITING.size():
		_lay(WRITING[i], i, rng)
	Lang.changed.connect(_repaint)
	print("wall_lore: %d writings on the bulkheads" % WRITING.size())


func _repaint() -> void:
	for i in _labels.size():
		if is_instance_valid(_labels[i]):
			_labels[i].text = Lang.t(_lines[i])


func _lay(entry: Dictionary, index: int, rng: RandomNumberGenerator) -> void:
	var spec: Dictionary = PAINT[str(entry["paint"])]
	var base := 64.0
	var yaw := float(entry["yaw"])

	var label := Label3D.new()
	label.name = "WallWriting_%02d" % (index + 1)
	label.text = Lang.t(str(entry["text"]))
	label.font_size = int(base)
	# The letters are sized in metres rather than points, so a stencil reads at
	# corridor distance and a scrawl only up close.
	label.pixel_size = float(spec["height"]) / base
	label.modulate = spec["color"]
	label.outline_size = 0
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Out of the plate, along the way the writing faces, so the ribs and
	# stringers never cut into the letters.
	var facing := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	label.position = (entry["at"] as Vector3) + facing * proud
	var tilt := float(spec["tilt"])
	label.rotation_degrees = Vector3(0.0, yaw, rng.randf_range(-tilt, tilt))
	add_child(label)
	_labels.append(label)
	_lines.append(str(entry["text"]))
