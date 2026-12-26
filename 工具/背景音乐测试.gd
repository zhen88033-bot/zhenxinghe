extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var music = root.get_node("BackgroundMusic")
	music.set_level(35)
	for in_city in [false, true]:
		music.set_city(in_city)
		music._process(3.0)
		var player: AudioStreamPlayer = music._city if in_city else music
		var list: AudioStreamPlaylist = player.stream
		assert(list.loop and list.stream_count == 3)
		assert(player.playing and not player.stream_paused)
		var songs: Array = music.CITY if in_city else music.VILLAGE
		assert(load("res://资源/声音/%s.ogg" % songs[0]).loop)
		var offset := 0.0
		for i in list.stream_count:
			var song := list.get_list_stream(i) as AudioStreamOggVorbis
			assert(song and not song.loop and song.get_length() > 1.0)
			offset += song.get_length()
			player.seek(offset - 0.25)
			await create_timer(0.6).timeout
			assert(player.playing)
		music.duck(true)
		assert(player.stream_paused)
		music.duck(false)
		assert(not player.stream_paused)
	music.set_city(false)
	music._process(3.0)
	assert(music._city.stream_paused and not music.stream_paused)
	music.set_level(0)
	assert(music.stream_paused)
	music.stop()
	music._city.stop()
	await create_timer(0.3).timeout
	print("背景音乐测试通过")
	quit()
