extends CanvasLayer

@onready var player := $"../Player"
@onready var atmosphere := $"../Atmosphere"
@onready var ending: Label = $Ending
@onready var music: AudioStreamPlayer = $Music
var rat
var sequence


func _ready():
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	player.set_playing(false)
	player.play_hint.hide()
	$"../UserInterface".hide()
	atmosphere.music.silence()
	var intro := create_tween()
	intro.tween_property(player.pipe_pose, "raise", 0.0, player.LOWER_TIME)
	intro.tween_callback(atmosphere.finish)
	intro.tween_property($Black, "modulate:a", 1.0, 1.0)
	intro.tween_callback(music.play)
	intro.tween_property(ending, "modulate:a", 1.0, 0.8)
	intro.tween_interval(10.0)
	await intro.finished

	var slow := create_tween().set_parallel()
	slow.tween_property(music, "pitch_scale", 0.53, 8.0)
	slow.tween_property(music, "volume_db", -14.0, 8.0)
	await replace_text(ending.text.get_slice(" Peace", 0), 1.3)
	await replace_text(ending.text.get_slice(". ", 1), 1.3)
	for i in 3:
		await replace_text("Hameln is saved.", 1.55, true)
	music.stop()
	await replace_text("Hameln is hungry.", 2.4)
	ending.hide()
	atmosphere.bell.stop()
	await get_tree().create_timer(0.85).timeout
	var claws := $"../RatClues".scratches as AudioStreamPlayer3D
	claws.play()
	await get_tree().create_timer(0.6).timeout
	claws.stop()
	transform_player()


func replace_text(line: String, seconds: float, toll := false):
	var fade := create_tween()
	fade.tween_property(ending, "modulate:a", 0.0, 0.23)
	await fade.finished
	ending.text = line
	if toll:
		atmosphere.bell.play()
	var reveal := create_tween()
	reveal.tween_property(ending, "modulate:a", 1.0, 0.25)
	reveal.tween_interval(seconds)
	await reveal.finished


func transform_player():
	player.hide()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	rat = preload("res://scenes/escape_rat.tscn").instantiate()
	get_parent().add_child(rat)
	sequence = preload("res://scripts/transformation.gd").new()
	sequence.name = "Transformation"
	sequence.handoff.connect(give_control, CONNECT_ONE_SHOT)
	get_parent().add_child(sequence)
	$Black.hide()


func give_control():
	rat.take_control(sequence.camera)
	# Only the low strings return beneath the stranger's pipe.
	atmosphere.music.volume_db = -14.0
	atmosphere.music.play()
	# Ease into moonlight as the rat leaves the pool of light at the stall.
	atmosphere.sun.rotation = Vector3(-0.9, -1.1, 0)
	atmosphere.sun.light_color = Color("96bfff")
	create_tween().tween_property(atmosphere.sun, "light_energy", 0.35, 2)
	$Objective.modulate.a = 0
	$Objective.show()
	var objective := create_tween()
	objective.tween_property($Objective, "modulate:a", 1.0, 0.65)
	objective.tween_interval(4)
	objective.tween_property($Objective, "modulate:a", 0.0, 1.0)
	objective.tween_callback($Objective.hide)


func _unhandled_input(event: InputEvent):
	if not rat or not rat.controlled:
		return
	if event.is_action_pressed("ui_cancel"):
		$Menu.visible = not $Menu.visible
	elif $Menu.visible and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		$Menu.hide()
	else:
		return
	rat.pointer_released = $Menu.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if $Menu.visible else Input.MOUSE_MODE_CAPTURED
	get_viewport().set_input_as_handled()


func _on_play_again_pressed():
	get_tree().change_scene_to_file("res://scenes/main.tscn")
