extends SceneTree

var failures := 0
var notes: Array[int] = []


func _initialize():
	create_timer(60).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func wait(seconds: float):
	for i in ceili(seconds * 60): await physics_frame


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var player = current_scene.get_node("Player")
	var sky = current_scene.get_node("WorldEnvironment")
	var sun = current_scene.get_node("DirectionalLight3D")
	var a = current_scene.get_node("Atmosphere")
	for rat in get_nodes_in_group("rats"):
		rat.set_physics_process(false)
	a.tune.note_started.connect(func(note): notes.append(note))
	player.controls_locked = true
	await wait(0.3)
	check(not a.birds.playing and not a.figure.visible and notes.is_empty(), "Opening stays grounded")
	player.controls_locked = false
	await wait(0.3)
	check(a.birds.playing, "Sparrows in the market")
	var morning: Color = sky.environment.sky.sky_material.sky_top_color
	check(a.morning.sky.sky_material != sky.environment.sky.sky_material, "Private sky")
	check(a.terrain.assets != load("res://assets/terrain/assets.tres"), "Private terrain assets")
	check(a.terrain.assets.get_texture_count() == 5, "Keep the valley textures")
	check(a.terrain.assets.get_mesh_asset(0).material_override == a.grass, "Grass wind control")
	check(absf(a.terrain.data.get_height(a.figure.position) - a.figure.position.y) < 0.01, "Feet on the far bank")
	a.delivered(4)
	await wait(4)
	check(not a.mist.visible and sun.light_color == a.sunlight and notes.is_empty(), "Bright first trip")
	Input.action_press("play_pipe")
	await wait(0.9)
	Input.action_release("play_pipe")
	await wait(0.3)
	a.delivered(5)
	await wait(2)
	check(notes == [62, 65] and not a.tune.is_playing, "Faint echo of the player's last two notes")
	notes.clear()
	Input.action_press("play_pipe")
	await wait(0.9)
	Input.action_release("play_pipe")
	await wait(0.3)
	a.delivered(8)
	await wait(3)
	check(notes == [69, 71, 69, 67] and a.birds.playing, "Finish the phrase lowered just before eight")
	a.delivered(10)
	await wait(4)
	check(not a.birds.playing and not a.mist.visible, "Silence precedes the mist")
	a.delivered(11)
	await wait(3)
	check(a.mist.visible and not a.figure.visible, "Mist precedes the figure")

	# A single delivery crosses the echo, answer, birds, mist, reveal and contest.
	notes.clear()
	a.preview(4)
	Input.action_press("play_pipe")
	await wait(0.9)
	a.delivered(13)
	check(not a.can_reply() and not a.figure.visible, "No attack at grouped delivery")
	Input.action_release("play_pipe")
	await wait(0.2)
	Input.action_press("play_pipe")
	await wait(0.9)
	check(notes.is_empty() and not a.figure.visible, "Immediate restart postpones the answer")
	Input.action_release("play_pipe")
	await wait(1)
	check(not a.figure.visible and a.mist.visible and a.tune.is_playing, "Mist and answer precede reveal")
	await wait(4.5)
	check(notes == [71, 69, 67, 69] and not a.birds.playing, "One continuation, then silence, heard %s" % [notes])
	check(a.figure.visible and a.can_reply(), "Reveal and time to react before the contest")
	check(a.pose.raise == 0, "Double settles")
	Input.action_press("play_pipe")
	await wait(0.5)
	check(a.pose.raise == 1.0 and not a.tune.is_playing, "Mirrors the raised pipe silently")
	Input.action_release("play_pipe")
	await wait(0.5)
	check(a.pose.raise == 1.0, "Waits one beat before lowering")
	await wait(0.8)
	check(a.pose.raise == 0.0, "Lowers after the beat")
	a.delivered(15)
	await wait(4)
	check(sun.rotation.x > -0.4 and sun.light_color.b < 0.5, "Long golden shadows")
	check(a.morning.sky.sky_material.sky_top_color == morning, "Opening sky stays intact")
	a.reply()
	check(a.tune.is_playing, "The revealed Piper can reply")
	Input.action_press("play_pipe")
	await wait(0.4)
	a.delivered(19)
	Input.action_release("play_pipe")
	check(not a.figure.visible and not a.tune.is_playing and not a.can_reply(), "Last walk cuts off the reply")
	await wait(4)
	check(not a.mist.visible and a.grass.get_shader_parameter("sway") == 0, "Still, clear last walk")
	check(not a.music.playing, "Music stays silent after lowering")
	a.preview(4)
	for i in range(5, 20): a.delivered(i)
	check(a.pending.is_empty() and not a.figure.visible, "Nineteen cancels queued events")
	a.preview(4)
	a.delivered(13)
	a.delivered(20)
	await wait(0.5)
	check(not a.bell.playing and a.pending.is_empty(), "Wait for drowning before the bell")
	a.finish()
	check(a.bell.playing, "The missed toll")
	a.bell.stop()
	a.finish()
	check(not a.bell.playing, "Repeated completion calls cannot toll twice")
	player.controls_locked = true
	await wait(7)
	check(sun.light_energy == 0 and not a.figure.visible and not a.mist.visible, "Dusk during victory")
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Atmosphere failures: ", failures)
	quit(1 if failures else 0)
