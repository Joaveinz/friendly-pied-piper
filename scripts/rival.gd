extends Node

const BANK := Vector3(31.5, 0.1, -5)
const WARNING := 1.4

@onready var atmosphere := $"../Atmosphere"
@onready var player := $"../Player"
@onready var breath := AudioStreamPlayer3D.new()

var sustained := 0.0
var warning := 0.0
var targets: Array[TownRat] = []


func _ready():
	breath.stream = make_breath()
	breath.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(breath)


func _physics_process(delta: float):
	if atmosphere.score < 13 or atmosphere.score >= 19 or player.controls_locked:
		if warning > 0 or not targets.is_empty():
			breath.stop()
			warning = 0.0
			clear_targets()
		sustained = 0.0
		return
	if warning > 0 or not targets.is_empty():
		update_targets(delta)
		return
	if not atmosphere.can_reply():
		return
	if not player.is_playing:
		if not player.is_leading:
			sustained = 0.0
		return
	sustained += delta
	if sustained < 4.5 - 0.4 * (atmosphere.score - 13):
		return

	# The back of the line needs to round the corner too.
	var rats := get_tree().get_nodes_in_group("rats")
	rats.reverse()
	for rat: TownRat in rats:
		if not rat.is_following() or rat.personality == TownRat.Personality.STUBBORN:
			continue
		if rat.recovery_time > 0 or rat.state == TownRat.State.PASSAGE or not exposed(rat):
			continue
		targets.append(rat)
		rat.rival_call = atmosphere.figure.global_position
		if atmosphere.score == 13:
			break
	if not targets.is_empty():
		breath.global_position = atmosphere.figure.global_position + Vector3.UP * 1.5
		breath.play()
		warning = WARNING
		sustained = 0.0


func exposed(rat: TownRat) -> bool:
	# Once a rat has reached the water's edge, let it finish the crossing.
	return rat.has_sound_path(atmosphere.figure.global_position) and not rat.is_near_river(rat.global_position)


func update_targets(delta: float):
	if warning <= 0 and not atmosphere.tune.is_playing:
		clear_targets()
		return
	for i in range(targets.size() - 1, -1, -1):
		var rat := targets[i]
		if not is_instance_valid(rat) or not rat.is_alive:
			targets.remove_at(i)
		elif rat.is_frightened() or rat.state == TownRat.State.PASSAGE or not exposed(rat):
			rat.rival_call = Vector3.INF
			if rat.state == TownRat.State.DISTRACTED:
				rat.set_path([])
			targets.remove_at(i)
	if warning <= 0:
		return
	warning = maxf(0, warning - delta)
	if warning > 0:
		return
	if not atmosphere.can_reply():
		clear_targets()
		return
	atmosphere.reply()
	for rat in targets:
		if rat.apply_competing_song(0.25):
			rat.corner_time = 0.0
			rat.state = TownRat.State.DISTRACTED
			rat.set_path(rat.find_path(BANK) if atmosphere.score >= 14 else PackedVector3Array())


func clear_targets():
	for rat in targets:
		if is_instance_valid(rat):
			rat.rival_call = Vector3.INF
	targets.clear()


# A rising rush of air, with its own seed so it never changes the rats' routes.
func make_breath() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 451
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 16000
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(32000)
	var noise := 0.0
	for i in 16000:
		var t := i / 16000.0
		noise = lerpf(noise, rng.randf_range(-1, 1), 0.2 + 0.3 * t)
		var envelope := smoothstep(0, 0.7, t) * (1.0 - smoothstep(0.75, 1, t))
		samples.encode_s16(i * 2, int(21000 * noise * envelope))
	wave.data = samples
	return wave
