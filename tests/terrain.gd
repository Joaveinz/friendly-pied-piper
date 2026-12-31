extends SceneTree

const WATER_LEVEL := -0.45
const HIGHEST_HILL := 8.0
const RIVER_SPOT := Vector3(37, -1.2, -7)
const FAR_SPOTS := [
	Vector2(-55, 0), Vector2(-40, 40), Vector2(0, 55), Vector2(25, 50), Vector2(55, 10),
	Vector2(56, -20), Vector2(20, -52), Vector2(-20, -55), Vector2(-48, -30),
]

var failures := 0
var level: Node3D
var terrain: Terrain3D


func _initialize():
	create_timer(400, true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)


func wait(frames: int):
	for i in frames: await physics_frame


func ground(x: float, z: float) -> float:
	# Rays exactly along a height map edge can miss, hence the offset.
	var query := PhysicsRayQueryParameters3D.create(Vector3(x + 0.01, 60, z + 0.02), Vector3(x + 0.01, -20, z + 0.02), 1)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	return hit.position.y if hit else NAN


func run():
	level = load("res://scenes/Medieval_Town_1.tscn").instantiate()
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	terrain = level.get_node("NavigationRegion3D/Terrain3D")
	await physics_frame
	check_spawns()
	await wait(90)
	check_ground()
	check_rats()
	check_paths()
	await check_wall_corner()
	await check_rat_reaches_river()
	await check_wading()
	await check_containment()
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the birdsong.
	await process_frame
	print("Terrain failures: ", failures)
	quit(1 if failures else 0)


func check_ground():
	for spot in [Vector2(2, 0), Vector2(20, 20), Vector2(-20, -20), Vector2(20, 0), Vector2(-20, 0)]:
		check(absf(ground(spot.x, spot.y) - 0.5) < 0.02, "Town should be level at %s" % spot)
	for spot in FAR_SPOTS:
		var height := terrain.data.get_height(Vector3(spot.x, 0, spot.y))
		check(height > 0.0 and height < HIGHEST_HILL, "Valley floor at %s" % spot)
		check(absf(ground(spot.x, spot.y) - height) < 0.1, "Collision should match the terrain at %s" % spot)


func check_spawns():
	var districts := {"market": 4, "residential": 5, "craftsmen": 4, "old_quarter": 4, "riverside": 3}
	for district in districts:
		check(get_node_count_in_group(district) == districts[district], "Population of %s" % district)
	var counts := [0, 0, 0, 0, 0]
	# A small overlap with a foundation can push a rat below the heightmap.
	var query := PhysicsShapeQueryParameters3D.new()
	var clearance := SphereShape3D.new()
	clearance.radius = 0.45
	query.shape = clearance
	for rat in get_nodes_in_group("rats") + get_nodes_in_group("nests"):
		counts[rat.personality] += 1
		if rat.emerge_at > 0:
			check(not rat.visible and not rat.can_process() and not rat.is_in_group("rats"), "Dormant nest %s" % rat.name)
		query.transform.origin = rat.home + Vector3.UP * 0.4
		query.exclude = [rat.get_rid()]
		var hits := root.world_3d.direct_space_state.intersect_shape(query)
		for hit in hits:
			check(false, "%s spawns too close to %s" % [rat.name, hit.collider.get_path()])
	check(counts == [7, 5, 3, 3, 2], "Common, timid, greedy, stubborn and black population: %s" % [counts])


func check_rats():
	var rats := get_nodes_in_group("rats")
	check(rats.size() == 12, "Twelve rats start outside")
	for rat in rats:
		var height := terrain.data.get_height(rat.global_position)
		check(rat.is_on_floor() and absf(rat.global_position.y - height) < 0.15, "%s should rest on the ground" % rat.name)


func check_paths():
	var map := root.world_3d.navigation_map
	var all_rats := get_nodes_in_group("rats") + get_nodes_in_group("nests")
	var starts := all_rats.map(func(rat): return rat.global_position)
	for spot in FAR_SPOTS:
		starts.append(Vector3(spot.x, terrain.data.get_height(Vector3(spot.x, 0, spot.y)), spot.y))
	for start in starts:
		var path := NavigationServer3D.map_get_path(map, start, RIVER_SPOT, true)
		check(not path.is_empty() and path[0].distance_to(start) < 1.5
			and path[-1].distance_to(RIVER_SPOT) < 1.0, "Path to the river from %s" % start)


func check_wall_corner():
	# A glancing approach should slide along the front of the guildhall,
	# not lock the capsule against the corner or prevent a jump.
	var player := level.get_node("Player") as CharacterBody3D
	var origin := player.global_transform
	var pivot := player.get_node("TwistPivot") as Node3D
	var facing := pivot.rotation.y
	var corner := Vector3(-7.39, 2.496648, -9.949)
	player.global_position = corner
	pivot.rotation.y = -1.42
	Input.action_press("move_forward")
	await wait(20)
	check(player.global_position.x > corner.x + 1.0, "Slide past the stone wall toward the river")
	Input.action_release("move_forward")
	player.global_position = corner
	player.velocity = Vector3.ZERO
	await wait(3)
	Input.action_press("ui_accept")
	await wait(10)
	check(player.global_position.y > corner.y + 0.4, "Jump at the end of the stone wall")
	Input.action_release("ui_accept")
	pivot.rotation.y = facing
	player.global_transform = origin
	player.velocity = Vector3.ZERO


# Steers the real rat body along its own agent, so this does not depend on how rats are attracted.
func check_rat_reaches_river():
	var rat: CharacterBody3D = level.get_node("Rat4")
	var agent: NavigationAgent3D = rat.get_node("NavigationAgent3D")
	var score := level.get_node("UserInterface/ScoreLabel")
	rat.set_physics_process(false)
	agent.avoidance_enabled = false
	for connection in agent.velocity_computed.get_connections():
		agent.velocity_computed.disconnect(connection.callable)
	agent.target_position = RIVER_SPOT
	var last := rat.global_position
	for i in 1800:
		await physics_frame
		if not is_instance_valid(rat) or not rat.is_alive:
			break
		last = rat.global_position
		var direction := agent.get_next_path_position() - last
		direction.y = 0
		direction = direction.normalized() * 4.0
		rat.velocity = Vector3(direction.x, rat.velocity.y - 9.8 / 60.0, direction.z)
		rat.move_and_slide()
	await physics_frame
	check(score.score == 1 and get_node_count_in_group("rats") == 11, "A walking rat should drown, last seen at %s" % last)
	check(last.y < WATER_LEVEL + 0.1, "Only the water should score, not the bank")


func make_player(spot: Vector2, direction: Vector2) -> CharacterBody3D:
	var player: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	player.collision_layer = 0
	level.add_child(player)
	player.get_node("Skeleton3D/Pete/AnimationTree").active = false
	player.global_position = Vector3(spot.x, terrain.data.get_height(Vector3(spot.x, 0, spot.y)) + 2.1, spot.y)
	player.get_node("TwistPivot").rotation.y = atan2(-direction.x, -direction.y)
	return player


func walk(seconds: float, players: Array, each_frame := Callable()):
	Input.action_press("move_forward")
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	for i in int(seconds * 60):
		if i % 20 == 0: Input.action_press("ui_accept")
		if i % 20 == 10: Input.action_release("ui_accept")
		await physics_frame
		if each_frame: each_frame.call(i, players)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Input.action_release("move_forward")
	Input.action_release("ui_accept")


func check_wading():
	var players := []
	for z in range(-55, 61, 23):
		for side in [-1, 1]:
			var x := 40.0 + 4.0 * sin(z * 0.06) + 2.5 * sin(z * 0.023 + 1.0)
			players.append(make_player(Vector2(x, z), Vector2(side, 0)))
	await walk(5.0, players)
	for player in players:
		var height := terrain.data.get_height(player.global_position)
		check(height > WATER_LEVEL + 0.2, "Player should wade out near %s" % player.global_position)
		player.free()


func check_containment():
	var players := []
	for degrees in range(0, 360, 12):
		var direction := Vector2.from_angle(deg_to_rad(degrees))
		players.append(make_player(direction * 48.0, direction))
	for spread in [-0.5, -0.2, 0.0, 0.2, 0.5]:
		players.append(make_player(Vector2(37.5, -64), Vector2(spread, -1)))
		players.append(make_player(Vector2(39.5, 70), Vector2(spread, 1)))
	var highest := [-INF]
	# Straight at the cliffs first, then sweeping sideways along them.
	await walk(18.0, players, func(i, bodies):
		for body in bodies:
			if i > 480: body.get_node("TwistPivot").rotation.y += sin(i * 0.012) * 0.02
			highest[0] = maxf(highest[0], body.global_position.y))
	var backstop := PackedVector2Array()
	for wall in level.get_node("NavigationRegion3D/Dressing/Boundary").get_children():
		backstop.append(Vector2(wall.global_position.x, wall.global_position.z))
	for player in players:
		var spot := Vector2(player.global_position.x, player.global_position.z)
		check(Geometry2D.is_point_in_polygon(spot, backstop) and player.global_position.y > WATER_LEVEL, "Player escaped at %s" % player.global_position)
		for i in backstop.size():
			var edge := Geometry2D.get_closest_point_to_segment(spot, backstop[i], backstop[(i + 1) % backstop.size()])
			check(edge.distance_to(spot) > 1.0, "The cliff itself should stop the player at %s" % player.global_position)
	check(highest[0] - 2.0 < HIGHEST_HILL + 1.5, "Nobody should climb the cliffs, reached %.1f" % highest[0])
	for player in players: player.free()
