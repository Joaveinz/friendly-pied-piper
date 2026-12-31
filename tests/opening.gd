extends SceneTree

const OPENING = preload("res://scenes/cutscenes/opening.tscn")

var failures := 0
var cues := []
var results := []


func _initialize():
	create_timer(25).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func press(key: Key):
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func run():
	var scene = OPENING.instantiate()
	scene.completed.connect(func(skipped): results.append(skipped))
	scene.cue_started.connect(func(id, start, end):
		check(start < end and end <= 90.0, "Cue outside the opening: %s" % id)
		cues.append(id)
	)
	root.add_child(scene)
	var frame = scene.get_node("Frame")
	var caption = frame.get_node("Caption")
	var date = frame.get_node("Date")
	var tower = frame.get_node("Tower")
	var store = frame.get_node("GrainStore")
	check(cues == [&"sparrows"] and caption.text.is_empty(), "Start in the eaves")
	check(date.visible and date.text == "Hameln, 1284", "Date at the opening")
	var initial_angle: float = tower.get_node("Loft/Yoke").rotation
	scene._advance_to(1.6)
	check(caption.text == "The baker swore my bell made his bread rise.", "Baker line")
	check(tower.get_node("Loft/Yoke").rotation != initial_angle, "The bell swings")
	scene._advance_to(7.5)
	check(caption.text == "In forty years, I missed just one morning.", "Bell-ringer line")
	check(is_equal_approx(date.modulate.a, 0.5), "Date halfway through the fade")
	check(tower.get_node("Loft").position.x < tower.get_node("Roofs").position.x, "Loft passes roofs")
	scene._advance_to(8)
	check(not date.visible and tower.visible and not store.visible, "Date clears before the cut")
	scene._advance_to(9)
	check(store.visible and not tower.visible and caption.text.is_empty(), "Cut at nine seconds")
	var zoom: float = store.scale.x
	scene._advance_to(11.5)
	check(caption.text == "That autumn, rats got into our winter rye.", "Rye line")
	var spill = store.get_node("Spill")
	check(spill.visible and cues.back() == &"grain_on_wood", "First impact")
	check(spill.global_position.y < caption.global_position.y, "Keep impact above the subtitle")
	scene._advance_to(15)
	check(caption.text == "By Michaelmas, half the sacks were empty.", "Michaelmas line")
	check(store.scale.x < zoom and store.get_node("EatingRat/Paws/Kernel").visible, "Grain in paws")
	check(not spill.visible, "The picked-up kernel leaves the floor")
	scene._advance_to(17)
	check(cues == [&"sparrows", &"evening_bell", &"baker", &"forty_years", &"sacking",
		&"winter_rye", &"little_feet", &"grain_on_wood", &"michaelmas", &"little_feet"],
		"Crossed cues, once and in order")
	var panels = frame.get_node("Panels")
	check(panels.visible and not store.visible and results.is_empty(), "Continue under the stall")
	check(scene.get_node("Mix").stream.get_length() > scene.DURATION, "Birds extend into gameplay")
	scene._advance_to(42.4)
	check(caption.text.begins_with("Nah, mate."), "Subtitle follows the selected Piper take")
	scene._advance_to(57)
	check("floorboards" in caption.text, "Quiet morning request")
	scene._advance_to(63.4)
	check(tower.visible and not panels.visible, "Revisit the tower")
	var rest: float = tower.get_node("Loft/Yoke").rotation
	scene._advance_to(69)
	check(tower.get_node("Loft/Yoke").rotation == rest, "Bell stays silent and still")
	scene._advance_to(70)
	check(panels.visible and not tower.visible, "Dawn")
	scene._advance_to(84)
	check("boots" in caption.text, "Last line")
	scene._advance_to(88)
	check(caption.text.is_empty() and scene.modulate.a == 1, "Voice ends before dissolve")
	scene._advance_to(89)
	check(is_equal_approx(scene.modulate.a, 0.5), "Half dissolve")
	scene._advance_to(92)
	check(results == [false] and scene.elapsed == 90.0, "Completion on a long frame")
	check(not scene.visible and caption.text.is_empty(), "Embedded scene clears itself")

	# Standalone review holds the picture. Escape ends once, Enter starts a clean pass.
	current_scene = scene
	scene.play()
	scene._advance_to(1.5)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	await process_frame
	check(results == [false, true] and not scene.is_processing(), "Skip only once")
	check(frame.get_node("Replay").visible and caption.text.is_empty(), "Replay hint after skip")
	cues.clear()
	press(KEY_ENTER)
	check(cues == [&"sparrows"] and tower.visible and date.visible, "Restart at zero")
	check(scene.get_node("Mix").playing, "Restart with audio")
	scene._advance_to(90)
	await process_frame
	check(results == [false, true, false] and cues.size() == scene.CUES.size(), "All cues through replay")
	current_scene = null
	scene.play()
	scene._advance_to(11.5)
	press(KEY_ESCAPE)
	await process_frame
	check(results == [false, true, false, true] and not scene.visible, "Skip from the grain store")
	check(not scene.get_node("Mix").playing, "Skip stops the mix")
	scene.queue_free()
	await process_frame
	for skip in [false, true]:
		await check_handoff(skip)
	print("Opening failures: ", failures)
	quit(1 if failures else 0)


func check_handoff(skip: bool):
	change_scene_to_file("res://scenes/cutscenes/new_game.tscn")
	await scene_changed
	var intro = current_scene.get_node("Intro/Opening")
	var player = current_scene.get_node("Player")
	var hud = current_scene.get_node("UserInterface")
	var music = current_scene.get_node("AudioStreamPlayer")
	var rat = current_scene.get_node("Rat")
	var start: Vector3 = player.position
	Input.action_press("move_forward")
	Input.action_press("play_pipe")
	for i in 35:
		await physics_frame
	check(player.position.z == start.z and not player.is_playing, "No walking or pipe in opening")
	check(not hud.visible and not player.get_node("PlayHint").visible and not music.playing, "Quiet market")
	check(not rat.is_physics_processing() and root.disable_3d, "Hold the town while the frame is opaque")
	Input.action_release("move_forward")
	if skip:
		press(KEY_ESCAPE)
	else:
		intro._advance_to(83)
		check(not root.disable_3d and player.controls_locked, "Prepare the town before the dissolve")
		intro._advance_to(90)
	for i in 32:
		await physics_frame
	check(not root.disable_3d and hud.visible and music.playing and rat.is_physics_processing(), "Market starts")
	check(player.get_node("PlayHint").visible and not player.is_pointer_released, "Hint and mouse restored")
	check(not player.is_playing and player.pipe_pose.raise == 0.0, "Held input cannot start the tune")
	Input.action_release("play_pipe")
	for i in 3:
		await process_frame
	Input.action_press("play_pipe")
	for i in 30:
		await physics_frame
	check(player.is_playing, "Fresh press starts the first note")
	Input.action_release("play_pipe")
	unload_current_scene()
	await process_frame
	OS.delay_msec(300)
	await process_frame
