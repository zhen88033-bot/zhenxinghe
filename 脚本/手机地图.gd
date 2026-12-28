extends "res://脚本/地图.gd"
## 手机「地图」里的那块图。路网、地名、导航都借大地图的，这里只管自己看哪儿、看多大。
var atlas
var follow := true      # 跟着人走；拖一下就不跟了
var picked := ""
var pick := Vector2.INF
const MIN_ZOOM := 0.0025  # 330 像素宽的手机也能容下跨区全程

func borrow(map) -> void:
	atlas = map
	for k in ["network","travel","stops","places","_minor","shortcuts","_city","_campus","_campus_origin","guide","fleet"]: set(k,map.get(k))
	preferences = {"grid":false}
	expanded = true
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	zoom = 0.7

func sites() -> Dictionary: return atlas.sites()

func _sharp() -> float: return 2.0   # 机身上的屏幕放得比图大，多画一倍

func _input(_e: InputEvent) -> void: pass

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(_buttons): _buttons.free()

func tick() -> void:
	here = flat(travel.where())
	yaw = -travel.player.cam.global_rotation.y
	fleet = atlas.fleet
	if follow: origin = here
	queue_redraw()

func drag(by: Vector2) -> void:
	follow = false
	origin -= by/zoom
	queue_redraw()

func grow(k: float, at: Vector2) -> void:
	var p := origin+(at-size/2)/zoom
	zoom = clampf(zoom*k,MIN_ZOOM,12)
	if not follow: origin = p-(at-size/2)/zoom
	queue_redraw()

func tap(at: Vector2) -> void:
	picked = "地图上的点"
	pick = origin+(at-size/2)/zoom
	for key in _labels:
		if _labels[key].grow(5).has_point(at) and _points.has(key):
			picked = key.strip_edges()
			pick = _points[key]
			break
	queue_redraw()

func overview() -> void:
	var end: Vector2 = atlas.target
	if not end.is_finite(): return
	follow = false
	var box := Rect2(here,Vector2.ZERO).expand(end)
	for p in atlas.path: box = box.expand(p)
	origin = box.get_center()
	zoom = clampf(minf((size.x-70)/maxf(1,box.size.x),(size.y-250)/maxf(1,box.size.y)),MIN_ZOOM,3)
	origin.y += 60/zoom   # 底下让给卡片
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	_plots()
	_terrain()
	_draw_campus()
	if not stops.is_empty() and zoom>=0.028:
		const Rail := preload("res://脚本/地铁线路.gd")
		for n in 2:
			var line := PackedVector2Array()
			for title in Rail.LINES[n]: line.append(screen(stops[title]))
			draw_polyline(line,Rail.COLORS[n],3,true)
			for p in line:
				draw_circle(p,4.5,Rail.COLORS[n],true,-1,true)
				draw_circle(p,2.2,PAPER,true,-1,true)
	_wipe()
	# 避开手机屏幕右上的三个按钮和底部导航卡片。
	_reserve(Rect2(size.x-56,10,48,136))
	_reserve(Rect2(0,size.y-156,size.x,156))
	_place_marks(0)
	_draw_buses()
	if atlas.target.is_finite():
		var line := PackedVector2Array([screen(here)])
		for p in atlas.path: line.append(screen(p))
		line.append(screen(atlas.target))
		draw_polyline(line,SLIP,9,true)
		draw_polyline(line,Color("2f7de0"),5,true)
	_draw_marks()
	_place_names(places.keys(),0)
	for q in [[atlas.target,Color("e0463a")],[pick,Color("2f7de0")]]:
		if not q[0].is_finite(): continue
		var at := screen(q[0])
		if not Rect2(Vector2.ZERO,size).grow(30).has_point(at): continue
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(-7,-14),at+Vector2(7,-14)]),q[1])
		draw_circle(at+Vector2(0,-19),10,q[1],true,-1,true)
		draw_circle(at+Vector2(0,-19),4,Color.WHITE,true,-1,true)
	var me := screen(here)
	if not Rect2(Vector2.ZERO,size).grow(18).has_point(me): return
	draw_circle(me,17,Color(0.18,0.49,0.88,0.18),true,-1,true)
	draw_colored_polygon(PackedVector2Array([me+Vector2(0,-17).rotated(yaw),me+Vector2(7,-7).rotated(yaw),me+Vector2(-7,-7).rotated(yaw)]),Color("2f7de0"))
	draw_circle(me,8.5,Color.WHITE,true,-1,true)
	draw_circle(me,6.5,Color("2f7de0"),true,-1,true)
