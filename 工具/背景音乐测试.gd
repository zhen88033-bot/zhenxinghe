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
	# 夜里下雨，再起飞、跨区、落到雪中，最后天亮。
	for event in [
		[false, 4, true, "月照归途"],
		[false, 3, true, "檐下听雨"],
		[true, 3, true, "乘风入云"],
		[false, 6, true, "初雪无声"],
	]:
		music.set_context(event[0], event[1], event[2])
		music._process(1.5)
		music.set_context(event[0], event[1], event[2])
		if event[0]: music.set_city(true)
		music._process(1.5)
		var active: AudioStreamPlayer = music._players[music._target]
		assert(music.SONGS[music._target][0] == event[3])
		var theme := active.stream as AudioStreamPlaylist
		assert(theme.loop and theme.stream_count == 1)
		assert(theme.get_list_stream(0).get_length() > 89.0)
		assert(active.playing and not active.stream_paused)
		music.duck(true)
		assert(active.stream_paused)
		music.duck(false)
		assert(not active.stream_paused)
		active.seek(89.7)
		await create_timer(0.7).timeout
		assert(active.playing)
	music.set_context(false, 3, false)
	music._process(1.0)
	music.set_context(false, 7, false)
	music._process(1.0)
	var total := 0.0
	for power in music._power: total += power
	assert(is_equal_approx(total, 1.0))
	music._process(2.0)
	assert(not music._city.stream_paused and music.stream_paused)
	music.set_level(0)
	for player in music._players:
		assert(player.stream_paused)
		player.stop()
	await create_timer(0.3).timeout
	print("背景音乐测试通过")
	quit()
