extends Node3D
## A bird that should not be on a spaceship.
##
## Now and then a short, clean bird whistle sounds somewhere off in the ship: a
## living sound in a dead hull. It comes from a random spot a few metres around
## the suit, at a random pitch, so it is heard before it is placed. It never
## does anything else.
##
## The same call comes back warped and distorted when the thing jumps out (see
## `monster_director.gd`), so a clean whistle in the dark is never quite
## harmless again. That warped call is the calling: the jumpscare sounds with
## it, with no wait in between.

@export_file("*.wav", "*.ogg") var call_path := "res://audio/bird_whistle.wav"
## Seconds into a shift before the first whistle.
@export var first_delay := 25.0
@export var gap_min := 45.0
@export var gap_max := 110.0
## How near and how far from the suit the whistle can come from, in metres.
@export var near_distance := 3.0
@export var far_distance := 9.0
@export var volume_db := -15.0

var _timer := 0.0


func _ready() -> void:
	_timer = first_delay


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(gap_min, gap_max)
	play_call()


## One whistle from a random spot around the suit.
func play_call() -> void:
	if call_path.is_empty() or not ResourceLoader.exists(call_path):
		return
	var res: Resource = load(call_path)
	if not (res is AudioStream):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var angle := randf() * TAU
	var dist := randf_range(near_distance, far_distance)
	var at := player.global_position + Vector3(cos(angle) * dist, randf_range(0.4, 1.8), sin(angle) * dist)
	var voice := AudioStreamPlayer3D.new()
	voice.name = "BirdWhistle"
	voice.stream = res as AudioStream
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.max_distance = 28.0
	voice.unit_size = 3.0
	add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()
