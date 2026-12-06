extends Node3D
## The ship is not standing still in space.
##
## She is swinging around the hole she orbits, and the whole vessel swings with
## her: decks, walls, props, the suit inside. Everything that lives in the ship
## is a child of this node, so one turn here carries all of it at once and the
## rooms look exactly the same from the inside — a turn nobody can feel.
##
## The sky does not come along. The worlds, the stars and the hole each write
## their own place in space every frame, so they stay where they are and slide
## past her windows. That sliding is the only sign the ship is turning.
##
## The turn is deliberately tiny: a fraction of a degree a minute. Raise
## `degrees_per_second` to watch it, keep it near zero to let the windows show
## it instead.

## Degrees of turn each second. The default takes two hours for a full circle:
## three degrees a minute, slow enough that nothing inside can notice it.
@export var degrees_per_second := 0.05


func _process(delta: float) -> void:
	if is_zero_approx(degrees_per_second):
		return
	rotation.y = fposmod(rotation.y + deg_to_rad(degrees_per_second) * delta, TAU)
