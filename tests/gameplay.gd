extends SceneTree

var failures := 0


func _initialize():
	create_timer(120).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func run():
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("Options").pressed.emit()
	await scene_changed
	var volume = current_scene.get_node("Volume")
	check(volume.value == 100, "Volume should start at full scale")
	volume.value = 50
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.5), "Half volume")
	volume.value = 0
	check(AudioServer.is_bus_mute(0), "Zero should mute the sound")
	volume.value = 25
	check(not AudioServer.is_bus_mute(0), "Raising the volume should unmute")
	current_scene.get_node("Back").pressed.emit()
	await scene_changed
	current_scene.get_node("Options").pressed.emit()
	await scene_changed
	check(current_scene.get_node("Volume").value == 25, "Reopening options should retain volume")
	current_scene.get_node("Back").pressed.emit()
	await scene_changed
	current_scene.get_node("Play").pressed.emit()
	await scene_changed
	var skip := InputEventKey.new()
	skip.keycode = KEY_ESCAPE
	skip.pressed = true
	root.push_input(skip)
	skip.pressed = false
	root.push_input(skip)

	var player = current_scene.get_node("Player")
	check(not player.controls_locked and not player.is_pointer_released, "Skip into the market with mouse captured")
	var spawn = player.position
	var score = current_scene.get_node("UserInterface/ScoreLabel")
	check(is_equal_approx(current_scene.integrated_scale(Vector2i(2880, 1800)), 1600.0 / 2880.0), "Scale the 16:9 game on a tall display")
	check(is_equal_approx(current_scene.integrated_scale(Vector2i(1920, 1080)), current_scene.render_scale), "Keep the configured scale on smaller displays")
	check(is_equal_approx(current_scene.integrated_scale(Vector2i(3840, 2160)), 0.5), "Keep at least half resolution at 4K")
	var rat = current_scene.get_node("Rat3")
	for i in 30: await physics_frame
	check(get_node_count_in_group("rats") == 12 and get_node_count_in_group("nests") == 8 and score.score == 0, "New game")
	check(score.text == "Rats: 0 / 20", "Show the whole task, including nests")
	var playback = player.animation_tree["parameters/playback"]
	var cape := player.get_node("Cape") as SoftBody3D
	var hem: int = cape.get_point_count() - 1 - cape.COLLAR_CENTER
	check(cape.is_point_pinned(0) and not cape.is_point_pinned(hem), "Cape collar pinned and hem free")
	check(playback.get_current_node() == &"Idle", "Piper starts idle")
	# Sprint on the open meadow rather than into the wall beside spawn.
	player.global_position = Vector3(26, 3, 0)
	for i in 45: await physics_frame
	var resting_height: float = cape.get_point_transform(hem).y - player.global_position.y
	Input.action_press("move_right")
	for i in 10: await physics_frame
	check(playback.get_current_node() == &"Run" and absf(player.velocity.x - 5.0) < 0.1, "Walk normally")
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.keycode = KEY_SHIFT
	shift.shift_pressed = true
	shift.pressed = true
	Input.parse_input_event(shift)
	for i in 40: await physics_frame
	check(player.velocity.x > 7.9 and player.animation_tree["parameters/Run/blend_position"] == 1.0, "Shift runs at full speed")
	check(cape.get_point_transform(hem).y - player.global_position.y > resting_height + 0.1, "Running lifts the hem")
	shift.pressed = false
	shift.shift_pressed = false
	Input.parse_input_event(shift)
	for i in 10: await physics_frame
	check(absf(player.velocity.x - 5.0) < 0.1, "Release Shift to walk")
	Input.action_release("move_right")
	var facing = player.get_node("Skeleton3D").rotation.y
	for i in 10: await physics_frame
	check(player.global_position.x > 32 and is_equal_approx(player.get_node("Skeleton3D").rotation.y, facing), "Keep facing the direction of travel when stopping")
	check(not rat.is_inside_music_area, "Distant rat should ignore the player")
	Input.action_press("ui_accept")
	for i in 5: await physics_frame
	Input.action_release("ui_accept")
	check(playback.get_current_node() == &"Jump", "Piper plays the jump animation")
	for i in 65: await physics_frame
	check(playback.get_current_node() == &"Idle", "Landing returns the piper to idle")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var distance: float = player.camera_arm.spring_length
	Input.parse_input_event(wheel)
	for i in 15: await physics_frame
	check(player.camera_arm.spring_length < distance, "Wheel up zooms in")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.factor = 2
	Input.parse_input_event(wheel)
	for i in 15: await physics_frame
	check(player.camera_arm.spring_length > distance, "Wheel down zooms out")
	player.position = Vector3(5, 2.5, 15)
	rat.position = Vector3(5, rat.position.y, 8)
	rat.pause(5)
	var start = rat.position
	var highest = start.y
	Input.action_press("play_pipe")
	for i in 300:
		await physics_frame
		highest = maxf(highest, rat.position.y)
		if rat.is_following() and rat.position.z > start.z + 3:
			break
	check(rat.is_following() and rat.position.z > start.z + 3, "Rat should follow after approaching")
	check(highest - start.y < 0.05, "Rat should stay on the ground")
	player.position = Vector3(0, 2.5, -5)
	for i in 210: await physics_frame
	check(not rat.is_inside_music_area and not rat.is_following(), "Rat should stop following")
	Input.action_release("play_pipe")

	rat.position = Vector3(42, -1.1, 0)
	for i in 5: await physics_frame
	check(score.score == 1 and get_node_count_in_group("rats") == 11, "River should score once")
	check(is_instance_valid(rat) and not rat.is_alive and rat.has_node("Splash"), "Rat splashes before sinking")
	player.position = Vector3(0, -10, 30)
	for i in 5: await physics_frame
	check(player.position.distance_to(spawn) < 0.1 and score.score == 1, "Recover from falling")

	# Guide a rat around the covered well and down the high street.
	current_scene.get_node("Rat").position = Vector3(-4, 0.6, 0)
	current_scene.get_node("Rat").pause(5)
	player.position = Vector3(-4, 2.5, -2.5)
	Input.action_press("play_pipe")
	for i in 150: await physics_frame
	check(current_scene.get_node("Rat").is_following(), "Earn trust before rounding the well")
	for x in [1, 6, 11, 16, 21, 26, 31, 36, 41]:
		player.position = Vector3(x, 2.5, -2.5 if x == 1 else 0.0)
		for i in 270:
			await physics_frame
			if not current_scene.has_node("Rat"):
				break
			if current_scene.get_node("Rat").position.x > x - 1.6:
				break
	check(not current_scene.has_node("Rat") and score.score >= 2, "Lure rat around the well to the river")
	Input.action_release("play_pipe")

	# Other rats can join the trip around the well. Start with the full
	# initial group to check exactly which nests a single sweep uncovers.
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	score = current_scene.get_node("UserInterface/ScoreLabel")
	for i in 10: await physics_frame
	for wave in [12, 17, 19]:
		for remaining in get_nodes_in_group("rats"):
			remaining.position = Vector3(42, -1.1, 0)
		for i in 15: await physics_frame
		check(score.score == wave and get_node_count_in_group("nests") + get_node_count_in_group("rats") == 20 - wave,
			"Expected %d after grouped deliveries, got %d" % [wave, score.score])
	var last = current_scene.get_node("Rat20")
	check(last.is_in_group("rats") and last.is_in_group("market") and last.visible and last.position.length() < 4.0,
		"Last rat emerges in the square at nineteen")
	for i in 100: await physics_frame
	check(current_scene.name == "MedievalTown1" and score.text == "Rats: 19 / 20", "Wait for the last rat")
	last.position = Vector3(42, -1.1, 0)
	for i in 20: await physics_frame
	check(score.score == 20 and not current_scene.has_node("GameWon"), "Show the last splash before winning")
	for i in 120: await physics_frame
	check(current_scene.has_node("GameWon") and current_scene.get_node("Atmosphere").finished, "Ring after sinking")
	for i in 60 * 60:
		await physics_frame
		if current_scene.has_node("EscapeRat") and current_scene.get_node("EscapeRat").controlled:
			break
	var escape = current_scene.get_node_or_null("EscapeRat")
	check(escape != null and escape.controlled, "Handoff to the playable rat")
	if escape and escape.controlled:
		skip.pressed = true
		root.push_input(skip)
		var menu := current_scene.get_node("GameWon/Menu")
		check(menu.visible, "Escape opens the return option")
		menu.pressed.emit()
		await scene_changed
		current_scene.get_node("Play").pressed.emit()
		await scene_changed
		check(current_scene.get_node("UserInterface/ScoreLabel").score == 0, "Replay resets score")
		check(get_node_count_in_group("rats") == 12 and get_node_count_in_group("nests") == 8, "Replay restores rats and nests")
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # The audio thread releases the level music in real time.
	await process_frame
	print("Gameplay failures: ", failures)
	quit(1 if failures else 0)
