extends SceneTree

var failures := 0
var shoulder_height := 0.0


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func wait(seconds: float):
	for frame in roundi(seconds * 60): await physics_frame


func run():
	var level := load("res://scenes/Medieval_Town_1.tscn").instantiate() as Node3D
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	var player = level.get_node("Player")
	var tune = player.pipe_tune
	var voice: AudioStreamPlayer3D = tune.instrument.voice
	var pose: PipePose = player.pipe_pose
	pose.modification_processed.connect(func():
		shoulder_height = 0.0
		for side in pose.arms:
			var arm: int = pose.arms[side][0]
			var shoulder := pose.get_skeleton().get_bone_parent(arm)
			shoulder_height += (pose.get_bone(arm).origin.y - pose.get_bone(shoulder).origin.y) * 0.5)
	var group: Array[TownRat] = []
	player.position = Vector3(15, 2.5, 0)
	for rat in get_nodes_in_group("rats"):
		if group.size() < 3:
			rat.position = Vector3(13, 0.6, group.size() - 1)
			rat.pause(5)
			group.append(rat)
		else:
			rat.queue_free()
	await wait(0.5)
	Input.action_press("play_pipe")
	await wait(8.3)
	var relaxed := shoulder_height
	check(group.all(func(rat): return rat.is_following()), "Three rats join the procession")
	await wait(2.4)
	player.twist_pivot.rotation.y = -PI / 2
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var waver := 0.0
	for frame in 84:
		await physics_frame
		var note: Array = tune.TUNE[tune.index]
		if tune.sounding and note[1] * tune.EIGHTH - tune.time_left > 0.1:
			var pitch := pow(2.0, (note[0] - 69) / 12.0)
			waver = maxf(waver, absf(voice.pitch_scale / pitch - 1.0))
	check(player.is_playing and shoulder_height > relaxed + 0.02, "Shoulders rise near exhaustion")
	check(waver > 0.005 and waver < 0.02, "The last notes waver slightly")
	await wait(0.4)
	var interrupted: int = tune.index
	check(not player.is_playing and not voice.playing, "Forced breath after twelve seconds")
	await wait(1.6)
	check(not player.is_playing and pose.raise < 1.0, "Breath lasts two seconds")
	check(is_equal_approx(player.velocity.x, TownRat.SPEED), "No sprint ahead during a breath")
	check(group.all(func(rat): return not rat.hears_pipe and rat.is_following() and rat.enchantment == 1.0),
		"The moving group stays together without hearing a note")
	await wait(0.3)
	check(player.is_playing and tune.index == interrupted + 1, "Resume on the next note while held")
	check(group.all(func(rat): return rat.hears_pipe and rat.is_following()), "Group hears the tune again")
	Input.action_release("sprint")
	Input.action_release("move_forward")

	await wait(11.3)
	var remaining: float = player.air
	Input.action_release("play_pipe")
	await wait(0.1)
	check(group.all(func(rat): return not rat.is_following()), "Voluntary stop lets the rats settle")
	Input.action_press("play_pipe")
	await wait(0.2)
	check(player.is_playing and player.air <= remaining, "Quick tap gives no free air")
	Input.action_release("play_pipe")
	await wait(1.5)
	check(player.air > remaining and player.air < player.PLAY_TIME, "Short rest recovers only part of a phrase")
	await wait(1.4)
	check(group.all(func(rat): return rat.state == TownRat.State.PAUSE and rat.position.distance_to(rat.home) < 0.5),
		"Followers settle where the Piper stopped for a rest")
	await wait(0.1)
	check(player.air == player.PLAY_TIME, "Full recovery in three seconds")
	check(group.all(func(rat): return rat.enchantment == 1.0), "Three seconds of grace")
	await wait(3.5)
	check(group.all(func(rat): return absf(rat.enchantment - 0.5) < 0.03), "Trust fades gradually")
	await wait(3.6)
	check(group.all(func(rat): return rat.enchantment == 0.0), "After ten seconds away rats are free")

	# Keep the sightline fixed through the bakery while the tune continues.
	var rat := group[0]
	var bakery := level.get_node("NavigationRegion3D/Hameln/Baker3") as Node3D
	rat.position = bakery.to_global(Vector3(0, 0.05, 3.5))
	rat.velocity = Vector3.ZERO
	rat.pause(2)
	player.position = bakery.to_global(Vector3(1, 2, 3.5))
	Input.action_press("play_pipe")
	await wait(0.5)
	check(rat.hears_pipe and not rat.is_following(), "Returning Piper has to earn trust again")
	rat.listen(1.0)
	check(rat.is_following(), "Close song restores trust")
	player.position = bakery.to_global(Vector3(0, 2, -3.5))
	rat.listen(2.9)
	check(not rat.hears_pipe and not rat.is_following() and rat.enchantment == 1.0, "Wall ends corner grace before trust")
	rat.listen(7.2)
	check(rat.enchantment == 0.0, "Even a nearby song behind a wall cannot preserve trust")

	player.air = 0.05
	await wait(0.2)
	Input.action_release("play_pipe")
	await wait(0.1)
	Input.action_press("play_pipe")
	await wait(1.0)
	check(not player.is_playing and not player.is_leading, "Repressing cannot skip a forced breath")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(1.0)
	check(not player.is_playing and not voice.playing, "Losing focus cancels automatic resumption")
	Input.action_release("play_pipe")
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the birdsong.
	await process_frame
	print("Breath failures: ", failures)
	quit(1 if failures else 0)
