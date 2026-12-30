extends Node3D


func _ready():
	var ripple := $Ripple as MeshInstance3D
	ripple.position.y = 0.012
	ripple.scale = Vector3.ONE * 0.25
	var wave := create_tween().set_parallel()
	wave.tween_property(ripple, "scale", Vector3(1.9, 0.35, 1.9), 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	wave.tween_property(ripple, "transparency", 1.0, 0.95).set_delay(0.25)
