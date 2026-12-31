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


func wait_for(state: TownRat.State, frames: int):
	for frame in frames:
		await physics_frame
		if rat.state == state:
			return
	check(false, "Expected %s, got %s at %s" % [TownRat.State.keys()[state], TownRat.State.keys()[rat.state], rat.position])


func run():
	var level := load("res://scenes/Medieval_Town_1.tscn").instantiate() as Node3D
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	player = level.get_node("Player")
	rat = level.get_node("Rat3")
	var second := level.get_node("Rat5") as TownRat
	check(get_node_count_in_group("rats") == 12, "Twelve roaming rats")
	for other in get_nodes_in_group("rats"):
		if other != rat and other != second:
			other.queue_free()
	second.pause(30)
	for frame in 180: await physics_frame
	check(rat.state == TownRat.State.PAUSE and rat.position.distance_to(rat.home) < 0.2, "First rat waits near spawn")
	Input.action_press("move_right")
	for frame in 20: await physics_frame
	Input.action_release("move_right")
	check(rat.state == TownRat.State.ALERT and rat.position.distance_to(rat.home) < 0.2, "Walk up to the first rat")
	check(rat.model.basis.y.dot(Vector3.UP) < 0.95, "Alert rat lifts its nose")
	Input.action_press("play_pipe")
	await wait_for(TownRat.State.FOLLOW, 150)
	Input.action_release("play_pipe")
	for frame in 5: await physics_frame

	rat.pause(5)
	Input.action_press("ui_accept")
	for frame in 15: await physics_frame
	Input.action_release("ui_accept")
	check(not player.is_on_floor() and rat.state == TownRat.State.ALERT, "Takeoff alone must not frighten the rat")
	await wait_for(TownRat.State.FLEE, 60)
	check(player.is_on_floor(), "Landing triggers flight")
	await wait_for(TownRat.State.HIDE, 240)
	var under_cover := rat.position
	check(under_cover.distance_to(rat.shelter.global_position) < 0.45, "Inside the chosen shelter")
	Input.action_press("play_pipe")
	for frame in 45: await physics_frame
	check(player.is_playing and rat.is_inside_music_area and not rat.is_following(), "Frightened rat stays under cover")
	await wait_for(TownRat.State.PEEK, 60)
	await wait_for(TownRat.State.FOLLOW, 300)
	check(rat.position.distance_to(under_cover) > 0.6, "Steps outside before following again")
	Input.action_release("play_pipe")
	for frame in 5: await physics_frame

	# Opposite sides of the courtyard fence.
	await place(Vector3(7.6, 0.67, 24.2), Vector3(7.1, 2.5, 22.4))
	await sprint()
	check(rat.state == TownRat.State.PAUSE, "Running behind a fence does not alarm the rat")

	# Start just inland of the automatic river retreat, then sprint from town.
	second.position = Vector3(33, 0.67, 1.2)
	await place(Vector3(33, 0.67, 0), Vector3(30, 2.5, 0))
	for runner in [rat, second]:
		check(runner.state in [TownRat.State.PAUSE, TownRat.State.ALERT] and not runner.is_near_river(runner.position),
			"Rats should not already be fleeing the river")
	await sprint()
	await wait_for(TownRat.State.FLEE, 2)
	check(second.state == TownRat.State.FLEE and second.shelter != rat.shelter, "Two rats choose separate openings")
	var reached_cover := {}
	for frame in 600:
		await physics_frame
		for runner in [rat, second]:
			if not is_instance_valid(runner) or not runner.is_alive or runner.is_near_river(runner.position):
				check(false, "Frightened rat approached the water")
				quit(1)
				return
			if runner.state == TownRat.State.HIDE:
				reached_cover[runner.name] = true
		if reached_cover.size() == 2:
			break
	check(reached_cover.size() == 2, "Both rats should reach inland shelter, got %s" % [reached_cover.keys()])
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the birdsong.
	await process_frame
	print("Wary rat failures: ", failures)
	quit(1 if failures else 0)


func place(at: Vector3, piper: Vector3):
	player.position = piper
	rat.position = at
	rat.velocity = Vector3.ZERO
	rat.pause(5)
	for frame in 20: await physics_frame


func sprint():
	Input.action_press("move_right")
	Input.action_press("sprint")
	for frame in 6: await physics_frame
	check(player.velocity.x > player.SPEED, "Piper sprint at %s, velocity %s" % [player.position, player.velocity])
	Input.action_release("sprint")
	Input.action_release("move_right")
