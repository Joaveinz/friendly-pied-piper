extends SceneTree

var failures := 0
var handoffs := 0


func _initialize():
	create_timer(30).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var rat := preload("res://scenes/escape_rat.tscn").instantiate()
	current_scene.add_child(rat)
	var film := preload("res://scripts/transformation.gd").new()
	film.handoff.connect(func(): handoffs += 1)
	current_scene.add_child(film)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(150, 20)
	root.push_input(motion)
	check(film.look == Vector2.ZERO and not rat.visible, "Keep the reveal hidden")
	# Step the cinematic clock independently of the renderer and level physics.
	for i in 64:
		film._process(0.1)
	var before := film.neck.get_bone_global_pose(film.head)
	var camera := film.camera.global_transform
	root.push_input(motion)
	film._process(0.0)
	check(not film.neck.get_bone_global_pose(film.head).is_equal_approx(before), "Turn the reflected head")
	check(not film.camera.global_transform.is_equal_approx(camera), "Look around the puddle")
	for i in 47:
		film._process(0.1)
	check(film.shot == 3 and not film.tune.is_playing, "Hold on the silent reflection")
	for i in 30:
		film._process(0.1)
	check(film.tune.is_playing and film.stranger.visible and not rat.visible, "Play before revealing the rat")
	for i in 8:
		film._process(0.1)
	var start := film.follower.position
	check(handoffs == 0 and rat.visible and film.follower.visible, "Watch from cover")
	for i in 32:
		film._process(0.1)
	await process_frame
	check(film.follower.position.z > start.z + 1.0, "The second rat leaves cover")
	check(handoffs == 1 and not film.is_processing(), "Release the camera exactly once")
	check(rat.to_local(film.camera.global_position).is_equal_approx(Vector3(0, 0.35, -0.6)), "Match the spring arm")
	unload_current_scene()
	await create_timer(0.2).timeout
	# The audio mixer runs in real time even with --fixed-fps.
	OS.delay_msec(300)
	await process_frame
	print("Transformation failures: ", failures)
	quit(1 if failures else 0)
