extends Node3D

func _process(_delta):
	if not get_tree().has_group("rats"):
		get_tree().change_scene_to_file("res://scenes/GameWon.tscn")


func _on_death_area_body_entered(body):
	if body.is_in_group("rats") and body.is_alive:
		body.is_alive = false
		body.queue_free()
		$UserInterface/ScoreLabel.increase_score()


func _on_trash_area_body_entered(body):
	if body.is_in_group("rats"):
		body.is_inside_trash_area = true
