class_name PipePose
extends SkeletonModifier3D

## Keeps the pipe in the right hand and blends both arms into a playing pose.
## Works in the space of the pipe's parent: metres, +Y up, +Z forward, +X to the character's left.

const FINGERS = ["Index", "Middle", "Ring", "Pinky"]
const HEAD_TILT = 0.12
const MOUTH = Vector3(0, 0.022, 0.138) # Lips relative to the head bone.
const PIPE_PITCH = 0.75
const FOREARM_TWIST = 0.6

@export var pipe: Node3D

## 0 = carried at the side, 1 = at the lips.
var raise := 0.0
var fatigue := 0.0
## How many finger holes are covered, counted from the mouthpiece. Drives the fingers.
var covered_holes := 6

var arms := {}
var fingers := {}
var head: int
var to_model: Transform3D
var from_model: Transform3D
var lifts := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	var skeleton := get_skeleton()
	head = skeleton.find_bone("mixamorig1_Head")
	for side in ["Left", "Right"]:
		arms[side] = [
			skeleton.find_bone("mixamorig1_%sArm" % side),
			skeleton.find_bone("mixamorig1_%sForeArm" % side),
			skeleton.find_bone("mixamorig1_%sHand" % side),
		]
		for finger in FINGERS + ["Thumb"]:
			for joint in [1, 2, 3]:
				var bone_name := "%sHand%s%d" % [side, finger, joint]
				fingers[bone_name] = skeleton.find_bone("mixamorig1_" + bone_name)


func _process_modification_with_delta(delta: float) -> void:
	if not pipe:
		return
	var skeleton := get_skeleton()
	to_model = pipe.get_parent().global_transform.affine_inverse() * skeleton.global_transform
	from_model = to_model.affine_inverse()
	var weight := smoothstep(0.0, 1.0, raise)

	# Lift the collarbones before solving the arms back to the pipe.
	if fatigue > 0.0:
		for side in arms:
			var shoulder := skeleton.get_bone_parent(arms[side][0])
			var lift := 0.4 if side == "Left" else -0.4
			set_bone_basis(shoulder, Basis(Vector3.BACK, lift * fatigue * weight) * get_bone(shoulder).basis)

	var left_hand := get_bone(arms.Left[2])
	var right_hand := get_bone(arms.Right[2])
	var head_pose := get_bone(head)
	head_pose.basis = head_pose.basis.slerp(Basis(Vector3.RIGHT, HEAD_TILT), weight * 0.85)
	set_bone_basis(head, head_pose.basis)

	var carried := right_hand * carried_grip().affine_inverse()
	var played := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PIPE_PITCH), head_pose * MOUTH)
	var pose := carried.interpolate_with(played, weight)
	pose.origin += Vector3(0, 0, 0.12) * sin(weight * PI)
	pipe.transform = pose

	if weight > 0.0:
		var right_grip := carried_grip().interpolate_with(playing_grip("Right"), weight)
		reach("Right", pose * right_grip, Vector3(-0.75, -1.0, -0.15), weight)
		reach("Left", left_hand.interpolate_with(pose * playing_grip("Left"), weight), Vector3(0.75, -1.0, -0.15), weight)
	pose_fingers(weight, delta)


func carried_grip() -> Transform3D:
	return hand_on_pipe("Right", Vector3(0.095, 0.035, -0.27), 0.0, 0.0)


func playing_grip(side: String) -> Transform3D:
	if side == "Left":
		return hand_on_pipe(side, Vector3(-0.112, -0.022, -0.14), 0.4, 0.6)
	return hand_on_pipe(side, Vector3(0.112, -0.022, -0.25), 0.4, 0.6)


# Palm towards the holes and fingers across the shaft, thumb side nearest the mouth.
# Sweep turns the fingers towards the bell and lift raises them above the wrist.
func hand_on_pipe(side: String, wrist: Vector3, sweep: float, lift: float) -> Transform3D:
	var hand := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
	var direction := 1.0
	if side == "Right":
		hand = Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
		direction = -1.0
	return Transform3D(Basis(Vector3.UP, sweep * direction) * Basis(Vector3.BACK, lift * direction) * hand, wrist)


func reach(side: String, target: Transform3D, elbow_direction: Vector3, weight: float) -> void:
	var upper := get_bone(arms[side][0])
	var lower := get_bone(arms[side][1])
	var hand := get_bone(arms[side][2])
	var upper_length := upper.origin.distance_to(lower.origin)
	var lower_length := lower.origin.distance_to(hand.origin)
	var offset := target.origin - upper.origin
	var distance := clampf(offset.length(), 0.05, (upper_length + lower_length) * 0.999)
	var axis := offset.normalized()
	var current := (lower.origin - upper.origin).slide(axis).normalized()
	var pole := current.lerp(elbow_direction.slide(axis).normalized(), weight).slide(axis).normalized()
	var along := (upper_length ** 2 + distance ** 2 - lower_length ** 2) / (2.0 * distance)
	var elbow := upper.origin + axis * along + pole * sqrt(maxf(upper_length ** 2 - along ** 2, 0.0))
	var wrist := upper.origin + axis * distance

	set_bone_basis(arms[side][0], aim(upper.basis, elbow - upper.origin))
	lower = get_bone(arms[side][1])
	var forearm := aim(lower.basis, wrist - elbow)
	forearm = forearm.slerp(aim(target.basis, wrist - elbow), FOREARM_TWIST * weight)
	set_bone_basis(arms[side][1], forearm)
	set_bone_basis(arms[side][2], target.basis)


func aim(bone_basis: Basis, direction: Vector3) -> Basis:
	return Basis(Quaternion(bone_basis.y, direction.normalized())) * bone_basis


func pose_fingers(weight: float, delta: float) -> void:
	for i in lifts.size():
		var lifted := 1.0 if i >= covered_holes else 0.0
		lifts[i] = move_toward(lifts[i], lifted * weight, delta * 12.0)
	for i in FINGERS.size():
		var left_lift: float = lifts[i] if i < 3 else 0.0
		var right_lift: float = lifts[i + 3] if i < 3 else 0.0
		var playing := Vector3(0.75, 0.6, 0.3)
		var closed := Vector3(1.15, 1.35, 0.9)
		curl("LeftHand" + FINGERS[i], playing + Vector3.LEFT * left_lift * 0.35, weight)
		curl("RightHand" + FINGERS[i], closed.lerp(playing + Vector3.LEFT * right_lift * 0.35, weight), 1.0)
	curl("LeftHandThumb", Vector3(0.5, 0.3, 0.3), weight)
	curl("RightHandThumb", Vector3(0.5, 0.3, 0.3), weight)
	# Wraps the thumb around the shaft while the pipe is carried.
	bend("RightHandThumb1", Quaternion.from_euler(Vector3(0.4, -0.06, 0.46)), 1.0 - weight)
	bend("RightHandThumb2", Quaternion(Vector3.BACK, 0.3), 1.0 - weight)
	bend("RightHandThumb3", Quaternion(Vector3.BACK, 0.3), 1.0 - weight)


func curl(finger: String, angles: Vector3, weight: float) -> void:
	for joint in 3:
		bend(finger + str(joint + 1), Quaternion(Vector3.RIGHT, angles[joint]), weight)


func bend(bone_name: String, offset: Quaternion, weight: float) -> void:
	var skeleton := get_skeleton()
	var bone: int = fingers[bone_name]
	var bent := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * offset
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(bent, weight))


func get_bone(bone: int) -> Transform3D:
	return (to_model * get_skeleton().get_bone_global_pose(bone)).orthonormalized()


func set_bone_basis(bone: int, model_basis: Basis) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = (from_model.basis * model_basis).orthonormalized()
	skeleton.set_bone_global_pose(bone, pose)
