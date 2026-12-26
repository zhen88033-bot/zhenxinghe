extends AudioStreamPlayer
## 封面和村庄共用主播放器。离开区域后暂停该曲，下次回来接着听。
const FADE_SECONDS := 3.0
const VILLAGE := ["星兜沟", "风过田埂", "星落小院"]
const CITY := ["青城漫步", "树影单车", "沿河灯火"]
enum MusicTheme { VILLAGE_DAY, CITY_DAY, RAIN, SNOW, NIGHT, FLIGHT }
const SONGS := [VILLAGE, CITY, ["檐下听雨"], ["初雪无声"], ["月照归途"], ["乘风入云"]]
var _city := AudioStreamPlayer.new()
var _players: Array[AudioStreamPlayer] = []
var _level := 0.0
var _region := MusicTheme.VILLAGE_DAY
var _target := MusicTheme.VILLAGE_DAY
var _power := PackedFloat64Array()
var _start := PackedFloat64Array()
var _elapsed := FADE_SECONDS
var _ducked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_players = [self, _city]
	add_child(_city)
	while _players.size() < SONGS.size():
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_power.resize(SONGS.size())
	_power[_region] = 1.0
	set_process(false)

func set_level(percent: float) -> void:
	_level = percent / 100.0
	_apply_mix()

func duck(on: bool) -> void:
	_ducked = on
	_apply_mix()

func set_city(in_city: bool) -> void:
	var was_regional := _target == _region
	_region = MusicTheme.CITY_DAY if in_city else MusicTheme.VILLAGE_DAY
	if was_regional: _select(_region)

func set_context(flying: bool, weather: int, night: bool) -> void:
	# 昼夜.gd 中 4 是雨后、7 是晴雪，只有正在下雨或下雪时才切换。
	if flying: _select(MusicTheme.FLIGHT)
	elif weather == 3: _select(MusicTheme.RAIN)
	elif weather == 6: _select(MusicTheme.SNOW)
	elif night: _select(MusicTheme.NIGHT)
	else: _select(_region)

func _select(theme: MusicTheme) -> void:
	if theme == _target: return
	_target = theme
	_start = _power.duplicate()
	_elapsed = 0.0
	set_process(true)

func _process(dt: float) -> void:
	if _elapsed >= FADE_SECONDS: return
	_elapsed = minf(_elapsed + dt, FADE_SECONDS)
	# 从当前各轨功率淡到目标，连续变天或中途折返也保持总功率不变。
	var weight := sin(_elapsed / FADE_SECONDS * PI / 2.0)
	for i in _players.size():
		_power[i] = lerpf(_start[i], 1.0 if i == _target else 0.0, weight * weight)
	_apply_mix()
	if _elapsed >= FADE_SECONDS: set_process(false)

func _apply_mix() -> void:
	for i in _players.size():
		_track(_players[i], SONGS[i], sqrt(_power[i]))

func _playlist(songs: Array) -> AudioStreamPlaylist:
	var playlist := AudioStreamPlaylist.new()
	playlist.stream_count = songs.size()
	playlist.loop = true
	playlist.fade_time = 1.5
	for i in songs.size():
		var song: AudioStreamOggVorbis = load("res://资源/声音/%s.ogg" % songs[i])
		# 车载电台共用原曲，单曲循环设置只改在背景音乐的副本上。
		if song.loop:
			song = song.duplicate()
			song.loop = false
		playlist.set_list_stream(i, song)
	return playlist

func _track(track: AudioStreamPlayer, songs: Array, gain: float) -> void:
	var level := 0.0 if _ducked else _level * gain
	if level <= 0.0:
		if track.playing: track.stream_paused = true
		return
	track.volume_linear = level
	if track.stream == null:
		track.stream = _playlist(songs)
		track.play()
	elif track.stream_paused:
		track.stream_paused = false
