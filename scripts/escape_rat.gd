extends CharacterBody3D

@onready var animation := $Sketchfab_Scene/AnimationPlayer
@onready var arm: SpringArm3D = $Arm
var controlled := false
var pointer_released := false
var shelter: Vector3
var yaw := 0.0
var pitch := 0.0


func take_control(camera: Camera3D):
	shelter = global_position
	yaw = camera.global_rotation.y
	pitch = camera.global_rotation.x
	arm.add_excluded_object(get_rid())
	arm.global_rotation = Vector3(pitch, yaw, 0)
	$Arm/Camera.global_transform = camera.global_transform
	$Arm/Camera.make_current()
	$HitBox.disabled = false
	controlled = true


func _unhandled_input(event: InputEvent):
	if controlled and event is InputEventMouseMotion and not pointer_released:
		yaw -= event.relative.x * 0.002
		pitch = clampf(pitch - event.relative.y * 0.002, -0.8, 0.35)


func _physics_process(delta: float):
	if not controlled:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if pointer_released:
		input = Vector2.ZERO
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	velocity.x = direction.x * TownRat.SPEED
	velocity.z = direction.z * TownRat.SPEED
	velocity.y += get_gravity().y * delta
	move_and_slide()
	if global_position.y < -5:
		global_position = shelter
		velocity = Vector3.ZERO
		reset_physics_interpolation()
	if direction:
		arm.spring_length = move_toward(arm.spring_length, 1.15, delta * 0.6)
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(14 * delta, 1))
		animation.play("Run")
	else:
		animation.stop()
	arm.global_rotation = Vector3(pitch, yaw, 0)
