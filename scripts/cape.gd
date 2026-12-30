extends SoftBody3D

# A continuous cloth grid replaces the imported mantle's split embroidery seams.
const WIDTH := 13
const HEIGHT := 16
const PIN_COUNT := WIDTH * 2
const COLLAR_CENTER := 6

var rig: Skeleton3D
var model: Node3D
var spine: int
var rest_to_spine: Transform3D
var pattern := PackedVector3Array()
var last_frame: Transform3D


func _init(skeleton_node: Skeleton3D):
	name = "Cape"
	rig = skeleton_node
	model = rig.get_parent().get_parent()
	spine = rig.find_bone("mixamorig1_Spine2")
	var rest := rig.global_transform * rig.get_bone_global_rest(spine)
	rest_to_spine = rest.affine_inverse() * model.global_transform
	top_level = true
	collision_layer = 0
	collision_mask = 0
	ray_pickable = false
	simulation_precision = 10
	linear_stiffness = 0.98
	damping_coefficient = 9.0
	total_mass = 0.4
	last_frame = model.global_transform
	mesh = make_cloth(last_frame)


func shoulder_frame() -> Transform3D:
	return rig.global_transform * rig.get_bone_global_pose(spine) * rest_to_spine


func make_cloth(anchor: Transform3D) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wool := ShaderMaterial.new()
	wool.shader = preload("res://assets/models/larry/cape.gdshader")
	surface.set_material(wool)
	for row in HEIGHT:
		var v := float(row) / (HEIGHT - 1)
		for col in WIDTH:
			var u := float(col) / (WIDTH - 1)
			var side := u * 2.0 - 1.0
			var pleat := cos(u * TAU * 3.0) * (0.013 + 0.016 * v)
			var point := Vector3(side * (0.21 + 0.17 * v), 1.45 - v * 0.95,
				-0.148 - v * 0.33 + 0.055 * side * side + pleat)
			pattern.append(point)
			surface.set_uv(Vector2(u, v))
			surface.add_vertex(anchor * point)
			if row > 0 and col > 0:
				var i := row * WIDTH + col
				for index in [i - WIDTH - 1, i - 1, i, i - WIDTH - 1, i, i - WIDTH]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


func _ready():
	for i in PIN_COUNT:
		set_point_pinned(i, true)


func _physics_process(delta: float) -> void:
	var anchor := shoulder_frame()
	var frame := model.global_transform
	var speed := frame.origin.distance_to(last_frame.origin) / delta
	var lift := minf(1.0, speed / get_parent().RUN_SPEED)
	# The running clip leans the chest forward. Keep the collar on the
	# outside of the padded coat as the shoulder blades rotate.
	anchor.origin -= frame.basis.z * 0.07 * lift * lift
	var body := get_physics_rid()
	for i in PIN_COUNT:
		PhysicsServer3D.soft_body_move_point(body, i, anchor * pattern[i])
	# Simulate in the moving character's frame so a respawn never stretches
	# the cloth. Gentle restoring forces replace Jolt's missing bend constraints.
	var inverse := last_frame.affine_inverse()
	var mass := total_mass / pattern.size()
	var collar := frame.affine_inverse() * anchor * pattern[COLLAR_CENTER] - pattern[COLLAR_CENTER]
	for i in range(PIN_COUNT, pattern.size()):
		var local := inverse * get_point_transform(i)
		var drop := pattern[0].y - pattern[i].y
		PhysicsServer3D.soft_body_move_point(body, i, frame * local)
		var target := pattern[i] + collar
		target.z -= 0.6 * drop * lift + 0.09 * lift
		target.y += 0.34 * drop * lift * lift
		var restoring := (target - local) * Vector3(130, 50, 70)
		apply_impulse(i, frame.basis * restoring * mass * delta)
	last_frame = frame
