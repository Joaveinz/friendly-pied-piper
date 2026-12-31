class_name TownRat
extends CharacterBody3D

enum State { PAUSE, DASH, FOLLOW, PASSAGE, ALERT, FLEE, HIDE, PEEK, LISTEN, APPROACH, FORAGE, DISTRACTED, WAIT }
enum Personality { COMMON, TIMID, GREEDY, STUBBORN, BLACK }

const CHARM_TIMES := {
	Personality.COMMON: 1.5,
	Personality.TIMID: 3.0,
	Personality.GREEDY: 2.0,
	Personality.STUBBORN: 5.0,
	Personality.BLACK: 6.0,
}
const COATS := {
	Personality.TIMID: Color("e0efff"),
	Personality.GREEDY: Color("ffcf92"),
	Personality.STUBBORN: Color("c19586"),
	Personality.BLACK: Color("585464"),
}

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var usual_radius := nav_agent.radius
@onready var model: Node3D = $Sketchfab_Scene
@onready var root_node = $Sketchfab_Scene/Sketchfab_model/RAT_fbx/Object_2/RootNode
@onready var player = get_parent().get_node_or_null("Player")
@onready var animation_player = $Sketchfab_Scene/AnimationPlayer
@onready var model_basis := model.basis

## Overlap with the Piper's music area alone doesn't guarantee a clear sound path.
@export var is_inside_music_area : bool = false
@export var is_alive : bool = true
## Seconds to wait before wandering. Zero uses the usual random pause.
@export var initial_pause := 0.0
## Number of deliveries before the rat leaves its nest. Zero starts in town.
@export var emerge_at := 0
@export var personality := Personality.COMMON
## Zero uses the personality's normal charm time.
@export_range(0, 12, 0.1, "or_greater", "suffix:s") var charm_time_override := 0.0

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
const ALERT_DISTANCE = 4.0
const SCARE_DISTANCE = 3.0
const QUIET_TIME = 1.5
const CURIOSITY = 0.3
const APPROACH_SPEED = 1.5
const CORNER_GRACE = 1.1
const TRUST_GRACE = 3.0
const RECOVERY_GRACE = 6.0
const FORGET_TIME = 10.0
const CATCH_UP_SPEED = 5.2

var state := State.PAUSE
var hears_pipe := false
var corner_time := 0.0
var out_of_earshot := 0.0
var enchantment := 0.0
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
var player_falling := false
var shelter: Marker3D
var diversion_cooldown := 0.0
var rival_call := Vector3.INF
var recovery_time := 0.0


func _ready() -> void:
	if personality != Personality.COMMON:
		var fur := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var coat := fur.get_active_material(0).duplicate() as StandardMaterial3D
		coat.albedo_color = COATS[personality]
		fur.material_override = coat
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(60)
	floor_constant_speed = true
	# Following rats must not block the piper when he turns around.
	if player:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
	home = global_position
	if initial_pause > 0.0:
		pause(initial_pause)
	# The agent only handles avoidance here, but it reports no velocity until it has a target.
	nav_agent.target_position = home
	facing = randf_range(-PI, PI)
	root_node.rotation.y = facing
	# Tall enough to notice water below a high bank.
	river_shape.size = Vector3(RIVER_CLEARANCE * 2, 40, RIVER_CLEARANCE * 2)
	if emerge_at > 0:
		remove_from_group("rats")
		add_to_group("nests")
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED


func emerge() -> void:
	remove_from_group("nests")
	add_to_group("rats")
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	pause(initial_pause if initial_pause > 0.0 else 2.0)
	if emerge_at == 19:
		state = State.WAIT


func is_following() -> bool:
	return is_alive and (hears_pipe or corner_time > 0.0) and enchantment >= 1.0 and not is_frightened()


# Called for an audible rival phrase. A fully charmed stubborn rat stays loyal
# until ordinary silence or separation has begun to erode its trust.
func apply_competing_song(loss: float) -> bool:
	if not is_alive or loss <= 0.0 or enchantment <= 0.0:
		return false
	if personality == Personality.STUBBORN and enchantment >= 1.0:
		return false
	enchantment = maxf(0.0, enchantment - loss)
	return true


func has_sound_path(feet: Vector3) -> bool:
	# Sound travels under carts and through the low bakery passage at rat height.
	var ear: Vector3 = $HitBox.position
	var query := PhysicsRayQueryParameters3D.create($HitBox.global_position, feet + ear)
	var bodies: Array[RID] = [player.get_rid()]
	for rat in get_tree().get_nodes_in_group("rats"):
		bodies.append(rat.get_rid())
	query.exclude = bodies
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(query).is_empty():
		return true
	# A rat beside the mouth can also hear a song coming straight down the tunnel.
	var entry := nearby_passage()
	if not entry:
		return false
	query.from = entry.get_node("Entrance").global_position + ear
	if not space.intersect_ray(query).is_empty():
		return false
	query.to = $HitBox.global_position
	return space.intersect_ray(query).is_empty()


func listen(delta: float) -> void:
	var in_range := false
	var clear := false
	if is_instance_valid(player) and player.is_leading:
		var feet: Vector3 = player.get_feet_position()
		in_range = global_position.distance_to(feet) <= 8.0
		clear = in_range and has_sound_path(feet)
	hears_pipe = clear and player.is_playing
	if not in_range:
		corner_time = 0.0
	elif not clear:
		corner_time = maxf(0.0, corner_time - delta)
	# A held breath preserves a clear trail, but silence still counts toward decay.
	if not hears_pipe:
		out_of_earshot += delta
		if out_of_earshot > TRUST_GRACE:
			var fading := minf(delta, out_of_earshot - TRUST_GRACE)
			enchantment = maxf(0.0, enchantment - fading / (FORGET_TIME - TRUST_GRACE))
		return
	out_of_earshot = 0.0
	if state == State.FLEE:
		return
	var distance := flat_distance(global_position, player.global_position)
	if state == State.WAIT:
		enchantment = 1.0
	elif state == State.DISTRACTED and (rival_call.is_finite() or distance > 2.0):
		return
	if state == State.FORAGE:
		if distance > 2.0:
			return
		pause(0.0)
	elif personality == Personality.GREEDY and enchantment < 1.0 and distance > 2.0:
		if state != State.PASSAGE and not is_frightened() and diversion_cooldown <= 0.0 and seek_food():
			return
	var charm_time: float = charm_time_override if charm_time_override > 0.0 else CHARM_TIMES[personality]
	if distance > 5.0:
		# Curiosity draws the rat closer, but can't earn full trust at a distance.
		if enchantment < CURIOSITY:
			enchantment = minf(CURIOSITY, enchantment + delta * 0.5 / charm_time)
	else:
		enchantment = minf(1.0, enchantment + delta * (2.0 if distance <= 2.0 else 1.0) / charm_time)
	if state == State.HIDE and enchantment >= CURIOSITY:
		state_time = 0.0
	if is_following():
		corner_time = CORNER_GRACE


func is_frightened() -> bool:
	return state in [State.FLEE, State.HIDE, State.PEEK]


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
	diversion_cooldown -= delta
	recovery_time -= delta
	if state == State.FORAGE and state_time <= 0.0:
		pause(random_rest())
	var landed: bool = player_falling and is_instance_valid(player) and player.is_on_floor()
	player_falling = is_instance_valid(player) and player.velocity.y < -2.5
	listen(delta)
	# Leave room to pass each other at a bend without steering the tail into cover.
	nav_agent.radius = 0.32 if is_following() else usual_radius
	# Finish the squeeze even if the pipe stops. Repathing inside the
	# foundation would snap the route back onto the nearest street.
	if state == State.PASSAGE and path_index < path.size() and state_time > 0.0:
		nav_agent.velocity = path_direction() * SPEED
		return
	if is_following():
		if state == State.DISTRACTED:
			# A long search for a lost rat must not use up its safe return.
			recovery_time = RECOVERY_GRACE
		follow(State.FOLLOW)
	elif state in [State.DISTRACTED, State.WAIT]:
		# Finish the detour, then wait for the Piper instead of wandering off.
		nav_agent.velocity = path_direction() * SPEED
		return
	elif hears_pipe and not is_frightened() and state != State.FORAGE:
		if enchantment >= CURIOSITY:
			follow(State.APPROACH)
		else:
			state = State.LISTEN
			set_path([])
			var offset: Vector3 = player.global_position - global_position
			facing = atan2(offset.x, offset.z)
	elif state in [State.LISTEN, State.APPROACH, State.FOLLOW, State.PASSAGE]:
		home = global_position
		dashes_left = 0
		# Give the Piper time to rest before the procession wanders off.
		pause(TRUST_GRACE - out_of_earshot if enchantment >= 1.0 else randf_range(0.2, 0.8))
	else:
		scurry(delta, landed)

	var speed := dash_speed if state == State.DASH else SPEED
	if state in [State.PEEK, State.APPROACH]:
		speed = APPROACH_SPEED
	elif state == State.FOLLOW and not path.is_empty() and flat_distance(global_position, path[-1]) > 1.5:
		speed = CATCH_UP_SPEED
	nav_agent.velocity = path_direction() * speed


func nearby_passage() -> Marker3D:
	for entry in get_tree().get_nodes_in_group("rat_passages"):
		if flat_distance(global_position, entry.get_node("Entrance").global_position) > 3.0:
			continue
		var exit_spot := entry.get_node(entry.get_meta("other_end"))
		if flat_distance(player.global_position, exit_spot.get_node("Entrance").global_position) <= 3.0:
			return entry
	return null


func follow(next_state: State) -> void:
	if state != next_state:
		state = next_state
		state_time = 0.0
	if state_time <= 0.0:
		var entry := nearby_passage()
		if entry and take_passage(entry):
			return
		state_time = REPATH_TIME * randf_range(0.8, 1.2)
		var target: Vector3 = player.trail_target(self) if state == State.FOLLOW else player.get_feet_position()
		set_path(find_path(target))
		# The mesh can end at the bank. Finish the last stretch into the water.
		if state == State.FOLLOW and hears_pipe and is_near_river(target):
			path.append(target)


func take_passage(entry: Marker3D, escaping := false) -> bool:
	var route := path_to_shelter(entry)
	if route.is_empty():
		return false
	var exit_spot := entry.get_node(entry.get_meta("other_end"))
	route.append(exit_spot.global_position)
	route.append(exit_spot.get_node("Entrance").global_position)
	var length := path_length(route)
	if escaping and (length > 18.0 or river_exposure(route) > 0.0):
		return false
	set_path(route)
	state = State.PASSAGE
	state_time = length / SPEED + 2.0
	return true


func path_to_shelter(spot: Marker3D) -> PackedVector3Array:
	var entrance: Vector3 = spot.get_node("Entrance").global_position
	var route := find_path(entrance)
	if route.is_empty() or flat_distance(route[-1], entrance) > WAYPOINT_DISTANCE:
		return PackedVector3Array()
	route.append(spot.global_position)
	return route


func react_to_player(landed: bool) -> void:
	if not is_instance_valid(player):
		return
	var distance := flat_distance(global_position, player.global_position)
	if distance > ALERT_DISTANCE:
		return
	var motion: Vector3 = player.get_real_velocity()
	var speed := Vector2(motion.x, motion.z).length()
	if not landed and speed < 0.1 and absf(motion.y) < 0.5:
		return
	var query := PhysicsRayQueryParameters3D.create($HitBox.global_position, player.get_feet_position() + Vector3.UP * 0.5)
	query.exclude = [get_rid(), player.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	if state == State.HIDE:
		state_time = QUIET_TIME
		return
	if is_near_river(global_position):
		return
	if personality == Personality.BLACK and diversion_cooldown <= 0.0:
		# Retry blocked routes sparingly and give the Piper time to reach the exit.
		diversion_cooldown = 0.5
		for entry in get_tree().get_nodes_in_group("rat_passages"):
			if flat_distance(global_position, entry.global_position) < 11.0 and take_passage(entry, true):
				diversion_cooldown = 15.0
				return
	var timid := personality == Personality.TIMID
	var startled: bool = landed or speed > player.SPEED + 0.5 or timid
	if startled and distance < (ALERT_DISTANCE if timid else SCARE_DISTANCE) and flee_to_shelter():
		return
	if state != State.ALERT:
		state = State.ALERT
		set_path([])
	state_time = 0.8
	var offset: Vector3 = player.global_position - global_position
	facing = atan2(offset.x, offset.z)


func flee_to_shelter() -> bool:
	# A second rat can block the first one's way back out.
	var occupied: Array[Marker3D] = []
	for rat in get_tree().get_nodes_in_group("rats"):
		if rat.is_frightened():
			occupied.append(rat.shelter)
	var shortest := INF
	for spot in get_tree().get_nodes_in_group("rat_shelters"):
		if spot in occupied or flat_distance(global_position, spot.global_position) >= shortest:
			continue
		var route := path_to_shelter(spot)
		if route.is_empty():
			continue
		var length := path_length(route)
		if length < shortest and river_exposure(route) == 0.0:
			shortest = length
			shelter = spot
			set_path(route)
	if shortest == INF:
		return false
	state = State.FLEE
	enchantment = 0.0
	# Allow for other fleeing rats crossing this route on the way to cover.
	state_time = shortest / SPEED + 2.0
	dashes_left = 0
	return true


func seek_food() -> bool:
	# The produce stalls have fruit above their openings. Loose food can
	# provide its own walkable marker in the rat_food group.
	var food := get_tree().get_nodes_in_group("rat_food")
	for spot in get_tree().get_nodes_in_group("rat_shelters"):
		if spot.get_parent().name in ["Orchard", "Greengrocer", "Harvest"]:
			food.append(spot.get_node("Entrance"))
	var shortest := 5.0
	var best := PackedVector3Array()
	for target in food:
		if flat_distance(global_position, target.global_position) >= shortest:
			continue
		var route := find_path(target.global_position)
		if route.is_empty() or flat_distance(route[-1], target.global_position) > WAYPOINT_DISTANCE:
			continue
		var length := path_length(route)
		if length < shortest and river_exposure(route) == 0.0:
			best = route
			shortest = length
	if best.is_empty():
		diversion_cooldown = 0.5
		return false
	set_path(best)
	state = State.FORAGE
	state_time = shortest / SPEED + 1.5
	diversion_cooldown = 10.0
	return true


func scurry(delta: float, landed: bool) -> void:
	river_check_time -= delta
	if river_check_time <= 0.0:
		river_check_time = 0.15
		if is_near_river(global_position):
			if state != State.DASH or not is_dash_clear():
				flee_river()
			if state == State.PAUSE:
				return
		elif state == State.FLEE and path_index > 0 and path_index < path.size() - 1:
			# Avoidance can push a rat past a turn. Replan instead of doubling back.
			var closest := Geometry3D.get_closest_point_to_segment(global_position, path[path_index - 1], path[path_index])
			if flat_distance(global_position, closest) > 1.0:
				var route := path_to_shelter(shelter)
				if not route.is_empty() and river_exposure(route) == 0.0:
					set_path(route)

	if state not in [State.FLEE, State.PEEK] and not hears_pipe:
		react_to_player(landed)
	if state in [State.PASSAGE, State.FORAGE]:
		return
	if state == State.ALERT:
		if state_time <= 0.0:
			pause(random_rest())
		return
	if state == State.FLEE:
		if path_index >= path.size():
			state = State.HIDE
			state_time = QUIET_TIME
			set_path([])
		elif state_time <= 0.0:
			# Another rat may have taken the opening.
			home = global_position
			pause(0.5)
		return
	if state == State.HIDE:
		if state_time <= 0.0:
			state = State.PEEK
			state_time = 1.4
			set_path([shelter.get_node("Entrance").global_position])
		return
	if state == State.PEEK:
		if state_time <= 0.0 or (hears_pipe and path_index >= path.size()):
			home = global_position
			pause(random_rest())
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
		if personality == Personality.GREEDY and enchantment < 1.0 and diversion_cooldown <= 0.0 and seek_food():
			return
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
	if state in [State.APPROACH, State.FOLLOW] and flat_distance(global_position, player.global_position) < STOP_DISTANCE:
		return Vector3.ZERO
	while path_index < path.size() and flat_distance(global_position, path[path_index]) < WAYPOINT_DISTANCE:
		path_index += 1
	var target := global_position
	if path_index < path.size():
		target = path[path_index]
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
	if state in [State.PAUSE, State.ALERT, State.HIDE, State.LISTEN, State.WAIT] \
			or (state in [State.PEEK, State.DISTRACTED] and path_index >= path.size()):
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
	if rival_call.is_finite():
		var offset := rival_call - global_position
		facing = atan2(offset.x, offset.z)
	root_node.rotation.y = lerp_angle(root_node.rotation.y, facing, minf(delta * ANGULAR_ACCELERATION, 1.0))

	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	var tilt := Basis(Quaternion(Vector3.UP, normal))
	var nose_up := sniff * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.03)) if state == State.PAUSE else 0.0
	if state in [State.ALERT, State.PEEK]:
		nose_up = 0.5
	elif rival_call.is_finite() or state == State.LISTEN or (state == State.HIDE and hears_pipe):
		nose_up = 0.65
	elif state == State.APPROACH:
		nose_up = 0.25
	var right := Vector3.RIGHT.rotated(Vector3.UP, root_node.rotation.y)
	var target := tilt * Basis(right, -nose_up) * model_basis
	model.basis = model.basis.orthonormalized().slerp(target.orthonormalized(), minf(delta * 12.0, 1.0))


func drown(surface_y: float) -> void:
	is_alive = false
	hears_pipe = false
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
