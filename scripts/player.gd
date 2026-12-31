extends CharacterBody3D

signal playing_changed(is_playing: bool)

const SPEED = 5.0
const RUN_SPEED = 8.0
const MIN_ZOOM = 1.6
const MAX_ZOOM = 10.0
const JUMP_VELOCITY = 4.5
const ANGULAR_ACCELERATION = 10
const RAISE_TIME = 0.3
const LOWER_TIME = 0.4
const PLAY_TIME = 12.0
const BREATH_TIME = 2.0
const REST_TIME = 3.0
const MUSIC_DUCK_DB = -14.0
const FOOTSTEP_TIME = 0.16
const TRAIL_SIZE = 9

static var hint_dismissed := false

## Falling below this height returns the player to the starting position.
@export var fall_height := -5.0

## A held breath keeps the procession moving, but earns no trust.
var is_playing := false
var is_leading := false
var air := PLAY_TIME
var breath_left := 0.0
var footsteps: Array[Vector3] = []
var step_time := 0.0
var is_pointer_released := false
# Seconds the button must stay up before it can start the tune.
var play_lock := 0.01
var level_music: AudioStreamPlayer
var level_music_volume := 0.0
var duck_tween: Tween

# Get the gravity from the project settings to be synced with RigidBody nodes.
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var mouse_sensitivity := 0.001
var twist_input := 0.0
var pitch_input := 0.0

@onready var twist_pivot := get_node("%TwistPivot")
@onready var pitch_pivot := get_node("%TwistPivot/PitchPivot")
@onready var camera_arm: SpringArm3D = $TwistPivot/PitchPivot/CameraArm
@onready var zoom_target := camera_arm.spring_length
@onready var animation_tree = $Skeleton3D/Pete/AnimationTree
@onready var spawn_position := global_position
@onready var pipe_pose: PipePose = $Skeleton3D/Pete/Armature/Skeleton3D/PipePose
@onready var pipe_tune = $PipeTune
@onready var play_hint: Label = $PlayHint/Label

func _ready() -> void:
	var animations: AnimationPlayer = $Skeleton3D/Pete/AnimationPlayer
	animations.get_animation("Running").loop_mode = Animation.LOOP_LINEAR
	animation_tree.active = true
	var cape := preload("res://scripts/cape.gd").new($Skeleton3D/Pete/Armature/Skeleton3D)
	add_child(cape)
	camera_arm.add_excluded_object(get_rid())
	floor_snap_length = 0.2
	floor_constant_speed = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	pipe_tune.instrument = $Skeleton3D/Pete/Pipe
	pipe_tune.note_started.connect(_on_note_started)
	play_hint.visible = not hint_dismissed
	find_level_music.call_deferred()
	
func _exit_tree():
	set_playing(false)
	if duck_tween:
		duck_tween.kill()
	if is_instance_valid(level_music):
		level_music.volume_db = level_music_volume
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		play_lock = 0.2
		set_playing(false)

func _process(delta):
	var is_pressed := Input.is_action_pressed("play_pipe")
	if not is_pressed:
		play_lock = maxf(play_lock - delta, 0.0)
	var wants_to_play := is_pressed and play_lock == 0.0 and not is_pointer_released
	update_breath(delta, wants_to_play)
	var raising := wants_to_play and breath_left <= RAISE_TIME
	pipe_pose.raise = move_toward(pipe_pose.raise, float(raising), delta / (RAISE_TIME if raising else LOWER_TIME))
	set_playing(raising and pipe_pose.raise == 1.0 and breath_left == 0.0, wants_to_play)

func update_breath(delta: float, wants_to_play: bool) -> void:
	if breath_left > 0.0:
		breath_left = maxf(0.0, breath_left - delta)
		if breath_left == 0.0:
			air = PLAY_TIME
	elif is_playing:
		air = maxf(0.0, air - delta)
		if air == 0.0:
			breath_left = BREATH_TIME
	elif not wants_to_play and pipe_pose.raise == 0.0:
		# Only recover with the pipe down, so quick taps can't refill it.
		air = minf(PLAY_TIME, air + delta * PLAY_TIME / (REST_TIME - LOWER_TIME))
	pipe_pose.fatigue = breath_left / BREATH_TIME if breath_left > 0.0 else 1.0 - smoothstep(0.0, 3.0, air)
	pipe_tune.instrument.fatigue = pipe_pose.fatigue

func set_playing(value: bool, held := false) -> void:
	var was_leading := is_leading
	is_leading = value or (was_leading and held)
	if was_leading and not is_leading:
		footsteps.clear()
		step_time = 0.0
	if value == is_playing:
		return
	is_playing = value
	if is_playing:
		pipe_tune.start(was_leading)
		dismiss_hint()
	else:
		pipe_tune.stop()
	duck_level_music()
	playing_changed.emit(is_playing)

func get_feet_position() -> Vector3:
	return $HitBox.global_position + Vector3.DOWN * $HitBox.shape.height * 0.5

func trail_target(follower: TownRat) -> Vector3:
	if footsteps.is_empty():
		return get_feet_position()
	var index := 0
	for rat in get_tree().get_nodes_in_group("rats"):
		if rat == follower:
			break
		if rat.is_following():
			index += 1
	return footsteps[mini(index, footsteps.size() - 1)]

# Prefers a player in the "music" group, then any non-positional player beside this node.
func find_level_music() -> void:
	level_music = get_tree().get_first_node_in_group("music") as AudioStreamPlayer
	if not level_music:
		var players := get_parent().find_children("*", "AudioStreamPlayer", false, false)
		if players:
			level_music = players[0]
	if level_music:
		level_music_volume = level_music.volume_db

func duck_level_music() -> void:
	if not is_instance_valid(level_music) or not is_inside_tree():
		return
	if duck_tween:
		duck_tween.kill()
	duck_tween = create_tween()
	var volume := level_music_volume + (MUSIC_DUCK_DB if is_playing else 0.0)
	duck_tween.tween_property(level_music, "volume_db", volume, 0.4 if is_playing else 1.2)

func dismiss_hint() -> void:
	if play_hint.visible and not hint_dismissed:
		create_tween().tween_property(play_hint, "modulate:a", 0.0, 0.5)
	hint_dismissed = true

func _physics_process(delta):
	camera_arm.spring_length = lerpf(camera_arm.spring_length, zoom_target, 1.0 - exp(-12.0 * delta))
	if global_position.y < fall_height:
		global_position = spawn_position
		footsteps.clear()
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		return

	# Add the gravity.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction = (twist_pivot.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") and pipe_pose.raise == 0.0 and not is_leading
	var speed := RUN_SPEED if sprinting else SPEED
	if is_leading:
		speed = TownRat.SPEED
	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		$Skeleton3D.rotation.y = lerp_angle($Skeleton3D.rotation.y, atan2(velocity.x, velocity.z), delta * ANGULAR_ACCELERATION)
	else:
		velocity.x = 0
		velocity.z = 0

	twist_pivot.rotate_y(twist_input)
	pitch_pivot.rotate_x(pitch_input)
	pitch_pivot.rotation.x = clamp(pitch_pivot.rotation.x,
		deg_to_rad(-30),
		deg_to_rad(30),
	)
	twist_input = 0
	pitch_input = 0
	update_animation_parameters(sprinting, delta)
	move_and_slide()
	# Sampling even at rest brings the tail up to the Piper when he waits.
	if is_leading:
		step_time -= delta
		if step_time <= 0.0:
			step_time += FOOTSTEP_TIME
			footsteps.push_front(get_feet_position())
			if footsteps.size() > TRAIL_SIZE:
				footsteps.pop_back()
	
func _input(event):
	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		is_pointer_released = true
		set_playing(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not is_pointer_released:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			zoom_target = clampf(zoom_target * pow(1.16, step * event.factor), MIN_ZOOM, MAX_ZOOM)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if is_pointer_released:
			is_pointer_released = false
			play_lock = 0.01
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		twist_input -= event.relative.x * mouse_sensitivity
		pitch_input -= event.relative.y * mouse_sensitivity

func _on_music_area_body_entered(body):
	if body.is_in_group("rats"):
		body.is_inside_music_area = true

func _on_music_area_body_exited(body):
	if body.is_in_group("rats"):
		body.is_inside_music_area = false
		
func update_animation_parameters(sprinting: bool, delta: float):
	var moving := not Vector2(velocity.x, velocity.z).is_zero_approx()
	animation_tree["parameters/conditions/is_idle"] = not moving
	animation_tree["parameters/conditions/is_running"] = moving
	animation_tree["parameters/conditions/jump_pressed"] = Input.is_action_just_pressed("ui_accept") and is_on_floor()
	var blend: float = animation_tree["parameters/Run/blend_position"]
	animation_tree["parameters/Run/blend_position"] = move_toward(blend, float(sprinting), delta * 7.0)


func _on_note_started(midi: int) -> void:
	pipe_pose.covered_holes = 6 - [64, 65, 67, 69, 71, 74].bsearch(midi, false)
