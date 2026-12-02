extends Node3D
## Emergency strobe. The lamp flashes in place on a beat — it does not sweep,
## because a moving light source makes the whole room look like it is shaking.

@export var pulse_rate := 0.9       # flashes per second
@export var peak_energy := 2.6
@export var phase := 0.0            # seconds of offset, so a chain does not flash in lockstep
@export var base_glow := 0.0        # dim red that never goes out
## When the monster director is in the scene the strobe only runs while the
## thing is actually out: red means "it is here", never "alarm".
@export var presence_gated := true

var _light: OmniLight3D
var _t := 0.0
var _director: Node


func _ready() -> void:
	add_to_group("strobe")
	_t = phase
	for child in get_children():
		if child is OmniLight3D:
			_light = child
			break
	if presence_gated:
		_director = get_tree().get_first_node_in_group("director")


func _process(delta: float) -> void:
	_t += delta

	if _light == null:
		return

	if _director != null and not bool(_director.call("red_alert")):
		_light.light_energy = 0.0
		return

	# Sharp on/off beat rather than a smooth fade.
	var beat := fmod(_t * pulse_rate, 1.0)
	var energy := base_glow
	if beat < 0.18:
		energy = peak_energy
	elif beat < 0.3:
		energy = maxf(base_glow, peak_energy * 0.35)
	_light.light_energy = energy
