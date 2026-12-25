extends "res://脚本/校园座.gd"
## 坐下以后手边的东西照样对得准、按得动的座位：食堂的凳子、教室的课桌椅。迈一步就起身。

func place(at: Vector3, face: Vector3, aside: Vector3, words: String) -> void:
	aisles[at] = aside
	seat_at(at,face,Vector3(0.5,0.6,0.5),words)

func seated() -> bool: return _seat.is_finite()

func _physics_process(dt: float) -> void:
	super(dt)
	if not seated(): return
	var player := city.travel.player
	player._find_target()   # 坐着时玩家自己不找，这里替他找
	if player.target==null or player.target.get_parent()==self:
		player.target = null
		player.hint.emit("迈一步就起身")
