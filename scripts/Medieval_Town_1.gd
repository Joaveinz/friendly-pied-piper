extends Node3D

@export_range(0.5, 1.0) var render_scale := 0.67


func _ready():
	# Project-wide downscaling would also shrink Terrain3D's tiny picking viewport.
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_viewport().scaling_3d_scale = render_scale


func _process(_delta):
	if not get_tree().has_group("rats") and not get_tree().has_group("drowning"):
		get_tree().change_scene_to_file("res://scenes/GameWon.tscn")


func _on_death_area_body_entered(body):
	if body.is_in_group("rats") and body.is_alive:
		body.drown($DeathArea.global_position.y)
		$UserInterface/ScoreLabel.increase_score()


func _on_trash_area_body_entered(body):
	if body.is_in_group("rats"):
		body.is_inside_trash_area = true
