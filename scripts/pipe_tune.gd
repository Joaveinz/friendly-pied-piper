extends Node

## Plays a looping dorian jig on an instrument with play_note(midi) and stop_note().
## Each bar is six eighth notes long. A note is [midi, eighths], where 0 is a rest.

signal note_started(midi: int)

const EIGHTH = 0.235
const TONGUE = 0.05
const TUNE = [
	[62, 2], [65, 1], [69, 2], [71, 1],
	[69, 2], [67, 1], [69, 2], [0, 1],
	[72, 2], [71, 1], [69, 2], [67, 1],
	[65, 2], [67, 1], [64, 2], [0, 1],
	[62, 2], [65, 1], [69, 2], [71, 1],
	[72, 2], [69, 1], [74, 3],
	[72, 1], [69, 1], [67, 1], [65, 1], [67, 1], [64, 1],
	[62, 4], [0, 2],
	[74, 2], [74, 1], [72, 1], [71, 1], [69, 1],
	[71, 2], [67, 1], [69, 2], [0, 1],
	[72, 2], [71, 1], [69, 1], [67, 1], [65, 1],
	[67, 2], [65, 1], [64, 2], [0, 1],
	[65, 2], [67, 1], [69, 2], [71, 1],
	[72, 1], [71, 1], [69, 1], [74, 2], [69, 1],
	[72, 1], [69, 1], [67, 1], [65, 1], [64, 1], [60, 1],
	[62, 4], [0, 2],
]

var is_playing := false
var instrument: Node
var index := 0
var beat := 0
var time_left := 0.0
var sounding := false


func start(resuming := false) -> void:
	if is_playing:
		return
	is_playing = true
	if not resuming:
		index = -1
		beat = 0
	time_left = 0.0
	advance()


func stop() -> void:
	if not is_playing:
		return
	is_playing = false
	release()


func _process(delta: float) -> void:
	if not is_playing:
		return
	time_left -= delta
	if time_left <= 0.0:
		advance()
	elif sounding and beat % 3 == 0 and time_left <= TONGUE:
		release()


# Notes inside a beat are slurred. The last note of each beat is cut short.
func advance() -> void:
	index = (index + 1) % TUNE.size()
	var note: Array = TUNE[index]
	beat = (beat + note[1]) % 6
	time_left = maxf(time_left + note[1] * EIGHTH, EIGHTH * 0.5)
	if note[0]:
		sounding = true
		instrument.play_note(note[0])
		note_started.emit(note[0])
	else:
		release()


func release() -> void:
	if sounding:
		sounding = false
		instrument.stop_note()
