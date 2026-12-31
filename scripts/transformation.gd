extends Node3D

signal handoff

const RAT = preload("res://scenes/rat_model.tscn")
const GRAIN = preload("res://assets/story/grain.wav")
const RUSTLE = preload("res://assets/story/rustle.wav")
const START := Vector3(0, 0.03, 0.68)
const POOL := Vector3(0, 0.022, 1.135)
const TAPS := [0.72, 1.09, 1.31]

var shot := 0
var camera := Camera3D.new()
var look := Vector2.ZERO
var elapsed := 0.0
var tap := 0
var shaft := MeshInstance3D.new()
var scratch := false
var brush := false
var kernel := Node3D.new()
var glint := SpotLight3D.new()
var paw := Node3D.new()
var feather := Node3D.new()
var water := ShaderMaterial.new()
var reflection := SubViewport.new()
var neck: Skeleton3D
var head: int
var rest: Transform3D
var stranger := preload("res://assets/models/larry/RiverRoad.glb").instantiate()
var pose := PipePose.new()
var tune := preload("res://scripts/pipe_tune.gd").new()
var follower := Node3D.new()
@onready var rat: CharacterBody3D = $"../EscapeRat"


func _ready():
	# Stage the entire sequence in the shelter's frame, facing out along +Z.
	global_transform = $"../NavigationRegion3D/Hameln/Harvest".global_transform
	rat.global_transform = global_transform.translated_local(START)
	camera.near = 0.01
	camera.attributes = CameraAttributesPractical.new()
	add_child(camera)
	camera.make_current()
	make_stall()
	make_puddle()
	make_stranger()
	add_child(follower)
	follower.add_child(RAT.instantiate())
	follower.scale = Vector3.ONE * 0.58
	follower.hide()
	grain(0.0)


func _input(event):
	if shot == 3 and event is InputEventMouseMotion:
		look = (look + event.relative * 0.003).clamp(Vector2(-0.68, -0.28), Vector2(0.68, 0.28))


func _process(delta):
	elapsed += delta
	if elapsed < 2.6:
		grain(elapsed)
	elif elapsed < 6.2:
		market(elapsed - 2.6)
	elif elapsed < 11.2:
		puddle(elapsed - 6.2)
	elif elapsed < 14.5:
		passing(elapsed - 11.2)
	else:
		settle(elapsed - 14.5)


func frame(eye: Vector3, target: Vector3, fov: float):
	camera.position = eye
	camera.look_at(to_global(target))
	camera.fov = fov


func sound(stream: AudioStream, db := 0.0, pitch := 1.0):
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func grain(t: float):
	shot = 1
	var focus := smoothstep(0.0, 2.6, t)
	frame(Vector3(0.005, 0.079, 0.365 + 0.025 * focus), Vector3(0, 0.048, 0.63), 28)
	camera.attributes.dof_blur_far_enabled = true
	camera.attributes.dof_blur_far_distance = 0.31
	camera.attributes.dof_blur_far_transition = 0.28
	camera.attributes.dof_blur_amount = 0.34
	# Grain.wav has a 65 ms lead-in. Land each smaller arc on its own tick.
	if tap < TAPS.size() and t >= TAPS[tap] - 0.065:
		sound(GRAIN, -5.0 * tap, 1.0 + 0.07 * tap)
		tap += 1
	var bounce := 0.0
	var roll := 0.0
	for i in TAPS.size():
		var start: float = 0.16 if i == 0 else TAPS[i - 1]
		var u := inverse_lerp(start, TAPS[i], t)
		bounce += maxf(0.0, 4 * u * (1 - u)) * [0.045, 0.029, 0.018][i]
		roll += clampf(u, 0, 1) * PI
	kernel.position = Vector3(0.116 - 0.162 * smoothstep(0.0, 1.64, t), 0.041 + bounce, 0.63)
	kernel.rotation = Vector3(0.43, -0.21, roll)


func market(t: float):
	if shot != 2:
		shot = 2
		shaft.show()
		glint.position = Vector3(0.35, 1.34, 1.26)
		glint.look_at(to_global(Vector3(1.12, 0.54, 1.15)))
		glint.spot_range = 1.95
		glint.spot_angle = 58
		glint.light_color = Color("afcdff")
		glint.light_energy = 1.1
		camera.attributes.dof_blur_far_enabled = false
		sound(RUSTLE)
		paw.show()
	var move := smoothstep(0.0, 3.4, t)
	var down := smoothstep(1.56, 3.45, t)
	var eye := Vector3(0.04, 0.092 + 0.09 * move, 0.32 + 0.32 * move + 0.125 * sin(PI * move))
	var target := Vector3(0.74 * sin(PI * move), 0.23 + 0.38 * sin(PI * move), 1.08)
	frame(eye, target.lerp(Vector3(0, 0.038, 0.862), down), 62)
	var reach := smoothstep(2.45, 3.12, t)
	paw.position = Vector3(-0.18 + 0.11 * reach, 0.038 + 0.04 * sin(PI * reach), 0.51 + 0.29 * reach)
	if t >= 3.0 and not scratch:
		var claws: AudioStreamWAV = $"../RatClues".scratches.stream.duplicate()
		claws.loop_mode = AudioStreamWAV.LOOP_DISABLED
		sound(claws, -9, 1.35)
		scratch = true


func puddle(t: float):
	if shot != 3:
		shot = 3
		paw.hide()
		shaft.hide()
		glint.hide()
		reflection.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		water.set_shader_parameter("face", 1.0)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var lean := smoothstep(0.0, 1.35, t)
	var eye := Vector3(0, 0.46 - 0.05 * lean, 0.915 + 0.043 * lean)
	frame(eye, POOL + Vector3(-look.x * 0.105, 0, -look.y * 0.095 - 0.035), 58)
	# Turn the head around its own joint, in the portrait camera's axes.
	var turn := Basis.from_euler(Vector3(look.y + 0.035 * sin(t * 3), 0.85 * look.x - 0.15, 0))
	var bone := neck.global_basis
	neck.set_bone_global_pose(head, Transform3D(bone.inverse() * turn * bone * rest.basis, rest.origin))


func passing(t: float):
	if shot != 4:
		shot = 4
		water.set_shader_parameter("face", 0.0)
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		sound(preload("res://assets/story/boots.wav"))
		stranger.show()
		feather.show()
		var walk: AnimationPlayer = stranger.get_node("AnimationPlayer")
		walk.play("Walking")
		# The leading heel plants 35% into this cycle, then every 0.70s.
		walk.speed_scale = walk.current_animation_length / 1.4
		walk.seek(walk.current_animation_length * 0.25, true)
	var drift := smoothstep(1.25, 2.95, t)
	frame(Vector3(0, 0.087 + 0.16 * drift, 0.836),
		Vector3(lerpf(-0.16 + 0.37 * sin(PI * t / 2.1), -0.18, drift), 0.142 - 0.11 * drift, 1.58 - 0.46 * drift), 39)
	stranger.position = Vector3(-0.81, 0.016, 1.485) + stranger.basis.z * minf(t, 2.75) * 1.24
	if t >= 0.87 and not brush:
		sound(RUSTLE, -1)
		brush = true
	feather.position = Vector3(-0.223 + 0.073 * sin(drift * TAU), 0.026 + 0.55 * (1 - drift), 1.12)
	feather.rotation = Vector3(0.31 * sin(drift * TAU), 0.35 + 2.6 * (1 - drift), 0.53 * sin(3 * PI * drift))
	pose.raise = smoothstep(2.08, 2.65, t)
	if t >= 2.65 and not tune.is_playing:
		stranger.get_node("AnimationPlayer").play("Idle", 0.22)
		tune.start()


func settle(t: float):
	if shot != 5:
		shot = 5
		rat.show()
		follower.show()
	var ease := smoothstep(0, 2.45, t)
	frame(START + Vector3(0.24 * (1 - ease), 0.27 + 0.08 * ease, -0.53 - 0.07 * ease),
		START + Vector3(0.1 * (1 - ease), 0.13, 0.35), 65)
	var step := clampf(t - 1.05, 0, 2.45)
	var run: AnimationPlayer = follower.get_node("Sketchfab_Scene/AnimationPlayer")
	follower.rotation.y = lerpf(-0.96, 0.16, smoothstep(0.22, 1.1, t)) + 0.98 * smoothstep(0.28, 1.52, step)
	follower.position = Vector3(0.37 + 0.62 * step * smoothstep(0.05, 2.45, step), 0.029, 0.93 + 1.12 * step - 0.21 * step * step)
	if step > 0 and not run.is_playing():
		run.play("Run")
		run.speed_scale = 0.57
	if t >= 3.5:
		run.pause()
		set_process(false)
		set_process_input(false)
		handoff.emit()


func prop(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.material_override = material
	parent.add_child(item)
	return item


func paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 24
	shape.rings = 12
	var part := prop(parent, shape, at, paint(color))
	part.scale = size
	return part


func make_stall():
	# Use just the top strip of the town's timber atlas.
	for i in 6:
		var plank := BoxMesh.new()
		plank.size = Vector3(1.2, 0.016, 0.143)
		var oak := paint(Color("d5ad89") if i % 2 == 0 else Color("efcc9c"))
		oak.albedo_texture = preload("res://assets/town/WoodTrim.jpg")
		oak.uv1_scale = Vector3(0.38, 0.065, 1)
		oak.uv1_offset = Vector3(i * 0.28, i * 0.034, 0)
		prop(self, plank, Vector3(0, 0.024, 0.074 + 0.145 * i), oak)
	add_child(glint)
	glint.position = Vector3(-0.165, 0.17, 0.48)
	glint.look_at(to_global(Vector3(0, 0.04, 0.63)))
	glint.spot_range = 0.5
	glint.spot_angle = 34
	glint.light_energy = 0.15
	glint.light_color = Color("ffdf92")
	glint.shadow_enabled = true
	add_child(kernel)
	for side in [-1, 1]:
		var husk := oval(kernel, Vector3(0, 0.0026 * side, 0), Vector3(0.046, 0.012, 0.016), Color(2.0, 1.75, 1.3))
		husk.rotation.z = 0.015 * side
		var surface := husk.material_override as StandardMaterial3D
		surface.albedo_texture = preload("res://assets/town/WoodTrim.jpg")
		surface.uv1_scale = Vector3(0.82, 0.18, 1)
	oval(kernel, Vector3(0.016, 0, 0), Vector3(0.016, 0.007, 0.01), Color("d8a053"))
	add_child(paw)
	paw.hide()
	var wrist := oval(paw, Vector3(-0.075, 0.016, -0.096), Vector3(0.073, 0.06, 0.24), Color.WHITE)
	wrist.rotation.y = 0.63
	wrist.material_override.albedo_texture = preload("res://assets/rat_animated/textures/material_baseColor.png")
	wrist.material_override.uv1_scale = Vector3(0.27, 0.26, 1)
	wrist.material_override.uv1_offset = Vector3(0.18, 0.27, 0)
	oval(paw, Vector3.ZERO, Vector3(0.072, 0.03, 0.063), Color("c68b78"))
	for i in 4:
		var finger := Vector3((i - 1.5) * 0.017, 0.002, 0.038 - absf(i - 1.5) * 0.01)
		oval(paw, finger, Vector3(0.017, 0.016, 0.05), Color("e7ad90")).rotation.y = finger.x * 9
		oval(paw, finger + Vector3(finger.x * 0.22, -0.002, 0.026), Vector3(0.01, 0.011, 0.022), Color("ffe4bd"))
	for i in 2:
		var box := preload("res://assets/models/MedievalAssets/Box01/Box01.glb").instantiate()
		add_child(box)
		box.position = Vector3(1.12, 0.02 + 0.74 * i, 1.24)
		box.rotation.y = -0.15 + i * 0.33
	var moon := SpotLight3D.new()
	add_child(moon)
	moon.position = Vector3(0.68, 1.95, 1.8)
	moon.look_at(to_global(Vector3(-0.1, 0, 0.84)))
	moon.light_color = Color("85baff")
	moon.spot_range = 4.0
	moon.spot_angle = 34.0
	moon.light_energy = 2.6
	moon.shadow_enabled = true
	var lamp := OmniLight3D.new()
	add_child(lamp)
	lamp.position = Vector3(-0.48, 0.405, 0.91)
	lamp.light_color = Color("ffb458")
	lamp.light_energy = 0.29
	lamp.omni_range = 1.85

	# A narrow, feathered strip of blue light through the drifting dust.
	var haze := GradientTexture2D.new()
	haze.gradient = Gradient.new()
	haze.gradient.colors = PackedColorArray([Color("adcaff30"), Color("adcaff00")])
	haze.fill = GradientTexture2D.FILL_RADIAL
	haze.fill_from = Vector2(0.5, 0.5)
	haze.fill_to = Vector2(1, 0.5)
	var beam := paint(Color.WHITE)
	beam.albedo_texture = haze
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft.mesh = QuadMesh.new()
	shaft.mesh.size = Vector2(0.68, 2.25)
	shaft.material_override = beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = Vector3(0.29, 0.85, 1.245)
	shaft.rotation = Vector3(0, PI, 0.35)
	shaft.hide()
	add_child(shaft)
	var dust := CPUParticles3D.new()
	add_child(dust)
	dust.position = Vector3(0.27, 0.81, 1.31)
	dust.amount = 158
	dust.lifetime = 5
	dust.preprocess = 5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.31, 0.48, 0.22)
	dust.gravity = Vector3(0.008, -0.018, 0)
	dust.scale_amount_min = 0.001
	dust.scale_amount_max = 0.005
	dust.mesh = SphereMesh.new()
	dust.mesh.radial_segments = 5
	dust.mesh.rings = 2
	dust.mesh.material = paint(Color("ffedba"))
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func make_puddle():
	# Only render the portrait during the interactive shot. No second town pass.
	reflection.size = Vector2i(640, 640)
	reflection.own_world_3d = true
	reflection.transparent_bg = true
	reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(reflection)
	var model := RAT.instantiate()
	reflection.add_child(model)
	neck = model.find_child("Skeleton3D", true, false)
	head = neck.find_bone("Bone.002_07")
	rest = neck.get_bone_global_pose(head)
	var lens := Camera3D.new()
	reflection.add_child(lens)
	lens.position = Vector3(0, 0.13, 0.79)
	lens.fov = 46
	for side in [-1, 1]:
		var light := DirectionalLight3D.new()
		reflection.add_child(light)
		light.rotation = Vector3(-0.42, 0.87 * side, 0)
		light.light_color = Color("ffe3ac") if side == -1 else Color("abcaff")
		light.light_energy = 0.88
	water.shader = preload("res://assets/story/puddle.gdshader")
	water.set_shader_parameter("portrait", reflection.get_texture())
	var pool := PlaneMesh.new()
	pool.size = Vector2(0.49, 0.51)
	prop(self, pool, POOL, water)


func make_stranger():
	add_child(stranger)
	stranger.hide()
	stranger.rotation.y = 1.23
	var rig := stranger.get_node("Armature/Skeleton3D")
	rig.get_node("Boxwood pipe").hide()
	rig.get_node("Embroidered mantle").hide()
	pose.pipe = preload("res://assets/piper/instrument.tscn").instantiate()
	stranger.add_child(pose.pipe)
	rig.add_child(pose)
	tune.instrument = pose.pipe
	add_child(tune)
	# Lengthen the player's mantle to sweep the cobbles for this close-up.
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 2:
		for i in 33:
			var u := i / 32.0
			var side := u * 2 - 1
			var fold := 0.034 * cos(3 * TAU * u)
			cloth.set_uv(Vector2(u, row))
			cloth.add_vertex(Vector3(side * (0.21 + 0.25 * row), 1.45 - row * 1.42,
				-0.15 - 0.55 * row + row * 0.33 * side * side + fold))
			if row and i:
				for index in [i - 1, i + 32, i + 33, i - 1, i + 33, i]:
					cloth.add_index(index)
	cloth.generate_normals()
	var wool := ShaderMaterial.new()
	wool.shader = preload("res://assets/models/larry/cape.gdshader")
	prop(stranger, cloth.commit(), Vector3.ZERO, wool)
	make_feather()


func make_feather():
	add_child(feather)
	feather.hide()
	oval(feather, Vector3.ZERO, Vector3(0.004, 0.004, 0.207), Color("eed19a"))
	var vanes := SurfaceTool.new()
	vanes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		for i in 24:
			var width := 0.032 * sin(PI * pow((i + 0.5) / 24.0, 0.7))
			var root := Vector3(0, 0, 0.081 - 0.0062 * i)
			var tip := root + Vector3(side * width, width * 0.19, -0.024)
			var color := Color("ffbd44") if i >= 19 else Color("c03818")
			vanes.set_color(color.lightened(0.09 * (i % 2)).srgb_to_linear())
			var gap := Vector3.BACK * (0.004 if i == 10 or i == 17 else 0.007)
			for p in [root, tip, tip + gap, root, tip + gap, root + Vector3.BACK * 0.007]:
				vanes.add_vertex(p)
	vanes.generate_normals()
	var plume := paint(Color.WHITE)
	plume.vertex_color_use_as_albedo = true
	plume.cull_mode = BaseMaterial3D.CULL_DISABLED
	prop(feather, vanes.commit(), Vector3.ZERO, plume)
