extends Node3D

## Play MIDI notes with a synthesized, looping reed tone. No input bindings here.
@onready var voice: AudioStreamPlayer3D = $Voice
var envelope: Tween
var fatigue := 0.0


func _ready() -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 48000
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = 24000
	var samples := PackedByteArray()
	samples.resize(wave.loop_end * 2)
	for i in wave.loop_end:
		var t := TAU * i / wave.mix_rate
		var p := 440.0 * t + 0.115 * sin(6.0 * t)
		var tone := sin(p) + 0.39 * sin(2*p) + 0.31 * sin(3*p) + 0.13 * sin(4*p) + 0.08 * sin(5*p)
		samples.encode_s16(i * 2, roundi(13200.0 * tone * (1.0 + 0.026 * sin(6*t))))
	wave.data = samples
	voice.stream = wave


func play_note(midi: int) -> void:
	if envelope:
		envelope.kill()
	envelope = create_tween()
	var pitch := pow(2.0, (midi - 69) / 12.0)
	if not voice.playing:
		voice.volume_db = -52.0
		voice.pitch_scale = pitch * 0.985
		voice.play()
	envelope.tween_property(voice, "pitch_scale", pitch, 0.035)
	envelope.parallel().tween_property(voice, "volume_db", -8.0, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if fatigue > 0.0:
		for bend in [-0.012, 0.006, -0.009, 0.003]:
			envelope.tween_property(voice, "pitch_scale", pitch * (1.0 + bend * fatigue), 0.095).set_trans(Tween.TRANS_SINE)


func stop_note() -> void:
	if envelope:
		envelope.kill()
	envelope = create_tween()
	envelope.tween_property(voice, "volume_db", -56.0, 0.11)
	envelope.tween_callback(voice.stop)
