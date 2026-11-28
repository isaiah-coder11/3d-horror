extends AudioStreamPlayer3D
## Placeholder ambience emitter. Drop an .ogg at the exported `path`
## (e.g. res://audio/hull_groan.ogg) and it loops automatically.
## If min_gap > 0 it plays intermittently with a random pause instead of looping.

@export_file("*.ogg") var path := ""
@export var db := -8.0
@export var min_gap := 0.0
@export var max_gap := 0.0

var _wait := 0.0


func _ready() -> void:
	volume_db = db
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream_res: Resource = load(path)
	if stream_res is not AudioStream:
		return
	if stream_res is AudioStreamOggVorbis or stream_res is AudioStreamMP3:
		stream_res.loop = min_gap <= 0.0
	stream = stream_res
	if min_gap <= 0.0:
		play()
	else:
		_wait = randf_range(min_gap, max( min_gap, max_gap))


func _process(delta: float) -> void:
	if stream == null or min_gap <= 0.0:
		return
	if playing:
		return
	_wait -= delta
	if _wait <= 0.0:
		play()
		_wait = randf_range(min_gap, max(min_gap, max_gap))
