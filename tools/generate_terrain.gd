extends SceneTree
# Rebuilds the valley: terrain data, water, boundary and dressing.
# Overwrites hand edits made to those files in the editor. Run with:
#   godot --headless --script res://tools/generate_terrain.gd
# and then rebake with res://tools/bake_navigation.gd.

const SEED := 1284
const DIR := "res://assets/terrain/"
const DATA_DIR := DIR + "data"
const HALF := 256
const SIZE := HALF * 2

const TOWN_HEIGHT := 0.5
const WATER_LEVEL := -0.45
const WATER_DEPTH := 0.85
const FALL_Z := -72.0
const FALL_HEIGHT := 9.0
const DAM_Z := 80.0
const CONTAINED_HEIGHT := 13.5
const RIVER_ORIGIN := Vector3(41.0, WATER_LEVEL, 0.0)

enum { CLIFF, GRASS, MEADOW, PATH, PEBBLES }
enum { TUFT, PINE }

const TEXTURES := [
	["Cliff", "rock030", 0.09, Color(1.75, 1.72, 1.66)],
	["Grass", "grass004", 0.22, Color(0.92, 0.98, 0.78)],
	["Meadow", "ground037", 0.16, Color(0.78, 0.86, 0.66)],
	["Path", "grass_path_2", 0.2, Color(0.95, 0.88, 0.78)],
	["Pebbles", "ganges_river_pebbles", 0.25, Color(0.9, 0.9, 0.88)],
]

const PATHS := [
	[Vector2.ZERO, Vector2(21, 0), Vector2(26, -0.6), Vector2(31, -3), Vector2(36, -5)],
	[Vector2(1, -3), Vector2(2.6, 4), Vector2(3.6, 12), Vector2(6, 16.6), Vector2(12.5, 20), Vector2(24, 20.5), Vector2(33, 23)],
	[Vector2(-15, -9), Vector2(-15, -18), Vector2(-12, -21), Vector2(-3, -27), Vector2(-9, -42), Vector2(-22, -52)],
	[Vector2.ZERO, Vector2(-22, 0), Vector2(-27, 1), Vector2(-42, 4), Vector2(-55, 7)],
	[Vector2(-22, -52), Vector2(-40, -38), Vector2(-48, -18), Vector2(-42, 4)],
	[Vector2(6, 16.6), Vector2(3, 27), Vector2(-4, 42), Vector2(4, 57)],
]

const MARKET := Rect2(-24, -18, 48, 36)

var edge_noise := make_noise(1, 0.9)
var crag_noise := make_noise(2, 0.06)
var hill_noise := make_noise(3, 0.02)
var detail_noise := make_noise(4, 0.11)
var ridge_noise := make_noise(5, 0.016)
var tint_noise := make_noise(6, 0.035)

var river: Array[Vector2] = []
var heights := PackedFloat32Array()
var boundary: Array[Vector2] = []


func _initialize():
	run.call_deferred()


func make_noise(offset: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + offset
	noise.frequency = frequency
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 3
	return noise


func run():
	for folder in ["data", "models"]:
		DirAccess.make_dir_recursive_absolute(DIR + folder)
	for z in range(-180, 181, 2):
		river.append(Vector2(river_x(z), z))
	build_heights()
	build_boundary()
	if "--terrain-only" in OS.get_cmdline_user_args():
		await save_terrain()
		print("Terrain generated")
		quit()
		return
	save_models()
	await save_terrain()
	save_river()
	save_dressing()
	print("Terrain generated")
	quit()


# --- Shape of the land ---

func river_x(z: float) -> float:
	var x := 40.0 + 4.0 * sin(z * 0.06) + 2.5 * sin(z * 0.023 + 1.0)
	x -= pow(maxf(0.0, -z - 76.0), 2.0) * 0.012
	x += pow(maxf(0.0, z - 64.0), 2.0) * 0.012
	return x


func river_distance(p: Vector2) -> float:
	var nearest := INF
	var first := clampi(int((p.y - 26.0 + 180.0) / 2.0), 0, river.size() - 2)
	var last := clampi(int((p.y + 26.0 + 180.0) / 2.0), 1, river.size() - 1)
	for i in range(first, last):
		var on_line := Geometry2D.get_closest_point_to_segment(p, river[i], river[i + 1])
		nearest = minf(nearest, p.distance_squared_to(on_line))
	return sqrt(nearest)


func water_height(z: float) -> float:
	return WATER_LEVEL + FALL_HEIGHT * smoothstep(FALL_Z + 1.2, FALL_Z - 1.2, z)


func path_distance(p: Vector2) -> float:
	var nearest := INF
	for path in PATHS:
		for i in path.size() - 1:
			nearest = minf(nearest, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])))
	return nearest


func town_distance(p: Vector2) -> float:
	var outside := (p.abs() - Vector2(16, 17)).max(Vector2.ZERO)
	return outside.length()


# Signed distance to the foot of the cliffs, positive outside the valley.
func cliff_distance(p: Vector2) -> float:
	var direction := p.normalized()
	var edge := 69.0 + 7.0 * edge_noise.get_noise_2dv(direction)
	return p.length() - edge + 3.5 * crag_noise.get_noise_2dv(p)


func land_height(p: Vector2) -> float:
	var from_river := river_distance(p)
	var outside := cliff_distance(p)
	var hills := (hill_noise.get_noise_2dv(p) * 0.6 + 0.4) * 5.5 + detail_noise.get_noise_2dv(p) * 0.35
	hills *= smoothstep(8.0, 34.0, town_distance(p)) * smoothstep(9.0, 30.0, from_river)
	var height := TOWN_HEIGHT + hills + 2.0 * smoothstep(-20.0, 0.0, outside) * smoothstep(10.0, 24.0, from_river)

	if outside > 0.0:
		var gorge := smoothstep(7.5, 14.0, from_river)
		var strata := detail_noise.get_noise_2dv(p * 1.7) * 1.6
		var first_tier := (18.0 + 6.0 * hill_noise.get_noise_2dv(p * 1.4)) * smoothstep(-1.0, 7.5, outside)
		var second_tier := (9.0 + 9.0 * crag_noise.get_noise_2dv(p * 0.6)) * smoothstep(15.0, 21.0, outside)
		height += (first_tier + second_tier + strata * smoothstep(1.0, 5.0, outside)) * gorge
		var ridge := 1.0 - absf(ridge_noise.get_noise_2dv(p)) * 1.8
		var mountain := smoothstep(20.0, 95.0, outside) * (34.0 + 34.0 * ridge)
		mountain -= 45.0 * smoothstep(125.0, 185.0, outside)
		height += mountain * smoothstep(12.0, 60.0, from_river)

	if from_river < 13.0:
		var surface := water_height(p.y)
		var bed := surface - WATER_DEPTH + detail_noise.get_noise_2dv(p * 2.0) * 0.12
		var channel := lerpf(bed, surface + 0.12, smoothstep(2.4, 5.4, from_river))
		if p.y < FALL_Z + 6.0:
			var brink := smoothstep(FALL_Z + 6.0, FALL_Z, p.y)
			height = lerpf(height, maxf(height, WATER_LEVEL + FALL_HEIGHT + 3.0), brink * smoothstep(5.4, 8.5, from_river))
		height = lerpf(channel, height, smoothstep(5.2, 13.0 if p.y > FALL_Z + 6.0 else 8.5, from_river))
		var dam := smoothstep(DAM_Z - 3.5, DAM_Z + 1.0, p.y + detail_noise.get_noise_2dv(p * 1.5) * 2.0)
		dam *= 1.0 - smoothstep(DAM_Z + 14.0, DAM_Z + 40.0, p.y)
		height = lerpf(height, maxf(height, 17.0 + 3.0 * detail_noise.get_noise_2dv(p)), dam)
	return height


func build_heights():
	heights.resize(SIZE * SIZE)
	for z in SIZE:
		for x in SIZE:
			heights[z * SIZE + x] = land_height(Vector2(x - HALF, z - HALF))


func height_at(p: Vector2) -> float:
	var g := (p + Vector2(HALF, HALF)).clamp(Vector2.ZERO, Vector2(SIZE - 2, SIZE - 2))
	var x := int(g.x)
	var z := int(g.y)
	var i := z * SIZE + x
	return lerpf(lerpf(heights[i], heights[i + 1], g.x - x),
		lerpf(heights[i + SIZE], heights[i + SIZE + 1], g.x - x), g.y - z)


func slope_at(p: Vector2) -> float:
	var dx := height_at(p + Vector2(1, 0)) - height_at(p - Vector2(1, 0))
	var dz := height_at(p + Vector2(0, 1)) - height_at(p - Vector2(0, 1))
	return Vector2(dx, dz).length() * 0.5


# The backstop stands where the visible cliff is already far too high to climb.
func build_boundary():
	for degrees in range(0, 360, 3):
		var direction := Vector2.from_angle(deg_to_rad(degrees))
		var r := 50.0
		while height_at(direction * r) < CONTAINED_HEIGHT + TOWN_HEIGHT and r < 125.0:
			r += 0.5
		assert(r < 125.0, "The valley is open at %d degrees" % degrees)
		boundary.append(direction * (r + 0.5))


# --- Terrain3D data ---

func save_terrain():
	var height_map := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, heights.to_byte_array())
	var control_map := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var color_map := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var inside := PackedVector2Array(boundary)
	for z in SIZE:
		for x in SIZE:
			var p := Vector2(x - HALF, z - HALF)
			control_map.set_pixel(x, z, Color(Terrain3DUtil.as_float(control_at(p, inside)), 0, 0))
			color_map.set_pixel(x, z, color_at(p))

	for file in DirAccess.get_files_at(DATA_DIR):
		DirAccess.remove_absolute(DATA_DIR + "/" + file)

	var assets := make_assets()
	ResourceSaver.save(assets, DIR + "assets.tres")
	assets.take_over_path(DIR + "assets.tres")
	var terrain := Terrain3D.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	terrain.set_camera(camera)
	terrain.material = load(DIR + "material.tres")
	terrain.assets = assets
	root.add_child(terrain)
	terrain.region_size = Terrain3D.SIZE_256
	terrain.data.import_images([height_map, control_map, color_map], Vector3(-HALF, 0, -HALF), 0.0, 1.0)
	add_vegetation(terrain)
	await process_frame
	terrain.data.save_directory(DATA_DIR)
	terrain.queue_free()
	camera.queue_free()


func control_at(p: Vector2, inside: PackedVector2Array) -> int:
	var from_river := river_distance(p)
	var outside := cliff_distance(p)
	var noise := detail_noise.get_noise_2dv(p)
	var base := GRASS
	var overlay := MEADOW
	var blend := clampf(0.42 + tint_noise.get_noise_2dv(p) * 1.1, 0.0, 0.85)
	var automatic := outside > -3.0 + noise * 2.0 or slope_at(p) > 0.62

	var path := 1.0 - smoothstep(0.9, 2.3, path_distance(p) + noise * 0.9)
	var square := 1.0 - smoothstep(4.5, 7.5, p.distance_to(Vector2(1.5, -2.5)) + noise * 2.0)
	path = maxf(path, square * 0.9)
	if path > 0.02:
		overlay = PATH
		blend = path
		automatic = false
	if from_river < 8.5 + noise * 1.5:
		base = PEBBLES
		overlay = PATH if path > 0.3 else GRASS
		blend = smoothstep(5.6, 8.0, from_river + noise * 1.5)
		automatic = outside > 2.0 and from_river > 5.5
	if (absf(p.y - FALL_Z) < 3.0 or p.y > DAM_Z - 4.0) and from_river < 9.0:
		automatic = true

	return (Terrain3DUtil.enc_base(base) | Terrain3DUtil.enc_overlay(overlay)
		| Terrain3DUtil.enc_blend(int(blend * 255.0)) | Terrain3DUtil.enc_auto(automatic)
		| Terrain3DUtil.enc_nav(Geometry2D.is_point_in_polygon(p, inside)))


# RGB tints the textures and alpha shifts their roughness.
func color_at(p: Vector2) -> Color:
	var shade := 0.93 + tint_noise.get_noise_2dv(p * 1.6) * 0.16
	var color := Color(shade * 1.02, shade, shade * 0.95)
	var damp := 1.0 - smoothstep(5.0, 7.5, river_distance(p))
	color = color.lerp(Color(0.62, 0.62, 0.58), damp * 0.7)
	color.a = lerpf(0.5, 0.36, damp)
	return color.clamp()


func make_assets() -> Terrain3DAssets:
	var assets := Terrain3DAssets.new()
	for i in TEXTURES.size():
		var settings: Array = TEXTURES[i]
		var texture := Terrain3DTextureAsset.new()
		texture.name = settings[0]
		texture.albedo_texture = load(DIR + "textures/%s_alb_ht.png" % settings[1])
		texture.normal_texture = load(DIR + "textures/%s_nrm_rgh.png" % settings[1])
		texture.uv_scale = settings[2]
		texture.albedo_color = settings[3]
		texture.normal_depth = 1.2
		texture.ao_strength = 0.8
		texture.detiling_rotation = 0.12 if i != CLIFF else 0.0
		assets.set_texture_asset(i, texture)

	var tuft := Terrain3DMeshAsset.new()
	tuft.name = "Grass tuft"
	tuft.scene_file = load(DIR + "models/grass_tuft.tscn")
	tuft.lod0_range = 55.0
	tuft.fade_margin = 8.0
	tuft.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	assets.set_mesh_asset(TUFT, tuft)
	var pine := Terrain3DMeshAsset.new()
	pine.name = "Pine"
	pine.scene_file = load(DIR + "models/pine.tscn")
	pine.lod0_range = 420.0
	assets.set_mesh_asset(PINE, pine)
	return assets


# --- Vegetation ---

func random_transform(p: Vector2, sink: float, scale: float) -> Transform3D:
	var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * scale)
	return Transform3D(basis, Vector3(p.x, height_at(p) - sink, p.y))


func add_vegetation(terrain: Terrain3D):
	seed(SEED)
	var tufts: Array[Transform3D] = []
	var tuft_colors := PackedColorArray()
	while tufts.size() < 15000:
		var p := Vector2(randf_range(-80, 80), randf_range(-80, 80))
		var lush := tint_noise.get_noise_2dv(p * 1.3) * 1.5 + 0.55
		if randf() > lush or cliff_distance(p) > 0.5 or slope_at(p) > 0.7:
			continue
		if river_distance(p) < 7.0 or path_distance(p) < 1.9 or MARKET.has_point(p):
			continue
		if town_distance(p) < 4.0 and randf() > 0.35:
			continue
		tufts.append(random_transform(p, 0.03, randf_range(0.65, 1.35)))
		var warm := randf()
		tuft_colors.append(Color(0.85 + warm * 0.3, 0.95 + warm * 0.1, 0.8))
	terrain.instancer.add_transforms(TUFT, tufts, tuft_colors)

	var pines: Array[Transform3D] = []
	var pine_colors := PackedColorArray()
	for tree in valley_trees():
		pines.append(tree)
	var attempts := 0
	while pines.size() < 520 and attempts < 60000:
		attempts += 1
		var p := Vector2(randf_range(-175, 175), randf_range(-175, 175))
		var outside := cliff_distance(p)
		if outside < 7.0 or slope_at(p) > 0.85 or river_distance(p) < 15.0:
			continue
		if randf() > tint_noise.get_noise_2dv(p) * 1.6 + 0.5:
			continue
		pines.append(random_transform(p, 0.3, randf_range(0.8, 1.5)))
	for i in pines.size():
		var shade := randf_range(0.75, 1.1)
		pine_colors.append(Color(shade, shade, shade * randf_range(0.85, 1.0)))
	terrain.instancer.add_transforms(PINE, pines, pine_colors)


# Trees the player can walk up to. They get colliders in the dressing scene.
func valley_trees() -> Array[Transform3D]:
	var random_state := randi()
	seed(SEED + 20)
	var trees: Array[Transform3D] = []
	while trees.size() < 42:
		var p := Vector2(randf_range(-75, 75), randf_range(-75, 75))
		var outside := cliff_distance(p)
		if outside > -2.0 or outside < -20.0 or town_distance(p) < 14.0 or slope_at(p) > 0.5:
			continue
		if river_distance(p) < 11.0 or path_distance(p) < 4.0:
			continue
		if trees.any(func(tree): return Vector2(tree.origin.x, tree.origin.z).distance_to(p) < 3.0):
			continue
		if randf() > tint_noise.get_noise_2dv(p) * 2.0 + 0.45:
			continue
		trees.append(random_transform(p, 0.2, randf_range(0.75, 1.25)))
	seed(random_state)
	return trees


# --- Water ---

func save_river():
	var area := Area3D.new()
	area.name = "River"
	area.add_to_group("river", true)

	# Convex slices end at the water line. The bank rises above them, so they never touch dry ground.
	for z in range(int(FALL_Z) + 2, int(DAM_Z) + 2, 6):
		var points := PackedVector3Array()
		for end in [z, mini(z + 6, int(DAM_Z) + 2)]:
			var side := river_side(end) * 6.4
			var center := Vector2(river_x(end), end)
			for p in [center - side, center + side]:
				for y in [WATER_LEVEL - 1.6, WATER_LEVEL]:
					points.append(Vector3(p.x, y, p.y) - RIVER_ORIGIN)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.name = "Slice%d" % area.get_child_count()
		collision.shape = shape
		area.add_child(collision)
		collision.owner = area

	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = make_water_mesh()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(water)
	water.owner = area
	save_scene(area, DIR + "river.tscn")


func river_side(z: float) -> Vector2:
	return Vector2(1, -(river_x(z + 0.5) - river_x(z - 0.5))).normalized()


func make_water_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 9
	var rows := 0
	var along := 0.0
	var z := -112.0
	while z <= DAM_Z + 4.0:
		var fall := absf(z - FALL_Z) < 4.0
		# The sheet of water drops slightly downstream of the rock behind it.
		var y := water_height(z - 1.5)
		var steep := absf(water_height(z - 1.3) - water_height(z - 1.7)) / 0.4
		var spray := smoothstep(FALL_Z + 9.0, FALL_Z + 2.5, z) if z > FALL_Z + 1.5 else 0.0
		for i in columns:
			var across := (i / float(columns - 1) - 0.5) * 2.0
			var p := Vector2(river_x(z), z) + river_side(z) * across * 6.8
			tool.set_color(Color(clampf(steep * 0.8, 0.0, 1.0), spray, 0))
			tool.set_uv(Vector2(across * 6.8, along))
			tool.add_vertex(Vector3(p.x, y, p.y) - RIVER_ORIGIN)
		if rows > 0:
			for i in columns - 1:
				var a := (rows - 1) * columns + i
				for index in [a, a + 1, a + columns, a + 1, a + columns + 1, a + columns]:
					tool.add_index(index)
		rows += 1
		var step := 0.2 if fall else 1.0
		along += Vector2(step, water_height(z - 1.5 + step) - y).length()
		z += step
	tool.generate_normals()
	tool.generate_tangents()
	tool.set_material(load(DIR + "water.tres"))
	return tool.commit()


# --- Boundary, rocks and tree trunks ---

func save_dressing():
	seed(SEED + 40)
	var dressing := Node3D.new()
	dressing.name = "Dressing"

	var walls := StaticBody3D.new()
	walls.name = "Boundary"
	add_owned(walls, dressing, dressing)
	for i in boundary.size():
		var from := boundary[i]
		var to := boundary[(i + 1) % boundary.size()]
		var middle := (from + to) * 0.5
		var box := BoxShape3D.new()
		box.size = Vector3(from.distance_to(to) + 1.0, 70, 1)
		var collision := CollisionShape3D.new()
		collision.name = "Wall%d" % i
		collision.shape = box
		collision.transform = Transform3D(Basis(Vector3.UP, -(to - from).angle()), Vector3(middle.x, 30, middle.y))
		add_owned(collision, walls, dressing)

	var trunks := StaticBody3D.new()
	trunks.name = "TreeTrunks"
	add_owned(trunks, dressing, dressing)
	for tree in valley_trees():
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.3 * tree.basis.x.length()
		cylinder.height = 4.0
		var collision := CollisionShape3D.new()
		collision.name = "Trunk%d" % trunks.get_child_count()
		collision.shape = cylinder
		collision.position = tree.origin + Vector3.UP * 1.5
		add_owned(collision, trunks, dressing)

	var rocks := Node3D.new()
	rocks.name = "Rocks"
	add_owned(rocks, dressing, dressing)
	add_rocks(rocks, dressing)
	save_scene(dressing, DIR + "dressing.tscn")


func add_rocks(rocks: Node3D, dressing: Node3D):
	var placed: Array[Vector2] = []
	var trees := valley_trees()
	while placed.size() < 34:
		var p := Vector2(randf_range(-76, 76), randf_range(-76, 76))
		var outside := cliff_distance(p)
		var from_river := river_distance(p)
		if outside > -2.5 or town_distance(p) < 14.0 or path_distance(p) < 5.0:
			continue
		if from_river < 5.6 or (from_river > 8.0 and from_river < 14.0) or (outside < -9.0 and from_river > 8.0 and randf() > 0.12):
			continue
		if from_river < 8.0 and placed.filter(func(other): return river_distance(other) < 8.0).size() > 8:
			continue
		if placed.any(func(other): return other.distance_to(p) < 6.0):
			continue
		if trees.any(func(tree): return Vector2(tree.origin.x, tree.origin.z).distance_to(p) < 3.0):
			continue
		placed.append(p)
		var size := randf_range(0.6, 1.1) if from_river < 8.0 else randf_range(1.0, 2.8)
		add_rock(rocks, dressing, p, Vector3(size, size * randf_range(1.2, 2.0), size), 0.12 * size)

	# Boulders heaped against the rockfall that swallows the river.
	for i in 9:
		var z := DAM_Z - 12.0
		var p := Vector2.ZERO
		while height_at(p) < WATER_LEVEL + 0.7 or p == Vector2.ZERO:
			z += 0.25
			p = Vector2(river_x(z), z) + river_side(z) * (-5.0 + i * 1.25)
		var size := randf_range(1.9, 2.9)
		add_rock(rocks, dressing, p - Vector2(0, randf_range(0.0, 1.5)), Vector3(size, size * 2.2, size), 0.1)


func add_rock(rocks: Node3D, dressing: Node3D, p: Vector2, size: Vector3, sink: float):
	var rock: Node3D = load("res://assets/models/MedievalAssets/Rock02/Rock02.glb").instantiate()
	rock.name = "Rock%d" % rocks.get_child_count()
	var ground := height_at(p)
	for i in 8:
		ground = minf(ground, height_at(p + Vector2.from_angle(TAU * i / 8.0) * size.x))
	rock.transform = Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(size),
		Vector3(p.x, ground - sink, p.y))
	add_owned(rock, rocks, dressing)
	var mesh: MeshInstance3D = rock.find_children("*", "MeshInstance3D", true, false)[0]
	var local := mesh.transform
	var parent := mesh.get_parent()
	while parent != rock:
		local = parent.transform * local
		parent = parent.get_parent()
	var shape: ConvexPolygonShape3D = mesh.mesh.create_convex_shape(true, true)
	shape.points = rock.transform * local * shape.points
	var body := StaticBody3D.new()
	body.name = "%sBody" % rock.name
	add_owned(body, rocks, dressing)
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	add_owned(collision, body, dressing)


func add_owned(node: Node, parent: Node, scene: Node):
	parent.add_child(node)
	node.owner = scene


func save_scene(node: Node, path: String):
	var scene := PackedScene.new()
	scene.pack(node)
	ResourceSaver.save(scene, path)
	node.free()


# --- Plant models ---

func save_models():
	seed(SEED + 60)
	save_model("grass_tuft", "GrassTuft", [make_tuft_mesh()])
	save_model("pine", "Pine", [make_pine_mesh()])


func save_model(file: String, node_name: String, meshes: Array):
	var model := Node3D.new()
	model.name = node_name
	for i in meshes.size():
		var instance := MeshInstance3D.new()
		instance.name = "%sLOD%d" % [node_name, i]
		instance.mesh = meshes[i]
		add_owned(instance, model, model)
	save_scene(model, DIR + "models/%s.tscn" % file)


func make_tuft_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in 16:
		var angle := randf() * TAU
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x) * randf_range(0.012, 0.02)
		var foot := out * randf_range(0.0, 0.2)
		var height := randf_range(0.16, 0.38)
		var middle := foot + out * height * 0.18 + Vector3.UP * height * 0.6
		var tip := foot + out * height * 0.55 + Vector3.UP * height
		var dark := Color(0.06, 0.11, 0.02, 0.0)
		var mid := Color(0.12, 0.2, 0.04, 0.4)
		var light := Color(0.22, 0.32, 0.08, 1.0)
		for corner in [[foot - side, dark], [middle - side * 0.8, mid], [foot + side, dark],
				[foot + side, dark], [middle - side * 0.8, mid], [middle + side * 0.8, mid],
				[middle - side * 0.8, mid], [tip, light], [middle + side * 0.8, mid]]:
			tool.set_color(corner[1])
			tool.add_vertex(corner[0])
	tool.set_material(load(DIR + "models/grass.tres"))
	return tool.commit()


func make_pine_mesh() -> ArrayMesh:
	var tree_height := 9.0
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides)
		for corner in [[a, 0.26, 0.0], [b, 0.26, 0.0], [a, 0.02, 1.0], [b, 0.26, 0.0], [b, 0.02, 1.0], [a, 0.02, 1.0]]:
			trunk.set_normal(corner[0])
			trunk.set_color(Color.WHITE)
			trunk.add_vertex(corner[0] * corner[1] + Vector3.UP * corner[2] * tree_height)
	trunk.set_material(load(DIR + "models/pine_bark.tres"))
	var mesh := trunk.commit()

	var needles := SurfaceTool.new()
	needles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whorls := 19
	for whorl in whorls:
		var up := whorl / float(whorls - 1)
		var y := lerpf(1.1, tree_height - 0.35, pow(up, 0.9))
		var length := lerpf(2.5, 0.45, pow(up, 0.85))
		var branches := 7 if up < 0.6 else 5
		for i in branches:
			var turn := Basis(Vector3.UP, TAU * (i + randf_range(-0.2, 0.2) + (whorl % 2) * 0.5) / branches)
			var droop := lerpf(-0.42, 0.35, up) + randf_range(-0.08, 0.08)
			var out := turn * Vector3(cos(droop), sin(droop), 0) * length * randf_range(0.7, 1.15)
			var foot := Vector3(0, y + randf_range(-0.2, 0.2), 0)
			for tilt in [0.5, -0.5]:
				var side: Vector3 = turn * Vector3(0, sin(tilt), cos(tilt)) * length * 0.42
				var corners := [[foot - side, Vector2(0, 1)], [foot + out - side, Vector2(0, 0)],
					[foot + side, Vector2(1, 1)], [foot + out + side, Vector2(1, 0)]]
				for index in [0, 1, 2, 2, 1, 3]:
					var vertex: Vector3 = corners[index][0]
					var shade := clampf(Vector2(vertex.x, vertex.z).length() / length, 0.35, 1.0)
					needles.set_normal((Vector3(vertex.x, 0, vertex.z).normalized() + Vector3.UP * 0.7).normalized())
					needles.set_color(Color(shade, shade, shade))
					needles.set_uv(corners[index][1])
					needles.add_vertex(vertex)
	needles.set_material(load(DIR + "models/pine_needles.tres"))
	return needles.commit(mesh)
