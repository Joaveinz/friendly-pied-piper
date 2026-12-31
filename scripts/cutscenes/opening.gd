extends Control

signal cue_started(id: StringName, start: float, end: float)
signal completed(skipped: bool)

const CUT := 9.0
const DURATION := 90.0
const FRAME := Vector2(1152, 648)

# Seconds on the mixed soundtrack. Break long readings at the recorded pauses.
const CUES := [
	[0.0, CUT, &"sparrows"],
	[0.55, 6.4, &"evening_bell"],
	[1.35, 4.45, &"baker", "The baker swore my bell made his bread rise."],
	[4.65, 8.0, &"forty_years", "In forty years, I missed just one morning."],
	[CUT, 11.8, &"sacking"],
	[9.51, 12.6, &"winter_rye", "That autumn, rats got into our winter rye."],
	[10.4, 11.15, &"little_feet"],
	[11.5, 12.35, &"grain_on_wood"],
	[12.85, 16.1, &"michaelmas", "By Michaelmas, half the sacks were empty."],
	[14.3, 14.85, &"little_feet"],
	[17.43, 20.7, &"grain", "We swept up every grain we could find."],
	[22.58, 28.25, &"guilders", "The mayor promised a thousand guilders\nto whoever could rid Hameln of rats."],
	[29.3, 34.55, &"stranger", "One evening, from my loft, I saw a stranger\ncoming down the valley road."],
	[35.24, 40.9, &"cart", "Before he’d said so much as good evening,\nhe’d helped the baker push his cart uphill."],
	[42.12, 45.9, &"gold", "Nah, mate. Keep your gold and buy flour with it."],
	[46.31, 51.62, &"weser", "At dawn I’ll play my pipe and lead\nyour rats down to the Weser."],
	[53.37, 55.73, &"quiet", "All I ask is a quiet morning."],
	[55.8, 61.15, &"listener", "Even the little fellow under the baker’s floorboards\nmust be able to hear my pipe."],
	[63.33, 65.9, &"bell_ringer", "And you, bell-ringer …"],
	[66.0, 69.85, &"promise", "not a sound until the last rat is gone."],
	[70.6, 72.95, &"smith", "I gave him my word."],
	[74.35, 76.5, &"chock", "So did the baker."],
	[77.58, 81.08, &"shutters", "By sunrise, he had the square to himself."],
	[82.87, 87.4, &"boots", "Even up in my loft, I could hear his boots on the cobbles."],
]

var elapsed := 0.0
var next_cue := 0
var caption_end := 0.0

@onready var tower := $Frame/Tower
@onready var store := $Frame/GrainStore
@onready var latency := AudioServer.get_output_latency()


func _ready():
	resized.connect(_fit)
	_fit()
	play()


func _fit():
	var fit := minf(size.x / FRAME.x, size.y / FRAME.y)
	$Frame.scale = Vector2.ONE * fit
	$Frame.position = (size - FRAME * fit) * 0.5


func play():
	elapsed = 0.0
	next_cue = 0
	caption_end = 0.0
	$Frame/Replay.hide()
	$Mix.play()
	modulate.a = 1.0
	show()
	set_process(true)
	_update_frame()


func _unhandled_input(event: InputEvent):
	if is_processing() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish(true)
	elif $Frame/Replay.visible and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		play()


func _finish(skipped: bool):
	set_process(false)
	if skipped or get_tree().current_scene == self:
		$Mix.stop()
	$Frame/Skip.hide()
	$Frame/Caption.text = ""
	$Frame/Date.hide()
	if get_tree().current_scene == self:
		$Frame/Replay.show()
	else:
		hide()
	completed.emit(skipped)


func _process(delta: float):
	# Use the audio clock so low frame rates cannot leave the picture behind the voices.
	var seconds := elapsed + delta
	if $Mix.playing:
		seconds = $Mix.get_playback_position() + AudioServer.get_time_since_last_mix() - latency
	_advance_to(seconds)


func _advance_to(seconds: float):
	elapsed = clampf(seconds, elapsed, DURATION)
	_update_frame()
	if elapsed >= DURATION:
		_finish(false)


func _update_frame():
	while next_cue < CUES.size() and CUES[next_cue][0] <= elapsed:
		var cue: Array = CUES[next_cue]
		next_cue += 1
		if cue.size() == 4:
			$Frame/Caption.text = cue[3]
			caption_end = cue[1]
		cue_started.emit(cue[2], cue[0], cue[1])
	if elapsed >= caption_end:
		$Frame/Caption.text = ""
	var promise := elapsed >= 63.0 and elapsed < 70.0
	tower.visible = elapsed < CUT or promise
	store.visible = elapsed >= CUT and elapsed < 17.0
	$Frame/Panels.visible = not tower.visible and not store.visible
	$Frame/Skip.visible = elapsed < 4.0
	$Frame/Skip.modulate.a = clampf(4.0 - elapsed, 0.0, 0.8)
	if get_tree().current_scene != self:
		modulate.a = 1.0 - smoothstep(88.0, DURATION, elapsed)
	$Frame/Date.visible = elapsed < CUT - 1.0
	$Frame/Date.modulate.a = clampf(CUT - 1.0 - elapsed, 0.0, 1.0)
	if promise:
		# Revisit the same bell at rest. The rope stays slack.
		_tower(CUT)
		$Frame/Tower/Loft/Yoke.rotation = -0.16
		$Frame/Tower/Loft/Yoke/Clapper.rotation = 0.16
		$Frame/Tower/Loft/Rope.rotation = 0.0
		$Frame/Tower/Loft.position.x = 702 - 90 * smoothstep(63, 70, elapsed)
		$Frame/Tower/Loft.scale = Vector2.ONE * 1.68
	elif tower.visible:
		_tower(elapsed)
	elif store.visible:
		_grain_store(elapsed - CUT)
	else:
		$Frame/Panels.pose(elapsed)


func _tower(t: float):
	var drift := smoothstep(0.0, CUT, t)
	var loft := $Frame/Tower/Loft
	$Frame/Tower/Roofs.position.x = 576.0 - drift * 20.0
	$Frame/Tower/Roofs.scale = Vector2.ONE * (1.0 + 0.06 * drift)
	loft.position = FRAME * 0.5 - Vector2(84, 8) * drift
	loft.scale = Vector2.ONE * (1.0 + 0.24 * drift)

	# The clapper lags the bronze and the swing dies away after one pull.
	var swing := TAU * (t - 0.55) / 2.9
	$Frame/Tower/Loft/Yoke.rotation = -0.16 + 0.46 * sin(swing) * exp(-0.36 * t)
	$Frame/Tower/Loft/Yoke/Clapper.rotation = 0.16 - 0.67 * cos(swing) * exp(-0.64 * t)
	$Frame/Tower/Loft/Rope.rotation = 0.038 * sin(swing - 0.5) * exp(-0.48 * t)


func _grain_store(t: float):
	# Track the stitching down to the spill, then leave time to watch the family.
	var close := 1.0 - smoothstep(0.0, 3.3, t)
	var focus := FRAME * 0.5 - Vector2(210, 140) * close
	store.scale = Vector2.ONE * (1.04 + 0.86 * close)
	store.position = FRAME * 0.5 - focus * store.scale
	$Frame/GrainStore/Room.position.x = 576.0 - 65.0 * close

	var far_run := smoothstep(1.4, 2.15, t)
	var near_run := smoothstep(5.3, 5.85, t)
	var far := $Frame/GrainStore/FarRat
	var near := $Frame/GrainStore/NearRat
	far.position.x = 1024.0 - 157.0 * far_run
	near.position.x = 87.0 + 95.0 * near_run
	far.pose(t, sin(PI * far_run))
	near.pose(t + 0.6, sin(PI * near_run))
	$Frame/GrainStore/EatingRat.pose(t + 1.3, 0.0, smoothstep(3.7, 4.45, t))

	var spill := $Frame/GrainStore/Spill
	var fall := clampf((t - 2.05) / 0.45, 0.0, 1.0)
	var bounce := clampf((t - 2.5) / 0.35, 0.0, 1.0)
	spill.visible = t >= 2.05 and t <= 3.7
	spill.position.x = 428 + 54 * fall + 22 * bounce
	spill.position.y = 321 + 142 * fall * fall - 88 * bounce * (1.0 - bounce)
	spill.rotation = 5.0 * fall + 2.0 * bounce
