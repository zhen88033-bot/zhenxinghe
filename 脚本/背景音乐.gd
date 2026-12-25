extends AudioStreamPlayer
## 封面和村庄共用主播放器。离开区域后暂停该曲，下次回来接着听。
const FADE_SECONDS := 3.0
var _city := AudioStreamPlayer.new()
var _level := 0.0
var _mix := 0.0
var _target := 0.0
var _ducked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_city)
	set_process(false)

func set_level(percent: float) -> void:
	_level = percent / 100.0
	_apply_mix()

## 车里开着收音机，这边先停下
func duck(on: bool) -> void:
	_ducked = on
	_apply_mix()

func set_city(in_city: bool) -> void:
	_target = 1.0 if in_city else 0.0
	set_process(_mix != _target)

func _process(dt: float) -> void:
	_mix = move_toward(_mix, _target, dt / FADE_SECONDS)
	_apply_mix()
	if _mix == _target: set_process(false)

func _apply_mix() -> void:
	# 等功率交叉淡化，途中折返时从当前比例往回走。
	_track(self, "res://资源/声音/星兜沟.ogg", cos(_mix * PI / 2.0) if _mix < 1.0 else 0.0)
	_track(_city, "res://资源/声音/青城漫步.ogg", sin(_mix * PI / 2.0))

func _track(track: AudioStreamPlayer, path: String, gain: float) -> void:
	var level := 0.0 if _ducked else _level * gain
	if level <= 0.0:
		if track.playing: track.stream_paused = true
		return
	track.volume_linear = level
	if track.stream == null:
		track.stream = load(path)
		track.play()
	elif track.stream_paused:
		track.stream_paused = false
