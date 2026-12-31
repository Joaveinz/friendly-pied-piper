extends SceneTree
## Offline assembly. Bake each building into one mesh with one surface per
## material; keep the individual buildings and street furniture editable.

const DIR := "res://assets/town/"
const OLD := "res://assets/models/MedievalAssets/"
const OAK := Color("573527")
const CHESTNUT := Color("97633d")
const BRASS := Color("d89d48")
const IRON := Color("30323b")
const IVORY := Color("ffedc3")
const HOUSE := Vector3(6, 6, 6)
const SHOP := Vector3(4, 6, 6)
const HALL := Vector3(8, 6, 8)
const TOWER := Vector3(4, 12, 4)
const GAP := 1.2
const CLEARANCE := 0.56

var modules: Node3D
var market := Node3D.new()
var batches := {}
var materials := {}
var facade: Color
var tiles: Color
var frame := Transform3D.IDENTITY


func _initialize():
	seed(1284)
	modules = load(DIR + "modules.glb").instantiate()
	market.name = "Hameln"
	build_house("Guildhall", HALL, "fff4d7", "4c6371", 0)
	build_house("Dyer", HOUSE, "a9d0c8", "997161", 1)
	build_house("Baker", HOUSE, "ffdfae", "b49680", 2)
	build_house("Tanner", HOUSE, "e3b7a0", "766860", 3)
	build_house("Weaver", SHOP, "fff6df", "91786a", 1)
	build_house("Glover", SHOP, "eabe83", "4c6371", 2)
	build_house("ClockTower", TOWER, "ffdda8", "4c6371", 0)
	build_well()
	build_pennants()
	build_waymarker()
	build_stall("Orchard", Color("ac3430"), Color("cd3023"))
	build_stall("Greengrocer", Color("266863"), Color("84ad38"))
	build_stall("Harvest", Color("d18a2b"), Color("e38321"))
	part("Prop_Wagon", Vector3(0, 0, 1.12))
	paw_mark(Vector3(0, 0.82, -2.015), PI)
	save_mesh("Wagon")
	build_fence()
	place_market()
	place_courtyard()
	place_old_quarter()
	place_craftsmen()
	place_riverside()
	var scene := PackedScene.new()
	assert(scene.pack(market) == OK)
	assert(ResourceSaver.save(scene, DIR + "market.tscn") == OK)
	print("Market assembled: ", market.get_child_count(), " placements")
	market.free()
	modules.free()
	quit()


func material(key: String) -> StandardMaterial3D:
	if materials.has(key):
		return materials[key]
	var mat := StandardMaterial3D.new()
	mat.resource_name = key
	mat.roughness = 0.88
	if key == "WindowGlass":
		mat.albedo_color = Color("604134")
		mat.emission_enabled = true
		mat.emission = Color("ffb557")
		mat.emission_energy_multiplier = 0.27
	elif key == "Paint":
		mat.vertex_color_use_as_albedo = true
	else:
		mat.albedo_texture = load(DIR + key + ".jpg")
		match key:
			"WoodTrim": mat.albedo_color = Color("846755")
			"Plaster": mat.albedo_color = facade
			"RoundTiles":
				mat.albedo_color = tiles
				if tiles.b > tiles.r:
					mat.albedo_color = Color(0.15, 0.55, 1.25)
	materials[key] = mat
	return mat


func batch(key: String) -> SurfaceTool:
	if not batches.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material(key))
		batches[key] = tool
	return batches[key]


func part(key: String, at: Vector3, angle := 0.0, size := Vector3.ONE):
	var mesh: Mesh = modules.get_node(key).mesh
	var pose := Transform3D(Basis(Vector3.UP, angle).scaled_local(size), at)
	for i in mesh.get_surface_count():
		batch(mesh.surface_get_material(i).resource_name).append_from(mesh, i, frame * pose)


func paint(shape: PrimitiveMesh, at: Vector3, color: Color, rotation := Basis.IDENTITY):
	var tool := batch("Paint")
	var arrays := shape.get_mesh_arrays()
	var pose := frame * Transform3D(rotation, at)
	for i in arrays[Mesh.ARRAY_INDEX]:
		tool.set_normal(pose.basis * arrays[Mesh.ARRAY_NORMAL][i])
		tool.set_color(color.srgb_to_linear())
		tool.add_vertex(pose * arrays[Mesh.ARRAY_VERTEX][i])


func beam(at: Vector3, size: Vector3, color := OAK, rotation := Basis.IDENTITY):
	var box := BoxMesh.new()
	box.size = size
	paint(box, at, color, rotation)


func drum(at: Vector3, radius: float, height: float, color: Color, axis := Vector3.UP):
	var cylinder := CylinderMesh.new()
	cylinder.bottom_radius = radius
	cylinder.top_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 20
	paint(cylinder, at, color, Basis(Quaternion(Vector3.UP, axis)))


func save_mesh(label: String):
	var result := ArrayMesh.new()
	for key in batches:
		var tool: SurfaceTool = batches[key]
		if key == "Paint": tool.index()
		tool.commit(result)
	var path := DIR + label + ".res"
	assert(ResourceSaver.save(result, path, ResourceSaver.FLAG_COMPRESS) == OK)
	batches.clear()
	materials.clear()
	frame = Transform3D.IDENTITY


func build_house(label: String, size: Vector3, plaster: String, roof: String, style: int):
	facade = Color(plaster)
	tiles = Color(roof)
	var tower := size == TOWER
	for side in 4:
		var width := size.x if side % 2 == 0 else size.z
		var depth := size.z if side % 2 == 0 else size.x
		var columns := int(width / 2)
		var turn := Basis(Vector3.UP, side * PI / 2)
		frame = Transform3D(turn, turn * Vector3(0, 0, depth / 2))
		for level in int(size.y / 3):
			var base := level * 3.0
			var stone := (level == 0 and style != 1) or (tower and level < 3)
			var wall := "Wall_UnevenBrick_" if stone else "Wall_Plaster_"
			for column in columns:
				var pos := Vector3(1 - width / 2 + 2 * column, base, 0)
				var outside := column == 0 or column == columns - 1
				if label == "BakerPassage" and level == 0 and ((side == 0 and column == 0) or (side == 2 and column == 2)):
					# Shorten the two wall panels above the actual opening.
					var stretch := Vector3(1, 1 - CLEARANCE / 3, 1)
					var sill := pos + Vector3.UP * CLEARANCE
					part(wall + ("Window_Wide_Round" if side == 0 else "Straight"), sill, 0, stretch)
					if side == 0:
						part("Window_Wide_Round1", sill + Vector3.BACK * 0.01, 0, stretch)
					for jamb in [-1, 1]:
						for row in 3:
							beam(pos + Vector3(jamb * 0.8, (row + 0.5) * CLEARANCE / 3, 0.02), Vector3(0.4, CLEARANCE / 3 - 0.01, 0.37), Color("a69680"))
					beam(sill + Vector3(0, 0.09, 0.13), Vector3(1.68, 0.18, 0.23), CHESTNUT)
					paw_mark(sill + Vector3(0, 0.14, 0.27))
				elif level == 0 and side == 0 and column == (columns - 1) / 2:
					part(wall + "Door_Round", pos)
					part("DoorFrame_Round_Brick" if stone else "DoorFrame_Round_WoodDark", pos)
					part("Door_4_Round" if style % 2 == 0 else "Door_1_Round", pos + Vector3(-0.51, 0, -0.07))
				elif tower and level == 2:
					part(wall + "Straight", pos)
				elif not stone and not tower and outside and columns > 2 and (level == 1 or side % 2 == 1):
					part(wall + ("Straight_R" if column == 0 else "Straight_L"), pos)
				elif stone and side != 0 and (column + side) % 2 == 0:
					part(wall + "Straight", pos)
				else:
					var window := "Thin_Round" if tower or side % 2 == 1 else "Wide_Round"
					if not tower and not stone and style != 0 and side % 2 == 0:
						window = "Wide_Flat"
					part(wall + "Window_" + window + ("2" if window == "Wide_Flat" else ""), pos)
					part("Window_" + window + "1", pos + Vector3(0, 0, 0.01))
					if window == "Wide_Flat" and columns == 3:
						part("WindowShutters_Wide_Flat_Open", pos)
					if level == 1 and side == 0 and not tower and (style == 1 or style == 2):
						flower_box(pos + Vector3(0, 0.89, 0.36))
				if column > 0:
					beam(pos + Vector3(-1, 1.5, 0.014), Vector3(0.13, 3, 0.12))
			part("Corner_Exterior_Wood", Vector3(width / 2, base, 0))
			beam(Vector3(0, base + 2.89, 0.065), Vector3(width + 0.3, 0.18, 0.16))
		if tower:
			clock_face()
		elif side % 2 == 0:
			part("Roof_Front_Brick%d" % width, Vector3(0, size.y, 0))
			if size == HALL:
				beam(Vector3(0, 2.94, 0.65), Vector3(6.3, 0.19, 1.3))
				for x in [-2, 0, 2]: part("Balcony_Cross_Straight", Vector3(x, 3, 0.18))
				for x in [-3, 3]:
					beam(Vector3(x, 3.53, 0.65), Vector3(0.1, 1, 1.1))
					beam(Vector3(x, 2.52, 0.44), Vector3(0.15, 1.14, 0.15), OAK, Basis(Vector3.RIGHT, 0.89))
				for x in [-2.55, 2.55]:
					beam(Vector3(x, 5.36, 0.23), Vector3(0.86, 2.04, 0.04), Color("862930"))
					beam(Vector3(x, 5.36, 0.26), Vector3(0.45, 0.45, 0.03), BRASS, Basis(Vector3.BACK, PI / 4))
					beam(Vector3(x, 4.43, 0.26), Vector3(0.87, 0.09, 0.03), BRASS)
	frame = Transform3D.IDENTITY
	if label == "BakerPassage":
		for side in [-1, 1]:
			beam(Vector3(-2 + side * 0.7, CLEARANCE / 2, 0), Vector3(0.2, CLEARANCE, 6), Color("625846"))
		beam(Vector3(-2, CLEARANCE + 0.05, 0), Vector3(GAP, 0.1, 6))
	if tower:
		part("Roof_Tower_RoundTiles", Vector3(0, size.y, 0))
	else:
		part("Roof_RoundTiles_%dx%d" % [size.x, size.z], Vector3(0, size.y, 0))
		part("Prop_Chimney" if style % 2 == 0 else "Prop_Chimney2", Vector3(size.x * 0.28, size.y + 0.8, -1.4))
	save_mesh(label)


func clock_face():
	var face := Vector3(0, 7.45, 0.16)
	drum(face, 1.25, 0.16, OAK, Vector3.BACK)
	drum(face + Vector3.BACK * 0.09, 1.16, 0.08, BRASS, Vector3.BACK)
	drum(face + Vector3.BACK * 0.14, 1.06, 0.06, Color("213543"), Vector3.BACK)
	for i in 12:
		var rot := Basis(Vector3.BACK, TAU * i / 12)
		beam(face + rot * Vector3(0, 0.87, 0.185), Vector3(0.085, 0.24, 0.03), IVORY, rot)
	for angle in [-0.9, 1.46]:
		var rot := Basis(Vector3.BACK, angle)
		beam(face + rot * Vector3(0, 0.32, 0.216), Vector3(0.074, 0.72, 0.04), BRASS, rot)
	drum(face + Vector3.BACK * 0.26, 0.104, 0.08, BRASS, Vector3.BACK)


func build_well():
	# Coursed masonry and a timber windlass, roofed in the town's red tile.
	tiles = Color("997866")
	drum(Vector3(0, 0.465, 0), 1.05, 0.9, Color("625846"))
	for row in 2:
		var radius := 2.28 + row * 0.23
		for i in 48:
			var rot := Basis(Vector3.UP, (i + row * 0.5) * TAU / 48)
			var shade := Color("716252") if row == 0 else Color("baa689")
			beam(rot * Vector3(0, 0.013, radius), Vector3(radius * 0.126, 0.026, 0.221), shade * randf_range(0.75, 1.1), rot)
	for row in 5:
		var radius := 1.01 if row in [0, 4] else 0.97
		for i in 18:
			var rot := Basis(Vector3.UP, (i + 0.5 * (row % 2)) * TAU / 18)
			var stone := Color("a69680") * randf_range(0.77, 1.03)
			beam(rot * Vector3(0, 0.11 + row * 0.19, radius), Vector3(0.39, 0.183, 0.43 if row == 4 else 0.35), stone, rot)
	drum(Vector3(0, 0.925, 0), 0.84, 0.012, Color("193a45"))
	for sign_x in [-1, 1]:
		beam(Vector3(sign_x * 1.0, 1.82, 0), Vector3(0.19, 1.86, 0.22))
		beam(Vector3(sign_x * 0.73, 2.34, 0), Vector3(0.12, 0.81, 0.13), CHESTNUT, Basis(Vector3.BACK, sign_x * 0.78))
		for h in [1.04, 2.53]: beam(Vector3(sign_x, h, 0), Vector3(0.24, 0.14, 0.26), IRON)
	beam(Vector3(0, 2.65, 0), Vector3(2.78, 0.16, 0.24))
	part("Roof_RoundTiles_4x6", Vector3(0, 2.67, 0), 0, Vector3(0.61, 0.36, 0.3))
	drum(Vector3(0, 1.81, 0), 0.092, 2.66, CHESTNUT, Vector3.RIGHT)
	for i in 9: drum(Vector3(i * 0.037 - 0.15, 1.81, 0), 0.128, 0.034, Color("cb995f"), Vector3.RIGHT)
	drum(Vector3(0, 1.21, 0.12), 0.019, 1.2, BRASS)
	beam(Vector3(1.32, 1.64, 0), Vector3(0.08, 0.4, 0.08), IRON)
	drum(Vector3(1.44, 1.47, 0), 0.049, 0.3, CHESTNUT, Vector3.RIGHT)
	drum(Vector3(-0.4, 1.13, 0.92), 0.158, 0.34, CHESTNUT)
	for h in [1.02, 1.27]: drum(Vector3(-0.4, h, 0.92), 0.17, 0.036, IRON)
	drum(Vector3(-0.4, 1.302, 0.92), 0.136, 0.012, Color("302620"))
	save_mesh("Well")


func flower_box(at: Vector3):
	beam(at, Vector3(1.32, 0.25, 0.32), CHESTNUT)
	beam(at + Vector3.UP * 0.1, Vector3(1.39, 0.065, 0.36))
	var bud := SphereMesh.new()
	bud.radial_segments = 6
	bud.rings = 3
	for i in 12:
		var point := at + Vector3(i * 0.101 - 0.57, randf_range(0.18, 0.25), randf_range(-0.02, 0.09))
		bud.radius = 0.135
		bud.height = 0.22
		paint(bud, point, Color("47612a") * randf_range(0.72, 1.2))
		bud.radius = 0.064
		bud.height = 0.126
		paint(bud, point + Vector3(0, 0.081, 0.075), IVORY if i % 3 == 0 else Color("e33832"))


func build_pennants():
	# Short swags above the two ends of the high street, clear of the clock.
	var palette := [Color("973333"), BRASS, Color("285875"), IVORY]
	for side in [-1, 1]:
		for i in range(-5, 6):
			var z := 0.55 * i
			var point := Vector3(side * 12.1, 4.15 + z * z * 0.116, z)
			beam(point, Vector3(0.029, 0.029, 0.63), OAK, Basis(Vector3.RIGHT, -atan(0.232 * z)))
			var tool := batch("Paint")
			var a := point + Vector3(0, -0.05 * z, -0.22)
			var b := point + Vector3(0, 0.05 * z, 0.22)
			var c := point + Vector3(0.1, -0.62, 0.08)
			var normal := (b - a).cross(c - a).normalized()
			for v in [a, c, b, a, b, c]:
				tool.set_color(palette[(i + 5) % 4].srgb_to_linear())
				tool.set_normal(normal)
				tool.add_vertex(v)
	save_mesh("Pennants")


func build_waymarker():
	beam(Vector3(0, 1.42, 0), Vector3(0.14, 2.84, 0.14))
	beam(Vector3(0.19, 2.34, 0), Vector3(1.68, 0.58, 0.15), CHESTNUT)
	beam(Vector3(0.19, 2.34, 0.08), Vector3(1.59, 0.5, 0.03), Color("214459"))
	beam(Vector3(0.68, 2.34, 0.109), Vector3(0.38, 0.048, 0.03), IVORY)
	for s in [-1, 1]:
		beam(Vector3(0.8, 2.34 + s * 0.07, 0.11), Vector3(0.23, 0.045, 0.035), IVORY, Basis(Vector3.BACK, -s * 0.67))
	drum(Vector3(0, 2.84, 0), 0.113, 0.15, BRASS)
	save_mesh("RiverSign")


func paw_mark(at: Vector3, yaw := 0.0):
	var turn := Basis(Vector3.UP, yaw)
	var normal := turn.z
	beam(at, Vector3(0.37, 0.28, 0.05), Color("214459"), turn)
	drum(at + turn * Vector3(0, -0.045, 0.03), 0.063, 0.02, BRASS, normal)
	for toe in [-1, 0, 1]:
		drum(at + turn * Vector3(toe * 0.085, 0.079 - absf(toe) * 0.037, 0.03), 0.032, 0.02, IVORY, normal)


func build_fence():
	frame.origin.z = 0.31
	for x in [-1.32, 1.32]:
		beam(Vector3(x, 0.75, 0), Vector3(0.16, 1.5, 0.18))
	for h in [0.65, 1.16]:
		beam(Vector3(0, h, 0), Vector3(2.72, 0.16, 0.14), CHESTNUT)
	for i in range(-6, 7):
		var bottom := CLEARANCE if absi(i) <= 3 else 0.05
		beam(Vector3(i * 0.2, (1.35 + bottom) / 2, 0.11), Vector3(0.17, 1.35 - bottom, 0.08), OAK if i % 2 else CHESTNUT)
	beam(Vector3(0, 0.61, -0.35), Vector3(1.2, 0.1, 0.76))
	paw_mark(Vector3(0, 0.73, 0.17))
	save_mesh("Fence")


func build_stall(label: String, stripe: Color, fruit: Color):
	for x in [-1.52, 1.52]:
		for z in [-0.78, 0.78]:
			beam(Vector3(x, 1.14, z), Vector3(0.105, 2.28, 0.105))
			beam(Vector3(x, 0.18, z), Vector3(0.15, 0.36, 0.15), CHESTNUT)
		beam(Vector3(x, 2.46, 0), Vector3(0.12, 0.62, 0.12))
	beam(Vector3(0, 2.72, 0), Vector3(3.66, 0.14, 0.16))
	for side in [-1, 1]:
		beam(Vector3(0, 2.18, side * 0.78), Vector3(3.56, 0.09, 0.11))
		for i in 11:
			var cloth := stripe if i % 2 == 0 else IVORY
			var x := (i - 5) * 0.33
			beam(Vector3(x, 2.475, side * 0.55), Vector3(0.331, 0.055, 1.257), cloth, Basis(Vector3.RIGHT, side * 0.51))
			beam(Vector3(x, 2.08, side * 1.1), Vector3(0.33, 0.2, 0.048), cloth)
			drum(Vector3(x, 1.99, side * 1.1), 0.164, 0.043, cloth, Vector3.BACK)
	for i in 6:
		var wood := CHESTNUT * randf_range(0.75, 1.05)
		for x in [-1.05, 1.05]:
			beam(Vector3(x, 0.1 + i * 0.133, 0.4), Vector3(0.9, 0.127, 0.78), wood)
		if i >= 4:
			beam(Vector3(0, 0.1 + i * 0.133, 0.4), Vector3(GAP, 0.127, 0.78), wood)
	beam(Vector3(0, 0.29, -0.04), Vector3(GAP, 0.58, 0.08))
	paw_mark(Vector3(0, 0.71, 0.82))
	for x in [-0.94, 0, 0.94]:
		beam(Vector3(x, 0.86, 0.4), Vector3(0.92, 0.15, 0.78), OAK)
		for side in [-1, 1]:
			beam(Vector3(x, 0.94, 0.4 + side * 0.37), Vector3(0.92, 0.16, 0.04), CHESTNUT)
			beam(Vector3(x + side * 0.44, 0.94, 0.4), Vector3(0.04, 0.16, 0.74), CHESTNUT)
		var apple := SphereMesh.new()
		apple.radius = 0.105
		apple.height = 0.19
		apple.radial_segments = 7
		apple.rings = 3
		for i in 4:
			for j in 3:
				paint(apple, Vector3(x + (i - 1.5) * 0.2, randf_range(1.01, 1.08), 0.4 + (j - 1) * 0.2), fruit.lightened(randf_range(0, 0.18)))
	save_mesh(label)


func place(item: Node3D, at: Vector3, yaw: float):
	market.add_child(item, true)
	item.owner = market
	item.position = at
	item.rotation.y = deg_to_rad(yaw)


func solid(label: String, x: float, z: float, yaw: float, size := Vector3.ZERO, factor := 1.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	place(body, Vector3(x, 0, z), yaw)
	var visual: Node3D
	var path := DIR + label + ".res"
	var imported := not ResourceLoader.exists(path)
	if imported:
		visual = load(OLD + label + "/" + label + ".glb").instantiate()
	else:
		visual = MeshInstance3D.new()
		visual.mesh = load(path)
	visual.name = "Model"
	visual.scale = Vector3.ONE * factor
	body.add_child(visual)
	visual.owner = market
	if size != Vector3.ZERO:
		box_collider(body, size * factor, Vector3.UP * size.y * factor / 2)
	return body


func box_collider(body: StaticBody3D, size: Vector3, center: Vector3):
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = center
	collision.name = "Collision"
	body.add_child(collision, true)
	collision.owner = market


func shelter(body: StaticBody3D, opening: Vector3, side: int, label := "Shelter") -> Marker3D:
	var spot := Marker3D.new()
	spot.name = label
	body.add_child(spot)
	spot.owner = market
	spot.add_to_group("rat_shelters", true)
	spot.position = opening - Vector3.BACK * side * 0.52
	spot.rotation.y = PI if side < 0 else 0.0
	var entrance := Marker3D.new()
	entrance.name = "Entrance"
	spot.add_child(entrance)
	entrance.owner = market
	entrance.position.z = 1.35
	return spot


func sheltered_prop(label: String, x: float, z: float, yaw: float, size: Vector3, side := 1):
	var body := solid(label, x, z, yaw)
	var height := 0.44 if label == "Wagon" else CLEARANCE
	var width := (size.x - GAP) / 2
	for edge in [-1, 1]:
		box_collider(body, Vector3(width, size.y, size.z), Vector3(edge * (GAP + width) / 2, size.y / 2, 0))
	box_collider(body, Vector3(GAP, size.y - height, size.z), Vector3(0, (size.y + height) / 2, 0))
	box_collider(body, Vector3(GAP, height, size.z - 0.86), Vector3(0, height / 2, -side * 0.43))
	shelter(body, Vector3.BACK * side * size.z / 2, side)


func wagon(x: float, z: float, yaw: float):
	sheltered_prop("Wagon", x, z, yaw, Vector3(1.92, 1.45, 3.8), -1)


func passage(label: String, x: float, z: float, yaw: float):
	var body := solid("BakerPassage", x, z, yaw)
	body.name = label
	box_collider(body, Vector3(0.4, 6, 6), Vector3(-2.8, 3, 0))
	box_collider(body, Vector3(4.4, 6, 6), Vector3(0.8, 3, 0))
	box_collider(body, Vector3(GAP, 6 - CLEARANCE, 6), Vector3(-2, 3 + CLEARANCE / 2, 0))
	var street := shelter(body, Vector3(-2, 0, 3), 1, "Street")
	var court := shelter(body, Vector3(-2, 0, -3), -1, "Court")
	for end in [street, court]:
		end.add_to_group("rat_passages", true)
		end.set_meta("other_end", end.get_path_to(court if end == street else street))


func place_market():
	# The high street runs east to the river. Leave two cross streets for
	# collecting followers, and a clear approach to the well from the south.
	solid("Guildhall", -3.4, -14.3, 0, HALL)
	# Leave two metres beside the guildhall so the lane survives the navigation bake.
	solid("ClockTower", 4.6, -12.4, 0, TOWER)
	solid("Dyer", 10.1, -14.1, -4, HOUSE)
	solid("Weaver", -11.1, -13.5, 6, SHOP)
	solid("Baker", -19.2, -13, 9, HOUSE)
	solid("Tanner", 19.6, -13.4, -7, HOUSE)
	solid("Baker", -13.25, -5.85, 90, HOUSE)
	solid("Glover", -13.35, 5.5, 86, SHOP)
	solid("Weaver", 13.3, -5.35, -90, SHOP)
	solid("Tanner", 13.7, 5.8, -91, HOUSE)
	solid("Dyer", -9.5, 14.6, 177, HOUSE)
	solid("Glover", -2.2, 14.7, 180, SHOP)
	solid("Weaver", 19.2, 14.8, 183, SHOP)
	for lot in [[-20.5, 5.6, 92], [21, 5.4, -88], [-18.9, 14, 182], [20.8, -5, -81]]:
		solid("Stylized Hut01", lot[0], lot[1], lot[2], Vector3(6, 5, 5.6), 0.91)
	solid("Well", -1.3, 0, -13, Vector3(2.44, 2.7, 2.44))
	var pennants := MeshInstance3D.new()
	pennants.name = "Pennants"
	pennants.mesh = load(DIR + "Pennants.res")
	place(pennants, Vector3.ZERO, 0)
	river_sign(6.5, -2.35, -30)
	place_stalls()
	build_house("BakerPassage", HOUSE, "ffdfae", "b49680", 2)
	passage("Baker3", 11, 14.3, 185)


func river_sign(x: float, z: float, yaw: float):
	var post := solid("RiverSign", x, z, yaw, Vector3(0.2, 2.82, 0.2))
	var sign_text := Label3D.new()
	sign_text.name = "River"
	sign_text.text = "RIVER"
	sign_text.font_size = 64
	sign_text.pixel_size = 0.0049
	sign_text.modulate = IVORY
	sign_text.outline_size = 0
	sign_text.double_sided = false
	post.add_child(sign_text)
	sign_text.owner = market
	sign_text.position = Vector3(-0.08, 2.34, 0.102)


func place_stalls():
	var stall := Vector3(3.32, 2.25, 1.72)
	sheltered_prop("Orchard", -6.9, -4.5, 65, stall)
	sheltered_prop("Greengrocer", 7.2, -4.8, -59, stall)
	sheltered_prop("Harvest", -7.15, 4.9, 103, stall)
	wagon(8.1, 5.9, 17)
	wagon(-13, 9.4, 89)
	for spot in [[-7.8, -8, 30], [6.4, -8, -25], [-8.3, 8.1, 135], [8.9, 9, -140], [16, -2.26, 0], [-16, 2.45, 180]]:
		solid("Streetlamp01", spot[0], spot[1], spot[2], Vector3(0.46, 3.4, 0.46), 0.84)
	for spot in [[-4.6, -8.45, 0], [2.7, -8.35, 0], [3, 9.6, 180], [-9.3, 3.9, 90]]:
		solid("Bench01", spot[0], spot[1], spot[2], Vector3(2.35, 0.69, 0.65))
	for spot in [[-8.45, -2.65], [-6.95, 2.4], [8.35, -2.46], [9.45, 3.4], [-11.8, -9.6], [11, -10.6], [19.4, -9.6], [-13.3, 12.5], [16.9, 12.4], [-18.8, -8.5], [1.35, 12.3]]:
		solid("Barrel03", spot[0], spot[1], randf_range(0, 90), Vector3(0.77, 1, 0.77))
		solid("Box01", spot[0] + 0.89, spot[1] + 0.1, randf_range(-12, 12), Vector3(0.82, 0.76, 0.82))


func place_courtyard():
	# The back of the bakery opens onto the court. Leave the gap to its
	# east clear for a shortcut from the south cross street.
	solid("Glover", -2.6, 22.3, 83, SHOP)
	solid("Dyer", 4.4, 26.9, 179, HOUSE)
	solid("Baker", 11.4, 27.1, 184, HOUSE)
	solid("Weaver", 18.3, 24.8, 177, SHOP)
	solid("Tanner", 25.9, 16.9, -83, HOUSE)
	solid("Glover", 25.8, 27.1, -96, SHOP)
	solid("Bench01", 5.4, 23.2, 180, Vector3(2.35, 0.69, 0.65))
	wagon(12.8, 22.8, 86)
	sheltered_prop("Fence", 7.85, 23.45, 180, Vector3(2.8, 1.5, 0.92))
	sheltered_prop("Fence", 1.0, 20.4, 90, Vector3(2.8, 1.5, 0.92))
	solid("Barrel03", 1.4, 21.9, 15, Vector3(0.77, 1, 0.77))
	for spot in [Vector2(0.9, 18.8), Vector2(15.9, 21.6), Vector2(28.3, 20.5)]:
		solid("Streetlamp01", spot.x, spot.y, 0, Vector3(0.46, 3.4, 0.46), 0.84)
	river_sign(11.4, 17.9, -28)

	# A low, sagging line of linen between upstairs windows.
	for i in 8:
		var t := i - 3.5
		var height := 4.22 + 0.044 * t * t
		var line := Vector3(10, height, 20.7 + t)
		var tilt := Basis(Vector3.RIGHT, -0.088 * t)
		beam(line, Vector3(0.025, 0.025, 1.06), OAK, tilt)
		if i in [0, 7]: continue
		var length := 1.05 if i % 2 else 0.72
		var cloth := [IVORY, Color("558f99"), Color("ba583e")][i % 3] as Color
		beam(line - tilt.y * length / 2, Vector3(0.035, length, 0.84), cloth, tilt)
		beam(line - tilt.y * (length - 0.08), Vector3(0.04, 0.04, 0.84), IVORY if i % 3 else CHESTNUT, tilt)
		for side in [-1, 1]:
			beam(line + tilt.z * 0.35 * side, Vector3(0.06, 0.12, 0.04), CHESTNUT, tilt)
	save_mesh("Laundry")
	var laundry := MeshInstance3D.new()
	laundry.name = "Laundry"
	laundry.mesh = load(DIR + "Laundry.res")
	place(laundry, Vector3.ZERO, 0)


func place_old_quarter():
	# Crooked roofs against the hillside. Keep the old well off the lane
	# that curls behind the inn and comes back out beside the courtyard.
	for lot in [[-29.5, -15.2, 80], [-29.6, 6.2, 96], [-28.6, 21.2, 76], [-14.8, 31.4, 177]]:
		solid("Stylized Hut01", lot[0], lot[1], lot[2], Vector3(6, 5, 5.6), 0.91)
	solid("Glover", -29.4, -5.6, 83, SHOP)
	solid("Tanner", -30.1, 13.3, 93, HOUSE)
	solid("Dyer", -21.4, 29.1, 172, HOUSE)
	solid("Weaver", -7.6, 31.1, 186, SHOP)
	passage("Chandler", -20.5, -5.5, 0)
	passage("OldInn", -12, 22.6, -90)
	solid("Well", -20.2, 22.2, 35, Vector3(2.44, 2.7, 2.44))
	solid("Bench01", -25.3, 21.4, 78, Vector3(2.35, 0.69, 0.65))
	solid("Streetlamp01", -26.1, -2.4, 50, Vector3(0.46, 3.4, 0.46), 0.84)


func place_craftsmen():
	# Two yards open onto the road behind the guildhall. The dyers hang
	# their bolts of cloth high enough for a procession to walk underneath.
	solid("Glover", -22, -25, 8, SHOP)
	passage("Spinner", -14.6, -24.9, 90)
	solid("Tanner", -4.9, -25.4, -3, HOUSE)
	passage("Fuller", 5.1, -25.1, 90)
	passage("Potter", 16, -25.6, 0)
	solid("Weaver", 22.3, -25.4, -4, SHOP)
	solid("Dyer", -10.4, -34.5, -5, HOUSE)
	solid("Glover", 10.6, -34.5, 6, SHOP)
	river_sign(12.2, -22, -25)
	solid("Barrel03", -5.7, -21.6, 10, Vector3(0.77, 1, 0.77))
	solid("Barrel03", -4.8, -21.6, 23, Vector3(0.77, 1, 0.77))
	for i in 4:
		var x := (i - 1.5) * 1.12
		var dye := [Color("19578b"), Color("a62632"), Color("da8b1a"), Color("247774")][i] as Color
		var bottom := 2.95 + i % 2 * 0.44
		beam(Vector3(x, 4.8, 0), Vector3(1, 0.08, 0.23), dye)
		for side in [-1, 1]:
			var hem: float = bottom + side * 0.15
			beam(Vector3(x, (4.8 + hem) / 2, side * 0.09), Vector3(1, 4.8 - hem, 0.045), dye)
			for stripe in [0.08, 0.19]:
				beam(Vector3(x, hem + stripe, side * 0.09), Vector3(1, 0.04, 0.055), IVORY)
	beam(Vector3(0, 4.7, 0), Vector3(5, 0.13, 0.13))
	save_mesh("DyedCloth")
	solid("DyedCloth", -9.7, -24.6, 0)
	solid("DyedCloth", 10.6, -24.3, 180)


func place_riverside():
	# Keep the centre of the high street open to the far bank. The crane
	# and stacked cargo mark the turning for the lower landing.
	solid("Weaver", 27.95, -5.7, 0, SHOP).position.y = -0.36
	passage("Boatwright", 28.9, 5.8, 0)
	solid("Barrel03", 30.9, 13.5, 17, Vector3(0.77, 1, 0.77))
	for box in [Vector3(31.9, 0, 13.4), Vector3(32.8, 0, 13.4), Vector3(32.4, 0.76, 13.4)]:
		solid("Box01", box.x, box.z, 0, Vector3(0.82, 0.76, 0.82)).position.y = box.y + 0.07
	beam(Vector3(0, 2.5, 0), Vector3(0.4, 5, 0.4))
	beam(Vector3(1.15, 4.5, 0), Vector3(4, 0.33, 0.32), CHESTNUT)
	beam(Vector3(0.95, 3.46, 0), Vector3(0.24, 2.8, 0.24), OAK, Basis(Vector3.BACK, -PI / 4))
	for y in [0.32, 2.33, 4.06]:
		beam(Vector3(0, y, 0), Vector3(0.46, 0.18, 0.46), IRON)
	drum(Vector3(2.77, 4.5, 0), 0.32, 0.41, OAK, Vector3.BACK)
	drum(Vector3(2.77, 4.5, 0), 0.13, 0.45, BRASS, Vector3.BACK)
	drum(Vector3(3.04, 3.75, 0), 0.035, 1.5, CHESTNUT)
	drum(Vector3(3.04, 3, 0), 0.12, 0.18, IRON, Vector3.BACK)
	save_mesh("Hoist")
	solid("Hoist", 31.1, 12.4, 0, Vector3(0.46, 5, 0.46))
