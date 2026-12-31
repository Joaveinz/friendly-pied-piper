extends AudioStreamPlayer

## Long bows have no downbeat. Only the player's notes set the pulse.
const BOWS = [
	preload("res://assets/music/hameln/ground.ogg"),
	preload("res://assets/music/hameln/hearth.ogg"),
	preload("res://assets/music/hameln/far_bank.ogg"),
]
const COURSES = {
	50: preload("res://assets/music/hameln/course_50.wav"),
	57: preload("res://assets/music/hameln/course_57.wav"),
	62: preload("res://assets/music/hameln/course_62.wav"),
}
const DRUM = preload("res://assets/music/hameln/frame.wav")

# One row per bar of the jig. Leave the end of each phrase open for the river.
const LUTE = [
	[50, 0, 57, 62, 0, 0],
	[53, 0, 0, 57, 0, 0],
	[48, 0, 55, 60, 0, 55],
	[50, 0, 0, 57, 0, 0],
	[50, 0, 57, 62, 0, 57],
	[53, 0, 0, 55, 0, 0],
	[48, 0, 55, 53, 0, 57],
	[50, 0, 0, 0, 0, 0],
	[50, 0, 57, 60, 0, 0],
	[55, 0, 0, 62, 0, 0],
	[48, 0, 55, 60, 0, 55],
	[50, 0, 0, 57, 0, 0],
	[50, 0, 57, 62, 0, 0],
	[53, 0, 57, 55, 0, 59],
	[48, 0, 55, 57, 0, 0],
	[50, 0, 0, 0, 0, 0],
]

var bows := AudioStreamSynchronized.new()
var rhythm := AudioStreamPlayer.new()
var offsets: Array[int] = []
var lute_gain := 1.0
var drum_gain := 1.0
@onready var tune = $"../Player/PipeTune"


func _init():
	bows.stream_count = BOWS.size()
	for i in BOWS.size():
		bows.set_sync_stream(i, BOWS[i])
	stream = bows
	set_day(0)


func _ready():
	rhythm.stream = AudioStreamPolyphonic.new()
	add_child(rhythm)
	var eighth := 0
	for note in tune.TUNE:
		offsets.append(eighth)
		eighth += note[1]
	tune.note_started.connect(accompany)


func set_day(day: float):
	bows.set_sync_stream_volume(0, linear_to_db(1.0 - smoothstep(7, 18, day)))
	bows.set_sync_stream_volume(1, linear_to_db(1.0 - smoothstep(5, 13, day)))
	bows.set_sync_stream_volume(2, linear_to_db(smoothstep(4, 14, day)))
	drum_gain = 1.0 - smoothstep(5, 10, day)
	lute_gain = 1.0 - smoothstep(6, 14, day)


func accompany(_midi: int):
	if not playing or lute_gain <= 0:
		return
	var eighth := offsets[tune.index]
	var beat := eighth % 6
	var pitch: int = LUTE[eighth / 6][beat]
	if pitch == 0:
		return
	if not rhythm.playing:
		rhythm.play()
	var voices := rhythm.get_stream_playback() as AudioStreamPlaybackPolyphonic
	var root := 50 if pitch < 54 else (57 if pitch < 60 else 62)
	var accent := 0.0 if beat == 0 else (-3.0 if beat == 3 else -7.0)
	voices.play_stream(COURSES[root], 0, linear_to_db(lute_gain) - 7 + accent, pow(2, (pitch - root) / 12.0))
	if beat % 3 == 0 and drum_gain > 0:
		voices.play_stream(DRUM, 0, linear_to_db(drum_gain) - 10 + accent, 1.0 if beat == 0 else 1.32)


func silence():
	stop()
	rhythm.stop()
