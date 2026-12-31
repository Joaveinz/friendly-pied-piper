extends Node3D

const PIPE = preload("res://assets/piper/piper.glb")


func _ready():
	var player := get_node_or_null("../../Player")
	if not player: # The navigation bake only loads static geometry.
		return
	for i in 6:
		var flute := PIPE.instantiate()
		$Shed.add_child(flute)
		flute.position = Vector3(-0.36 + 0.12 * i, 0.65, -0.24)
		flute.rotation = Vector3(-1.86 - 0.06 * (i % 2), 0, 0.25 - 0.07 * i)

	var lost := PIPE.instantiate()
	$Driftwood.add_child(lost)
	lost.position = Vector3(0.26, 0.155, 0.15)
	lost.rotation = Vector3(0.04, 1.78, 0)
	var wood: MeshInstance3D = lost.find_child("Instrument", true, false)
	var wet: StandardMaterial3D = wood.get_active_material(0).duplicate()
	wet.albedo_color *= Color(0.53, 0.63, 0.61)
	wet.roughness = 0.24
	wood.set_surface_override_material(0, wet)
	# The same forked nick in the rosewood, just below the brass ferrule.
	var cut := BoxMesh.new()
	cut.size = Vector3(0.003, 0.003, 0.021)
	cut.material = StandardMaterial3D.new()
	cut.material.albedo_color = Color("f4bc77")
	for pipe in [lost, player.get_node("Skeleton3D/Pete/Pipe")]:
		for side in [-1, 1]:
			var nick := MeshInstance3D.new()
			nick.mesh = cut
			nick.position = Vector3(0.004 * side, 0.015, -0.45)
			nick.rotation.y = side * 0.41
			pipe.add_child(nick)
	for item in find_children("*", "MeshInstance3D", true, false):
		if item != $Pine and not $Bridge.is_ancestor_of(item):
			item.visibility_range_end = 32
