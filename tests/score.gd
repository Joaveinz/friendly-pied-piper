extends SceneTree

var failures := 0


func _initialize():
	create_timer(30).timeout.connect(func(): quit(1))
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)


func run():
	change_scene_to_file("res://scenes/Medieval_Town_1.tscn")
	await scene_changed
	var town = current_scene.get_node("Atmosphere")
	var score = town.music
	var tune = town.player.pipe_tune
	var bows = score.bows
	var length := 0
	for i in tune.TUNE.size():
		check(score.offsets[i] == length, "The accompaniment counts rests at note %d" % i)
		length += tune.TUNE[i][1]
	check(score.LUTE.size() * 6 == length, "One accompaniment bar for every six eighths")
	for i in bows.stream_count:
		var stem = bows.get_sync_stream(i)
		check(stem.loop and absf(stem.get_length() - length * 2 * tune.EIGHTH) < 0.001, "Two complete jigs per loop")
	check(score.playing and not score.rhythm.playing, "Only strings before the first note")
	var playback = score.get_stream_playback()
	tune.start()
	check(score.rhythm.playing, "First note immediately adds the pulse")
	tune.stop()
	check(score.get_stream_playback() == playback, "Stopping leaves the same string performance running")

	# A breath can interrupt a bar. The first note afterwards may have no pluck.
	score.rhythm.stop()
	tune.index = 2
	tune.start(true)
	check(tune.index == 3 and not score.rhythm.playing, "No downbeat on the last eighth")
	tune.advance()
	check(score.rhythm.playing, "Pulse returns on the next bar")
	tune.stop()
	score.rhythm.stop()
	town.preview(10)
	check(score.drum_gain == 0 and score.lute_gain > 0 and score.lute_gain < 1, "The drum fades first")
	town.play_phrase(4)
	check(not score.rhythm.playing, "The other Piper plays alone")
	town.preview(14)
	tune.start()
	check(not score.rhythm.playing and bows.get_sync_stream_volume(2) == 0, "Low strings take over")
	tune.stop()
	town.preview(0)
	tune.start()
	check(score.rhythm.playing, "Morning restores the pulse")
	town.delivered(19)
	tune.stop()
	tune.start()
	check(not score.playing and not score.rhythm.playing, "No tails or restarts on the final walk")
	tune.stop()
	unload_current_scene()
	await create_timer(0.2).timeout
	OS.delay_msec(300)
	await process_frame
	print("Score failures: ", failures)
	quit(1 if failures else 0)
