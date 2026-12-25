extends "res://脚本/公园.gd"
## 教室里的空座位：坐法跟公园长椅一样，起身时挪到过道上，不会卡在课桌里。
var aisles := {}   # 座位 -> 起身往哪边挪

func desk(at: Vector3, face: Vector3, aside: Vector3) -> void:
	aisles[at] = aside
	seat_at(at,face,Vector3(0.55,0.95,0.6),"坐下听课")

func stand() -> void:
	var from := _seat
	super()
	if from.is_finite() and aisles.has(from): city.travel.player.global_position = to_global(from-Vector3.UP*0.38+aisles[from])
