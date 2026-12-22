extends SceneTree
## 首尾相接的路，接头高度对不对得上：数据里原来同高的接头，接平高架以后高差不能超过 0.9 米（工具/桥面.gd 的 SEAM）。
## 算法和烘焙好的 资源/地图.res 都查，地图忘了重做也会报错。十几秒，用 --headless 运行。
##   godot --path . --headless --script res://工具/接缝测试.gd
const Joints := preload("res://工具/桥面.gd")
# 以前断开过的地方，村庄坐标：北二环桥下的辅路，还有几处匝道口
const SPOTS := [[6245.9,-55105.6],[6309.6,-55114.0],[6299.8,-55127.4],[6245.3,-55119.4],[14229.0,-56947.0],[4708.0,-54634.0],[4625.0,-54591.0],
	[8613.2,-53854.3],[3091.4,-56388.7],[1145.2,-51856.3],[15238.6,-55989.5],[15092.4,-56443.7],[15085.6,-56442.1],[15230.8,-55988.1]]

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json"))
	var village := Vector2(data.village[0],data.village[1])
	var joints := Joints.new(data.roads)
	var before := joints._seams()
	joints.level()
	var broken := joints.cliffs(before)
	for q: Array in broken: print("  断崖 %s 路%d 和路%d 差 %.1f 米" % [Vector2(q[0])/5.0-village,q[1],q[2],q[3]])
	print("算法：%d 个接头，断开 %d 个" % [before.size(),broken.size()])

	# 地图里每条边两头的高度，按平面位置归拢；高度应当和刚算出来的路一致
	var map := load("res://资源/地图.res")
	var points: PackedVector2Array = map.get_meta("points")
	var edges: PackedInt32Array = map.get_meta("edges")
	var levels: PackedVector2Array = map.get_meta("levels")
	var at := {}  # 路口点 -> [高度, …]
	for e in levels.size():
		for j in 2:
			var n := Vector2i(((points[edges[e*2+j]]+village)*5.0).round())
			at.get_or_add(n,[]).append(levels[e][j])
	var off := 0
	var missing := 0
	for q: Array in before:
		var found := []
		for x in range(-1,2):
			for y in range(-1,2): found.append_array(at.get(q[0]+Vector2i(x,y),[]))
		for id: int in [q[1],q[2]]:
			var want: float = joints._at(id,q[0])
			if found.is_empty(): missing += 1
			# 路面比算出来的高零点几米（铺面厚度），北边山脚下还要加地面高度，不查
			elif want>=0.3 and found.all(func(h: float) -> bool: return absf(h-want)>0.5) and Vector2(q[0]).y/5.0>-5000:
				off += 1
				if off<=10: print("  地图对不上 %s 路%d 应高 %.1f，地图里 %s" % [Vector2(q[0])/5.0-village,id,want,found])
	print("地图：对不上 %d 处，找不到 %d 处" % [off,missing])

	var steep := 0
	for p: Array in SPOTS:
		var here := []
		for e in levels.size():
			for j in 2:
				if points[edges[e*2+j]].distance_to(Vector2(p[0],p[1]))<0.6: here.append(levels[e][j])
		here.sort()
		var gap := 0.0
		for k in here.size()-1: gap = maxf(gap,here[k+1]-here[k])
		if here.is_empty() or gap>Joints.SEAM:
			steep += 1
			print("  %s 还断着 %s" % [p,here])
	print("以前断开的 %d 处，还断着 %d 处" % [SPOTS.size(),steep])
	quit(1 if broken.size()+off+missing+steep>0 else 0)
