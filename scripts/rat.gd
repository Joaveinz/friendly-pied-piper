class_name TownRat
extends CharacterBody3D

enum State { PAUSE, DASH, FOLLOW }

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D = $Sketchfab_Scene
@onready var root_node = $Sketchfab_Scene/Sketchfab_model/RAT_fbx/Object_2/RootNode
@onready var player = get_parent().get_node_or_null("Player")
@onready var animation_player = $Sketchfab_Scene/AnimationPlayer
@onready var model_basis := model.basis

## True while the rat is close enough to hear the pipe. It follows only if the pipe is also playing.
@export var is_inside_music_area : bool = false
@export var is_inside_trash_area : bool = false
@export var is_alive : bool = true

const SPEED = 4.0
const ACCELERATION = 30.0
const GRAVITY = 9.8
const ANGULAR_ACCELERATION = 10
const WANDER_RADIUS = 4.0
const RIVER_CLEARANCE = 1.5
const STOP_DISTANCE = 0.7
const WAYPOINT_DISTANCE = 0.4
const REPATH_TIME = 0.2
const MAX_FALL_TIME = 3.0

var state := State.PAUSE
var home: Vector3
var path := PackedVector3Array()
var path_index := 0
var dash_speed := SPEED
var dashes_left := 0
var state_time := randf_range(0.1, 2.5)
var look_time := randf_range(0.2, 1.0)
var river_check_time := randf_range(0.0, 0.2)
var stuck_time := 0.0
var fall_time := 0.0
var facing := 0.0
var sniff := 0.0
var river_shape := BoxShape3D.new()


func _ready() -> void:
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(60)
	floor_constant_speed = true
	# Following rats must not block the piper when he turns around.
	if player:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
	home = global_position
	# The agent only handles avoidance here, but it reports no velocity until it has a target.
	nav_agent.target_position = home
	facing = randf_range(-PI, PI)
	root_node.rotation.y = facing
	# Tall enough to notice water below a high bank.
	river_shape.size = Vector3(RIVER_CLEARANCE * 2, 40, RIVER_CLEARANCE * 2)


func is_following() -> bool:
	return is_alive and is_inside_music_area and is_instance_valid(player) and player.is_playing


func _physics_process(delta):
	if is_on_floor():
		fall_time = 0.0
	else:
		velocity.y -= GRAVITY * delta
		fall_time += delta
		if fall_time > MAX_FALL_TIME:
			global_position = home + Vector3.UP * 0.5
			velocity = Vector3.ZERO
			fall_time = 0.0
			pause(1.0)

	state_time -= delta
	if is_following():
		follow()
	elif state == State.FOLLOW:
		home = global_position
		dashes_left = 0
		pause(randf_range(0.2, 0.8))
	else:
		scurry(delta)

	var speed := 0.0 if state == State.PAUSE else (SPEED if state == State.FOLLOW else dash_speed)
	nav_agent.velocity = path_direction() * speed


func follow() -> void:
	if state != State.FOLLOW:
		state = State.FOLLOW
		state_time = 0.0
	if state_time <= 0.0:
		state_time = REPATH_TIME * randf_range(0.8, 1.2)
		set_path(find_path(player.get_feet_position()))


func scurry(delta: float) -> void:
	river_check_time -= delta
	if river_check_time <= 0.0:
		river_check_time = 0.15
		if is_near_river(global_position):
			if state != State.DASH or not is_dash_clear():
				flee_river()
			if state == State.PAUSE:
				return

	if state == State.DASH:
		var moved := get_real_velocity()
		stuck_time = stuck_time + delta if Vector2(moved.x, moved.z).length() < dash_speed * 0.25 else 0.0
		if path_index >= path.size():
			dashes_left -= 1
			pause(randf_range(0.05, 0.25) if dashes_left > 0 else random_rest())
		elif state_time <= 0.0 or stuck_time > 0.35:
			dashes_left = 0
			pause(randf_range(0.2, 0.8))
		return

	look_time -= delta
	if look_time <= 0.0:
		look_time = randf_range(0.25, 1.1)
		facing += randf_range(-1.1, 1.1)
		sniff = randf_range(0.1, 0.35) if randf() < 0.5 else 0.0
	if state_time <= 0.0:
		if dashes_left <= 0:
			dashes_left = randi_range(1, 4)
		start_dash()


func random_rest() -> float:
	return randf_range(2.0, 4.5) if randf() < 0.25 else randf_range(0.4, 1.8)


func pause(duration: float) -> void:
	state = State.PAUSE
	state_time = duration
	look_time = randf_range(0.15, 0.6)
	set_path([])


func dash_along(new_path: PackedVector3Array) -> void:
	state = State.DASH
	dash_speed = randf_range(2.8, 4.8)
	stuck_time = 0.0
	sniff = 0.0
	set_path(new_path)
	state_time = path_length(new_path) / dash_speed + 1.0


func start_dash() -> void:
	for attempt in 8:
		var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.7, 3.0)
		var target := global_position + offset
		if flat_distance(target, home) > WANDER_RADIUS:
			target = home + offset
		var candidate := find_path(target)
		if candidate.is_empty() or flat_distance(candidate[-1], target) > 0.5:
			continue
		if path_length(candidate) > WANDER_RADIUS * 2.0 or river_exposure(candidate) > 0.0:
			continue
		dash_along(candidate)
		return
	pause(randf_range(0.3, 1.0))


# Takes the route that leaves the water's edge soonest.
func flee_river() -> void:
	var best := PackedVector3Array()
	var best_exposure := INF
	for i in 24:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var target := global_position + direction * (2.0 if i < 12 else 4.0)
		var candidate := find_path(target)
		if candidate.is_empty() or flat_distance(candidate[-1], target) > 0.7 or is_near_river(candidate[-1]):
			continue
		var exposure := river_exposure(candidate)
		if exposure < best_exposure:
			best = candidate
			best_exposure = exposure
	if best.is_empty():
		pause(0.5)
		return
	home = best[-1]
	dashes_left = 1
	dash_along(best)


func is_dash_clear() -> bool:
	return not path.is_empty() and not is_near_river(path[-1])


# Metres of the route that lie close to the water.
func river_exposure(route: PackedVector3Array) -> float:
	var exposure := 0.0
	for i in range(1, route.size()):
		var steps := maxi(ceili(flat_distance(route[i - 1], route[i]) / 0.5), 1)
		for step in range(1, steps + 1):
			if is_near_river(route[i - 1].lerp(route[i], float(step) / steps)):
				exposure += 0.5
	return exposure


func is_near_river(point: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = river_shape
	query.transform.origin = point
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 64):
		if hit.collider.is_in_group("river") or hit.collider.name.begins_with("DeathArea"):
			return true
	return false


func find_path(target: Vector3) -> PackedVector3Array:
	var map := nav_agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(map, global_position, target, true, nav_agent.navigation_layers)


func set_path(new_path: PackedVector3Array) -> void:
	path = new_path
	path_index = 0


# Compares positions on the ground plane, because the mesh rarely matches the slope exactly.
func path_direction() -> Vector3:
	if state == State.PAUSE:
		return Vector3.ZERO
	if state == State.FOLLOW and flat_distance(global_position, player.global_position) < STOP_DISTANCE:
		return Vector3.ZERO
	while path_index < path.size() and flat_distance(global_position, path[path_index]) < WAYPOINT_DISTANCE:
		path_index += 1
	var target := global_position
	if path_index < path.size():
		target = path[path_index]
	elif state == State.FOLLOW:
		# The mesh can end at the bank, so the last stretch goes straight for the player.
		target = player.global_position
	var direction := target - global_position
	direction.y = 0
	return direction.normalized()


func path_length(route: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, route.size()):
		length += route[i - 1].distance_to(route[i])
	return length


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _on_navigation_agent_3d_velocity_computed(safe_velocity):
	if not is_alive:
		return
	var delta := get_physics_process_delta_time()
	if state == State.PAUSE:
		safe_velocity = Vector3.ZERO
	safe_velocity.y = velocity.y
	velocity = velocity.move_toward(safe_velocity, ACCELERATION * delta)
	move_and_slide()
	animate(delta)


func animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.1:
		animation_player.stop()
	else:
		animation_player.play("Run")
		animation_player.speed_scale = 0.5 * speed / SPEED
		facing = atan2(velocity.x, velocity.z)
	root_node.rotation.y = lerp_angle(root_node.rotation.y, facing, minf(delta * ANGULAR_ACCELERATION, 1.0))

	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	var tilt := Basis(Quaternion(Vector3.UP, normal))
	var nose_up := sniff * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.03)) if state == State.PAUSE else 0.0
	var right := Vector3.RIGHT.rotated(Vector3.UP, root_node.rotation.y)
	var target := tilt * Basis(right, -nose_up) * model_basis
	model.basis = model.basis.orthonormalized().slerp(target.orthonormalized(), minf(delta * 12.0, 1.0))


func drown(surface_y: float) -> void:
	is_alive = false
	remove_from_group("rats")
	add_to_group("drowning")
	set_physics_process(false)
	nav_agent.set_deferred("avoidance_enabled", false)
	$HitBox.set_deferred("disabled", true)
	$Area3D/CollisionShape3D.set_deferred("disabled", true)
	var entry := global_position
	entry.y = surface_y
	var drift := Vector3(velocity.x, 0, velocity.z).normalized() * 0.85
	velocity = Vector3.ZERO
	animation_player.play("Run")
	animation_player.speed_scale = 0.85
	var splash := preload("res://scenes/splash.tscn").instantiate()
	add_child(splash)
	splash.global_position = entry
	var tween := create_tween()
	tween.tween_method(_sink.bind(entry, drift), 0.0, 1.0, 1.5)
	tween.tween_callback(queue_free)


func _sink(t: float, entry: Vector3, drift: Vector3) -> void:
	# Paddle, bob twice, then roll over as the water closes above the rat.
	var sinking := smoothstep(0.52, 0.94, t)
	var bob := sin(t * TAU * 3.0) * 0.065 * (1.0 - sinking)
	global_position = entry + drift * (1.0 - (1.0 - t) ** 2)
	global_position.y += bob - 0.06 - sinking * 0.55
	var forward := Vector3.BACK.rotated(Vector3.UP, root_node.rotation.y)
	var pitch := Basis(Vector3.UP.cross(forward), -0.45 + bob * 4.0)
	model.basis = Basis(forward, sinking * 1.65) * pitch * model_basis
	animation_player.speed_scale = 0.85 * (1.0 - sinking)
