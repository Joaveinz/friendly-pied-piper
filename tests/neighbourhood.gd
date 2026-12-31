extends SceneTree

# Lead small and large groups down the roads, including the loop back to the square.
const HIGH_STREET := [Vector2(2, 0), Vector2(23, 0), Vector2(31, -3), Vector2(41, -5)]
const COURT := [Vector2(5, 8), Vector2(4, 16), Vector2(7, 20)]
const SHORTCUT := [Vector2(15.5, 19.5), Vector2(15.5, 10), Vector2(5, 9)]
const ALLEY := [Vector2(18, 19.6), Vector2(22, 21.7), Vector2(30, 22.4), Vector2(46, 23)]
const CRAFTSMEN := [Vector2(2, 0), Vector2(1.35, -8), Vector2(1.45, -20.2),
	Vector2(23, -20.2), Vector2(31, -22), Vector2(40, -22)]
const RIVERSIDE := [Vector2(5, 8), Vector2(5, 9.7), Vector2(24, 9.7), Vector2(33, 10), Vector2(45, 10)]

var player: CharacterBody3D
var followers: Array[TownRat] = []


func _initialize():
	run.call_deferred()


func run():
	var loop := COURT + SHORTCUT + COURT + ALLEY
	for trip in [[3, CRAFTSMEN], [3, RIVERSIDE], [3, HIGH_STREET], [3, loop], [6, loop]]:
		var count: int = trip[0]
		var route: Array = trip[1]
		change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
		await scene_changed
		player = current_scene.get_node("Player")
		followers.clear()
		for rat in get_nodes_in_group("rats"):
			if followers.size() < count:
				# Compare the same followers at different group sizes.
				rat.personality = TownRat.Personality.COMMON
				rat.position = Vector3(followers.size() % 3 + 1, 0.6, 6 if followers.size() < 3 else 5)
				rat.pause(2)
				followers.append(rat)
			elif rat.name != "Rat7": # Keep the level running after delivery.
				rat.queue_free()
		for frame in 10: await physics_frame
		if not check_cover():
			quit(1)
			return
		Input.action_press("play_pipe")
		for frame in 150: await physics_frame
		if not followers.all(func(rat): return rat.is_following()):
			push_error("All %d rats should be enchanted before departure" % count)
			quit(1)
			return
		for point in route:
			if not await lead_to(point):
				quit(1)
				return
			if point == ALLEY[2] and not await check_tail():
				quit(1)
				return
		Input.action_release("move_forward")
		for frame in 120: await physics_frame
		Input.action_release("play_pipe")
		if current_scene.get_node("UserInterface/ScoreLabel").score != count:
			push_error("Failed to deliver %d followers via %s" % [count, route])
			quit(1)
			return
		print(count, " rats delivered via ", route)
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


func gaps() -> Array:
	return followers.map(func(rat): return rat.flat_distance(player.position, rat.position))


func check_tail() -> bool:
	# Rats can overtake one another while avoiding collisions.
	var distances := gaps()
	var front: float = distances.min()
	var tail: float = distances.max()
	if followers.size() == 3:
		if tail > 4.0:
			push_error("Three rats should keep up on the straight, tail %.2f m behind" % tail)
			return false
		return true
	Input.action_release("move_forward")
	for frame in 100: await physics_frame
	var caught_up: float = gaps().max()
	print("Six rats: front %.2f m, tail %.2f m, tail after waiting %.2f m" % [front, tail, caught_up])
	if tail <= 4.0 or tail < front + 2.0 or caught_up > tail - 1.0:
		push_error("Expected a long procession to close up when waiting")
		return false
	return true


func lead_to(point: Vector2) -> bool:
	var waiting := false
	for frame in 600:
		await physics_frame
		var offset := point - Vector2(player.position.x, player.position.z)
		if offset.length() < 0.25:
			return true
		var furthest := 0.0
		for rat in followers:
			if not is_instance_valid(rat) or not rat.is_alive:
				continue
			furthest = maxf(furthest, rat.flat_distance(player.position, rat.position))
		# Small groups should make the turns without stopping to regroup.
		waiting = followers.size() > 3 and point != ALLEY[2] and furthest > (3.0 if waiting else 4.0)
		if waiting:
			Input.action_release("move_forward")
		else:
			player.twist_pivot.rotation.y = atan2(-offset.x, -offset.y)
			Input.action_press("move_forward")
	push_error("Stuck en route to %s at %s" % [point, player.position])
	for rat in followers:
		if is_instance_valid(rat): print(rat.name, " at ", rat.position)
	return false
