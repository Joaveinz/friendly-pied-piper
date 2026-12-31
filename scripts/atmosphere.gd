extends Node3D

const Tune = preload("res://scripts/pipe_tune.gd")
const BEAT := Tune.EIGHTH * 3
const BANK := Vector3(49, 0, -5)

## Run the town at a chosen time of day. -1 follows actual deliveries.
@export_range(-1, 20) var preview_score := -1

@onready var player := $"../Player"
@onready var music: AudioStreamPlayer = $"../AudioStreamPlayer"
@onready var sun: DirectionalLight3D = $"../DirectionalLight3D"
@onready var world: WorldEnvironment = $"../WorldEnvironment"
@onready var terrain: Terrain3D = $"../NavigationRegion3D/Terrain3D"
@onready var morning := world.environment
@onready var sunlight := sun.light_color
@onready var elevation := sun.rotation.x
@onready var energy := sun.light_energy

var grass: ShaderMaterial = preload("res://assets/terrain/models/grass.tres").duplicate()
@onready var mist := MeshInstance3D.new()
@onready var figure: Node3D = preload("res://assets/models/larry/RiverRoad.glb").instantiate()
@onready var pose := PipePose.new()
@onready var pipe = preload("res://assets/piper/instrument.tscn").instantiate()
@onready var birds := AudioStreamPlayer.new()
@onready var bell := AudioStreamPlayer.new()
@onready var tune := Tune.new()
var score := 0
var finished := false
var pending: Array[int] = []
var delay := 0.0
var release_left := 0.0
var notes_left := 0
var hold := 0.0
var day := 0.0
var haze := 0.0
var still := 0.0


func _ready():
	world.environment = morning.duplicate(true)
	# Give only this valley's tufts a wind control. Don't change the imported material.
	var assets := ResourceLoader.load(terrain.assets.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as Terrain3DAssets
	assets.get_mesh_asset(0).material_override = grass
	terrain.assets = assets
	make_mist()
	make_figure()
	birds.stream = preload("res://assets/story/birds.wav")
	birds.finished.connect(birds.play)
	add_child(birds)
	bell.stream = preload("res://assets/story/bell.wav")
	add_child(bell)
	player.playing_changed.connect(on_playing_changed)
	if preview_score >= 0:
		preview(preview_score)


func make_figure():
	figure.position = BANK
	figure.position.y = terrain.data.get_height(BANK)
	var skeleton := figure.get_node("Armature/Skeleton3D")
	skeleton.get_node("Boxwood pipe").hide()
	skeleton.get_node("Felt hat and plume").mesh = preload("res://assets/story/broken_plume.res")
	# Leave the brass trim and rigid embroidered mantle on this version of the Piper.
	for part in skeleton.get_children():
		if part is MeshInstance3D:
			var wool: StandardMaterial3D = part.get_active_material(0).duplicate()
			wool.albedo_color *= Color(0.47, 0.57, 0.7)
			part.set_surface_override_material(0, wool)
	figure.add_child(pipe)
	pose.pipe = pipe
	skeleton.add_child(pose)
	var glint := OmniLight3D.new()
	glint.position = Vector3(1, 1.9, 0.7)
	glint.light_color = Color("ffb865")
	glint.light_energy = 3.0
	glint.omni_range = 2.3
	figure.add_child(glint)
	figure.hide()
	add_child(figure)
	var animation: AnimationPlayer = figure.get_node("AnimationPlayer")
	animation.play("Idle")
	animation.advance(0.0)
	animation.pause()
	tune.instrument = pipe
	tune.note_started.connect(func(_midi): notes_left -= 1)
	add_child(tune)


func make_mist():
	# A translucent ribbon along the gravel shelf avoids a valley-wide volume pass.
	var strip := QuadMesh.new()
	strip.size = Vector2(58, 4.8)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float density;
void fragment() {
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - ground.z / ground.w;
	vec2 p = UV * vec2(3.0, 0.55);
	float vapour = texture(noise_map, p + vec2(TIME * 0.009, 0.0)).r;
	float bank = smoothstep(0.0, 0.18, min(UV.x, 1.0 - UV.x));
	float height = smoothstep(0.13, 0.55, UV.y + vapour * 0.23) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	ALBEDO = vec3(0.57, 0.69, 0.8);
	ALPHA = density * bank * height * (0.4 + vapour) * smoothstep(0.0, 1.2, gap);
}"""
	material.set_shader_parameter("noise_map", preload("res://assets/terrain/water.tres").get_shader_parameter("foam_noise"))
	mist.mesh = strip
	mist.material_override = material
	mist.position = BANK + Vector3(1.1, 0.85, 0)
	mist.rotation.y = 1.32
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.hide()
	add_child(mist)


func delivered(count: int):
	if count <= score:
		return
	if count >= 19:
		clear_encounters()
		music.silence()
		birds.stop()
	else:
		if score < 5 and count >= 5:
			pending.append(5)
		if score < 8 and count >= 8:
			# One answer for a large procession, never two overlapping flutes.
			pending.erase(5)
			pending.append(8)
		if score < 12 and count >= 12:
			pending.append(12)
			delay = maxf(delay, BEAT)
	score = count


func clear_encounters():
	pending.clear()
	figure.hide()
	tune.stop()
	pipe.voice.stop()
	delay = 0.0
	hold = 0.0
	pose.raise = 0
	release_left = 0.0


func finish():
	if score == 20 and not finished:
		finished = true
		bell.play()


func preview(count: int):
	clear_encounters()
	if count >= 19:
		music.silence()
	elif score >= 19:
		music.play()
	score = count
	figure.visible = count >= 12 and count < 19
	day = count
	haze = float(count >= 11 and count < 19)
	still = float(count >= 19)
	apply_light()


func can_reply() -> bool:
	return score >= 13 and score < 19 and figure.visible and delay <= 0.0 \
		and not tune.is_playing and not player.get("controls_locked")


func reply():
	if can_reply():
		play_phrase(4)


func on_playing_changed(playing: bool):
	# The pipe may come down just before a splash. Exclude forced breaths.
	release_left = 0.0 if playing or player.is_leading else 2 * BEAT


func play_phrase(length: int):
	tune.index = player.pipe_tune.index
	tune.beat = player.pipe_tune.beat
	if length == 2:
		# Retrace the last two sounded notes, including any rest between them.
		var back := length
		while back > 0:
			var note: Array = Tune.TUNE[tune.index]
			if note[0]:
				back -= 1
			tune.beat = posmod(tune.beat - note[1], 6)
			tune.index = posmod(tune.index - 1, Tune.TUNE.size())
	pipe.voice.unit_size = 2.5 if length == 2 else 15.0
	notes_left = length
	tune.start(true)
	delay = BEAT


func update_encounters(delta: float):
	release_left = maxf(0, release_left - delta)
	if tune.is_playing:
		if notes_left == 0 and tune.time_left <= delta:
			tune.stop()
		return
	delay = maxf(0, delay - delta)
	if delay > 0 or pending.is_empty():
		return
	if pending[0] == 12:
		pending.pop_front()
		figure.show()
		hold = BEAT * 2
		delay = BEAT * 3
	elif release_left > 0 and release_left <= BEAT:
		release_left = 0.0
		if not Input.is_action_pressed("play_pipe") and player.pipe_pose.raise == 0:
			play_phrase(2 if pending.pop_front() == 5 else 4)


func _process(delta: float):
	if player.get("controls_locked") and score < 20:
		return
	if score < 10 and not birds.playing:
		birds.play()
	if day != score:
		day = move_toward(day, score, delta * maxf(0.35, (score - day) * 0.8))
		haze = move_toward(haze, float(score >= 11 and score < 19), delta * 0.5)
		still = move_toward(still, float(score >= 19), delta * 0.5)
		apply_light()
	update_encounters(delta)
	if figure.visible:
		var offset: Vector3 = player.global_position - figure.global_position
		figure.rotation.y = atan2(offset.x, offset.z)
		var raised: float = player.pipe_pose.raise
		if tune.is_playing or raised == 1.0:
			hold = BEAT
		hold = maxf(0, hold - delta)
		if raised > pose.raise or tune.is_playing or hold > 0:
			pose.raise = move_toward(pose.raise, 1.0, delta / player.RAISE_TIME)
		else:
			pose.raise = move_toward(pose.raise, raised, delta / player.LOWER_TIME)
		var close := 1.0 - smoothstep(5, 11, offset.length())
		mist.position.x = BANK.x + 1.1 - close * 3.0
		mist.material_override.set_shader_parameter("density", haze * (0.39 + 0.75 * close))


func apply_light():
	music.set_day(day)
	var gold := smoothstep(7, 15, day)
	var low := smoothstep(15, 19, day)
	var dusk := smoothstep(19, 20, day)
	sun.rotation.x = lerpf(elevation, -0.34, gold) + 0.2 * low + 0.17 * dusk
	sun.light_color = sunlight.lerp(Color("ffac64"), gold).lerp(Color("ff804c"), low)
	sun.light_energy = energy * (1.0 - 0.35 * low) * (1.0 - dusk)
	var env := world.environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	var blue: ProceduralSkyMaterial = morning.sky.sky_material
	sky.sky_top_color = blue.sky_top_color.lerp(Color("384f86"), gold).lerp(Color("18234c"), dusk)
	sky.sky_horizon_color = blue.sky_horizon_color.lerp(Color("ffd8a1"), gold).lerp(Color("ed9063"), low).lerp(Color("776b91"), dusk)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.ambient_light_color = morning.ambient_light_color.lerp(Color("879bcf"), gold)
	env.ambient_light_energy = morning.ambient_light_energy - 0.28 * gold - 0.16 * low - 0.26 * dusk
	env.fog_density = morning.fog_density + 0.004 * haze
	env.fog_light_color = morning.fog_light_color.lerp(Color("667ba6"), gold).lerp(Color("343957"), dusk)
	mist.visible = haze > 0
	mist.material_override.set_shader_parameter("density", 0.39 * haze)
	grass.set_shader_parameter("sway", (0.09 - 0.05 * gold) * (1.0 - still))
	birds.volume_db = -55.0 * smoothstep(9, 10, day)
	if day >= 10:
		birds.stop()
