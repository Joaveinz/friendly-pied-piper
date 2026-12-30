@tool
extends EditorScenePostImport


func _post_import(scene: Node) -> Object:
	# The Piper clips hold the arms up permanently. Keep the cape animation on
	# the matching relaxed clips so PipePose can raise the hands on demand.
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	for clip in ["Idle", "Walking", "Jump"]:
		var relaxed := player.get_animation(clip)
		var playing := player.get_animation("Piper" + clip)
		for track in playing.get_track_count():
			if playing.track_get_type(track) == Animation.TYPE_BLEND_SHAPE:
				playing.copy_track(track, relaxed)
	return scene
