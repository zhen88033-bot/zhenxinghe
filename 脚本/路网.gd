extends RefCounted
const Cover := preload("res://脚本/加载幕.gd")
## 统一使用 Travel.where() 的村庄坐标。每条边最长 60 米。
const DATA := preload("res://资源/地图.res")
const TILE := 500.0
var points: PackedVector2Array = DATA.get_meta("points")
var edges: PackedInt32Array = DATA.get_meta("edges")
var widths: PackedFloat32Array = DATA.get_meta("widths")
var roofs: PackedVector2Array = DATA.get_meta("roofs")
var tiles := {}
var graph := AStar2D.new()
var lanes := []          # 后修的路：[从哪, 到哪, 宽]

# 市区场景和路网资源保留原始站名，地图、地铁和区域提示共用游戏里的名字。
static func station_name(source: String) -> String:
	match source:
		"艺术学院": return "澄光艺术学院"
	return source

func _init() -> void:
	graph.reserve_space(points.size())
	for i in points.size():
		if Cover.busy and i % 2000 == 0: Cover.pulse()
		graph.add_point(i,points[i])
	for i in widths.size():
		if Cover.busy and i % 1000 == 0: Cover.pulse()
		var a := edges[2*i]
		graph.connect_points(a,edges[2*i+1])
		tiles.get_or_add(Vector2i((points[a]/TILE).floor()),[]).append(i)

# 从投影点沿所在路段的两端择近接入，避免走到最近顶点再折返。
func _snap(p: Vector2) -> Array:
	var a := graph.get_closest_point(p)
	var here := graph.get_point_position(a)
	var best := here
	var b := a
	for j in graph.get_point_connections(a):
		var q := Geometry2D.get_closest_point_to_segment(p,here,graph.get_point_position(j))
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
			b = j
	return [best,a,b]

## 后修的路：从 from 接到最近的老路上，直通到 to。只进导航图和 lanes（地图照着画），
## points、edges、widths、tiles 不动：车流、公交按它们的序号另记着账
func lay(from: Vector2, to: Vector2, width: float) -> void:
	var s := _snap(from)
	var last := graph.get_available_point_id()
	graph.add_point(last,s[0])
	for i in [1,2]: graph.connect_points(last,s[i])
	var n := ceili(from.distance_to(to)/20)
	for i in n+1:
		var next := graph.get_available_point_id()
		graph.add_point(next,from.lerp(to,float(i)/n))
		graph.connect_points(last,next)
		last = next
	lanes.append([s[0],to,width])

func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var a := _snap(start)
	var b := _snap(goal)
	if start.distance_to(a[0]) > 500 or goal.distance_to(b[0]) > 500: return []
	var s := graph.get_available_point_id()
	graph.add_point(s,a[0])
	var e := graph.get_available_point_id()
	graph.add_point(e,b[0])
	for i in [1,2]:
		graph.connect_points(s,a[i])
		graph.connect_points(e,b[i])
	if a[1] in [b[1],b[2]] and a[2] in [b[1],b[2]]: graph.connect_points(s,e)
	var path := graph.get_point_path(s,e)
	graph.remove_point(s)
	graph.remove_point(e)
	return path
