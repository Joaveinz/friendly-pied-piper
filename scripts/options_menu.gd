extends Control


func _ready():
	if not AudioServer.is_bus_mute(0):
		$Volume.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(0)) * 100)


func _on_back_pressed():
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_volume_value_changed(value):
	AudioServer.set_bus_mute(0, value == 0)
	if value > 0:
		AudioServer.set_bus_volume_db(0, linear_to_db(value / 100.0))

