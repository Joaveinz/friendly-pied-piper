extends SceneTree

# A path to the far end alone could send followers all the way around a block.
# Check each straight stretch, including the narrow lane beside the guildhall.
const WEST := [
	Vector2(2, 0), Vector2(0.4, -8), Vector2(1, -20.2), Vector2(-24.7, -20.2),
	Vector2(-24.7, 0), Vector2(-4, 0), Vector2(-3, -2.5), Vector2(2, -2.5), Vector2(2, 0),
]
const INN := [
	Vector2(-24.7, 0), Vector2(-24.7, 18.6), Vector2(-16.5, 18.6), Vector2(-16.5, 26.9),
	Vector2(-7, 26.9), Vector2(-7, 18.6), Vector2(-16.5, 18.6),
]
const DYERS := [
	Vector2(1, -20.2), Vector2(-9.7, -20.2), Vector2(-9.7, -29.2),
	Vector2(1, -29.2), Vector2(1, -20.2),
]
const QUAY := [
	Vector2(1, -20.2), Vector2(24.8, -20.2), Vector2(24.8, 0),
	Vector2(24.8, 9.8), Vector2(33, 9.8), Vector2(33, 0), Vector2(24.8, 0),
]
const CROSSINGS := [
	Vector2(-13, 0), Vector2(2, 0), Vector2(11, 0),
	Vector2(1, -20.2), Vector2(5, 20), Vector2(22, -21.5),
]

var failures := 0


func _initialize():
	run.call_deferred()


func run():
	var level := load("res://scenes/Medieval_Town_1.tscn").instantiate() as Node3D
	level.get_node("AudioStreamPlayer").autoplay = false
	root.add_child(level)
	for frame in 60: await physics_frame
	for loop in [WEST, INN, DYERS, QUAY]:
		for i in range(1, loop.size()):
			check_lane(loop[i - 1], loop[i])
	check_tower(level.get_node("NavigationRegion3D/Hameln"))
	level.queue_free()
	await create_timer(0.2).timeout
	OS.delay_msec(300) # Let the audio thread release the birdsong.
	await process_frame
	print("District failures: ", failures)
	quit(1 if failures else 0)


func check_lane(a: Vector2, b: Vector2):
	var start := Vector3(a.x, 1, a.y)
	var end := Vector3(b.x, 1, b.y)
	var path := NavigationServer3D.map_get_path(root.world_3d.navigation_map, start, end, true)
	var distance := 0.0
	for i in range(1, path.size()):
		distance += path[i - 1].distance_to(path[i])
	if path.is_empty() or path[0].distance_to(start) > 0.5 or path[-1].distance_to(end) > 0.5 \
			or distance > a.distance_to(b) + 1:
		failures += 1
		push_error("Expected a direct lane from %s to %s, got %s" % [a, b, path])


func check_tower(town: Node3D):
	# Physics boxes end at the eaves. Test the actual rooflines and hanging cloth.
	var tower := town.get_node("ClockTower") as Node3D
	var roof := tower.global_position + Vector3.UP * 16.5
	var meshes := {}
	for model in town.find_children("*", "MeshInstance3D", true, false):
		if not meshes.has(model.mesh):
			var mesh := TriangleMesh.new()
			mesh.create_from_faces(model.mesh.get_faces())
			meshes[model.mesh] = mesh
		for crossing in CROSSINGS:
			for height in [0.85, 2.3]:
				var eye := Vector3(crossing.x, height, crossing.y)
				var hit: Dictionary = meshes[model.mesh].intersect_segment(model.to_local(eye), model.to_local(roof))
				if hit.is_empty() == tower.is_ancestor_of(model):
					failures += 1
					push_error("Tower sightline from %s failed at %s" % [eye, model.get_path()])
