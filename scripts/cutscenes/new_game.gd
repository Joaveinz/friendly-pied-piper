extends CanvasLayer

@onready var town := get_parent()
@onready var player := $"../Player"
@onready var mix := $Opening/Mix


func _ready():
	_set_playable(false)
	# Avoid drawing the 3D town behind opaque paintings. Warm up before the dissolve.
	get_viewport().disable_3d = true
	$Opening.cue_started.connect(_on_cue)
	$Opening.completed.connect(_enter_market)


func _on_cue(id: StringName, _start: float, _end: float):
	if id == &"boots":
		get_viewport().disable_3d = false


func _exit_tree():
	get_viewport().disable_3d = false


func _set_playable(active: bool):
	player.controls_locked = not active
	player.get_node("PlayHint").visible = active
	town.get_node("UserInterface").visible = active
	for rat in get_tree().get_nodes_in_group("rats"):
		rat.set_physics_process(active)


func _enter_market(skipped: bool):
	# The player's normal press lock counts down only once the button is up.
	get_viewport().disable_3d = false
	_set_playable(true)
	town.get_node("AudioStreamPlayer").play()
	if not skipped and mix.playing:
		# The last three seconds of the mix carry the birds into the market.
		await mix.finished
	queue_free()
