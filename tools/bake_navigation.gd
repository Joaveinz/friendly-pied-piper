extends SceneTree
# Rebakes the level navigation mesh from the props and the terrain. Run with:
#   godot --headless --script res://tools/bake_navigation.gd

const LEVEL := "res://scenes/Medieval_Town_1.tscn"
const OUTPUT := "res://assets/terrain/navigation.res"
const VALLEY := AABB(Vector3(-100, -10, -100), Vector3(200, 60, 200))


func _initialize():
	run.call_deferred()


func run():
	if not ResourceLoader.exists(OUTPUT):
		ResourceSaver.save(NavigationMesh.new(), OUTPUT)
	var level: Node3D = load(LEVEL).instantiate()
	level.set_script(null)
	# Only the region contributes static geometry. Avoid starting actors, cloth
	# simulation and music or disabling the physics space needed by Terrain3D.
	for child in level.get_children():
		if child is not NavigationRegion3D:
			child.free()
	# Terrain3D still needs a clipmap target without the player camera.
	level.add_child(Camera3D.new())
	root.add_child(level)
	await process_frame

	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"town_geometry"
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_height = 0.75
	mesh.agent_radius = 0.5
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 40.0
	mesh.region_min_size = 8.0
	mesh.edge_max_error = 1.0
	mesh.detail_sample_distance = 4.0
	mesh.detail_sample_max_error = 1.0

	var props := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, props, level)
	# A raised copy leaves no headroom on top of low props, which rats cannot climb.
	var source := NavigationMeshSourceGeometryData3D.new()
	source.merge(props)
	var vertices := props.get_vertices()
	for i in range(1, vertices.size(), 3):
		vertices[i] += 0.5
	source.append_arrays(vertices, props.get_indices())

	var terrain: Terrain3D = level.get_node("NavigationRegion3D/Terrain3D")
	source.add_faces(terrain.generate_nav_mesh_source_geometry(VALLEY), Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)

	# The bake is in world space and the region is not at the origin.
	var to_region: Transform3D = level.get_node("NavigationRegion3D").global_transform.affine_inverse()
	mesh.vertices = to_region * mesh.vertices
	ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Navigation polygons: ", mesh.get_polygon_count())
	level.free()
	quit(0 if mesh.get_polygon_count() else 1)
