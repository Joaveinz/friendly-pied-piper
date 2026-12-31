extends SceneTree

const IDLE_SECONDS = 90

var failures := 0


func _initialize():
	create_timer(400).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func wait(seconds: float):
	for i in ceili(seconds * 60): await physics_frame


func click(pressed: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = Vector2(600, 400)
	Input.parse_input_event(event)


func press_escape():
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
	await wait(0.1)


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var player = current_scene.get_node("Player")
	var tune = player.get_node("PipeTune")
	var voice = player.get_node("Skeleton3D/Pete/Pipe/Voice")
	var pipe = voice.get_parent()
	var hint = player.get_node("PlayHint/Label")
	var music = current_scene.get_node("AudioStreamPlayer")
	var volume = music.volume_db
	var score = current_scene.get_node("UserInterface/ScoreLabel")
	var rats = get_nodes_in_group("rats")
	await wait(0.5)

	# Idle rats move and pause, but keep out of the water.
	var starts := {}
	var moving := {}
	var travelled := {}
	var synchronised := 0
	for rat in rats:
		starts[rat] = rat.position
		moving[rat] = 0
		travelled[rat] = 0.0
	for i in IDLE_SECONDS * 60:
		await physics_frame
		var active := 0
		for rat in rats:
			if not is_instance_valid(rat):
				continue
			if rat.velocity.length() > 0.5:
				moving[rat] += 1
				active += 1
			travelled[rat] = maxf(travelled[rat], rat.position.distance_to(starts[rat]))
		if active == rats.size():
			synchronised += 1
	check(score.score == 0 and get_node_count_in_group("rats") == 12 and get_node_count_in_group("nests") == 8,
		"Idle rats should never score or open nests")
	for rat in starts:
		var share: float = moving[rat] / (IDLE_SECONDS * 60.0)
		check(share > 0.1 and share < 0.9, "Rat should dash and pause: %.2f" % share)
		check(travelled[rat] > 1.0 and travelled[rat] < 8.0, "Rat should roam near home: %.1f" % travelled[rat])
	check(synchronised < IDLE_SECONDS * 3, "Rats should not move in step")
	if failures:
		await finish()
		return

	var rat = current_scene.get_node("Rat3")
	rat.position = Vector3(36.3, 0.6, 0)
	await wait(0.1)
	check(rat.is_near_river(rat.position), "Test rat should start near the water")
	await wait(4)
	check(is_instance_valid(rat) and not rat.is_near_river(rat.global_position), "Rat should move away from the water")

	# Being in range is not enough, the pipe has to play.
	player.position = Vector3(5, 2.5, 15)
	rat.position = Vector3(5, 0.6, 8.5)
	rat.home = rat.position
	rat.pause(5) # Keeps it from wandering out of range before the music starts.
	await wait(1)
	check(rat.is_inside_music_area and not rat.is_following() and not voice.playing, "No following without music")
	check(hint.visible, "Hint should show at first")
	var carried_height: float = pipe.position.y
	check(carried_height < 1.3, "Carry the pipe below chest height while silent")
	Input.action_press("play_pipe")
	await wait(0.6)
	check(pipe.position.y > carried_height + 0.3, "Raise the pipe to the lips")
	check(player.is_playing and not rat.is_following() and voice.playing, "Listen before following")
	await wait(4)
	check(rat.is_following(), "Earn trust after approaching")
	check(rat.position.distance_to(player.get_feet_position()) < 5, "Rat should approach the piper")
	check(music.playing and is_equal_approx(music.volume_db, volume), "The pipe leaves the strings playing at full level")
	check(is_zero_approx(hint.modulate.a), "Hint should hide after use")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await wait(0.5)
	check(absf(Vector2(player.velocity.x, player.velocity.z).length() - TownRat.SPEED) < 0.1, "Play at rat speed even with Shift held")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	Input.action_press("ui_accept")
	await wait(0.1)
	check(player.velocity.y > 1 and player.is_playing, "Jump while playing")
	Input.action_release("ui_accept")
	Input.action_release("play_pipe")
	await wait(0.5)
	check(not player.is_playing and not rat.is_following() and not voice.playing, "Release should stop the tune")
	check(pipe.position.y < 1.3, "Lower the pipe after playing")
	check(rat.home.distance_to(rat.position) < 3.5, "Rat should settle where it was left")
	await wait(1.5)
	check(music.playing and is_equal_approx(music.volume_db, volume), "The strings carry through the release")

	# Loop three times and stop on a sounding note.
	var loops := [0]
	var last_index := [-1]
	tune.note_started.connect(func(_midi):
		# A restart after a short phrase must not count as a full loop.
		if tune.index == 0 and last_index[0] == tune.TUNE.size() - 2:
			loops[0] += 1
		last_index[0] = tune.index)
	Input.action_press("play_pipe")
	for frame in 90 * 60:
		await physics_frame
		if loops[0] == 3 and tune.sounding and voice.playing:
			break
	check(loops[0] == 3 and tune.sounding and voice.playing, "Tune should loop: %d" % loops[0])
	Input.action_release("play_pipe")
	await wait(0.5)
	check(not voice.playing and not tune.sounding, "No stuck note after looping")

	for i in 12:
		Input.action_press("play_pipe")
		await wait(0.05 * i)
		Input.action_release("play_pipe")
		await wait(0.05)
	await wait(0.5)
	check(not player.is_playing and not voice.playing and player.pipe_pose.raise == 0, "No stuck note after taps")

	# A click that recaptures the pointer does not play, the next one does.
	click(true)
	await wait(1)
	check(player.is_playing, "Click should play")
	await press_escape()
	check(not player.is_playing and player.is_pointer_released, "Esc should stop the tune")
	click(false)
	await wait(0.2)
	click(true)
	await wait(1)
	check(not player.is_playing and not player.is_pointer_released, "Recapture click should not play")
	click(false)
	await wait(0.1)
	click(true)
	await wait(1)
	check(player.is_playing, "Next click should play")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(1)
	check(not player.is_playing and not voice.playing, "Losing focus should stop the tune")
	click(false)
	await wait(0.4)

	Input.action_press("play_pipe")
	await wait(1)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	check(not is_instance_valid(voice), "Leaving the level should end the tune")
	Input.action_release("play_pipe")
	await finish()


func finish():
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # The audio thread needs real time to let go of the music.
	await process_frame
	print("Pipe failures: ", failures)
	quit(1 if failures else 0)
