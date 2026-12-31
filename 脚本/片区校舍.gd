extends "res://脚本/初中校舍.gd"
## 各片初中的一所：校门、前院、教学楼、综合楼、风雨操场、200 米跑道。教学楼、综合楼都走得进去。
## 原点在校门正中，+Z 朝街，校园占 x -58..58、z -150..0；周围剩下的边角按地块的形状铺草、砌围墙。
## draw() 在后台线程里跑，只算顶点，不建节点、不碰显卡（线程里提交会跟主线程互相等死）；
## 画完由 片区初中.gd 挂进场景叫 open()，分几帧提交，完了 ready_now 变真。
const WIDE := 58.0
const DEEP := 150.0
## 每所的外墙、腰线、窗帘换着来
const LOOKS := [["a5563f","e6ded0","9fb6bd"],["c3a47c","efe9db","b9a78a"],["7f9aa0","eceee8","c9b98f"],["b0785a","f0e8d8","8fa9a0"]]
var title := ""
var look := 0
var lot := PackedVector2Array()   ## 地块的轮廓，学校自己的坐标
var city: City

var ready_now := false
var wide := WIDE
var deep := DEEP
## [x, z, 宽, 深, 层, 名字, 朝向, 前后通]
var blocks := [[0.0,-44.0,78.0,14.0,4,"教学楼",0.0,true],[56.0,-82.0,40.0,14.0,3,"综合楼",-PI/2,false]]

## 走近才搭的几块：[名字, 画法, 随机种子]，一帧提交一块
func _parts() -> Array: return [["操场", _draw_field, 61]]

## 每所的配色
func _paint() -> void:
	var c: Array = LOOKS[look%LOOKS.size()]
	facade_color = Color(c[0])
	trim = Color(c[1])
	curtain = Color(c[2])

func draw() -> void:
	_paint()
	lined = true
	moving.bell = Vector3(0, 10, -40)
	_later = []
	_draft("校园", _draw_yard, 31+look)
	for q in _parts(): _draft(q[0], q[1], q[2])
	_draft("吊扇", _draw_fan)
	for q in blocks:
		var span: float = _bays(q[2])[1]
		for i in q[4]:
			if i < 2 or i == q[4]-1: _draft([q[5], i], _draw_storey.bind(q[2], q[3], i, q[4], q[5], q[7], false))
			for slot in _bays(q[2])[0]*2:
				var kind := _plan(q[5], i, slot, q[4], span)
				_draft([span, q[3], kind], _draw_room.bind(span, q[3], kind))
				_draft(["陈设", span, q[3], kind], _draw_dress.bind(span, q[3], kind), hash(kind))
		_draft(["夜窗", span, q[3]], _draw_night.bind(span, q[3]))
		_draft(["夜廊", q[2], q[4]], _draw_corridor.bind(q[2], q[4]))

func _draft(key: Variant, how: Callable, random_seed := 20240817) -> void:
	if _drawn.has(key): return
	var s := Shaper.new(random_seed)
	how.call(s)
	s.ready_arrays()
	_drawn[key] = s

func _draw_yard(s: Shaper) -> void:
	_ground(s)
	_front(s)
	_gate(s)
	_label(self, Vector3(55.95, 4.35, -82), "综 合 楼", 0.85, -PI/2)   # 门头上已有小字，大字挂在上头的空墙上
	_touch(func(label: Label3D): label.visibility_range_end = 90)
	_roof(s, 0, 14.87, -51, 78, 14)
	_roof(s, 63, 11.27, -82, 40, 14, PI/2)
	_crown(s)
	_garden(s)

func _draw_field(s: Shaper) -> void:
	_shelter(s)
	_track(s, 21, 16.5, 4, Vector3(4, 0.06, -126), PI/2)
	for x in [-37, 46]: for z in [-148.6, -103.6]: _mast(s, Vector3(x, 0.06, z), Vector3(4+signf(x)*14, 0, -126), 12)
	_rostrum(s, Vector3(4, 0.06, -102.6), 0, "阳光体育　快乐成长")
	_bars(s, Vector3(-47, 0.06, -140))

func open(in_city: City) -> void:
	city = in_city
	var words: Array = _later
	_later = null
	# 一帧提交一两件，不在走近的那一下卡住
	add_child(_make("校园", "校园", _draw_yard))
	for q: Callable in words: q.call()
	if not await _breathe(): return
	for q in blocks:
		_block(q[0], q[1], q[2], q[3], q[4], q[5], q[6], q[7])
		if city.demolition: city.demolition.resume_building(get_node(q[5]))
		if not await _breathe(): return
		_corridor_glow(q[0], q[1], q[2], q[4], q[6])
	for q in _parts():
		add_child(_make(q[0], q[0], q[1]))
		if not await _breathe(): return
	_drawn.clear()
	_start_motion(in_city)
	(get_node("动静") as Motion).own_lights()
	ready_now = true
	for i in _planted.size():
		Trees.plant(self, _planted[i], 420)
		if i%3 == 2 and not await _breathe(): return

## 歇一帧；歇的工夫学校要是拆了就别接着搭
func _breathe() -> bool:
	await get_tree().process_frame
	return is_inside_tree()

func contains_local(p: Vector3) -> bool: return p.y > -2 and p.y < 60 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), lot)

# 树要读网格文件、建碰撞，等接进场景再种
var _planted := []
func _tree(p: Vector3, size := 0.72, turn := 0.0) -> void:
	_planted.append(Transform3D(Basis(Vector3.UP, turn+p.x*1.7+p.z).scaled(Vector3.ONE*size), p))

func _ground(s: Shaper) -> void:
	# 地块剩的边角铺草，校园里铺砖。跟烘焙的地面隔开几厘米，免得两层皮贴着闪
	var ix := Geometry2D.triangulate_polygon(lot)
	for i in range(0, ix.size(), 3):
		for k in 3:
			var q := lot[ix[i+k]]
			s.v(Vector3(q.x, 0.052, q.y), Vector3.UP, Color("5f7442"), Shaper.LAWN)
	_grove(s)
	s.solid_box(-wide, -0.1, -deep, wide, 0.06, 0, Shaper.SLAB, Color("b3aa9c"))
	s.solid_box(-6.5, -0.1, 0, 6.5, 0.05, 5, Shaper.SLAB, Color("a39d92"))
	# 围墙顺着地块的边，留出校门。矮墙上立铁栏杆，外头看得见院里
	for i in lot.size():
		var a := lot[i]
		var b := lot[(i+1)%lot.size()]
		var l := a.distance_to(b)
		if l < 0.5: continue
		var d := (b-a)/l
		var near := clampf(-a.dot(d), 0, l)
		var off := (a+d*near).length()
		if off < 6:
			var half := sqrt(maxf(0.0, 49.0-off*off))
			_fence(s, a, a+d*(near-half))
			_fence(s, a+d*(near+half), b)
		else: _fence(s, a, b)

## 校园外圈到围墙之间的草地上错落种些树
func _grove(s: Shaper) -> void:
	var spots := []
	var box := Rect2(lot[0], Vector2.ZERO)
	for q in lot: box = box.expand(q)
	for i in int(box.size.x/15):
		for k in int(box.size.y/15):
			var q := box.position+Vector2(i+0.5+s.rnd(-0.3, 0.3), k+0.5+s.rnd(-0.3, 0.3))*15
			if absf(q.x) < wide+4 and q.y > -deep-4: continue
			var clear := Geometry2D.is_point_in_polygon(q, lot)
			for j in lot.size():
				if clear and Geometry2D.get_closest_point_to_segment(q, lot[j], lot[(j+1)%lot.size()]).distance_to(q) < 4: clear = false
			if clear: spots.append(q)
	var step := maxi(1, ceili(spots.size()/36.0))
	for i in range(0, spots.size(), step): _tree(Vector3(spots[i].x, 0.05, spots[i].y), s.rnd(0.6, 0.95))

func _fence(s: Shaper, a: Vector2, b: Vector2) -> void:
	var l := a.distance_to(b)
	if l < 0.6: return
	var d := b-a
	if (b-a).dot(d) <= 0: return
	s.at(a.x, 0, a.y, -d.angle())
	s.solid_box(0, 0, -0.14, l, 0.7, 0.14, skin, facade_color)
	s.box(0, 0.7, -0.18, l, 0.78, 0.18, Shaper.KERB, GRANITE)
	s.col(0, 0.7, -0.06, l, 2.3, 0.06)
	for y in [0.95, 2.05]: s.box(0, y, -0.02, l, y+0.05, 0.02, Shaper.PAINT, Color("3a4a4c"))
	var n := int(l/0.22)
	for i in n:
		var x := (i+0.5)*l/n
		s.quad(Vector3(x-0.012, 0.78, 0), Vector3(x+0.012, 0.78, 0), Vector3(x+0.012, 2.28, 0), Vector3(x-0.012, 2.28, 0), Vector3.BACK, Shaper.PAINT, Color("3a4a4c"))
	for i in maxi(2, ceili(l/6))+1:
		var x := i*l/maxi(2, ceili(l/6))
		s.box(x-0.2, 0, -0.2, x+0.2, 2.35, 0.2, skin, facade_color)
		s.box(x-0.25, 2.35, -0.25, x+0.25, 2.45, 0.25, Shaper.KERB, GRANITE)
	s.pop()

func _gate(s: Shaper) -> void:
	# 一高一低两座门墩，中间一道弧形的横梁；左边岗亭，右边校名石
	for q in [[-6.9, 5.6], [6.9, 4.4]]:
		s.solid_box(q[0]-0.75, 0, -0.75, q[0]+0.75, q[1], 0.75, skin, facade_color)
		s.box(q[0]-0.8, 0, -0.8, q[0]+0.8, 0.7, 0.8, Shaper.QUARTZ, PLINTH)
		s.box(q[0]-0.85, q[1], -0.85, q[0]+0.85, q[1]+0.18, 0.85, Shaper.PAINT, trim)
		Detail.lit(s, q[0]-0.18, 2.4, 0.75, q[0]+0.18, 3.1, 0.86, Color("ffe0b0"), -2.2)
	for i in 14:
		var a := -6.9+i*0.986
		var y0 := 5.0-0.0105*(a+6.9)*(a+6.9)*0.6+0.55*sin((a+6.9)/13.8*PI)
		var y1 := 5.0-0.0105*(a+7.886)*(a+7.886)*0.6+0.55*sin((a+7.886)/13.8*PI)
		s.hexa([Vector3(a,y0-0.75,-0.4), Vector3(a+0.99,y1-0.75,-0.4), Vector3(a+0.99,y1-0.75,0.4), Vector3(a,y0-0.75,0.4), Vector3(a,y0,-0.4), Vector3(a+0.99,y1,-0.4), Vector3(a+0.99,y1,0.4), Vector3(a,y0,0.4)], Shaper.PAINT, trim)
	s.col(-6.9, 3.6, -0.4, 6.9, 5.5, 0.4)
	_sign(Vector3(0, 6.15, 0.1), title, 0.95, GOLD)
	s.box(-title.length()*0.52, 5.5, 0, title.length()*0.52, 5.62, 0.1, Shaper.METAL, FRAME)
	s.box(-3.2, 4.72, 0.4, 3.2, 5.1, 0.46, Shaper.PLAIN, Color("15181b"))
	_label(self, Vector3(0, 4.91, 0.475), "", 0.26)
	_touch(func(label: Label3D):
		moving.led = label
		label.modulate = Color("ff6a3c")
		label.visibility_range_end = 70)
	_booth(s)

## 门卫室、闸机和门外的一排矮桩
func _booth(s: Shaper) -> void:
	s.at(-9.6, 0.06, -3.2)
	s.solid_box(-1.5, 0, -1.4, 1.5, 0.9, 1.4, Shaper.PAINT, Color("e2dfd5"))
	s.solid_box(-1.45, 0.9, -1.35, 1.45, 2.3, 1.35, Shaper.GLOSS, Color("4f6b78"))
	for x in [-1.5, 1.42]: for z in [-1.4, 1.32]: s.box(x, 0.9, z, x+0.08, 2.3, z+0.08, Shaper.PAINT, WHITE)
	s.box(-1.8, 2.3, -1.7, 1.8, 2.6, 1.7, Shaper.PAINT, JADE)
	s.pop()
	_label(self, Vector3(-9.6, 2.51, -1.49), "门 卫 室", 0.24)
	for i in 12:
		for k in 2: s.tube(Vector3(-6.0+i*0.2, 0.12, -1.3+k*0.5), Vector3(-6.0+i*0.2, 1.2, -0.8-k*0.5), 0.018, 0.018, 6, Shaper.SATIN_STEEL, TRIM)
	s.col(-6.1, 0, -1.4, -3.6, 1.2, -0.7)
	for x in [-2.6, -1.1, 1.1, 2.6, 4.2]:
		s.tube(Vector3(x, 0.05, 2.4), Vector3(x, 0.8, 2.4), 0.09, 0.09, 14, Shaper.SATIN_STEEL, TRIM, true)
		s.tube(Vector3(x, 0.6, 2.4), Vector3(x, 0.68, 2.4), 0.093, 0.093, 14, Shaper.PLAIN, GOLD)

func _front(s: Shaper) -> void:
	s.box(-4, 0.06, -41.5, 4, 0.068, 0, Shaper.QUARTZ, Color("9f978a"))
	for x in [-4.35, 4.0]: s.box(x, 0.06, -41.5, x+0.35, 0.069, 0, Shaper.QUARTZ, Color("86503f"))
	for side in [-1, 1]:
		_green(s, Rect2(-33 if side < 0 else 9, -36, 24, 22), 0.06, 5, true, look*2+side+1)
		for z in [-17.5, -23.5]: _bench(s, Vector3(side*7.4, 0.068, z), -side*PI/2)
		_bin(s, Vector3(side*7.4, 0.068, -20.5), -side*PI/2)
		for z in [-12, -36.8]: _yardlamp(s, Vector3(side*7.2, 0.06, z))
		_yardlamp(s, Vector3(side*36, 0.06, -26))
		_hedge(s, minf(side*4.6, side*37), -42.8, maxf(side*4.6, side*37), -41.9, 0.06, 0.55)
		_noticeboard(s, Vector3(side*21, 0.06, -9.5), 0, ["校务公开","星光榜","安全教育"] if side < 0 else ["团队风采","读书角","社团招新"])
	_flagstand(s, Vector3(0, 0.06, -30))
	_bikeshed(s, Vector3(-46, 0.06, -28), PI/2, 7)
	for i in 5: _pit(s, Vector3(46, 0.06, -8-i*7.5), 0.6)

func _pit(s: Shaper, p: Vector3, size: float) -> void:
	for q in [[-0.75,-0.75,0.75,-0.62],[-0.75,0.62,0.75,0.75],[-0.75,-0.62,-0.62,0.62],[0.62,-0.62,0.75,0.62]]:
		s.box(p.x+q[0], p.y, p.z+q[1], p.x+q[2], p.y+0.07, p.z+q[3], Shaper.KERB, GRANITE)
	s.box(p.x-0.62, p.y, p.z-0.62, p.x+0.62, p.y+0.03, p.z+0.62, Shaper.SOIL, Color("6a523c"))
	_tree(p, size)

## 教学楼正中的竖向门头、校训和两头的高窗框
func _crown(s: Shaper) -> void:
	for x in [-4.6, 4.0]: s.box(x, 3.0, -44, x+0.6, 16.4, -43.3, Shaper.PAINT, trim)
	s.box(-4.6, 15.6, -44, 4.6, 16.4, -43.3, Shaper.PAINT, trim)
	for side in [-1, 1]:
		for i in 5: s.box(side*(8+i*7)-0.2, 0.7, -44, side*(8+i*7)+0.2, 14.9, -43.72, Shaper.PAINT, trim)
	var words: String = ["勤学善思明理笃行","求真尚美自强不息","厚德博学敏行致远","诚朴勤勉团结奋进"][look%4]
	for j in 8: _sign(Vector3((j-3.5)*4.4+signf(j-3.5)*4.4, 10.95, -43.6), words[j], 0.95, GOLD)
	_sign(Vector3(0, 14.2, -43.5), "★", 1.2, GOLD)

## 教学楼和操场之间：花圃、长椅、乒乓球台
func _garden(s: Shaper) -> void:
	_green(s, Rect2(-30, -80, 26, 12), 0.06, 5, true, look+3)
	_green(s, Rect2(4, -80, 26, 12), 0.06, 5, true, look+6)
	for x in [-23, -11, 11, 23]: _bench(s, Vector3(x, 0.06, -66.6), 0)
	for x in [-32, 0, 32]: _yardlamp(s, Vector3(x, 0.06, -74))
	_bin(s, Vector3(-17, 0.06, -66.6))
	s.box(6, 0.06, -95.5, 32, 0.075, -86.5, Shaper.TRACK, Color("56805c"))
	for x in [10, 16, 22, 28]: _pingpong(s, Vector3(x, 0.075, -91))
	for i in 5: _pit(s, Vector3(-28+i*7, 0.06, -86), 0.5)

## 风雨操场：四面敞开的钢棚，底下是篮球场，下雨也能上体育课
func _shelter(s: Shaper) -> void:
	_ballcourt(s, Vector3(-46.5, 0.06, -80), PI/2)
	for z in range(-98, -61, 6):
		for x in [-56.4, -36.6]:
			s.tube(Vector3(x, 0.06, z), Vector3(x, 7, z), 0.16, 0.16, 14, Shaper.PAINT, TRIM)
			s.tube(Vector3(x, 0.06, z), Vector3(x, 1.7, z), 0.24, 0.24, 14, Shaper.PAINT, Color("3c6f8f"))
			s.col(x-0.2, 0, z-0.2, x+0.2, 7, z+0.2)
		var low := []
		var top := []
		for i in 13:
			var u := i/12.0
			low.append(Vector3(lerpf(-56.4, -36.6, u), 7+1.5*sin(u*PI), z))
			top.append(Vector3(lerpf(-56.4, -36.6, u), 7.7+1.7*sin(u*PI), z))
		s.path(low, 0.05, 6, Shaper.PAINT, TRIM)
		s.path(top, 0.05, 6, Shaper.PAINT, TRIM)
		for i in 12: s.tube(low[i], top[i+1] if i%2 else top[i], 0.028, 0.028, 5, Shaper.PAINT, TRIM)
	for i in 12:
		var u0 := lerpf(-0.05, 1.05, i/12.0)
		var u1 := lerpf(-0.05, 1.05, (i+1)/12.0)
		var a := Vector3(lerpf(-56.4, -36.6, u0), 7.78+1.7*sin(u0*PI), 0)
		var b := Vector3(lerpf(-56.4, -36.6, u1), 7.78+1.7*sin(u1*PI), 0)
		var n := Vector3(a.y-b.y, b.x-a.x, 0).normalized()
		var tone := Color("dcdfda") if i%4 else Color("8fb3bf")
		var z0 := Vector3(0, 0, -99.2)
		var z1 := Vector3(0, 0, -60.8)
		s.quad(a+z0, b+z0, b+z1, a+z1, n, Shaper.PAINT, tone)
		s.quad(a+z0-n*0.06, b+z0-n*0.06, b+z1-n*0.06, a+z1-n*0.06, -n, Shaper.PAINT, Color("c9cdca"))
	for z in [-92, -80, -68]:
		for x in [-51.5, -41.5]:
			Detail.lit(s, x-0.7, 7.55, z-0.14, x+0.7, 7.6, z+0.14, Color("f4f6ff"), -2.4)
		moving.lamps.append(Vector3(-46.5, 6.8, z))

const GRADES := ["初一","初二","初三"]
func _plan(block: String, level: int, slot: int, _floors: int, _span: float) -> String:
	if block == "综合楼": return ["阅览室","实验室","微机室"][level]
	return "实验室" if level == 3 and slot > 5 else "教室"

func _name_room(block: Node3D, at: Vector3, building: String, level: int, slot: int, kind: String) -> void:
	var words := "%d0%d  %s" % [level+1, slot+1, kind]
	if building == "教学楼" and kind == "教室": words = "%s（%d）班" % [GRADES[mini(level, 2)], slot+1+(8 if level == 3 else 0)]
	_label(block, at+Vector3(0, 2.12, 0.15), words, 0.17)
