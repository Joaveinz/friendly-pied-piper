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
	rat = level.get_node("Rat3")
	var near_rat := level.get_node("Rat5") as TownRat
	var far_rat := level.get_node("Rat8") as TownRat
	var distant_rat := level.get_node("Rat2") as TownRat
	for other in get_nodes_in_group("rats"):
		if other in [rat, near_rat, far_rat, distant_rat]:
			# Compare distance alone, keeping the same charm rate for every rat.
			other.personality = TownRat.Personality.COMMON
			other.pause(10)
		else:
			other.queue_free()

	# On the straight road, the nearer rats stand directly in the path of the song.
	player.position = Vector3(20, 2.5, 0)
	near_rat.position = Vector3(21.5, 0.6, 0)
	rat.position = Vector3(24, 0.6, 0)
	far_rat.position = Vector3(27.9, 0.6, 0)
	distant_rat.position = Vector3(11.8, 0.6, 0)
	for frame in 20: await physics_frame
	check(not rat.hears_pipe and rat.enchantment == 0.0, "Silence earns no trust")
	Input.action_press("play_pipe")
	for frame in 30: await physics_frame
	check(rat.state == TownRat.State.LISTEN and not rat.is_following(), "Listen before approaching")
	check(rat.model.basis.y.dot(Vector3.UP) < 0.95 and absf(rat.position.x - 24) < 0.05, "Lift nose and hold still")
	check(near_rat.enchantment > rat.enchantment and rat.enchantment > far_rat.enchantment and far_rat.enchantment > 0.0,
		"Stronger within two metres, normal within five, curious up to eight")
	check(not distant_rat.hears_pipe and distant_rat.enchantment == 0.0, "Beyond eight metres")
	for frame in 45: await physics_frame
	check(near_rat.is_following() and near_rat.enchantment == 1.0, "Nearby rat trusts first")
	check(rat.state == TownRat.State.APPROACH and not rat.is_following() and rat.position.x < 23.6, "Walk closer before following")
	check(far_rat.state == TownRat.State.APPROACH and far_rat.enchantment == TownRat.CURIOSITY, "Distant rat approaches out of curiosity")
	for frame in 45: await physics_frame
	check(rat.state == TownRat.State.FOLLOW and rat.is_following(), "Full trust after sustained playing")
	check(far_rat.enchantment == TownRat.CURIOSITY and not far_rat.is_following(), "Curiosity alone cannot earn full trust")
	Input.action_release("play_pipe")
	for frame in 4: await physics_frame
	check(not rat.hears_pipe and not rat.is_following() and rat.enchantment == 1.0, "Silence stops following but leaves trust intact")
	near_rat.queue_free()
	far_rat.queue_free()
	distant_rat.queue_free()

	var town := level.get_node("NavigationRegion3D/Hameln")
	var bakery := town.get_node("Baker3") as StaticBody3D
	# Parallel seven-metre lines through the solid foundation and through the opening.
	for x in [0.0, -2.0]:
		rat.position = bakery.to_global(Vector3(x, 0.05, 3.5))
		player.position = bakery.to_global(Vector3(x, 2, -3.5))
		rat.velocity = Vector3.ZERO
		rat.enchantment = 0.0
		rat.pause(5)
		for frame in 10: await physics_frame
		Input.action_press("play_pipe")
		for frame in 40: await physics_frame
		check(player.is_playing and rat.is_inside_music_area, "Both sides within music area")
		if x == 0.0:
			check(not rat.hears_pipe and rat.enchantment == 0.0, "Solid wall blocks the song")
			# Hold the same sightline while testing an established follower's grace.
			var behind_wall := player.position
			player.position = bakery.to_global(Vector3(1, 2, 3.5))
			rat.enchantment = 1.0
			rat.listen(0.1)
			player.position = behind_wall
			rat.listen(0.2)
			check(not rat.hears_pipe and rat.is_following(), "Brief obstruction keeps the procession moving")
			rat.listen(TownRat.CORNER_GRACE)
			check(not rat.is_following(), "A wall blocks an established follower after grace expires")
		else:
			check(rat.hears_pipe and rat.enchantment > 0.0, "Song reaches through the low opening")
		Input.action_release("play_pipe")
		for frame in 4: await physics_frame

	var spot := town.get_node("Wagon/Shelter") as Marker3D
	player.position = spot.to_global(Vector3(1.8, 2, 0))
	rat.position = spot.global_position + Vector3.UP * 0.05
	rat.shelter = spot
	rat.enchantment = 0.0
	rat.state = TownRat.State.HIDE
	rat.state_time = 10.0 # A natural peek would be too late for this test.
	for frame in 12: await physics_frame
	Input.action_press("play_pipe")
	for frame in 50: await physics_frame
	check(not rat.hears_pipe and rat.enchantment == 0.0 and rat.state == TownRat.State.HIDE, "Wagon side blocks the song")
	player.position = spot.to_global(Vector3(0, 2, 1.8))
	for frame in 42: await physics_frame
	check(rat.hears_pipe and rat.state == TownRat.State.PEEK and not rat.is_following(), "Coax the rat into the wagon opening")
	for frame in 60: await physics_frame
	check(rat.is_following() and spot.to_local(rat.position).z > 0.9, "Leave cover before following")
	Input.action_release("play_pipe")
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the final note at fixed FPS.
	await process_frame
	print("Enchantment failures: ", failures)
	quit(1 if failures else 0)
