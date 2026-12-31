extends SceneTree

var failures := 0


func _initialize():
	create_timer(65).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var player = current_scene.get_node("Player")
	var atmosphere = current_scene.get_node("Atmosphere")
	for rat in get_nodes_in_group("nests") + get_nodes_in_group("rats"):
		rat.queue_free()
	for i in 5: await physics_frame
	Input.action_press("play_pipe")
	for i in 45: await physics_frame
	check(player.is_playing, "Start with a held note")
	atmosphere.preview(19)
	atmosphere.delivered(20)
	current_scene.counter.score = 20
	for i in 45: await physics_frame
	check(player.controls_locked and not player.is_playing and player.pipe_pose.raise == 0.0, "Lower the pipe")
	check(atmosphere.bell.playing and not current_scene.get_node("UserInterface").visible, "Toll over the cut")
	var victory = current_scene.get_node("GameWon")
	var repeats := 0
	var lit := false
	var hungry := false
	var shots := []
	var looked := false
	for i in 60 * 55:
		await process_frame
		if victory.ending.text == "Hameln is saved.":
			if victory.ending.modulate.a > 0.8 and not lit:
				check(victory.music.playing and victory.music.pitch_scale < 1, "Slow the theme")
				repeats += 1
				lit = true
			if victory.ending.modulate.a < 0.2:
				lit = false
		elif victory.ending.text == "Hameln is hungry." and not hungry:
			hungry = true
			check(not victory.music.playing, "Cut the music first")
		if not victory.sequence:
			continue
		var sequence = victory.sequence
		if sequence.shot not in shots:
			shots.append(sequence.shot)
			if sequence.shot == 3:
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(90, 40)
				root.push_input(motion)
				looked = sequence.look.length() > 0.1
			if sequence.shot == 5:
				check(sequence.tune.is_playing, "The stranger starts the tune unaided")
		if victory.rat.controlled:
			break
	Input.action_release("play_pipe")
	check(repeats == 3 and hungry, "Three promises before the final line")
	check(shots == [1, 2, 3, 4, 5] and looked, "Five shots and responsive reflection")
	var actor = victory.rat
	check(actor.controlled and actor.visible and actor.get_node("Arm/Camera").current, "Player is a rat")
	check(atmosphere.music.playing and not atmosphere.music.rhythm.playing and atmosphere.music.volume_db < -10,
		"Only faint strings beneath the stranger's pipe")
	check(victory.get_node("Objective").visible and victory.get_node("Objective").text == "Escape Hameln", "Show the objective at handoff")
	check(not actor.is_in_group("rats") and not player.visible, "Never count the new player as a delivery")
	var start: Vector3 = actor.global_position
	Input.action_press("move_forward")
	for i in 40: await physics_frame
	Input.action_release("move_forward")
	check(actor.is_on_floor() and actor.global_position.distance_to(start) > 1.5, "Walk out into the street")
	check(current_scene.counter.score == 20 and not player.is_playing, "Leave the old controls behind")
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Ending failures: ", failures)
	quit(1 if failures else 0)
