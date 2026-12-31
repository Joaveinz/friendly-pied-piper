extends SceneTree

var failures := 0
var player: CharacterBody3D
var atmosphere
var rival
var lead: TownRat
var tail: TownRat
var stubborn: TownRat


func _initialize():
	create_timer(90).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func wait(seconds: float):
	for frame in ceili(seconds * 60): await physics_frame


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	atmosphere = current_scene.get_node("Atmosphere")
	rival = current_scene.get_node("Rival")
	lead = current_scene.get_node("Rat3")
	tail = current_scene.get_node("Rat5")
	stubborn = current_scene.get_node("Rat7")
	for rat in get_nodes_in_group("rats"):
		if rat not in [lead, tail, stubborn]:
			rat.queue_free()
	await wait(0.3)
	await first_reply()
	await take_cover()
	await protected_states()
	await bank_and_recovery()
	await last_walk()
	Input.action_release("play_pipe")
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Rival failures: ", failures)
	quit(1 if failures else 0)


func gather(score: int):
	Input.action_release("play_pipe")
	atmosphere.preview(12)
	await wait(0.5)
	player.position = Vector3(24, 2.5, 0)
	player.air = player.PLAY_TIME
	player.breath_left = 0.0
	var z := -0.8
	for rat in [lead, tail, stubborn]:
		rat.position = Vector3(23, 0.67, z)
		rat.velocity = Vector3.ZERO
		rat.pause(10)
		rat.recovery_time = 0.0
		rat.enchantment = 1.0
		z += 0.8
	atmosphere.preview(score)
	Input.action_press("play_pipe")


func first_reply():
	await gather(13)
	await wait(4)
	check(rival.targets.is_empty() and not atmosphere.tune.is_playing, "A short phrase draws no answer")
	await wait(1.1)
	check(rival.warning > 0 and rival.breath.playing and not atmosphere.tune.is_playing, "Inhale before the answer")
	check(rival.targets == [tail] and lead.is_following() and stubborn.is_following(), "One exposed follower at thirteen")
	var offset: Vector3 = atmosphere.figure.global_position - tail.position
	check(tail.model.basis.y.dot(Vector3.UP) < 0.9 and absf(angle_difference(tail.root_node.rotation.y, atan2(offset.x, offset.z))) < 0.2,
		"The rat lifts its nose and turns toward the other Piper")
	var start := tail.position
	await wait(1.4)
	check(atmosphere.tune.is_playing and not tail.is_following() and tail.position.distance_to(start) < 0.5, "First reply only distracts")
	await wait(3)
	check(tail.is_following(), "Close playing wins the first follower back")


func take_cover():
	await gather(18)
	await wait(3.2)
	check(rival.targets.size() == 2 and not stubborn.rival_call.is_finite(), "Earlier warning for several rats, stubborn stays loyal")
	Input.action_release("play_pipe")
	# The covered well stands between this spot and the far bank.
	lead.position = Vector3(-3, 0.67, 0)
	lead.velocity = Vector3.ZERO
	await wait(0.3)
	check(not lead.rival_call.is_finite() and lead.enchantment == 1.0, "A wall breaks the warning immediately")
	await wait(1)
	check(lead.enchantment == 1.0 and tail.state == TownRat.State.DISTRACTED, "Only the exposed tail loses trust")


func protected_states():
	await gather(18)
	await wait(2)
	player.air = 0.05
	await wait(1.2)
	check(player.is_leading and not player.is_playing and rival.warning == 0, "A held breath adds no playing time")
	await wait(1.9)
	check(rival.targets.size() == 2, "The phrase resumes after the breath")
	# Preserve the state each rat entered during the warning until the answer lands.
	lead.set_physics_process(false)
	tail.set_physics_process(false)
	lead.state = TownRat.State.PASSAGE
	tail.state = TownRat.State.FLEE
	await wait(1.5)
	check(lead.state == TownRat.State.PASSAGE and tail.state == TownRat.State.FLEE
		and lead.enchantment == 1.0 and tail.enchantment == 1.0, "A reply cannot interrupt a passage or flight")
	lead.set_physics_process(true)
	tail.set_physics_process(true)


func bank_and_recovery():
	await gather(14)
	await wait(6.2)
	check(atmosphere.tune.is_playing and tail.state == TownRat.State.DISTRACTED and lead.state == TownRat.State.DISTRACTED,
		"Fourteen pulls exposed followers away even with the pipe still up")
	check(stubborn.is_following(), "Stubborn follower ignores a full reply")
	await wait(4)
	for rat in [lead, tail]:
		check(rat.is_alive and rat.state == TownRat.State.DISTRACTED and rat.position.distance_to(rival.BANK) < 1.5,
			"%s waits on the bank at %s" % [rat.name, rat.position])
	# A last-frame overlap must not count as the player's delivery.
	current_scene._on_death_area_body_entered(lead)
	check(current_scene.counter.score == 0, "The rival cannot deliver rats")
	player.position = Vector3(31, 2.5, -1.5)
	await wait(0.6)
	check(lead.hears_pipe and not lead.is_following(), "Ordinary earshot is too far for recovery")
	await wait(8)
	check(not lead.is_following() and lead.position.distance_to(rival.BANK) < 1.5, "Distant playing cannot interrupt the wait")
	player.position = Vector3(31, 2.5, -5)
	await wait(0.7)
	check(lead.is_following() and tail.is_following(), "A close tune recovers both in the break")
	await wait(3)
	check(rival.targets.is_empty() and lead.is_following() and tail.is_following(), "Grace starts on recovery, even after a long search")


func last_walk():
	await gather(18)
	await wait(3.2)
	check(rival.warning > 0, "Final warning started")
	atmosphere.delivered(19)
	await wait(0.2)
	check(not rival.breath.playing and rival.targets.is_empty() and not tail.rival_call.is_finite(), "Nineteen cancels a pending reply")
	Input.action_release("play_pipe")
	var last: TownRat = current_scene.get_node("Rat20")
	last.emerge()
	var square := last.position
	await wait(12)
	check(last.position.distance_to(square) < 0.3 and not last.is_following(), "Last rat waits in the square")
	player.position = Vector3(7, 2.5, 1.6)
	await wait(0.2)
	Input.action_press("play_pipe")
	for i in 40:
		await physics_frame
		if last.hears_pipe:
			break
	check(last.is_following() and last.hears_pipe, "First audible note earns full trust even beyond five metres")
	await wait(6)
	check(not atmosphere.tune.is_playing and not rival.warning and last.is_following(), "An uninterrupted last walk")
