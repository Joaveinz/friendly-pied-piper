extends Node3D

@export_range(0.5, 1.0) var render_scale := 0.67
const INTEGRATED_TARGET := Vector2(1600, 900)
@onready var counter = $UserInterface/ScoreLabel


func _ready():
	# Project-wide downscaling would also shrink Terrain3D's tiny picking viewport.
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = render_scale
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		$DirectionalLight3D.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		$DirectionalLight3D.directional_shadow_max_distance = 55.0
		viewport.size_changed.connect(_update_render_scale)
		_update_render_scale()


func _update_render_scale():
	get_viewport().scaling_3d_scale = integrated_scale(get_window().size)


func integrated_scale(window_size: Vector2i) -> float:
	# The game keeps its 16:9 aspect. Ignore letterboxing on taller displays.
	var ratio := INTEGRATED_TARGET / Vector2(window_size.maxi(1))
	return clampf(maxf(ratio.x, ratio.y), 0.5, render_scale)


func _process(_delta):
	if counter.score == counter.TOTAL and not get_tree().has_group("drowning"):
		set_process(false)
		add_child(preload("res://scenes/GameWon.tscn").instantiate())


func _on_death_area_body_entered(body):
	if body.is_in_group("rats") and body.is_alive and body.state != TownRat.State.DISTRACTED:
		body.drown($DeathArea.global_position.y)
		counter.increase_score()
		$Atmosphere.delivered(counter.score)
		for rat in get_tree().get_nodes_in_group("nests"):
			if rat.emerge_at == counter.score:
				# Re-enable collisions outside the river's physics callback.
				rat.emerge.call_deferred()
