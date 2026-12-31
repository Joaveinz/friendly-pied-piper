extends SceneTree

# Walk to each rat, play, lead it into the river, then leave the stall as a rat.

const RAT_LIMIT = 120.0
const WAIT_DISTANCE = 4.0

var failures := 0
var player: CharacterBody3D
var level: Node
var stuck_frames := 0
var route := PackedVector3Array()
var destination := Vector3.ZERO


func _initialize():
	create_timer(1500).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func river_x(z: float) -> float:
	return 40.0 + 4.0 * sin(0.06 * z) + 2.5 * sin(0.023 * z + 1.0)


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func walk_towards(target: Vector3):
	# Follow one route through the block. Replanning every step can alternate
	# between two similar paths around the inn without making progress.
	if route.is_empty() or flat_distance(destination, target) > 1.0:
		destination = target
		var map: RID = player.get_world_3d().navigation_map
		route = NavigationServer3D.map_get_path(map, player.get_feet_position(), target, true)
	while not route.is_empty() and flat_distance(route[0], player.global_position) < 0.35:
		route.remove_at(0)
	var next := target if route.is_empty() else route[0]
	var offset := next - player.global_position
	player.twist_pivot.rotation.y = atan2(-offset.x, -offset.z)
	Input.action_press("move_forward")
	var moved := player.get_real_velocity()
	stuck_frames = stuck_frames + 1 if Vector2(moved.x, moved.z).length() < 1.0 else 0
	if stuck_frames > 20:
		route.clear()
		Input.action_press("ui_accept")
		stuck_frames = 0
	else:
		Input.action_release("ui_accept")


func stand():
	Input.action_release("move_forward")
	Input.action_release("ui_accept")
	stuck_frames = 0


func is_won() -> bool:
	return level.has_node("GameWon")


func lead(rat) -> bool:
	var goal := Vector3.ZERO
	for i in int(RAT_LIMIT * 60):
		await physics_frame
		if is_won() or not is_instance_valid(rat) or not rat.is_alive:
			return true
		check(player.global_position.y > -3.0 and rat.global_position.y > -3.0, "Fell through the ground")
		if failures:
			return false
		var distance := flat_distance(player.global_position, rat.global_position)
		if not Input.is_action_pressed("play_pipe"):
			if distance > 2.0:
				walk_towards(rat.global_position)
			else:
				Input.action_press("play_pipe")
				stand()
		elif distance > 7.5:
			Input.action_release("play_pipe")
		elif not rat.is_following() and player.is_playing and (distance > 2.0 or not rat.hears_pipe):
			walk_towards(rat.global_position)
		elif distance > WAIT_DISTANCE or not player.is_playing or not rat.is_following():
			stand()
		else:
			if goal == Vector3.ZERO:
				var z := clampf(player.global_position.z, -22.0, 23.0)
				goal = Vector3(river_x(z) + 1.0, -1.2, z)
			if flat_distance(player.global_position, goal) > 1.0:
				walk_towards(goal)
			else:
				stand()
	return false


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	level = current_scene
	player = level.get_node("Player")
	for i in 60: await physics_frame
	var frames := Engine.get_physics_frames()
	while not is_won() and not failures:
		var nearest = null
		for rat in get_nodes_in_group("rats"):
			if not nearest or flat_distance(rat.global_position, player.global_position) < flat_distance(nearest.global_position, player.global_position):
				nearest = rat
		if not nearest:
			await physics_frame
			continue
		var rat_name: String = nearest.name
		var from: Vector3 = nearest.global_position
		var scored: bool = await lead(nearest)
		check(scored, "%s never reached the river from %s" % [rat_name, from])
		print("%s scored: %s at %.0f s" % [rat_name, scored, (Engine.get_physics_frames() - frames) / 60.0])
		if not is_won():
			Input.action_release("play_pipe")
			stand()
			await physics_frame
			await physics_frame
	for action in ["play_pipe", "move_forward", "ui_accept"]:
		Input.action_release(action)
	check(is_won() and level.counter.score == 20, "All twenty rats reached the river")
	if is_won():
		for i in 60 * 60:
			await physics_frame
			if level.has_node("EscapeRat") and level.get_node("EscapeRat").controlled:
				break
		var actor = level.get_node_or_null("EscapeRat")
		check(actor != null and actor.controlled, "Control returns as a rat")
		if actor:
			var start: Vector3 = actor.global_position
			Input.action_press("move_forward")
			for i in 40: await physics_frame
			Input.action_release("move_forward")
			check(flat_distance(start, actor.global_position) > 1.5, "The rat can leave the stall")
	if current_scene:
		unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Playthrough failures: ", failures)
	quit(1 if failures else 0)
