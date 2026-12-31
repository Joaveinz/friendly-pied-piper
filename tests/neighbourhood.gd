extends SceneTree

# Lead three real followers down each road, including the loop back to the square.
const HIGH_STREET := [Vector2(2, 0), Vector2(23, 0), Vector2(31, -3), Vector2(41, -5)]
const COURT := [Vector2(5, 8), Vector2(4, 16), Vector2(7, 20)]
const SHORTCUT := [Vector2(15.5, 19.5), Vector2(15.5, 10), Vector2(5, 9)]
const ALLEY := [Vector2(18, 19.6), Vector2(22, 21.7), Vector2(30, 22.4), Vector2(46, 23)]

var player: CharacterBody3D
var followers: Array[TownRat] = []


func _initialize():
	run.call_deferred()


func run():
	for route in [HIGH_STREET, COURT + SHORTCUT + COURT + ALLEY]:
		change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
		await scene_changed
		player = current_scene.get_node("Player")
		followers.clear()
		for rat in get_nodes_in_group("rats"):
			if followers.size() < 3:
				rat.position = Vector3(followers.size() + 1, 0.6, 6)
				rat.pause(2)
				followers.append(rat)
			elif rat.name != "Rat7": # Keep the level running after delivery.
				rat.queue_free()
		for frame in 10: await physics_frame
		if not check_cover():
			quit(1)
			return
		Input.action_press("play_pipe")
		for frame in 40: await physics_frame
		for point in route:
			if not await lead_to(point):
				quit(1)
				return
		Input.action_release("move_forward")
		for frame in 120: await physics_frame
		Input.action_release("play_pipe")
		if current_scene.get_node("UserInterface/ScoreLabel").score != 3:
			push_error("Failed to deliver three followers via %s" % [route])
			quit(1)
			return
		print("Three rats delivered via ", route)
		unload_current_scene()
		await create_timer(0.2).timeout
	# Give the audio thread real time to release the last notes at fixed FPS.
	OS.delay_msec(300)
	await process_frame
	quit()


func check_cover() -> bool:
	# Sightlines from the far bank, at rat and Piper height.
	var space := root.world_3d.direct_space_state
	for height in [0.8, 2.1]:
		var bank := Vector3(52, 2.1, 0)
		var street := PhysicsRayQueryParameters3D.create(bank, Vector3(18, height, 0))
		var court := PhysicsRayQueryParameters3D.create(bank, Vector3(7, height, 20))
		if space.intersect_ray(street) or not space.intersect_ray(court):
			push_error("Expected an exposed high street and sheltered courtyard at y=%s" % height)
			return false
	return true


func lead_to(point: Vector2) -> bool:
	for frame in 600:
		await physics_frame
		var offset := point - Vector2(player.position.x, player.position.z)
		if offset.length() < 0.25:
			return true
		var wait_for_group := false
		for rat in followers:
			if is_instance_valid(rat) and rat.is_alive and rat.flat_distance(player.position, rat.position) > 4.0:
				wait_for_group = true
		if wait_for_group:
			Input.action_release("move_forward")
		else:
			player.twist_pivot.rotation.y = atan2(-offset.x, -offset.y)
			Input.action_press("move_forward")
	push_error("Stuck en route to %s at %s" % [point, player.position])
	for rat in followers:
		if is_instance_valid(rat): print(rat.name, " at ", rat.position)
	return false
