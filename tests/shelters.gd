extends SceneTree

var player: CharacterBody3D
var rat: TownRat
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func run():
	var level := load("res://scenes/Medieval_Town_1.tscn").instantiate() as Node3D
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	player = level.get_node("Player")
	rat = level.get_node("Rat5")
	var second := level.get_node("Rat8") as TownRat
	second.personality = TownRat.Personality.COMMON
	check(get_node_count_in_group("rats") == 12, "Twelve roaming rats")
	for other in get_nodes_in_group("rats"):
		if other != rat and other != second:
			other.queue_free()
	second.position = Vector3(13, 0.67, 10.2)
	second.pause(5)
	rat.pause(5)
	for frame in 10: await physics_frame
	var bakery := level.get_node("NavigationRegion3D/Hameln/Baker3")
	var street := bakery.get_node("Street") as Marker3D
	var court := bakery.get_node("Court") as Marker3D
	# Start at Rat5's actual spawn on the cross street, off-axis to the opening.
	await lure(street, court, false)
	check(court.to_local(second.position).z > 0.85 and second.is_on_floor(), "Both followers emerge into the court")
	second.queue_free()
	await lure(court, street, true)
	await detour(street, court)
	var mouths := get_nodes_in_group("rat_passages")
	check(get_node_count_in_group("rat_shelters") >= 8 + mouths.size(), "Keep stall, wagon and fence shelters alongside passages")
	for spot in get_nodes_in_group("rat_shelters"):
		await enter_and_leave(spot)
	# Walk the rat through every foundation from both sides, with the Piper outside.
	for entry in mouths:
		if entry in [street, court]:
			continue
		var other := entry.get_node(entry.get_meta("other_end")) as Marker3D
		rat.global_position = entry.get_node("Entrance").global_position + Vector3.UP * 0.05
		rat.velocity = Vector3.ZERO
		rat.enchantment = 0.0
		await lure(entry, other, false)
		for frame in 180: await physics_frame
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the birdsong.
	await process_frame
	print("Shelter failures: ", failures)
	quit(1 if failures else 0)


func lure(entry: Marker3D, exit_spot: Marker3D, interrupt: bool):
	player.global_position = exit_spot.to_global(Vector3(0, 2, 0.94))
	rat.pause(5)
	Input.action_press("play_pipe")
	var midway := entry.global_position.lerp(exit_spot.global_position, 0.5)
	var inside := false
	var emerged := false
	for frame in 300:
		await physics_frame
		if rat.global_position.distance_to(midway) < 0.5:
			inside = true
			if interrupt:
				Input.action_release("play_pipe")
		if inside and exit_spot.to_local(rat.global_position).z > 0.9 and rat.state != TownRat.State.PASSAGE:
			emerged = true
			break
	Input.action_release("play_pipe")
	check(inside and emerged and rat.is_on_floor(), "Rat must cross from %s and emerge, ended at %s" % [entry.get_path(), rat.position])
	for frame in 8: await physics_frame


func detour(street: Marker3D, court: Marker3D):
	player.global_position = street.get_node("Entrance").global_position + Vector3.UP * 2
	player.twist_pivot.rotation.y = street.global_rotation.y
	Input.action_press("move_forward")
	for frame in 40: await physics_frame
	var distance := street.to_local(player.global_position).z
	check(distance > 0.8 and distance < 1.0 and player.is_on_wall(), "Foundation stops the Piper")
	for target in [Vector3(15.5, 0, 10), Vector3(15.5, 0, 18.5), court.get_node("Entrance").global_position]:
		for frame in 180:
			await physics_frame
			if rat.flat_distance(player.position, target) < 0.2:
				break
			var offset: Vector3 = target - player.position
			player.twist_pivot.rotation.y = atan2(-offset.x, -offset.z)
		check(rat.flat_distance(player.position, target) < 0.2, "Piper stuck on detour at %s" % player.position)
	Input.action_release("move_forward")


func enter_and_leave(spot: Marker3D):
	var outside: Vector3 = spot.get_node("Entrance").global_position
	rat.global_position = outside + Vector3.UP * 0.05
	rat.velocity = Vector3.ZERO
	rat.pause(2)
	for frame in 10: await physics_frame
	var route := rat.path_to_shelter(spot)
	check(not route.is_empty(), "Reachable entrance at %s" % spot.get_path())
	rat.dash_along(route)
	for frame in 120:
		await physics_frame
		if rat.state == TownRat.State.PAUSE:
			break
	check(rat.global_position.distance_to(spot.global_position) < 0.41, "Enter %s at %s" % [spot.get_path(), rat.position])
	rat.dash_along(rat.find_path(outside + spot.global_basis.z * 0.45))
	for frame in 120:
		await physics_frame
		if rat.state == TownRat.State.PAUSE:
			break
	check(spot.to_local(rat.global_position).z > 1.1 and rat.is_on_floor(), "Leave %s at %s" % [spot.get_path(), rat.position])
