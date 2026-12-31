extends Node3D

# Fallen apples on the paved approaches. The muddy prints lead back to a home.
const APPLES := {
	"Rat3": Vector2(2.6, 6.2),
	"Rat4": Vector2(-0.9, -5.3),
	"Rat8": Vector2(5.1, 18.3),
	"Rat": Vector2(9.6, -21.0),
	"Rat6": Vector2(-24.4, 15.8),
	"Rat16": Vector2(-17.9, 18.2),
	"Rat11": Vector2(23.2, 0.8),
}
const DIRECTIONS := ["straight ahead", "ahead to the right", "to your right", "behind on the right",
	"behind you", "behind on the left", "to your left", "ahead to the left"]

@onready var player := $"../Player"
@onready var caption := Label.new()
@onready var scratches := AudioStreamPlayer3D.new()


func _ready():
	var trail := make_trail()
	var paving: float = $"../NavigationRegion3D/HighStreet".position.y
	for home in APPLES:
		var spot: Vector2 = APPLES[home]
		var food := MeshInstance3D.new()
		food.mesh = trail
		food.visibility_range_end = 24
		add_child(food)
		food.add_to_group("rat_food")
		food.position = Vector3(spot.x, paving + 0.005, spot.y)
		var target: Vector3 = get_parent().get_node(home).global_position
		target.y = food.global_position.y
		food.look_at(target)

	caption.name = "Listening"
	caption.position = Vector2(40, 64)
	caption.add_theme_font_size_override("font_size", 28)
	caption.add_theme_constant_override("outline_size", 8)
	caption.add_theme_color_override("font_color", Color("ffedc3"))
	caption.hide()
	$"../UserInterface".add_child(caption)
	scratches.stream = make_scratches()
	scratches.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(scratches)
	set_process(false)


func _unhandled_input(event: InputEvent):
	if event.is_action_pressed("listen") and can_listen():
		caption.show()
		set_process(true)


func can_listen() -> bool:
	return not player.get("controls_locked") and not player.is_pointer_released and not player.is_playing \
		and not Input.is_action_pressed("play_pipe") \
		and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless")


func _process(_delta):
	if not Input.is_action_pressed("listen") or not can_listen():
		caption.hide()
		scratches.stop()
		set_process(false)
		return
	var nearest := INF
	var sound := Vector3.ZERO
	for rat: TownRat in get_tree().get_nodes_in_group("rats"):
		# Lowering the pipe stops following immediately. Ignore the settled
		# procession through its grace period so it doesn't mask a loose rat.
		if not rat.is_alive or rat.enchantment >= 1.0:
			continue
		var distance := rat.flat_distance(player.global_position, rat.global_position)
		if distance < nearest:
			nearest = distance
			sound = rat.global_position
	if nearest == INF:
		caption.text = "All quiet"
		scratches.stop()
		return
	var local: Vector3 = player.twist_pivot.to_local(sound)
	var direction := roundi(atan2(local.x, -local.z) / (PI / 4.0))
	var strength := "Close" if nearest <= 5 else ("Soft" if nearest <= 12 else "Faint")
	caption.text = "%s scratching · %s" % [strength, DIRECTIONS[direction]]
	scratches.global_position = sound
	scratches.volume_db = -5.0 - minf(nearest, 18.0)
	if not scratches.playing:
		scratches.play()


# Three short scrapes with a pause. Use a local seed so listening never changes rat behaviour.
func make_scratches() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1284
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 16000
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = 24000
	var samples := PackedByteArray()
	samples.resize(wave.loop_end * 2)
	for start in [0, 1800, 4600]:
		var noise := 0.0
		for i in 1050:
			noise = lerpf(noise, rng.randf_range(-1, 1), 0.5)
			samples.encode_s16((start + i) * 2, int(26000 * noise * sin(PI * i / 1050)))
	wave.data = samples
	return wave


func make_trail() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	tool.set_material(paint)
	# Red skin at either end, a chewed waist, stem and scattered scraps.
	var skin := Color("cf3522")
	var flesh := Color("ffdf91")
	var mud := Color("48291e")
	oval(tool, Vector3(0, 0.04, 0), Vector3(0.13, 0.05, 0.12), skin)
	oval(tool, Vector3(0.01, 0.14, 0), Vector3(0.063, 0.128, 0.06), flesh)
	oval(tool, Vector3(0, 0.228, 0), Vector3(0.125, 0.048, 0.125), skin)
	oval(tool, Vector3(0, 0.285, 0), Vector3(0.014, 0.066, 0.014), mud)
	oval(tool, Vector3(0.052, 0.31, 0), Vector3(0.068, 0.018, 0.037), Color("659139"))
	for crumb in [Vector3(-0.16, 0.02, 0.04), Vector3(0.13, 0.02, -0.15), Vector3(-0.2, 0.02, -0.23)]:
		oval(tool, crumb, Vector3(0.04, 0.025, 0.032), flesh)
	for i in 7:
		var pad := Vector3(0.1 * sin(i * 0.8) + (0.07 if i % 2 else -0.07), 0, -0.4 - i * 0.35)
		oval(tool, pad, Vector3(0.066, 0.004, 0.06), mud)
		for toe in [-1, 0, 1]:
			oval(tool, pad + Vector3(0.064 * toe, 0, -0.11 + 0.03 * absf(toe)), Vector3(0.027, 0.004, 0.039), mud)
	tool.index()
	return tool.commit()


func oval(tool: SurfaceTool, at: Vector3, size: Vector3, color: Color):
	var shape := SphereMesh.new()
	shape.radial_segments = 8
	shape.rings = 3
	var arrays := shape.get_mesh_arrays()
	tool.set_color(color.srgb_to_linear())
	for i in arrays[Mesh.ARRAY_INDEX]:
		tool.set_normal((arrays[Mesh.ARRAY_NORMAL][i] / size).normalized())
		tool.add_vertex(at + 2.0 * size * arrays[Mesh.ARRAY_VERTEX][i])
