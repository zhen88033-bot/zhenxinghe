extends "res://工具/街景截图.gd"
## 侧路接到双幅大路上的丁字路口，固定机位。用法和 工具/街景截图.gd 一样：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/丁字路口截图.gd -- 改前 [机位名 …]
## 机位只按路网节点和侧路的方向定，改了路口的算法也不会变。

const SPOTS := {"医院旁":Vector2(967,380),"城西":Vector2(-1564,438),"对着的两个":Vector2(-178,2289),"带弯的":Vector2(-728,3708),"匝道分岔":Vector2(-1562,-4206)}

func _views() -> Dictionary:
	var flow = travel.get_node("街上")
	var base: Vector2 = flow.streets.base
	var views := {}
	for title: String in SPOTS:
		var id := -1
		var near := 60.0
		for i in flow.net.points.size():
			var d: float = flow.net.points[i].distance_to(SPOTS[title]+base)
			if d<near and flow.cross._exits(i).size()>=3:
				near = d
				id = i
		print(title," ",id," ",flow.net.points[id]-base)
		var ways: Array = Array(flow.cross._exits(id)).map(func(e: int) -> Vector2: return flow._direction(e))
		# 侧路是和另外两条都不顺的那条
		if ways.is_empty(): continue
		ways.sort_custom(func(a,b) -> bool: return _bent(ways,a)<_bent(ways,b))
		var side: Vector2 = ways[0]
		var p: Vector2 = flow.net.points[id]-base
		var at := func(out: float,y: float) -> Vector3: return Vector3(p.x+side.x*out,y,p.y+side.y*out)
		views[title] = [at.call(17,13),at.call(-6,0)]
		views[title+"平看"] = [at.call(9,1.8),at.call(-12,0.6)]
	return views

func _bent(ways: Array,a: Vector2) -> float:
	var most := 0.0
	for w: Vector2 in ways: if w!=a: most = maxf(most,absf(w.dot(a)))
	return most
