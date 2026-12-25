extends ColorRect
## The suit visor's own response, laid over the old-screen finish.
##
## While nothing is on the deck, the visor breathes slowly and stays clear. When
## the director says the thing is out (`red_alert` on the director), the breath
## quickens, the mist thickens and the colour fringe at the rim widens, so the
## suit knows before the mind does. It eases back once the deck is quiet again.
## Nothing here reads or changes the HUD.

@export var calm_breath_rate := 0.185
@export var fear_breath_rate := 0.30
@export var calm_mist := 0.11
@export var fear_mist := 0.19
@export var calm_aberration := 0.0015
@export var fear_aberration := 0.0026
## How fast the visor moves between calm and fear, per second.
@export var ease_speed := 0.9

var _fear := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = material as ShaderMaterial
	_apply()


func _process(delta: float) -> void:
	var director := get_tree().get_first_node_in_group("director")
	var target := 0.0
	if director != null and director.has_method("red_alert") and bool(director.call("red_alert")):
		target = 1.0
	_fear = move_toward(_fear, target, delta * ease_speed)
	_apply()


func _apply() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("breath_rate", lerpf(calm_breath_rate, fear_breath_rate, _fear))
	_mat.set_shader_parameter("breath_mist", lerpf(calm_mist, fear_mist, _fear))
	_mat.set_shader_parameter("aberration", lerpf(calm_aberration, fear_aberration, _fear))
