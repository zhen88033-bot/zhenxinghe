extends "res://工具/街景截图.gd"
## 路口转角的固定机位截图：离城中心最近的几个路口，每个拍一个转角的俯看和平看。用法和 工具/街景截图.gd 一样：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/转角截图.gd -- 改前 [机位名 …]

func _views() -> Dictionary:
	travel.player.global_position = travel.city.to_global(Vector3(-4,1,3))
	var flow = travel.get_node("街上")
	flow._physics_process(0.01)
	var list: Array = flow.streets.crossings.keys()
	var base: Vector2 = flow.streets.base
	list.sort_custom(func(a,b) -> bool: return a.center.distance_to(base)<b.center.distance_to(base))
	var views := {}
	for i in mini(3,list.size()):
		var j = list[i]
		for k in j.corners.size():
			var q = j.corners[k]
			var from: Vector2 = q.inner[6]-base
			var to: Vector2 = q.outer[6]-base
			var d := to.direction_to(from)
			var at := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x,j.y+y,p.y)
			views["俯看%d-%d"%[i,k]] = [at.call(from+d*4.5,7.0),at.call(from.lerp(to,0.5),0.0)]
			if k==0: views["平看%d"%i] = [at.call(from+d*3,1.7),at.call(to,0.0)]
	return views
