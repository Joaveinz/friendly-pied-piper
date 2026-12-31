extends SceneTree

var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func click(button: MouseButton, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = Vector2(600, 400)
	Input.parse_input_event(event)
	for i in 3: await physics_frame


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var player = current_scene.get_node("Player")
	var caption := current_scene.get_node("UserInterface/Listening") as Label
	var scratches: AudioStreamPlayer3D = current_scene.get_node("RatClues").scratches
	for rat in get_nodes_in_group("rats"):
		rat.set_physics_process(false)
	# The map may still be empty while the region syncs on its worker thread.
	var map := root.world_3d.navigation_map
	for i in 120:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 \
			and not NavigationServer3D.map_get_closest_point(map, player.position).is_zero_approx():
			break
	var terrain: Terrain3D = current_scene.get_node("NavigationRegion3D/Terrain3D")
	var traces := current_scene.get_node("NavigationRegion3D/PiperTraces")
	var shed := traces.get_node("Shed") as Node3D
	check(shed.find_children("Instrument", "MeshInstance3D", true, false).size() == 6, "Six abandoned pipes")
	check(NavigationServer3D.map_get_closest_point(map, shed.global_position).distance_to(shed.global_position) > 0.5,
		"Followers route around the shed")
	for clue in ["TornWool", "Shore/Hat", "Cape/Bones"]:
		var prop := traces.get_node(clue) as MeshInstance3D
		var bounds := prop.global_transform * prop.get_aabb()
		check(bounds.end.y > terrain.data.get_height(bounds.get_center()), "Visible above ground: " + clue)
	var food := get_nodes_in_group("rat_food")
	check(food.size() >= 5, "Loose food around town")
	for apple: MeshInstance3D in food:
		var box := apple.get_aabb()
		check(apple.is_visible_in_tree() and box.size.y > 0.25 and box.size.z > 2.5, "Visible core and tracks")
		for step in 7:
			var point := apple.to_global(Vector3.FORWARD * step * 0.4)
			var path := NavigationServer3D.map_get_closest_point(map, point)
			check(Vector2(point.x - path.x, point.z - path.z).length() < 0.1, "Walkable trail at %s" % point)
			var ground := terrain.data.get_height(point)
			check(ground <= point.y and point.y < ground + 0.03, "Tracks sit just above the ground at %s" % point)
	for rat in get_nodes_in_group("rats") + get_nodes_in_group("nests"):
		if rat.personality == TownRat.Personality.GREEDY:
			check(food.any(func(apple): return apple.position.distance_to(rat.home) < 5), "Food near %s" % rat.name)
	var greedy := current_scene.get_node("Rat6") as TownRat
	check(greedy.seek_food() and food.any(func(apple): return greedy.flat_distance(greedy.path[-1], apple.position) < 0.1),
		"Old Quarter rat can reach a gnawed apple")

	var target := current_scene.get_node("Rat3") as TownRat
	var follower := current_scene.get_node("Rat4") as TownRat
	follower.position = player.get_feet_position() + Vector3.LEFT
	follower.enchantment = 1
	follower.hears_pipe = true
	current_scene.get_node("Rat20").position = player.get_feet_position()
	for rat in get_nodes_in_group("rats"):
		if rat != target and rat != follower:
			rat.is_alive = false
			rat.position = player.get_feet_position()
	target.position = player.get_feet_position() + Vector3.RIGHT * 4
	if "controls_locked" in player:
		player.controls_locked = true
		await click(MOUSE_BUTTON_RIGHT, true)
		player.controls_locked = false
		await physics_frame
		check(not caption.visible, "Ignore presses during the opening")
		await click(MOUSE_BUTTON_RIGHT, false)
	await click(MOUSE_BUTTON_RIGHT, true)
	check(caption.visible and caption.text == "Close scratching · to your right", "Hear the nearest unled rat")
	check(scratches.playing and scratches.global_position == target.position, "Sound comes from the rat")
	follower.listen(1.0)
	for i in 3: await physics_frame
	check(scratches.global_position == target.position, "Settled followers stay quiet during a rest")
	player.twist_pivot.rotation.y = -PI / 2
	for i in 3: await physics_frame
	check(caption.text.ends_with("straight ahead"), "Direction follows the camera")
	target.position = player.get_feet_position() + Vector3(-12, 0, -12)
	for i in 3: await physics_frame
	check(caption.text == "Faint scratching · behind on the left", "Distance and direction follow movement")
	follower.listen(TownRat.TRUST_GRACE)
	for i in 3: await physics_frame
	check(scratches.global_position == follower.position, "Hear the nearer rat again when trust starts to fade")
	follower.enchantment = 1.0
	follower.hears_pipe = true
	target.is_alive = false
	for i in 3: await physics_frame
	check(caption.text == "All quiet" and not scratches.playing, "Ignore dead rats, followers and nests")
	target.is_alive = true
	await click(MOUSE_BUTTON_RIGHT, false)
	check(not caption.visible and not scratches.playing, "Release ends listening")
	await click(MOUSE_BUTTON_RIGHT, true)
	await click(MOUSE_BUTTON_LEFT, true)
	for i in 24: await physics_frame
	check(player.is_playing and not caption.visible and not scratches.playing, "Playing interrupts listening")
	await click(MOUSE_BUTTON_LEFT, false)
	await click(MOUSE_BUTTON_RIGHT, false)
	await click(MOUSE_BUTTON_RIGHT, true)
	check(caption.visible, "Can listen again")
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)
	for i in 3: await physics_frame
	check(not caption.visible and not scratches.playing, "Esc interrupts listening")
	await click(MOUSE_BUTTON_RIGHT, false)
	await click(MOUSE_BUTTON_RIGHT, true)
	check(player.is_pointer_released and not caption.visible and not scratches.playing, "Esc blocks listening")
	await click(MOUSE_BUTTON_RIGHT, false)
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Clue failures: ", failures)
	quit(1 if failures else 0)
