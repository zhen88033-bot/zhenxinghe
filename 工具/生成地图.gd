extends SceneTree
## 道路改变后运行 --headless --script res://工具/生成地图.gd
var points := PackedVector2Array()
var ids := {}
var edges := PackedInt32Array()
var widths := PackedFloat32Array()
var cells := {}
var segments := []

func point(p: Vector2) -> int:
	var key := p.snapped(Vector2.ONE * 0.1)
	if not ids.has(key):
		ids[key] = points.size()
		points.append(p)
	return ids[key]

func road(r: Dictionary, offset: Vector2) -> void:
	for i in r.p.size() - 1:
		var u: Array = r.p[i]
		var v: Array = r.p[i+1]
		var a := offset + Vector2(u[0], u[1])
		var b := offset + Vector2(v[0], v[1])
		if a.distance_to(b) < 0.1: continue
		var heights := Vector2(u[2], v[2]) if u.size() > 2 else Vector2.ZERO
		var cuts := {0.0:a, 1.0:b}
		var rect := Rect2(a, b-a).abs().grow(0.1)
		var seen := {}
		for x in range(floori(rect.position.x/250), floori(rect.end.x/250)+1):
			for y in range(floori(rect.position.y/250), floori(rect.end.y/250)+1):
				var bucket: Array = cells.get_or_add(Vector2i(x,y), [])
				for j in bucket:
					if seen.has(j): continue
					seen[j] = true
					var s: Array = segments[j]
					var p = Geometry2D.segment_intersects_segment(a,b,s[0],s[1])
					if p == null: continue
					var t := a.distance_to(p)/a.distance_to(b)
					var k: float = s[0].distance_to(p)/s[0].distance_to(s[1])
					# 立交桥上下层不连通
					if absf(lerpf(heights.x,heights.y,t)-lerpf(s[2].x,s[2].y,k)) > 2.5: continue
					cuts[t] = p
					s[3][k] = p
				bucket.append(segments.size())
		segments.append([a,b,heights,cuts,r.w])

func _initialize() -> void:
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json"))
	var village: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/村子.json"))
	var city := -Vector2(town.village[0], town.village[1])
	for r in village.roads: road(r, Vector2.ZERO)
	# 与市区生成器共用村北接线
	road({p=preload("res://工具/市区.gd")._link(-city), w=11},city)
	for r in town.roads + town.wild_roads: road(r,city)
	for s in segments:
		var keys: Array = s[3].keys()
		keys.sort()
		var a: Vector2 = s[0]
		for k in keys:
			var b: Vector2 = s[3][k]
			var n := ceili(a.distance_to(b)/(8 if a.length() < 1000 else 60))
			var prev := point(a)
			for i in n:
				var next := point(a.lerp(b,float(i+1)/n))
				if prev != next:
					edges.append(prev)
					edges.append(next)
					widths.append(s[4])
				prev = next
			a = b
	var roofs := PackedVector2Array()
	for b in village.buildings:
		var a := Vector2(b.a[0],b.a[1])
		var end := Vector2(b.b[0],b.b[1])
		var d := (end-a).normalized().orthogonal()*float(b.d)/2
		roofs.append_array([a+d,end+d,end-d,a-d])
	var map := Resource.new()
	map.set_meta("points",points)
	map.set_meta("edges",edges)
	map.set_meta("widths",widths)
	map.set_meta("roofs",roofs)
	map.set_meta("stations",town.stations)
	print(points.size()," points ",widths.size()," edges")
	quit(ResourceSaver.save(map,"res://资源/地图.res",ResourceSaver.FLAG_COMPRESS))
