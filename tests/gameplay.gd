extends SceneTree

var failures := 0


func _initialize():
	create_timer(30).timeout.connect(func(): quit(1))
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

	var player = current_scene.get_node("Player")
	var spawn = player.position
	var score = current_scene.get_node("UserInterface/ScoreLabel")
	var rat = current_scene.get_node("Rat3")
	for i in 30: await physics_frame
	check(get_node_count_in_group("rats") == 10 and score.score == 0, "New game")
	var playback = player.animation_tree["parameters/playback"]
	var cape = player.get_node("Skeleton3D/Pete/Armature/Skeleton3D/Embroidered mantle")
	var lift = cape.find_blend_shape_by_name("Lift")
	check(playback.get_current_node() == &"Idle", "Piper starts idle")
	var resting_lift = cape.get_blend_shape_value(lift)
	Input.action_press("move_right")
	for i in 10: await physics_frame
	check(playback.get_current_node() == &"Run" and cape.get_blend_shape_value(lift) > resting_lift, "Walking lifts the cape")
	Input.action_release("move_right")
	var facing = player.get_node("Skeleton3D").rotation.y
	for i in 10: await physics_frame
	check(player.position.x > spawn.x and is_equal_approx(player.get_node("Skeleton3D").rotation.y, facing), "Keep facing the direction of travel when stopping")
	check(not rat.is_inside_music_area, "Distant rat should ignore the player")
	Input.action_press("ui_accept")
	for i in 5: await physics_frame
	Input.action_release("ui_accept")
	check(playback.get_current_node() == &"Jump", "Piper plays the jump animation")
	for i in 65: await physics_frame
	check(playback.get_current_node() == &"Idle", "Landing returns the piper to idle")
	player.position = Vector3(5, 2.5, 15)
	rat.position = Vector3(5, rat.position.y, 8)
	rat.pause(5)
	var start = rat.position
	var highest = start.y
	Input.action_press("play_pipe")
	for i in 90:
		await physics_frame
		highest = maxf(highest, rat.position.y)
	check(rat.is_inside_music_area and rat.position.z > start.z + 3, "Rat should follow")
	check(highest - start.y < 0.05, "Rat should stay on the ground")
	player.position = spawn
	for i in 30: await physics_frame
	check(not rat.is_inside_music_area and not rat.is_following(), "Rat should stop following")

	rat.position = Vector3(42, -1.1, 0)
	for i in 5: await physics_frame
	check(score.score == 1 and get_node_count_in_group("rats") == 9, "River should score once")
	player.position = Vector3(0, -10, 30)
	for i in 5: await physics_frame
	check(player.position.distance_to(spawn) < 0.1 and score.score == 1, "Recover from falling")

	# A prop blocks the straight path between the first rat and the east river.
	current_scene.get_node("Rat").position = Vector3(18.5, 0.6, -15)
	current_scene.get_node("Rat").pause(5)
	for x in [24, 29, 34, 38]:
		player.position = Vector3(x, 2.5, -15)
		for i in 150:
			await physics_frame
			if not current_scene.has_node("Rat"):
				break
	check(not current_scene.has_node("Rat") and score.score == 2, "Lure rat around obstacle")
	Input.action_release("play_pipe")

	for remaining in get_nodes_in_group("rats"):
		remaining.position = Vector3(42, -1.1, 0)
	for i in 10: await physics_frame
	check(current_scene != null and current_scene.name == "GameWon", "Last rat should win")
	if current_scene != null and current_scene.name == "GameWon":
		current_scene.get_node("Control/ReturnToStart").pressed.emit()
		await scene_changed
		current_scene.get_node("Play").pressed.emit()
		await scene_changed
		check(current_scene.get_node("UserInterface/ScoreLabel").score == 0, "Replay resets score")
		check(get_node_count_in_group("rats") == 10, "Replay restores rats")
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # The audio thread releases the level music in real time.
	await process_frame
	print("Gameplay failures: ", failures)
	quit(1 if failures else 0)
