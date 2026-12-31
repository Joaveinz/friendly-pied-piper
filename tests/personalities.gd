extends SceneTree

var player: CharacterBody3D
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func wait_frames(count: int):
	for frame in count: await physics_frame


func run():
	var level := load("res://scenes/Medieval_Town_1.tscn").instantiate() as Node3D
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	# Isolate charm timings and the stall before introducing a loose food clue.
	for food in get_nodes_in_group("rat_food"):
		food.remove_from_group("rat_food")
	player = level.get_node("Player")
	var timid := level.get_node("Rat2") as TownRat
	var greedy := level.get_node("Rat4") as TownRat
	var black := level.get_node("Rat8") as TownRat
	var first := level.get_node("Rat3") as TownRat
	check(get_node_count_in_group("rats") == 12, "Twelve roaming rats")
	check(first.personality == TownRat.Personality.COMMON and first.initial_pause == 4.0, "First market rat")
	for rat in get_nodes_in_group("rats"):
		rat.pause(60)
	await wait_frames(12)
	check_charm([first, timid, greedy, level.get_node("Rat7"), black])
	for rat in get_nodes_in_group("rats"):
		if rat not in [timid, greedy, black]:
			rat.queue_free()
	await check_timid(timid)
	timid.queue_free()
	await check_food(greedy, level.get_node("NavigationRegion3D/Hameln/Orchard/Shelter/Entrance"))
	greedy.queue_free()
	await check_passage(black, level.get_node("NavigationRegion3D/Hameln/Baker3"))
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Personality failures: ", failures)
	quit(1 if failures else 0)


func check_charm(rats: Array[TownRat]):
	# Hold positions fixed so walking into the close range can't skew the timings.
	player.position = Vector3(20, 2.5, 0)
	player.is_leading = true
	player.is_playing = true
	var coats := []
	for i in rats.size():
		var rat := rats[i]
		var fur := rat.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var color: Color = fur.get_active_material(0).albedo_color
		check(color not in coats, "%s has a distinct coat" % rat.name)
		coats.append(color)
		var spawn := rat.position
		rat.position = Vector3(24, 0.67, 0)
		var duration: float = [1.5, 3.0, 2.0, 5.0, 6.0][i]
		rat.listen(duration - 0.05)
		check(not rat.is_following(), "%s waits for its full charm time" % rat.name)
		rat.listen(0.06)
		check(rat.is_following(), "%s charmed at %.1f seconds" % [rat.name, duration])
		var stubborn := rat.personality == TownRat.Personality.STUBBORN
		check(rat.apply_competing_song(0.25) != stubborn and rat.is_following() == stubborn,
			"Only a loyal stubborn rat resists competing music")
		rat.enchantment = 0.5
		check(rat.apply_competing_song(0.25) and rat.enchantment == 0.25, "Partial trust is vulnerable")
		rat.charm_time_override = 4.0
		rat.listen(1.0)
		check(rat.enchantment == 0.5, "Individual charm override")
		rat.charm_time_override = 0.0
		rat.enchantment = 0.0
		rat.corner_time = 0.0
		rat.diversion_cooldown = 0.0
		rat.position = spawn
	player.is_playing = false
	player.is_leading = false


func walk_up(rat: TownRat):
	player.position = rat.position + Vector3(-3.6, 1.85, 0)
	await wait_frames(12)
	Input.action_press("move_right")
	await wait_frames(6)
	Input.action_release("move_right")


func check_timid(rat: TownRat):
	rat.position = Vector3(8, 0.67, 0)
	await walk_up(rat)
	check(rat.state == TownRat.State.FLEE, "A walk within four metres startles a timid rat")
	Input.action_press("play_pipe")
	await wait_frames(320)
	check(rat.is_following(), "A still Piper can coax it out")
	Input.action_release("play_pipe")
	await wait_frames(30)


func check_food(rat: TownRat, fruit: Marker3D):
	player.position = Vector3(-1, 2.5, -6)
	await wait_frames(12)
	Input.action_press("play_pipe")
	await wait_frames(80)
	check(rat.hears_pipe and rat.state == TownRat.State.FORAGE and rat.enchantment == 0.0,
		"Fruit distracts a greedy rat from a distant tune")
	check(rat.flat_distance(rat.position, fruit.global_position) < 0.5, "Rat reached the orchard stall")
	player.position = fruit.global_position + Vector3(1, 2, 0)
	await wait_frames(10)
	check(rat.enchantment > 0.0, "Playing close interrupts the meal")
	await wait_frames(65)
	check(rat.is_following(), "Greedy rat joins the procession")
	Input.action_release("play_pipe")
	await wait_frames(30)

	# Far from the market a food clue can supply its own target.
	var crumb := Marker3D.new()
	root.add_child(crumb)
	crumb.position = Vector3(20, 0.67, 0)
	crumb.add_to_group("rat_food")
	rat.position = Vector3(22, 0.67, 0)
	rat.enchantment = 0.0
	rat.diversion_cooldown = 0.0
	rat.pause(5)
	player.position = Vector3(24.5, 2.5, 0)
	Input.action_press("play_pipe")
	await wait_frames(70)
	check(rat.state == TownRat.State.FORAGE and rat.position.distance_to(crumb.position) < 0.5, "Loose food")
	await wait_frames(190)
	check(rat.is_following(), "A sustained song wins once the meal is over")
	Input.action_release("play_pipe")
	crumb.queue_free()
	await wait_frames(30)


func check_passage(rat: TownRat, bakery: Node3D):
	var court := bakery.get_node("Court") as Marker3D
	var street := bakery.get_node("Street") as Marker3D
	var middle := court.global_position.lerp(street.global_position, 0.5)
	await walk_up(rat)
	check(rat.state == TownRat.State.PASSAGE, "Black rat heads for the passage without a song")
	var crossed := false
	for frame in 300:
		await physics_frame
		if rat.position.distance_to(middle) < 0.5:
			crossed = true
		if rat.state != TownRat.State.PASSAGE:
			break
	check(crossed and street.to_local(rat.position).z > 0.9, "Black rat emerges on the street at %s" % rat.position)
	player.position = street.to_global(Vector3(0, 2, 2.5))
	Input.action_press("play_pipe")
	await wait_frames(250)
	check(rat.is_following(), "Piper can reclaim the black rat at the exit")
	Input.action_release("play_pipe")
