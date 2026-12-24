extends AudioStreamPlayer
## 封面和村庄共用一个播放器，等设置读完音量再开始播放。

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func set_level(percent: float) -> void:
	volume_linear = percent / 100.0
	if percent <= 0:
		stream_paused = true
		return
	if stream == null:
		stream = load("res://资源/声音/星兜沟.ogg")
		play()
	else:
		stream_paused = false
