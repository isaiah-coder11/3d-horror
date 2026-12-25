extends AudioStreamPlayer3D
## Placeholder ambience emitter. Drop an .ogg or .wav at the exported `path`
## (e.g. res://audio/ambience_spine.wav) and it loops automatically.
## If min_gap > 0 it plays intermittently with a random pause instead of looping.
## Every repeat gets its own pitch, level and placement, so the same sample is
## never heard exactly the same way twice.

@export_file("*.ogg", "*.wav") var path := ""
@export var db := -8.0
@export var min_gap := 0.0
@export var max_gap := 0.0
## Pitch the sample plays at. Below 1.0 slows it down and deepens it, so one
## sample can sound different in a small room than in a hall.
@export var pitch := 1.0

@export_group("Variation")
## Fraction of pitch to drift either way: 0.04 is +/- 4%.
@export var vary_pitch := 0.04
## Decibels of level to drift either way.
@export var vary_db := 1.2
## Metres the emitter may move off its spot, so the direction changes a little.
@export var vary_position := 0.35

var _wait := 0.0
var _home := Vector3.ZERO


func _ready() -> void:
	_home = position
	volume_db = db
	pitch_scale = pitch
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream_res: Resource = load(path)
	if stream_res is not AudioStream:
		return
	if stream_res is AudioStreamOggVorbis or stream_res is AudioStreamMP3:
		stream_res.loop = min_gap <= 0.0
	elif stream_res is AudioStreamWAV:
		_set_wav_loop(stream_res as AudioStreamWAV, min_gap <= 0.0)
	stream = stream_res
	if min_gap <= 0.0:
		_start()
	else:
		_wait = randf_range(min_gap, max(min_gap, max_gap))


func _set_wav_loop(wav: AudioStreamWAV, should_loop: bool) -> void:
	if not should_loop:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	# Length in samples, not bytes: the importer may store the data compressed.
	wav.loop_end = int(wav.get_length() * wav.mix_rate)


## Plays the sample with this repeat's own pitch, level and placement.
func _start() -> void:
	pitch_scale = pitch * randf_range(1.0 - vary_pitch, 1.0 + vary_pitch)
	volume_db = db + randf_range(-vary_db, vary_db)
	# Emitters that sit at the listener (the suit sounds) stay put, otherwise
	# they would drift off the head and pan oddly.
	if vary_position > 0.0 and _home.length_squared() > 0.0001:
		position = _home + Vector3(
			randf_range(-vary_position, vary_position),
			randf_range(-vary_position * 0.4, vary_position * 0.4),
			randf_range(-vary_position, vary_position))
	play()


func _process(delta: float) -> void:
	if stream == null or min_gap <= 0.0:
		return
	if playing:
		return
	_wait -= delta
	if _wait <= 0.0:
		_start()
		_wait = randf_range(min_gap, max(min_gap, max_gap))
