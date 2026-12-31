extends SceneTree

# godot --script res://tools/preview_ending.gd
func _initialize():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var player := current_scene.get_node("Player")
	player.position = Vector3(38, 1.8, 0)
	player.get_node("Skeleton3D").rotation.y = PI / 2
	player.twist_pivot.rotation.y = -PI / 2
	player.pitch_pivot.rotation.x = -0.26
	player.play_hint.hide()
	for rat in get_nodes_in_group("rats") + get_nodes_in_group("nests"):
		if rat.name != "Rat20":
			rat.queue_free()
	var score := current_scene.get_node("UserInterface/ScoreLabel")
	score.score = 19
	score.update_score()
	current_scene.get_node("Atmosphere").preview(19)
	var last := current_scene.get_node("Rat20")
	last.emerge()
	last.position = Vector3(37, 0.4, 1)
	await create_timer(0.25).timeout
	Input.action_press("play_pipe")
	await create_timer(0.85).timeout
	last.position = Vector3(40.5, -0.6, 0.8)
	await create_timer(1.7).timeout
	Input.action_release("play_pipe")
