extends SceneTree

# godot --script res://tools/preview_atmosphere.gd
# Left/right steps the score, Tab swaps views, Space drops to rat height.

var atmosphere
var camera := Camera3D.new()
var count := 0
var bank := true
var low := false


func _initialize():
	run.call_deferred()


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	atmosphere = current_scene.get_node("Atmosphere")
	var player := current_scene.get_node("Player")
	player.hide()
	player.set_physics_process(false)
	player.set_process(false)
	player.get_node("PlayHint").hide()
	current_scene.get_node("UserInterface").hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for rat in get_nodes_in_group("rats"):
		rat.set_physics_process(false)
	current_scene.add_child(camera)
	camera.make_current()
	root.window_input.connect(handle_input)
	refresh()


func handle_input(event: InputEvent):
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: count = maxi(count - 1, 0)
			KEY_RIGHT: count = mini(count + 1, 20)
			KEY_TAB: bank = not bank
			KEY_SPACE: low = not low
			KEY_ESCAPE: quit()
			_: return
		refresh()


func refresh():
	atmosphere.preview(count)
	camera.position = Vector3(33, 0.5, -5) if bank else Vector3(1.4, 0.5, 6.7)
	camera.position.y += 0.25 if low else 1.7
	camera.look_at(Vector3(49, 1, -5) if bank else Vector3(1.4, 2.2, -4))
	root.title = "Atmosphere  %d/20  |  Left/Right score  |  Tab river/market  |  Space height  |  Esc exit" % count
