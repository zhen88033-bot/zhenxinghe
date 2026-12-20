extends Node3D
## 城市原点会移动。这里只用校区局部坐标判断地界。
func _ready() -> void:
	var city := get_parent() as City
	# 周边随机楼按中心清除，边界需外扩，避免墙体伸进校门和道路。
	var clearance := []
	for polygon in get_meta("plots"):
		clearance.append_array(Geometry2D.offset_polygon(polygon,45.0))
	city.clear_site(transform,Vector2(1170,1240),clearance)

func contains_local(q: Vector3) -> bool:
	if absf(q.y)>100 or absf(q.x)>1100 or absf(q.z)>1160: return false
	var p := Vector2(q.x,q.z)
	if p.length()<22: return true
	for polygon in get_meta("plots"):
		if Geometry2D.is_point_in_polygon(p,polygon): return true
	return false
