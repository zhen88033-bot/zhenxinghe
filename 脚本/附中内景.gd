extends "res://脚本/初中校舍.gd"
## 星河高级中学教学楼里的房间。样子照学校官网的室内照片，出处见 说明.md。
## 房间原点在走廊侧墙中点，-Z 朝外窗；讲台在 -X 墙。
const CREAM := Color("d8c9ad")
const TERRAZZO := Color("cdc1a6")
const BOARD := Color("1f4d3c")
const SLATE := Color("22282c")
const SEAT := Color("7f9ab8")
const DOOR := Color("6a2d25")
const CLOTH_RED := Color("a8211c")
const DARK := Color("2a2c30")
const TEAL := Color("1f5f58")
const SCREEN_BLUE := Color("2f6fd0")
const MAPLE := Color("c79a62")
const ROSEWOOD := Color("6e3326")

# 新闻里出现过 203、212、219、314、401、415、423、501 和南楼 523，其余号码按位置补。
const NUMBERS := {"教学楼": [1, 3, 8, 12, 15, 19, 21, 23], "南教学楼": [1, 3, 6, 8, 11, 13, 16, 18, 21, 23]}
const SPECIAL := {
	"教学楼": {0: {0: "校史馆", 1: "铸牢中华民族共同体意识实践教育基地", 2: "生态教育展室", 3: "茶文化馆", 4: "心理发展指导中心"},
		1: {5: "信息技术教室"}, 2: {4: "会议室"}},
	"南教学楼": {0: {0: "图书阅览室", 1: "电子阅览室", 2: "通用技术教室", 3: "汽车模拟驾驶室", 4: "数字化地理教室", 5: "生物实验室", 6: "生物组培实验室", 7: "物理力学实验室"},
		1: {0: "数学实验室", 1: "大数据基准教学中心", 2: "美术书法教室", 3: "音乐教室"}, 4: {9: "录播教室"}}}
const FURNISH := {
	"校史馆": "_history", "铸牢中华民族共同体意识实践教育基地": "_unity", "生态教育展室": "_ecology", "茶文化馆": "_tea", "心理发展指导中心": "_mind",
	"信息技术教室": "_computers", "会议室": "_meeting", "图书阅览室": "_library", "电子阅览室": "_computers", "通用技术教室": "_workshop",
	"汽车模拟驾驶室": "_driving", "数字化地理教室": "_geography", "生物实验室": "_biology", "生物组培实验室": "_culture", "物理力学实验室": "_physics",
	"数学实验室": "_maths", "大数据基准教学中心": "_meeting", "美术书法教室": "_art", "音乐教室": "_music", "录播教室": "_classroom", "教室": "_classroom", "智慧教室": "_classroom"}

var _classes := {}  # "楼/层/位" -> 班名
var _jobs := []  # [名字, 画法, Shaper, 位置, 多远不画]

# ───────── 画的时候顺手把字和灯记在 Shaper 上，建好网格再挂上去 ─────────
func _notes(s: Shaper, what: String) -> Array:
	if not s.has_meta(what):
		s.set_meta(what, [])
	return s.get_meta(what)

func _say(s: Shaper, x: float, y: float, z: float, words: String, size: float, color := WHITE) -> void:
	_notes(s, "字").append([s.xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z)), words, size, color])

func _shine(s: Shaper, x: float, y: float, z: float, reach: float, color := Color("fff3dd"), power := 1.3) -> void:
	_notes(s, "灯").append([s.xf * Vector3(x, y, z), reach, color, power])

# 圆管、椭球画完后让它亮起来：强度写在 UV 里，材质换成白天黑夜都亮的 SCREEN（GLOW 白天会灭）。
func _ignite(s: Shaper, from: int) -> void:
	var u: PackedVector2Array = s.surf.solid.u
	for i in range(from, u.size()):
		u[i] = Vector2(1.2, 0)
	s.surf.solid.u = u
	var c: PackedColorArray = s.surf.solid.c
	for i in range(from, c.size()):
		c[i] = Color(c[i], Shaper.SCREEN/255.0)
	s.surf.solid.c = c

func _count(s: Shaper) -> int:
	return s.surf.solid.u.size()

func _done(s: Shaper, title: String, far := 75.0) -> Node3D:
	var node := s.build(title)
	node.visibility_range_end = far
	for q in _notes(s, "字"):
		_label(node, Vector3.ZERO, q[1], q[2])
		var label := node.get_child(-1) as Label3D
		label.transform = q[0]
		label.modulate = q[3]
		label.visibility_range_end = clampf(q[2]*130, 16, 60)
	for q in _notes(s, "灯"):
		_light(node, q[0], q[1])
		var light := node.get_child(-1) as OmniLight3D
		light.light_color = q[2]
		light.light_energy = q[3]
	return node

# 顶点都在线程池里算，只碰各自的 Shaper；建节点留给主线程。
func _draw_job(i: int) -> void:
	_jobs[i][1].call(_jobs[i][2])

func _queue_rooms(title: String, w: float, d: float) -> void:
	var kinds := ["教室", "智慧教室"]
	for level in SPECIAL[title].values():
		kinds.append_array(level.values())
	for kind: String in kinds:
		_jobs.append([kind, _furnish.bind(w, d, kind), Shaper.new(), [w, d, kind], 75.0])

func _furnish(s: Shaper, w: float, d: float, kind: String) -> void:
	var deep := d-3.54
	_shell(s, w, deep, kind)
	call(FURNISH[kind], s, w/2, deep, kind)

# ───────── 排房间 ─────────
func _list_classes() -> void:
	var names: Array[String] = []
	for grade in ["高一", "高二", "高三", "初三"]:
		for i in 21:
			names.append("%s（%d）班" % [grade, i+1])
	for title: String in NUMBERS:
		for i in 5:
			for slot in NUMBERS[title].size():
				if not SPECIAL[title].get(i, {}).has(slot):
					_classes["%s/%d/%d" % [title, i, slot]] = names.pop_front()

func _plan(title: String, floor_index: int, slot: int, _floors: int, _span: float) -> String:
	if _classes.is_empty():
		_list_classes()
	return SPECIAL[title].get(floor_index, {}).get(slot, "教室" if (slot+floor_index)%2==0 else "智慧教室")

func _room_number(title: String, floor_index: int, slot: int) -> int:
	if title == "教学楼" and floor_index == 2 and slot == 4:
		return 314
	return (floor_index+1)*100 + NUMBERS[title][slot]

func _name_room(block: Node3D, at: Vector3, title: String, floor_index: int, slot: int, kind: String) -> void:
	var words: String = _classes.get("%s/%d/%d" % [title, floor_index, slot], kind)
	var short := words if words.length() < 9 else "铸牢中华民族共同体意识\n实践教育基地"
	_label(block, at+Vector3(0, 2.12, 0.15), "%d  %s" % [_room_number(title, floor_index, slot), short], 0.15 if words.length() < 9 else 0.1)
	if words != kind:
		_label(block, at+Vector3(-2.35 if title == "南教学楼" else -3.35, 1.79, 0.18), words, 0.07)

func _room(w: float, d: float, kind: String) -> Node3D:
	var key := [w, d, kind]
	if not _rooms.has(key):
		var s := Shaper.new()
		_furnish(s, w, d, kind)
		_rooms[key] = _done(s, kind)
		_finish(_rooms[key], w, d, kind)
	# 预制的第一间也放进楼里，由场景负责释放。只有同类的后续房间才要复制。
	var room: Node3D = _rooms[key]
	return room.duplicate() if room.get_parent() else room

## 花丛、盆栽：下半截贴着地鼓起来，叶子往外往上长，花开在顶上。初中校舍.gd 那份是个悬着的球，摆在草地上像碗
func _sprig(s: Shaper, r: float, h: float, green: Color, leaves: int, flower := Color(0,0,0,0)) -> void:
	s.ell(Vector3(0, h*0.1, 0), Vector3(r*0.82, h*0.66, r*0.82), 9, 7, Shaper.PLAIN, green.darkened(0.22))
	for i in leaves:
		var a := i*2.4
		var up := s.rnd(0.0, 1.0)
		var u := Vector3(cos(a)*sqrt(1-up*up*0.9), up, sin(a)*sqrt(1-up*up*0.9))
		var p := Vector3(0, h*0.1, 0)+u*Vector3(r*0.78, h*0.62, r*0.78)
		_blade(s, p, u+Vector3.UP*0.4, r*s.rnd(0.35, 0.55), s.vary(green.lightened(0.06), 0.25))
		if flower.a > 0 and i%4 == 0 and up > 0.25:
			for k in 5:   # 五瓣
				var d := Vector3(cos(k*TAU/5), 0.35, sin(k*TAU/5))
				_blade(s, p+u*r*0.3, d, r*0.17, s.vary(flower, 0.12))

## 教室里会动、会亮的：吊扇，还有天黑后远看窗里的灯光。跟着房间一起复制
var _night: Node3D
func _finish(room: Node3D, w: float, d: float, kind: String) -> void:
	if kind in ["教室", "智慧教室", "录播教室"]:
		for x in [-1.6, 2.0]:
			var fan := _fan()
			fan.position = Vector3(x, 2.94, -(d-3.54)/2)
			room.add_child(fan, true)
	var key := "%s_%s" % [w, d]
	if _night == null or _night.get_meta("key") != key:
		if _night: _night.free()
		_night = _make(["夜窗", w, d], "夜窗", _draw_night.bind(w, d))
		_night.set_meta("key", key)
		_night.visibility_range_begin = 17
		_night.visibility_range_end = 700
		_night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_night.visible = false
	room.add_child(_night.duplicate())

## 门外走廊的墙：橱窗、绿植、消防栓。z 是墙面
func _hallway(s: Shaper, r: float, kind: String) -> void:
	for i in 2:
		var x := -1.42+i*1.85
		s.box(x-0.03, 1.27, 0.095, x+0.73, 1.88, 0.125, Shaper.SATIN_STEEL, Color("b9bfc1"))
		s.box(x, 1.3, 0.125, x+0.7, 1.85, 0.13, Shaper.PLAIN, Color(["e7e2d2", "dfe6e6"][i]))
		s.box(x, 1.76, 0.13, x+0.7, 1.85, 0.133, Shaper.PLAIN, [Color("8f4a3c"), Color("41707c")][i])
		for k in 6:
			var u := x+0.05+(k%3)*0.21
			var v := 1.35+(k/3)*0.2
			s.box(u, v, 0.13, u+0.18, v+0.16, 0.134, Shaper.PLAIN, Color(["b9cbd0", "d9c48f", "cfa28c", "b4c49c", "c4bbd0"][(k*2+i+kind.length())%5]))
			s.box(u+0.02, v+0.03, 0.134, u+0.14, v+0.045, 0.136, Shaper.PLAIN, FRAME)
	# 水磨石地面，靠墙一道深色走边；吊顶上补两块灯盘
	s.box(-r, 0, 0.1, r, 0.008, 3.04, Shaper.TERRAZZO, Color("b9b2a2"))
	for z in [0.1, 2.86]: s.box(-r, 0.008, z, r, 0.011, z+0.18, Shaper.TERRAZZO, Color("6f6a62"))
	for x in [-r*0.55, r*0.55]: _lamp_panel(s, x-0.6, 1.5, 1.2, 0.3, 3.385)
	# 不锈钢扶手压着墙裙上沿
	s.box(-r+2.5, 1.17, 0.1, r-2.0, 1.2, 0.14, Shaper.SATIN_STEEL, Color("c4c9ca"))
	s.lathe(Vector3(r-2.35, 0.012, 0.32), [[0.0, 0.0], [0.13, 0.0], [0.17, 0.3], [0.16, 0.32]], 14, Shaper.CERAMIC, Color("dcd9d0"))
	s.at(r-2.35, 0.3, 0.32)
	_sprig(s, 0.24, 0.62, Color("4c7a3c"), 60)
	s.pop()

func _shell(s: Shaper, w: float, deep: float, kind: String) -> void:
	var r := w/2
	var gap := [[-r+0.45, -r+1.85, 0, 2.35], [r-1.85, r-0.45, 0, 2.35]]
	s.wall_x(-r, r, 0, 0.16, 0, 3.42, gap, Shaper.PLASTER, WHITE)
	for hole in gap:
		for x in [hole[0], hole[1]]:
			s.box(x-0.05, 0, -0.11, x+0.05, 2.42, 0.11, Shaper.WOOD, DOOR)
		s.box(hole[0], 2.35, -0.11, hole[1], 2.42, 0.11, Shaper.WOOD, DOOR)
		# 门扇向里敞开，贴着侧墙。
		var hinge: float = hole[0]+0.03 if hole[0] < 0 else hole[1]-0.03
		s.box(hinge-0.02, 0.02, -1.42, hinge+0.02, 2.33, -0.1, Shaper.WOOD, DOOR)
		s.box(hinge-0.03, 1.5, -0.95, hinge+0.03, 2.1, -0.55, Shaper.GLOSS, GLASS)
	# 走廊半截：浅色瓷砖墙裙和白吊顶。
	s.box(-r+1.9, 0, 0.08, r-1.9, 1.2, 0.095, Shaper.WALL_TILE, CREAM)
	for x in [-r, r-0.4]:
		s.box(x, 0, 0.08, x+0.4, 1.2, 0.095, Shaper.WALL_TILE, CREAM)
	_ceiling(s, -r, 0.08, r, 3.04, 3.4, 0)
	s.box(-0.95, 1.95, 0.08, 0.95, 2.29, 0.14, Shaper.PAINT, JADE)
	s.box(-0.98, 1.92, 0.08, 0.98, 1.95, 0.15, Shaper.SATIN_STEEL, TRIM)
	_hallway(s, r, kind)
	# 门头上的亮子
	for hole in gap:
		s.box(hole[0], 2.46, 0.08, hole[1], 2.95, 0.1, Shaper.PAINT, TRIM)
		s.box(hole[0]+0.06, 2.51, 0.1, hole[1]-0.06, 2.9, 0.105, Shaper.GLOSS, Color("596c74"))
	var class_room := kind in ["教室", "智慧教室"]
	if class_room:  # 电子班牌
		s.at(-r+2.15, 0, 0.08)
		s.box(-0.27, 1.02, 0, 0.27, 1.98, 0.06, Shaper.GLOSS, DARK)
		_lit(s, -0.23, 1.06, 0.23, 1.94, 0.065, Color("dfe9e2"))
		s.tube(Vector3(-0.17, 1.88, 0.066), Vector3(-0.17, 1.88, 0.07), 0.045, 0.045, 16, Shaper.PLAIN, JADE, true)
		_lit(s, -0.23, 1.36, 0.23, 1.64, 0.067, Color("7fa7c9"))
		_lit(s, -0.23, 1.07, 0.23, 1.34, 0.067, Color("b5332a"))
		_say(s, 0, 1.69, 0.075, "星期六    14:35", 0.045, DARK)
		s.pop()
	var floor_look := {"茶文化馆": [Shaper.FLOOR_TILE, Color("a5793f")], "心理发展指导中心": [Shaper.PAINT, Color("d39a5c")], "校史馆": [Shaper.GLOSS, Color("dfe1e0")],
		"铸牢中华民族共同体意识实践教育基地": [Shaper.GLOSS, Color("cfd6dc")], "大数据基准教学中心": [Shaper.GREY_WOOD, Color("b7aa98")], "美术书法教室": [Shaper.PAINT, Color("8e99a6")],
		"会议室": [Shaper.GREY_WOOD, Color("8a6a50")], "生态教育展室": [Shaper.FLOOR_TILE, Color("d8dad2")]}
	var look: Array = floor_look.get(kind, [Shaper.TERRAZZO, TERRAZZO] if class_room else [Shaper.FLOOR_TILE, Color("d3c8b2")])
	s.box(-r+0.08, 0, -deep, r-0.08, 0.012, -0.08, look[0], look[1])
	var paint: Color = {"茶文化馆": Color("d9a13f"), "生态教育展室": Color("aab6bd"), "数字化地理教室": Color("e6eef0")}.get(kind, WHITE)
	var dado: bool = kind not in ["茶文化馆", "生态教育展室", "校史馆", "铸牢中华民族共同体意识实践教育基地", "心理发展指导中心", "会议室"]
	for side in [-1, 1]:
		var x: float = side*(r-0.09)
		s.box(x-0.012, 0, -deep, x+0.012, 3.4, -0.08, Shaper.PAINT, paint)
		if dado:
			s.box(x-0.024, 0, -deep, x+0.024, 1.2, -0.08, Shaper.WALL_TILE, CREAM)
	s.box(-r+1.9, 0, -0.1, r-1.9, 3.4, -0.08, Shaper.PAINT, paint)
	s.box(-r, 2.42, -0.1, r, 3.4, -0.08, Shaper.PAINT, paint)
	if dado:
		s.box(-r+1.9, 0, -0.112, r-1.9, 1.2, -0.1, Shaper.WALL_TILE, CREAM)
	if kind in ["校史馆", "铸牢中华民族共同体意识实践教育基地"]:
		_grille(s, -r+0.1, -deep, r-0.1, -0.1, 3.4)
	else:
		_ceiling(s, -r+0.08, -deep, r-0.08, -0.08, 3.4)
	# 暖气片和两端收拢的窗帘。
	for x in [-r*0.62, 0, r*0.62]:
		for i in 14:
			s.box(x-0.63+i*0.09, 0.16, -deep+0.05, x-0.57+i*0.09, 0.8, -deep+0.13, Shaper.GLOSS, TRIM)
	var drape: Color = {"茶文化馆": Color("8c3b25"), "电子阅览室": Color("79aee0"), "物理力学实验室": Color("79aee0")}.get(kind, Color("8d939c"))
	for x in [-r+0.15, r-0.85]:
		_drape(s, x, x+0.7, 0.35, 3.1, -deep+0.2, drape)
	s.box(-r+0.1, 3.1, -deep+0.17, r-0.1, 3.14, -deep+0.22, Shaper.METAL, TRIM)
	for x in [-r*0.45, r*0.45]:
		_shine(s, x, 2.8, -deep/2, 7.5, Color("ffe4bd"), 0.85)

# 600 见方的矿棉板吊顶，灯盘嵌在格子里。every 为 0 时不放灯盘。
func _ceiling(s: Shaper, x0: float, z0: float, x1: float, z1: float, y: float, every := 4) -> void:
	s.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN, Shaper.PLAIN, Color("eceeeb"))
	var nx := roundi((x1-x0)/0.6)
	var nz := roundi((z1-z0)/0.6)
	for i in nx+1:
		var x := lerpf(x0, x1, float(i)/nx)
		s.quad(Vector3(x-0.012, y-0.006, z0), Vector3(x+0.012, y-0.006, z0), Vector3(x+0.012, y-0.006, z1), Vector3(x-0.012, y-0.006, z1), Vector3.DOWN, Shaper.PLAIN, Color("b9bdbd"))
	for i in nz+1:
		var z := lerpf(z0, z1, float(i)/nz)
		s.quad(Vector3(x0, y-0.006, z-0.012), Vector3(x1, y-0.006, z-0.012), Vector3(x1, y-0.006, z+0.012), Vector3(x0, y-0.006, z+0.012), Vector3.DOWN, Shaper.PLAIN, Color("b9bdbd"))
	if every == 0:
		return
	for i in range(2, nx-2, every):
		for j in range(2, nz-1, every):
			_lamp_panel(s, lerpf(x0, x1, float(i)/nx), lerpf(z0, z1, float(j)/nz), (x1-x0)/nx*2, (z1-z0)/nz, y-0.01)

func _lamp_panel(s: Shaper, x: float, z: float, w: float, d: float, y: float, color := WHITE) -> void:
	var on := Vector2(1.05, 0)
	s.quad(Vector3(x, y, z), Vector3(x+w, y, z), Vector3(x+w, y, z+d), Vector3(x, y, z+d), Vector3.DOWN, Shaper.SCREEN, color, PackedVector2Array([on, on, on, on]))
	# 灯盘的铝边框，压在灯面下沿
	if minf(w, d) > 0.3:
		for q in [[x-0.02, z-0.02, x+w+0.02, z+0.012], [x-0.02, z+d-0.012, x+w+0.02, z+d+0.02], [x-0.02, z, x+0.012, z+d], [x+w-0.012, z, x+w+0.02, z+d]]:
			s.quad(Vector3(q[0], y-0.004, q[1]), Vector3(q[2], y-0.004, q[1]), Vector3(q[2], y-0.004, q[3]), Vector3(q[0], y-0.004, q[3]), Vector3.DOWN, Shaper.PAINT, Color("c3c8c9"))

# 黑色格栅吊顶和轨道射灯，展馆用。
func _grille(s: Shaper, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	s.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN, Shaper.PLAIN, Color("17181b"))
	var n := floori((z1-z0)/0.3)
	for i in n:
		var z := z0+i*0.3
		s.box(x0, y-0.16, z, x1, y-0.02, z+0.07, Shaper.PLAIN, Color("30333a"))
	for j in range(1, floori((z1-z0)/2.6)+1):
		for i in range(1, floori((x1-x0)/2.4)+1):
			_lamp_panel(s, x0+i*2.4-0.5, z0+j*2.6-0.9, 0.32, 0.32, y-0.18)

func _drape(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, c: Color) -> void:
	var n := maxi(4, roundi((x1-x0)/0.1))
	for i in n:
		var a := lerpf(x0, x1, float(i)/n)
		var b := lerpf(x0, x1, float(i+1)/n)
		var za := z+(0.05 if i%2 else 0.0)
		var zb := z+(0.0 if i%2 else 0.05)
		s.quad(Vector3(a, y0, za), Vector3(b, y0, zb), Vector3(b, y1, zb), Vector3(a, y1, za), Vector3.ZERO, Shaper.CLOTH, s.vary(c, 0.08))

# ───────── 小件 ─────────
func _lit(s: Shaper, x0: float, y0: float, x1: float, y1: float, z: float, c: Color, power := 0.85) -> void:
	var u := Vector2(power, 0)
	s.quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK, Shaper.SCREEN, c, PackedVector2Array([u, u, u, u]))

func _screen(s: Shaper, x0: float, y0: float, x1: float, y1: float, c := SCREEN_BLUE, words := "", size := 0.2, ink := WHITE) -> void:
	s.box(x0-0.06, y0-0.06, 0, x1+0.06, y1+0.06, 0.06, Shaper.GLOSS, DARK)
	_lit(s, x0, y0, x1, y1, 0.064, c)
	if words != "":
		_say(s, (x0+x1)/2, (y0+y1)/2, 0.075, words, size, ink)

func _poster(s: Shaper, x0: float, y0: float, x1: float, y1: float, c: Color, words := "", size := 0.12, ink := WHITE) -> void:
	s.box(x0, y0, 0, x1, y1, 0.03, Shaper.PLAIN, c)
	if words != "":
		_say(s, (x0+x1)/2, (y0+y1)/2, 0.04, words, size, ink)

# 三面墙的坐标：x 向右看，z 朝屋里。
func _front(s: Shaper, r: float, mid: float) -> void:
	s.at(-r+0.115, 0, mid, PI/2)

func _back(s: Shaper, r: float, mid: float) -> void:
	s.at(r-0.115, 0, mid, -PI/2)

func _side(s: Shaper) -> void:
	s.at(0, 0, -0.115, PI)

func _table(s: Shaper, x0: float, z0: float, x1: float, z1: float, h: float, top: Color, leg := FRAME, mat := Shaper.GLOSS) -> void:
	s.box(x0, h-0.05, z0, x1, h, z1, mat, top)
	s.col(x0, 0, z0, x1, h, z1)
	for x in [x0+0.06, x1-0.12]:
		for z in [z0+0.06, z1-0.12]:
			s.box(x, 0, z, x+0.06, h-0.05, z+0.06, Shaper.METAL, leg)

# 椅面朝 +Z 坐，靠背在 -Z。靠背分三片往里弯，椅面前沿往下卷。
func _chair(s: Shaper, x: float, z: float, yaw: float, c: Color, office := false) -> void:
	s.at(x, 0, z, yaw)
	var seat := 0.455 if not office else 0.5
	s.box(-0.2, seat-0.03, -0.2, 0.2, seat, 0.16, Shaper.PAINT, c)
	s.hexa([Vector3(-0.2, seat-0.06, 0.2), Vector3(0.2, seat-0.06, 0.2), Vector3(0.2, seat-0.035, 0.21), Vector3(-0.2, seat-0.035, 0.21), Vector3(-0.2, seat-0.03, 0.16), Vector3(0.2, seat-0.03, 0.16), Vector3(0.2, seat, 0.16), Vector3(-0.2, seat, 0.16)], Shaper.PAINT, c)
	var top := 0.84 if not office else 1.05
	for k in [-1, 0, 1]:
		var x0 := -0.2 if k < 0 else -0.075 if k == 0 else 0.075
		var x1 := -0.075 if k < 0 else 0.075 if k == 0 else 0.2
		var z0 := -0.175 if k < 0 else -0.215
		var z1 := -0.175 if k > 0 else -0.215
		var p := []
		for q in [[0.57, 0.0], [top, -0.045]]:
			p.append_array([Vector3(x0, q[0], z0-0.02+q[1]), Vector3(x1, q[0], z1-0.02+q[1]), Vector3(x1, q[0], z1+q[1]), Vector3(x0, q[0], z0+q[1])])
		s.hexa(p, Shaper.PAINT, c)
	for side in [-0.19, 0.16]:
		s.box(side, 0, -0.2, side+0.03, 0.42, -0.17, Shaper.METAL, TRIM)
		s.box(side, 0, 0.16, side+0.03, 0.42, 0.19, Shaper.METAL, TRIM)
		s.box(side, 0.42, -0.21, side+0.03, 0.6, -0.18, Shaper.METAL, TRIM)
		if office:
			s.box(side, 0, -0.2, side+0.03, 0.03, 0.19, Shaper.METAL, TRIM)
	s.pop()

func _stool(s: Shaper, x: float, z: float, h: float, c: Color) -> void:
	s.tube(Vector3(x, h-0.05, z), Vector3(x, h, z), 0.16, 0.16, 12, Shaper.GLOSS, c, true)
	s.tube(Vector3(x, 0, z), Vector3(x, h-0.05, z), 0.03, 0.03, 6, Shaper.METAL, TRIM)
	s.tube(Vector3(x, 0, z), Vector3(x, 0.02, z), 0.14, 0.14, 12, Shaper.METAL, TRIM, true)

# 一张双人位：米白桌面，蓝塑料椅。学生面朝 -X。
func _pupil(s: Shaper, x: float, z: float) -> void:
	s.col(x-0.28, 0, z-0.64, x+0.72, 0.78, z+0.64)
	for side in [-1, 1]:
		var c: float = z+side*0.325
		s.box(x-0.22, 0.73, c-0.3, x+0.22, 0.76, c+0.3, Shaper.GLOSS, Color("d9d3bf"))
		s.box(x-0.23, 0.715, c-0.305, x+0.23, 0.732, c+0.305, Shaper.PLAIN, SEAT)
		s.box(x-0.18, 0.58, c-0.26, x+0.18, 0.71, c+0.26, Shaper.METAL, Color("a9b4c2"))
		for a in [-0.27, 0.24]:
			s.box(x-0.02, 0, c+a, x+0.02, 0.6, c+a+0.03, Shaper.METAL, TRIM)
			s.box(x-0.2, 0, c+a, x+0.2, 0.03, c+a+0.03, Shaper.METAL, TRIM)
		_chair(s, x+0.5, c, -PI/2, SEAT)
		# 摞起来的课本：一本一本错开，露出白书口；旁边摊着练习本、笔袋、水杯
		var y := 0.76
		for i in int(s.rf()*7):
			var t := s.rnd(0.014, 0.034)
			var a := c-0.27+s.rnd(0, 0.025)
			var b := x-0.18+s.rnd(0, 0.025)
			s.box(b, y, a, b+0.19, y+t, a+0.24, Shaper.PLAIN, s.vary([Color("d9d3c2"), Color("9b4a3f"), Color("4d6f92"), Color("c19c50"), Color("577a5e"), Color("7a5f86")][int(s.rf()*6)], 0.1), {pz = [Shaper.PLAIN, Color("e9e5d8")]})
			y += t
		if s.rf() > 0.4:
			s.box(x-0.1, 0.762, c+0.0, x+0.1, 0.77, c+0.14, Shaper.PLAIN, Color("e6e3d8"))
			s.box(x-0.1, 0.77, c+0.142, x+0.1, 0.772, c+0.26, Shaper.PLAIN, Color("f0ede3"))
			s.tube(Vector3(x-0.03, 0.777, c+0.05), Vector3(x+0.08, 0.777, c+0.12), 0.005, 0.005, 5, Shaper.PLAIN, DARK)
		if s.rf() > 0.62:
			s.box(x+0.13, 0.76, c-0.1, x+0.19, 0.8, c+0.1, Shaper.CLOTH, s.vary([Color("41617e"), Color("8a4d57"), Color("5f7d52")][int(s.rf()*3)], 0.1))
		if s.rf() > 0.72:
			s.tube(Vector3(x-0.14, 0.76, c+0.24), Vector3(x-0.14, 0.93, c+0.24), 0.03, 0.03, 10, Shaper.GLOSS, s.vary([Color("7fa3b5"), Color("c8cbc6"), Color("4e6a5a")][int(s.rf()*3)], 0.1), true)
			s.tube(Vector3(x-0.14, 0.93, c+0.24), Vector3(x-0.14, 0.965, c+0.24), 0.022, 0.022, 10, Shaper.PLAIN, DARK, true)
		# 有的椅背上搭着书包
		if s.rf() > 0.66:
			s.box(x+0.79, 0.42, c-0.13, x+0.9, 0.76, c+0.13, Shaper.CLOTH, s.vary([Color("33465c"), Color("5b3d42"), Color("3f5348")][int(s.rf()*3)], 0.1))
			s.box(x+0.9, 0.46, c-0.1, x+0.93, 0.62, c+0.1, Shaper.CLOTH, Color("3a4149"))

func _banner(s: Shaper) -> void:
	for q in [[-2.75, "富强 民主 文明\n和谐 自由 平等"], [0.6, "公正 法治 爱国\n敬业 诚信 友善"]]:
		s.box(q[0], 2.66, 0, q[0]+2.15, 3.14, 0.03, Shaper.PLAIN, CLOTH_RED)
		_say(s, q[0]+1.075, 2.9, 0.04, q[1], 0.17, GOLD)
	s.box(-0.5, 2.62, 0, 0.5, 3.18, 0.03, Shaper.PLAIN, Color("c8201a"))
	_say(s, -0.26, 2.98, 0.04, "★", 0.26, Color("ffd83a"))
	for i in 4:
		_say(s, -0.06+[0, 0.08, 0.08, 0][i], 3.1-i*0.075, 0.04, "★", 0.08, Color("ffd83a"))

func _blackboard(s: Shaper, c: Color, half: float) -> void:
	s.box(-half-0.05, 0.92, 0, half+0.05, 2.45, 0.05, Shaper.METAL, Color("c3a76a") if c == BOARD else FRAME)
	s.box(-half, 0.97, 0.05, half, 2.4, 0.06, Shaper.PLAIN, c)
	s.box(-half, 0.9, 0.04, half, 0.94, 0.14, Shaper.METAL, TRIM)

func _speaker(s: Shaper, x: float) -> void:
	s.box(x-0.13, 2.35, 0, x+0.13, 2.8, 0.2, Shaper.PLAIN, DARK)
	s.tube(Vector3(x, 2.5, 0.2), Vector3(x, 2.5, 0.21), 0.08, 0.08, 12, Shaper.PLAIN, FRAME, true)

func _lectern(s: Shaper, x: float, z: float, top := SLATE) -> void:
	s.solid_box(x-0.35, 0, z-1.4, x+0.35, 0.92, z+1.4, Shaper.GLOSS, Color("c9ccca"))
	s.box(x-0.4, 0.92, z-1.45, x+0.4, 0.96, z+1.45, Shaper.GLOSS, top)
	for i in 4:
		s.box(x+0.35, 0.08, z-1.33+i*0.68, x+0.36, 0.86, z-0.71+i*0.68, Shaper.PLAIN, TRIM)
	s.box(x-0.1, 0.96, z+0.5, x+0.2, 0.98, z+0.95, Shaper.PLAIN, DARK)

# ───────── 教室 ─────────
func _classroom(s: Shaper, r: float, deep: float, kind: String) -> void:
	var mid := -deep/2
	s.solid_box(-r+0.1, 0, mid-3.4, -r+1.7, 0.16, mid+3.4, Shaper.FLOOR_TILE, CREAM)
	_front(s, r, mid)
	_banner(s)
	if kind == "教室":
		_blackboard(s, BOARD, 2.75)
		_say(s, -1.35, 1.85, 0.07, "凝心聚力\n静待金榜", 0.36, Color("e8e2c2"))
		_screen(s, 0.35, 1.05, 2.6, 2.32, Color("e9edf2"), "第一课时", 0.22, Color("b5332a"))
	else:
		_blackboard(s, SLATE, 3.05)
		_screen(s, -1.2, 1.02, 1.2, 2.36, Color("e6ecf4"), "几何原本\n第五公设与反证法", 0.2, Color("24406b"))
		_say(s, -2.15, 1.75, 0.07, "学会提问\n学会思考", 0.22, Color("d9d9cf"))
		_say(s, 2.1, 1.75, 0.07, "今日作业", 0.2, Color("d9d9cf"))
	s.box(3.2, 2.62, 0, 3.6, 3.02, 0.05, Shaper.PLAIN, DARK)
	s.box(3.23, 2.65, 0.05, 3.57, 2.99, 0.055, Shaper.PLAIN, WHITE)
	s.box(3.39, 2.8, 0.055, 3.41, 2.95, 0.06, Shaper.PLAIN, DARK)
	s.box(3.4, 2.81, 0.055, 3.5, 2.83, 0.06, Shaper.PLAIN, DARK)
	_speaker(s, -3.4)
	s.box(3.35, 1.25, 0, 3.75, 1.95, 0.03, Shaper.PLAIN, WHITE)
	_say(s, 3.55, 1.6, 0.04, "课程表", 0.09, Color("35506e"))
	if kind == "录播教室":
		for side in [-1, 1]:
			for i in 5:
				s.box(side*4.8-1+i*0.4, 0.2, 0, side*4.8-0.66+i*0.4, 3.2, 0.04, Shaper.CLOTH, Color("b79d78"))
	s.pop()
	_lectern(s, -r+1.15, mid+0.2)
	var rows := floori((2*r-3.6)/1.12)
	for row in rows:
		for col in 4:
			_pupil(s, -r+2.75+row*1.12, mid+(col-1.5)*2.35)
	_back(s, r, mid)
	if kind == "录播教室":
		_screen(s, -1.3, 1.2, 1.3, 2.5, Color("41597a"), "录播中", 0.3)
		for i in 8:
			s.box(-5.9+i*1.5, 0.2, 0, -4.5+i*1.5, 0.95, 0.03, Shaper.CLOTH, Color("b79d78"))
	else:
		_blackboard(s, SLATE if kind == "智慧教室" else BOARD, 1.9)
		_say(s, 0, 1.75, 0.07, "以星河之志\n铸青春梦想新章", 0.28, GOLD)
		# 班级风采：软木板，标题条下面钉着照片、奖状和便签
		s.box(-3.95, 1.0, 0, -2.25, 2.45, 0.03, Shaper.WOOD, Color("8f6a48"))
		s.box(-3.9, 1.05, 0.03, -2.3, 2.4, 0.035, Shaper.PAINT, Color("bd9c70"))
		s.box(-3.8, 2.14, 0.035, -2.4, 2.35, 0.04, Shaper.PLAIN, Color("41647d"))
		_say(s, -3.1, 2.245, 0.05, "班级风采", 0.15)
		for i in 8:
			var u := -3.82+(i%4)*0.37
			var v := 1.62 if i < 4 else 1.14
			s.box(u, v, 0.035, u+0.31, v+0.4, 0.039, Shaper.PLAIN, Color("ece8dd"))
			s.box(u+0.025, v+0.1, 0.039, u+0.285, v+0.375, 0.041, Shaper.PLAIN, s.vary([Color("8fb0bd"), Color("a9b98a"), Color("c9a889"), Color("b7a7c0")][i%4], 0.12))
			for k in 3: s.ell(Vector3(u+0.09+k*0.065, v+0.17, 0.041), Vector3(0.028, 0.07, 0.004), 7, 4, Shaper.PLAIN, [Color("39455a"), Color("d8c4a4"), Color("5a4038")][(k+i)%3])
			s.ell(Vector3(u+0.155, v+0.385, 0.045), Vector3.ONE*0.012, 6, 4, Shaper.PLAIN, CLOTH_RED)
		_poster(s, 2.3, 1.05, 3.9, 2.4, Color("e9e2cf"), "敦品\n砺学\n养志\n创新", 0.22, CLOTH_RED)
		for i in 10:
			s.box(-5+i*0.46, 0, 0, -4.56+i*0.46, 0.82, 0.32, Shaper.GLOSS, Color("c2cad0"))
			s.box(-4.64+i*0.46, 0.4, 0.32, -4.6+i*0.46, 0.5, 0.335, Shaper.PLAIN, FRAME)
		s.col(-5, 0, 0, -0.4, 0.82, 0.32)
	s.pop()

# ───────── 微机：浅蓝矮隔断，黑椅子 ─────────
func _computers(s: Shaper, r: float, deep: float, kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	s.box(-2, 0.95, 0, 2, 2.75, 0.04, Shaper.PLAIN, WHITE)
	_lit(s, -1.9, 1.05, 1.9, 2.65, 0.045, Color("dce8f2"))
	_say(s, 0, 1.85, 0.06, "校园数字图书馆" if kind == "电子阅览室" else "信息技术", 0.34, Color("245a9c"))
	_speaker(s, -2.6)
	_speaker(s, 2.6)
	s.pop()
	_lectern(s, -r+1.2, mid, WHITE)
	for row in floori((2*r-3.8)/1.55):
		for bank in 2:
			s.at(-r+3+row*1.55, 0, mid+(bank-0.5)*5.4)
			s.box(-0.3, 0.7, -2.25, 0.35, 0.74, 2.25, Shaper.GLOSS, WHITE)
			s.box(-0.36, 0, -2.28, -0.3, 1.12, 2.28, Shaper.PLAIN, SEAT)
			s.box(-0.37, 1.12, -2.3, -0.29, 1.17, 2.3, Shaper.METAL, TRIM)
			s.col(-0.37, 0, -2.3, 0.85, 1.12, 2.3)
			for seat in 4:
				var z := -1.7+seat*1.13
				s.box(-0.32, 0.72, z-0.585, 0.3, 1.1, z-0.555, Shaper.GLOSS, Color("cddbe8"))
				s.box(-0.2, 0.74, z-0.03, -0.16, 0.86, z+0.03, Shaper.METAL, FRAME)
				s.box(-0.2, 0.84, z-0.28, -0.17, 1.18, z+0.28, Shaper.PLAIN, DARK)
				var u := Vector2(0.7, 0)
				s.quad(Vector3(-0.168, 0.86, z-0.26), Vector3(-0.168, 0.86, z+0.26), Vector3(-0.168, 1.16, z+0.26), Vector3(-0.168, 1.16, z-0.26), Vector3.RIGHT, Shaper.SCREEN, Color("6aa0dc"), PackedVector2Array([u, u, u, u]))
				s.box(0.02, 0.74, z-0.2, 0.16, 0.76, z+0.2, Shaper.PLAIN, DARK)
				_chair(s, 0.62, z, -PI/2, DARK, true)
			s.box(-0.32, 0.72, 2.25, 0.3, 1.1, 2.28, Shaper.GLOSS, Color("cddbe8"))
			s.pop()
	_back(s, r, mid)
	_poster(s, -3.2, 1.35, -1, 2.45, Color("5aa7d6"), "网络文明公约", 0.2)
	_poster(s, 1, 1.35, 3.2, 2.45, Color("e8edf0"), "人人守则\n爱护设备", 0.2, Color("245a9c"))
	s.pop()

# ───────── 数学实验室：深色墙嵌蓝屏和几何体 ─────────
const CRYSTAL := [Color("d8e03a"), Color("e0382f"), Color("5fb7d8"), Color("f0a62a")]

func _solid(s: Shaper, x: float, y: float, z: float, h: float, i: int) -> void:
	var c: Color = CRYSTAL[i%4]
	match i%4:
		0: s.tube(Vector3(x, y, z), Vector3(x, y+h, z), h*0.4, 0.002, 4, Shaper.GLOSS, c, true)
		1: s.tube(Vector3(x, y, z), Vector3(x, y+h, z), h*0.38, 0.002, 16, Shaper.GLOSS, c, true)
		2: s.tube(Vector3(x, y, z), Vector3(x, y+h*0.9, z), h*0.32, h*0.32, 6, Shaper.GLOSS, c, true)
		3: s.ell(Vector3(x, y+h*0.4, z), Vector3.ONE*h*0.4, 5, 3, Shaper.GLOSS, c)

func _hexdesk(s: Shaper, x: float, z: float, top: Color, parts: bool) -> void:
	s.at(x, 0, z)
	s.tube(Vector3(0, 0.7, 0), Vector3(0, 0.75, 0), 1.35, 1.35, 6, Shaper.GLOSS, top, true)
	s.tube(Vector3(0, 0, 0), Vector3(0, 0.7, 0), 0.35, 0.35, 6, Shaper.METAL, TRIM)
	s.col(-1.1, 0, -1.1, 1.1, 0.75, 1.1)
	for i in 6:
		s.at(0, 0, 0, i*PI/3)
		if parts:
			s.box(-0.02, 0.45, 0.2, 0.02, 1.05, 1.32, Shaper.PLAIN, SEAT)
			s.box(-0.015, 1.05, 0.2, 0.015, 1.2, 1.32, Shaper.GLOSS, Color("d5e2ec"))
			s.box(-0.03, 1.2, 0.2, 0.03, 1.23, 1.35, Shaper.METAL, TRIM)
		s.at(0, 0, 0, PI/6)
		_chair(s, 0, 1.55, PI, DARK if parts else SEAT, parts)
		s.pop()
		s.pop()
	s.pop()

func _maths(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	s.box(-4.2, 0.75, 0, 4.2, 3.2, 0.06, Shaper.PAINT, Color("524a47"))
	_screen(s, -2.1, 1.1, 2.1, 2.85, Color("2c62b8"), "改变世界的十个数学公式", 0.27)
	_say(s, 0, 2.5, 0.08, "CHANGE THE WORLD", 0.2)
	_say(s, 0, 1.45, 0.08, "a² + b² = c²      e^{iπ} + 1 = 0      F = ma", 0.14)
	for side in [-1, 1]:
		s.box(side*3.1-0.62, 1, 0.06, side*3.1+0.62, 2.95, 0.1, Shaper.GLOSS, WHITE)
		s.box(side*3.1-0.54, 1.08, 0.1, side*3.1+0.54, 2.87, 0.11, Shaper.PLAIN, Color("8fb5c9"))
		for row in 5:
			var y := 1.1+row*0.36
			s.box(side*3.1-0.54, y-0.02, 0.1, side*3.1+0.54, y, 0.32, Shaper.GLOSS, Color("6fb0d0"))
			for i in 4:
				_solid(s, side*3.1-0.38+i*0.25, y, 0.2, 0.22, i+row)
	for i in 4:
		s.solid_box(-3+i*1.5, 0, 0.02, -1.55+i*1.5, 0.72, 0.42, Shaper.GLOSS, WHITE)
	s.pop()
	for x in ([-1.0, 2.6] if r < 5 else [-1.6, 2.8]):
		for z in [mid-2.6, mid+2.6]:
			_hexdesk(s, x, z, Color("d7e1ea"), true)
			for i in 4:
				_solid(s, x+cos(i*1.6)*0.18, 0.75, z+sin(i*1.6)*0.18, 0.45 if i == 0 else 0.25, i)
	_back(s, r, mid)
	_poster(s, -3, 1, -1.8, 2.6, Color("2c4a72"), "欧几里得", 0.18)
	_poster(s, 1.8, 1, 3, 2.6, Color("2c4a72"), "祖冲之", 0.18)
	s.pop()

# ───────── 理化生实验室 ─────────
func _lab_front(s: Shaper, r: float, mid: float, words: String) -> void:
	_front(s, r, mid)
	_blackboard(s, BOARD, 2.6)
	_say(s, -1.2, 1.7, 0.07, words, 0.16, Color("e7ecdf"))
	_speaker(s, 3.2)
	s.pop()
	s.solid_box(-r+1, 0, mid-1.8, -r+1.75, 0.86, mid+1.8, Shaper.GLOSS, Color("dfe4e2"))
	s.box(-r+0.95, 0.86, mid-1.85, -r+1.8, 0.91, mid+1.85, Shaper.GLOSS, TEAL)

func _lab_bench(s: Shaper, x: float, z: float, half: float) -> void:
	s.solid_box(x-0.36, 0, z-half, x+0.36, 0.78, z+half, Shaper.GLOSS, Color("dfe6e8"))
	s.box(x-0.42, 0.78, z-half-0.05, x+0.42, 0.83, z+half+0.05, Shaper.GLOSS, TEAL)
	for i in 3:
		var a := z-half+0.35+i*(2*half-0.7)/2
		_stool(s, x+0.68, a, 0.46, Color("3f6fa5"))

func _physics(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_lab_front(s, r, mid, "注意事项：\n1. 用电时注意安全。\n2. 做完实验，仪器清点后归回原位。")
	for row in floori((2*r-3.6)/1.75):
		for side in [-1, 1]:
			var x := -r+3+row*1.75
			var z: float = mid+side*2.9
			_lab_bench(s, x, z, 2.1)
			# 浅蓝仪表台：表头、插座、接线柱。
			s.box(x-0.36, 0.83, z-1.7, x-0.12, 1.12, z+1.7, Shaper.PLAIN, Color("8fb9d8"))
			for i in 8:
				var a := z-1.5+i*0.43
				s.box(x-0.12, 0.93, a-0.09, x-0.11, 1.07, a+0.09, Shaper.PLAIN, WHITE if i%3 else DARK)
			s.box(x+0.05, 0.83, z-0.9, x+0.3, 0.86, z-0.1, Shaper.GLOSS, Color("3a2f86"))
			s.box(x, 0.83, z+0.3, x+0.25, 0.98, z+0.62, Shaper.METAL, FRAME)
			s.box(x, 0.83, z+1, x+0.2, 0.9, z+1.3, Shaper.WOOD, OAK)
	_back(s, r, mid)
	for i in 4:
		s.solid_box(-4+i*2, 0, 0, -2.1+i*2, 2.1, 0.45, Shaper.GLOSS, Color("cfd8db"))
		s.box(-3.95+i*2, 0.95, 0.45, -2.15+i*2, 2.05, 0.46, Shaper.GLOSS, GLASS)
	s.pop()

func _microscope(s: Shaper, x: float, y: float, z: float) -> void:
	s.at(x, y, z)
	s.box(-0.09, 0, -0.06, 0.1, 0.03, 0.06, Shaper.GLOSS, WHITE)
	s.box(0.04, 0.03, -0.025, 0.08, 0.26, 0.025, Shaper.GLOSS, WHITE)
	s.box(-0.08, 0.11, -0.06, 0.06, 0.125, 0.06, Shaper.PLAIN, DARK)
	s.tube(Vector3(-0.02, 0.15, 0), Vector3(-0.02, 0.27, 0), 0.02, 0.025, 8, Shaper.CHROME, TRIM, true)
	s.tube(Vector3(-0.02, 0.27, 0), Vector3(0.06, 0.4, 0), 0.024, 0.02, 8, Shaper.PLAIN, WHITE, true)
	s.tube(Vector3(0.06, 0.4, 0), Vector3(0.075, 0.425, 0), 0.023, 0.023, 8, Shaper.PLAIN, DARK, true)
	s.pop()

func _biology(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_lab_front(s, r, mid, "用显微镜观察\n1. 取镜与安放\n2. 对光    3. 观察")
	for row in floori((2*r-3.6)/1.6):
		for side in [-1, 1]:
			var x := -r+3+row*1.6
			var z: float = mid+side*2.9
			_lab_bench(s, x, z, 2.1)
			for i in 3:
				_microscope(s, x+0.1, 0.83, z-1.75+i*1.75)
				s.box(x-0.25, 0.83, z-1.45+i*1.6, x-0.02, 0.85, z-1.1+i*1.6, Shaper.GLOSS, WHITE)
	_back(s, r, mid)
	for i in 4:
		s.solid_box(-4+i*2, 0, 0, -2.1+i*2, 2.1, 0.45, Shaper.WOOD, OAK)
		s.box(-3.95+i*2, 0.95, 0.45, -2.15+i*2, 2.05, 0.46, Shaper.GLOSS, GLASS)
		for k in 5:
			s.tube(Vector3(-3.8+i*2+k*0.36, 2.1, 0.22), Vector3(-3.8+i*2+k*0.36, 2.4, 0.22), 0.07, 0.07, 10, Shaper.GLOSS, [Color("c7d9c0"), Color("d8c47c")][k%2], true)
	s.pop()

# 组培架：每层都有灯管，瓶里是试管苗。
func _culture(s: Shaper, r: float, deep: float, _kind: String) -> void:
	for row in 3 if r < 5 else 4:
		var x := -r+1.9+row*2.2
		for bank in 2:
			var z0 := -deep+1.4+bank*5.1
			s.col(x-0.3, 0, z0, x+0.3, 2.3, z0+4.2)
			for side in [-0.3, 0.26]:
				for i in 4:
					s.box(x+side, 0, z0+i*1.39, x+side+0.04, 2.3, z0+i*1.39+0.04, Shaper.METAL, Color("9fb3c4"))
			for level in 4:
				var y := 0.3+level*0.56
				s.box(x-0.3, y-0.03, z0, x+0.3, y, z0+4.2, Shaper.METAL, TRIM)
				_lamp_panel(s, x-0.04, z0+0.15, 0.08, 3.9, y+0.5, Color("f7e8ff"))
				for i in 13:
					var z := z0+0.25+i*0.31
					s.tube(Vector3(x+0.12, y, z), Vector3(x+0.12, y+0.14, z), 0.05, 0.05, 6, Shaper.GLOSS, Color("cfe0d6"), true)
					s.ell(Vector3(x+0.12, y+0.2, z), Vector3(0.05, 0.08, 0.05), 5, 4, Shaper.PLAIN, s.vary(GREEN, 0.2))
					if i%2:
						s.tube(Vector3(x-0.14, y, z), Vector3(x-0.14, y+0.2, z), 0.06, 0.04, 8, Shaper.GLOSS, Color("4b2420") if i%5 == 0 else Color("b9d0c2"), true)
		_shine(s, x+0.9, 1.4, -deep/2, 4, Color("f4e6ff"), 0.6)
	_side(s)
	_poster(s, -1.6, 1.2, 1.6, 2.5, Color("dfeadd"), "植物组织培养\n外植体  →  愈伤组织  →  试管苗", 0.17, Color("2f6040"))
	s.pop()

const GREEN := Color("5c9a3f")

# ───────── 通用技术、汽车模拟驾驶 ─────────
func _workshop(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	for q in [[-3.4, "桑塔纳2000发动机"], [-0.9, "桑塔纳2000变速器"], [1.6, "气动控制系统教学模型"]]:
		s.box(q[0]-0.05, 1.15, 0, q[0]+2.15, 2.85, 0.05, Shaper.PLAIN, DARK)
		s.box(q[0], 1.2, 0.05, q[0]+2.1, 2.8, 0.06, Shaper.PLAIN, Color("e9eae6") if q[0] < 1 else Color("aeb3b6"))
		_say(s, q[0]+1.05, 2.63, 0.07, q[1], 0.15, CLOTH_RED)
		for i in 5:
			var x: float = q[0]+0.35+i*0.35
			s.tube(Vector3(x, 1.55+0.28*(i%3), 0.06), Vector3(x, 1.55+0.28*(i%3), 0.14), 0.15, 0.15, 16, Shaper.GLOSS, [Color("e0622f"), Color("58a545"), Color("d8c23a"), Color("d8453a")][i%4], true)
			s.box(x, 1.5+0.28*(i%3), 0.06, x+0.35, 1.53+0.28*(i%3), 0.09, Shaper.METAL, Color("c0392b"))
	s.pop()
	s.solid_box(-r+0.12, 0, mid-4, -r+0.75, 0.85, mid+4, Shaper.GLOSS, Color("cdd2d4"))
	for row in 3 if r < 5 else 4:
		for side in [-1, 1]:
			var x := -r+2.6+row*2.1
			var z: float = mid+side*2.7
			_table(s, x-0.6, z-1.7, x+0.6, z+1.7, 0.8, OAK, FRAME, Shaper.WOOD)
			s.box(x-0.3, 0.8, z-0.2, x-0.1, 0.96, z+0.15, Shaper.METAL, Color("2c5f9e"))
			s.box(x+0.05, 0.8, z-1.2, x+0.4, 0.95, z-0.7, Shaper.PLAIN, Color("e2a72e"))
			for a in [-1.1, 0, 1.1]:
				_stool(s, x+0.9, z+a, 0.46, OAK)
	_back(s, r, mid)
	_poster(s, -2.5, 0.9, 2.5, 2.6, Color("7a8288"))
	for i in 12:
		s.box(-2.2+i*0.38, 1.3+0.5*(i%2), 0.03, -2.14+i*0.38, 1.75+0.5*(i%2), 0.07, Shaper.METAL, TRIM if i%3 else Color("c0392b"))
	s.pop()

func _driving(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	for bank in 2:
		for i in 4:  # 靠走廊留空，不挡门
			s.at(-r+1.9+bank*(3.8 if r < 5 else 4.6), 0, -deep+1.9+i*2.1)
			# 灰色驾驶舱外壳，三面包住屏幕。
			s.solid_box(-0.8, 0, -0.7, -0.55, 1.75, 0.7, Shaper.GLOSS, Color("b9bfc4"))
			for z in [-0.75, 0.69]:
				s.hexa([Vector3(-0.8, 0, z), Vector3(0.25, 0, z), Vector3(0.25, 0, z+0.06), Vector3(-0.8, 0, z+0.06), Vector3(-0.8, 1.75, z), Vector3(0, 1.75, z), Vector3(0, 1.75, z+0.06), Vector3(-0.8, 1.75, z+0.06)], Shaper.GLOSS, Color("c6ccd0"))
			s.box(-0.8, 1.7, -0.75, 0.02, 1.8, 0.75, Shaper.GLOSS, Color("c6ccd0"))
			s.box(-0.55, 0.6, -0.69, -0.2, 0.85, 0.69, Shaper.PLAIN, DARK)
			s.at(-0.55, 0, 0, PI/2)
			_screen(s, -0.45, 1.02, 0.45, 1.58, Color("5f9ed0"))
			_lit(s, -0.45, 1.02, 0.45, 1.25, 0.066, Color("545b5e"))
			s.pop()
			var wheel: Array = []
			for k in 17:
				wheel.append(Vector3(-0.08-0.05*sin(k*TAU/16), 0.92+0.18*sin(k*TAU/16), 0.2*cos(k*TAU/16)))
			s.path(wheel, 0.016, 5, Shaper.PLAIN, DARK)
			s.tube(Vector3(-0.2, 0.8, 0), Vector3(-0.08, 0.92, 0), 0.03, 0.03, 6, Shaper.PLAIN, DARK)
			s.solid_box(0.35, 0, -0.28, 0.95, 0.28, 0.28, Shaper.GLOSS, Color("cfd3d5"))
			s.box(0.38, 0.28, -0.25, 0.88, 0.44, 0.25, Shaper.CLOTH, DARK)
			s.box(0.84, 0.44, -0.25, 0.98, 1.1, 0.25, Shaper.CLOTH, Color("565b61"))
			s.box(0.86, 1.14, -0.14, 0.96, 1.36, 0.14, Shaper.CLOTH, DARK)
			s.pop()
	_front(s, r, mid)
	_say(s, 0, 2.6, 0.03, "汽车模拟驾驶", 0.34, Color("35506e"))
	s.pop()
	_back(s, r, mid)
	_poster(s, -1.8, 1.1, 1.8, 2.6, Color("d8e7d4"), "交通安全标志", 0.3, Color("2f6040"))
	s.pop()

# ───────── 数字化地理教室 ─────────
func _globe(s: Shaper, x: float, y: float, z: float, size: float) -> void:
	s.ell(Vector3(x, y+size*1.25, z), Vector3.ONE*size, 12, 8, Shaper.GLOSS, Color("3f9bd0"))
	for i in 4:
		var a := s.rnd(0, TAU)
		var b := s.rnd(-0.7, 0.9)
		var n := Vector3(cos(a)*cos(b), sin(b), sin(a)*cos(b))
		s.ell(Vector3(x, y+size*1.25, z)+n*size*0.62, Vector3.ONE*size*0.42, 7, 4, Shaper.GLOSS, [GREEN, Color("d8b65a"), Color("c98548")][i%3], 0.1)
	s.tube(Vector3(x, y, z), Vector3(x, y+size*0.3, z), size*0.5, size*0.1, 12, Shaper.PLAIN, DARK, true)

func _relief(s: Shaper, x: float, words: String, seed_at: float) -> void:
	s.box(x-1.2, 0.95, 0.08, x+1.2, 3.05, 0.13, Shaper.METAL, TRIM)
	s.box(x-1.1, 1.02, 0.13, x+1.1, 2.72, 0.14, Shaper.PLAIN, Color("6db3dc"))
	_say(s, x, 2.88, 0.14, words, 0.18, DARK)
	# 只示意高低起伏的色块，不画国界。
	for i in 22:
		var px := x+1.0*sin(i*2.4+seed_at)*sqrt(i/24.0)*0.8
		var py := 1.87+0.75*cos(i*2.4+seed_at)*sqrt(i/24.0)*0.85
		s.ell(Vector3(px, py, 0.14), Vector3(0.32-i*0.006, 0.22-i*0.004, 0.025+0.045*(22-i)/22.0), 9, 5, Shaper.PLAIN, [Color("b5784f"), Color("d0a35c"), Color("dcc878"), Color("9fbf63"), Color("6ea653")][mini(i/5, 4)], 0.15)

func _geography(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	s.box(-5, 0, 0, 5, 3.36, 0.08, Shaper.GLOSS, Color("2f8fc4"))
	s.box(-5, 3.12, 0.06, 5, 3.36, 0.2, Shaper.GLOSS, Color("7fb03c"))
	_relief(s, -1.35, "世界竖版立体模型", 0.4)
	_relief(s, 1.35, "中国竖版立体地形", 2.1)
	for side in [-1, 1]:
		s.box(side*2.75-0.06, 0, 0.08, side*2.75+0.06, 3.2, 0.2, Shaper.GLOSS, Color("7fb03c"))
		for level in 4:
			var y := 0.9+level*0.58
			s.box(side*3.8-0.95, y-0.04, 0.08, side*3.8+0.95, y, 0.45, Shaper.GLOSS, Color("55b4dc"))
			for i in 3:
				_globe(s, side*3.8-0.6+i*0.6, y, 0.26, 0.17)
	s.solid_box(-5, 0, 0.08, 5, 0.8, 0.45, Shaper.GLOSS, Color("2a7fb5"))
	s.pop()
	for x in ([-1.2, 2.5] if r < 5 else [-1.8, 2.6]):
		for z in [mid-2.6, mid+2.6]:
			_hexdesk(s, x, z, TEAL, false)
			for i in 3:
				_globe(s, x+0.4*cos(i*2.1), 0.75, z+0.4*sin(i*2.1), 0.24)
	_back(s, r, mid)
	_screen(s, -1.5, 1.1, 1.5, 2.6, Color("1d3f7a"), "等高线地形图", 0.28)
	s.pop()

# ───────── 会议桌：大数据中心为白桌白书架，314 为深色桌 ─────────
func _meeting(s: Shaper, r: float, deep: float, kind: String) -> void:
	var mid := -deep/2
	var white := kind == "大数据基准教学中心"
	_front(s, r, mid)
	_screen(s, -2.1, 1.1, -0.06, 2.3, Color("dfe8ef") if white else Color("2c62b8"), "基准教学\n数据看板" if white else "星河\n高级中学", 0.2, Color("245a9c") if white else WHITE)
	_screen(s, 0.06, 1.1, 2.1, 2.3, Color("7fb0c4") if white else Color("2c62b8"))
	s.pop()
	var top := WHITE if white else ROSEWOOD
	_table(s, -r+2.4, mid-0.8, r-1.6, mid+0.8, 0.75, top, top, Shaper.GLOSS)
	for i in floori((2*r-4.6)/0.85):
		for side in [-1, 1]:
			_chair(s, -r+2.95+i*0.85, mid+side*1.25, PI if side > 0 else 0.0, DARK, true)
	_back(s, r, mid)
	if white:
		s.box(-3.6, 0, 0, 1.2, 2.5, 0.04, Shaper.PLAIN, WHITE)
		s.col(-3.6, 0, 0, 1.2, 2.5, 0.35)
		for i in 9:
			s.box(-3.6+i*0.6, 0, 0.04, -3.56+i*0.6, 2.5, 0.35, Shaper.PLAIN, WHITE)
			for j in 6:
				if i < 8:
					s.box(-3.6+i*0.6, j*0.48, 0.04, -3+i*0.6, j*0.48+0.03, 0.35, Shaper.PLAIN, WHITE)
					if (i*3+j)%4 == 0:
						s.box(-3.56+i*0.6, j*0.48+0.03, 0.04, -3.04+i*0.6, j*0.48+0.48, 0.06, Shaper.PLAIN, SEAT)
					elif (i+j)%3 == 0:
						for k in 5:
							s.box(-3.5+i*0.6+k*0.08, j*0.48+0.03, 0.08, -3.44+i*0.6+k*0.08, j*0.48+0.33, 0.28, Shaper.PLAIN, [CLOTH_RED, JADE, SEAT, OAK][(k+j)%4])
		for x in [-3, -1.4, 0.4]:
			for i in 16:
				s.leaf(Vector3(x+s.rnd(-0.12, 0.12), 2.5-i*0.07, 0.36), Vector3(s.rnd(-1, 1), -0.6, 0.6), 0.2, 0.1, s.vary(GREEN, 0.2), 0.05)
		_poster(s, 1.7, 1, 3.9, 2.6, Color("59ada1"), "个性化学习手册\n校例成果展板", 0.2)
	else:
		_say(s, 0, 2.2, 0.03, "敦品  砺学  养志  创新", 0.32, CLOTH_RED)
		_poster(s, -2.8, 1.15, 2.8, 1.85, Color("efe9da"), "桃 李 芬 芳", 0.4, DARK)
	s.pop()

# ───────── 茶文化馆 ─────────
func _tea(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	s.box(-4.6, 0.3, 0, 4.6, 3.2, 0.05, Shaper.PLAIN, Color("d9ccb2"))
	s.box(-2.6, 2.7, 0.05, 2.6, 3.12, 0.08, Shaper.WOOD, Color("8a5a34"))
	_say(s, 0, 2.91, 0.09, "万里茶路的古往今生", 0.28, Color("f1dfb8"))
	# 一条发光的商路，从武夷山过呼和浩特、恰克图到莫斯科。
	var route := [Vector3(3.9, 0.75, 0.07), Vector3(3.2, 1.15, 0.07), Vector3(2.5, 1.35, 0.07), Vector3(1.6, 1.75, 0.07), Vector3(0.5, 1.7, 0.07), Vector3(-0.7, 2.1, 0.07), Vector3(-2.1, 2.15, 0.07), Vector3(-4, 2.45, 0.07)]
	for i in route.size()-1:
		var from := _count(s)
		s.tube(route[i], route[i+1], 0.025, 0.025, 6, Shaper.GLOW, Color("ff8a3a"))
		_ignite(s, from)
		s.box(route[i].x-0.35, route[i].y-0.62, 0.05, route[i].x+0.35, route[i].y-0.18, 0.06, Shaper.PLAIN, s.vary(Color("77756b"), 0.25))
	for q in [[3.9, 0.9, "武夷山"], [2.5, 1.5, "汉口"], [0.5, 1.85, "枕川"], [-0.7, 2.25, "恰克图"], [-4, 2.6, "莫斯科"]]:
		_say(s, q[0], q[1], 0.07, q[2], 0.15, Color("5a3a22"))
	s.pop()
	var x0 := -r+1.9
	var x1 := r-1.5
	_table(s, x0, mid-0.75, x1, mid+0.75, 0.76, Color("3a2c24"), Color("3a2c24"), Shaper.WOOD)
	s.box(x0, 0.76, mid-0.2, x1, 0.768, mid+0.2, Shaper.CLOTH, Color("c9667a"))
	for side in [-1, 1]:
		s.solid_box(x0, 0, mid+side*1.2-0.2, x1, 0.44, mid+side*1.2+0.2, Shaper.WOOD, Color("3a2c24"))
		for i in floori((x1-x0)/1.2):
			s.at(x0+0.7+i*1.2, 0.77, mid+side*0.48)
			s.box(-0.3, 0, -0.17, 0.3, 0.07, 0.17, Shaper.WOOD, Color("d0a05a"))
			s.lathe(Vector3(-0.15, 0.07, 0), [[0.03, 0], [0.06, 0.05], [0.065, 0.09], [0.02, 0.12]], 10, Shaper.GLOSS, Color("a9cdb6"))
			for k in 3:
				s.lathe(Vector3(0.05+k*0.09, 0.07, 0.04), [[0.018, 0], [0.035, 0.04]], 8, Shaper.GLOSS, Color("cfe3d4"))
			s.tube(Vector3(0.26, 0.07, -0.1), Vector3(0.26, 0.2, -0.1), 0.035, 0.035, 8, Shaper.WOOD, Color("b07a3c"))
			s.pop()
	_back(s, r, mid)
	s.solid_box(-2.4, 0, 0, 2.4, 2.2, 0.4, Shaper.WOOD, Color("3b2419"))
	for i in 4:
		for j in 3:
			s.box(-2.3+i*1.17, 0.25+j*0.64, 0.4, -1.22+i*1.17, 0.8+j*0.64, 0.41, Shaper.PLAIN, Color("e0a24c"))
			s.lathe(Vector3(-1.76+i*1.17, 0.27+j*0.64, 0.5), [[0.06, 0], [0.13, 0.14], [0.1, 0.28], [0.05, 0.33]], 12, Shaper.GLOSS, [Color("5d7f78"), Color("7a4a30"), Color("d5d8cf")][(i+j)%3])
	s.pop()
	_shine(s, 0, 2.2, mid, 6, Color("ffb765"), 0.9)

# ───────── 生态教育展室 ─────────
func _ecology(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	var grey := Color("aab6bd")
	for x in [-r*0.35, r*0.35]:
		s.solid_box(x-0.06, 0, mid-2.2, x+0.06, 3.05, mid+2.2, Shaper.PAINT, grey)
		s.box(x-0.075, 0, mid-2.21, x+0.075, 0.1, mid+2.21, Shaper.WOOD, ROSEWOOD)
	var walls := [[-r+0.115, PI/2, mid, 4], [r-0.115, -PI/2, mid, 4]]
	for x in [-r*0.35, r*0.35]:
		walls.append_array([[x-0.065, -PI/2, mid, 2], [x+0.065, PI/2, mid, 2]])
	var names := ["金丝猴", "天鹅", "红腹锦鸡", "马鹿", "普氏原羚", "雪豹", "丹顶鹤"]
	var n := 0
	for q in walls:
		s.at(q[0], 0, q[2], q[1])
		for i in int(q[3]):
			var x: float = (i-(q[3]-1)/2.0)*2.1
			n += 1
			s.box(x-0.52, 1, 0, x+0.52, 2.3, 0.04, Shaper.WOOD, Color("5f4330"))
			s.box(x-0.47, 1.05, 0.04, x+0.47, 2.25, 0.045, Shaper.PLAIN, WHITE)
			s.box(x-0.38, 1.16, 0.045, x+0.38, 2.14, 0.05, Shaper.PLAIN, s.vary(GREEN, 0.3))
			# 照片里的动物只点出轮廓。
			var fur: Color = [Color("c9863a"), Color("eef0ee"), Color("c0392b"), Color("8a5a34"), Color("c8a77a"), Color("c9c5bb"), Color("e6e8e8")][n%7]
			var bird := n%7 in [1, 2, 6]
			s.ell(Vector3(x-0.04, 1.6, 0.05), Vector3(0.17 if bird else 0.21, 0.1, 0.012), 14, 8, Shaper.PLAIN, fur)
			s.tube(Vector3(x+0.09, 1.63, 0.05), Vector3(x+0.18, 1.86, 0.05), 0.04, 0.025, 6, Shaper.PLAIN, fur)
			s.ell(Vector3(x+0.2, 1.88, 0.05), Vector3(0.055, 0.045, 0.012), 10, 6, Shaper.PLAIN, fur)
			s.tube(Vector3(x-0.2, 1.62, 0.05), Vector3(x-0.32, 1.5, 0.05), 0.04 if bird else 0.02, 0.01, 6, Shaper.PLAIN, fur)
			for a in ([-0.02, 0.04] if bird else [-0.2, -0.13, 0.05, 0.12]):
				s.box(x+a, 1.28, 0.05, x+a+0.022, 1.58, 0.056, Shaper.PLAIN, fur.darkened(0.2))
			s.box(x+0.62, 1.25, 0, x+0.82, 1.45, 0.01, Shaper.PLAIN, WHITE)
			_say(s, x+0.72, 1.35, 0.015, names[n%7], 0.045, DARK)
			s.box(x-0.4, 2.3, 0, x-0.39, 3.3, 0.005, Shaper.METAL, TRIM)
			s.box(x+0.39, 2.3, 0, x+0.4, 3.3, 0.005, Shaper.METAL, TRIM)
		s.pop()
	for z in [mid-3, mid, mid+3]:
		s.box(-r+0.6, 3.22, z-0.02, r-0.6, 3.26, z+0.02, Shaper.PLAIN, DARK)
		for i in floori(2*r/1.5):
			var x := -r+1+i*1.5
			s.tube(Vector3(x, 3.22, z), Vector3(x+0.12, 3.02, z+0.1), 0.05, 0.06, 8, Shaper.PLAIN, DARK, true)

# ───────── 心理发展指导中心 ─────────
func _mind(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	# 折纸一样的黄绿墙角。
	for q in [[-5, Color("e2b93a"), 1.0], [-4.1, Color("2f9c6c"), 0.8], [4.1, Color("2f9c6c"), 0.8], [5, Color("e2b93a"), 1.0]]:
		s.hexa([Vector3(q[0]-0.4, 0, 0), Vector3(q[0]+0.4, 0, 0), Vector3(q[0]+0.2, 0, 0.25), Vector3(q[0]-0.2, 0, 0.25), Vector3(q[0]-0.2, 3.36*q[2], 0), Vector3(q[0]+0.5, 3.36*q[2], 0), Vector3(q[0]+0.3, 3.36, 0.16), Vector3(q[0]-0.1, 3.3, 0.16)], Shaper.PAINT, q[1])
	_say(s, 0, 2.5, 0.03, "星河高级中学", 0.36, Color("7a3d30"))
	_say(s, 0, 2.02, 0.03, "心理发展指导中心", 0.42, Color("7a3d30"))
	s.pop()
	# 三个半围合卡座，圆桌和绿植。
	for i in 3:
		var z := -deep+1.9+i*3.6
		s.solid_box(r-1.1, 0, z-1, r-0.12, 0.45, z+1, Shaper.CLOTH, Color("d0644a"))
		s.box(r-0.42, 0.45, z-1, r-0.12, 1.5, z+1, Shaper.CLOTH, Color("d0644a"))
		s.solid_box(r-1.9, 0, z+1.15, r-0.12, 1.9, z+1.25, Shaper.PAINT, Color("a9cf72"))
		s.tube(Vector3(r-1.7, 0.68, z), Vector3(r-1.7, 0.72, z), 0.4, 0.4, 24, Shaper.GLOSS, WHITE, true)
		s.tube(Vector3(r-1.7, 0, z), Vector3(r-1.7, 0.68, z), 0.22, 0.04, 12, Shaper.GLOSS, WHITE)
		s.col(r-1.95, 0, z-0.25, r-1.45, 0.72, z+0.25)
		s.tube(Vector3(r-2.1, 0, z+1.2), Vector3(r-2.1, 0.4, z+1.2), 0.16, 0.22, 12, Shaper.GLOSS, WHITE, true)
		for k in 14:
			s.blade(Vector3(r-2.1, 0.4, z+1.2), k*0.9, s.rnd(0.5, 0.9), 0.06, 1.2, 0.35, s.vary(GREEN, 0.2), 0.1)
	# 沙盘桌和放沙具的矮柜。
	s.at(-r*0.25, 0, mid)
	_table(s, -0.8, -0.6, 0.8, 0.6, 0.72, Color("3f86b8"), OAK, Shaper.WOOD)
	s.box(-0.72, 0.72, -0.52, 0.72, 0.75, 0.52, Shaper.EARTH, Color("d8bf8c"))
	for i in 10:
		s.box(-0.6+i*0.13, 0.75, sin(i*2.0)*0.35, -0.54+i*0.13, 0.82+0.04*(i%3), sin(i*2.0)*0.35+0.06, Shaper.PLAIN, CRYSTAL[i%4])
	for q in [[0, 1, PI], [0, -1, 0.0], [1.2, 0, -PI/2]]:
		_chair(s, q[0], q[1], q[2], Color("a9cf72"))
	s.pop()
	_side(s)
	s.solid_box(-1.9, 0, 0, 1.9, 1.15, 0.35, Shaper.WOOD, OAK)
	for i in 26:
		s.box(-1.8+i*0.14, 0.15+0.35*(i%3), 0.35, -1.71+i*0.14, 0.27+0.35*(i%3), 0.4, Shaper.PLAIN, CRYSTAL[i%4])
	_say(s, 0, 2.3, 0.03, "阳光心态   悦纳自我", 0.26, Color("2f9c6c"))
	s.pop()

# ───────── 校史馆：沿革、名师、校友、荣誉四个展区 ─────────
func _history(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	s.box(-5.6, 0.3, 0, 5.6, 3.1, 0.06, Shaper.PAINT, Color("b02a22"))
	s.box(-1.6, 0.3, 0.06, 1.6, 3.1, 0.09, Shaper.PAINT, WHITE)
	_say(s, 0, 2.8, 0.1, "大 事 记", 0.34, CLOTH_RED)
	_say(s, 0, 1.6, 0.1, "1954    建校\n\n2017    承担国培计划\n\n2024    七十华诞", 0.16, DARK)
	_say(s, -3.6, 2.7, 0.07, "办学沿革", 0.36, GOLD)
	_say(s, 3.6, 2.7, 0.07, "荣誉成果", 0.36, GOLD)
	for side in [-1, 1]:
		for i in 6:
			var x: float = side*3.6-1.1+(i%3)*1.1
			s.box(x-0.45, 0.65+(i/3)*0.9, 0.06, x+0.45, 1.35+(i/3)*0.9, 0.09, Shaper.PLAIN, s.vary(Color("cfc3ac") if side < 0 else Color("d8b45a"), 0.12))
	s.pop()
	_back(s, r, mid)
	s.box(-5.6, 0.3, 0, 5.6, 3.1, 0.05, Shaper.PAINT, Color("f0efeb"))
	_say(s, -2.8, 2.75, 0.06, "名师风采", 0.36, CLOTH_RED)
	_say(s, 2.8, 2.75, 0.06, "校友成就", 0.36, CLOTH_RED)
	for i in 10:
		var x := -4.6+(i%5)*0.9+(0.0 if i < 5 else 5.6)
		for row in 2:
			s.box(x-0.3, 0.75+row*0.95, 0.05, x+0.3, 1.5+row*0.95, 0.08, Shaper.PLAIN, WHITE)
			s.box(x-0.26, 0.9+row*0.95, 0.08, x+0.26, 1.46+row*0.95, 0.085, Shaper.PLAIN, s.vary(Color("8fa0ac"), 0.2))
			s.ell(Vector3(x, 1.23+row*0.95, 0.085), Vector3(0.09, 0.11, 0.01), 10, 6, Shaper.PLAIN, Color("d9b79a"))
			s.ell(Vector3(x, 1.0+row*0.95, 0.085), Vector3(0.18, 0.12, 0.01), 10, 6, Shaper.PLAIN, Color("3b4454"))
	s.pop()
	# 校园沙盘，和外面的楼一样的位置关系。
	s.solid_box(-2.7, 0, mid-2.1, 2.7, 0.62, mid+2.1, Shaper.PAINT, WHITE)
	s.box(-2.6, 0.62, mid-2, 2.6, 0.64, mid+2, Shaper.PLAIN, Color("6e9a55"))
	s.push(Transform3D(Basis.from_scale(Vector3.ONE*0.0158), Vector3(-2.55, 0.64, mid-2.1)))
	for q in [[171, 77, 265, 93, 18, RED_BRICK], [172, 164, 268, 180, 18, RED_BRICK], [164, 57, 180, 128, 18, RED_BRICK], [260, 57, 276, 128, 18, RED_BRICK], [294, 57, 310, 128, 18, RED_BRICK],
			[130, 15, 194, 29, 14, RED_BRICK], [256, 15, 306, 29, 14, RED_BRICK], [180, 248, 260, 266, 14, RED_BRICK], [119, 101, 152, 178, 16, TRIM], [207, 123, 233, 140, 15, Color("405c72")], [244, 24, 250, 30, 28, RED_BRICK]]:
		s.box(q[0], 0, q[1], q[2], q[4], q[3], Shaper.PLAIN, q[5], {py = [Shaper.PLAIN, TRIM]})
	s.box(8, 0, 56, 100, 1, 224, Shaper.PLAIN, Color("b0523f"))
	s.box(20, 1, 88, 88, 2, 192, Shaper.PLAIN, GREEN)
	s.pop()
	for z in [mid-2.1, mid+2.1]:
		for x in [-2.7, 2.7]:
			s.tube(Vector3(x, 0.62, z), Vector3(x, 0.95, z), 0.02, 0.02, 6, Shaper.CHROME, TRIM)
		s.tube(Vector3(-2.7, 0.95, z), Vector3(2.7, 0.95, z), 0.02, 0.02, 6, Shaper.CHROME, TRIM)
	_side(s)
	_say(s, 0, 2.75, 0.03, "七秩芳华    再铸辉煌", 0.32, CLOTH_RED)
	s.pop()

const RED_BRICK := Color("af5540")

# ───────── 铸牢中华民族共同体意识实践教育基地：铜浮雕和蒙古包 ─────────
func _unity(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	var bronze := Color("8a5a3a")
	_front(s, r, mid)
	s.box(-5.6, 0, 0, 5.6, 3.2, 0.04, Shaper.PAINT, Color("e8ebe6"))
	s.box(-2.2, 0.5, 0.04, 2.2, 3.1, 0.1, Shaper.METAL, bronze)
	_say(s, 0, 2.7, 0.14, "中华民族共同体意识\n实践教育基地", 0.23, Color("e3b98a"))
	for i in 60:
		s.ell(Vector3(s.rnd(-1.9, 1.9), s.rnd(0.65, 2.3), 0.1), Vector3(s.rnd(0.1, 0.35), s.rnd(0.05, 0.16), 0.05), 8, 5, Shaper.METAL, s.vary(bronze, 0.2))
	for i in 9:
		s.bush(-2+i*0.5, 0.35, 0.2, 0.4, 16, GREEN)
	for side in [-1, 1]:
		s.box(side*3.9-1.2, 0.6, 0.04, side*3.9+1.2, 2.9, 0.07, Shaper.PAINT, Color("2f7a58"))
		_say(s, side*3.9, 2.65, 0.08, ["北疆之春  开新校", "深情牵挂  心系北疆"][0 if side < 0 else 1], 0.2, GOLD)
		for i in 4:
			s.box(side*3.9-1+(i%2)*1.05, 0.8+(i/2)*0.85, 0.07, side*3.9-0.05+(i%2)*1.05, 1.5+(i/2)*0.85, 0.09, Shaper.PLAIN, s.vary(Color("b9c8d0"), 0.2))
	s.pop()
	# 蓝白毡包，门朝屋里。
	var o := Vector3(r-2.7, 0, -deep+2.9)
	s.tube(o, o+Vector3.UP*1.65, 2.1, 2.1, 28, Shaper.CLOTH, Color("cfe0e6"))
	s.tube(o+Vector3.UP*1.65, o+Vector3.UP*2.75, 2.2, 0.45, 28, Shaper.CLOTH, Color("7fb9cf"))
	s.tube(o+Vector3.UP*2.75, o+Vector3.UP*2.85, 0.45, 0.45, 20, Shaper.WOOD, CLOTH_RED, true)
	for y in [0.25, 0.95, 1.6]:
		s.tube(o+Vector3.UP*y, o+Vector3.UP*(y+0.06), 2.115, 2.115, 28, Shaper.CLOTH, Color("b5722f"))
	s.col(o.x-1.75, 0, o.z-1.75, o.x+1.75, 2.6, o.z+1.75)
	s.at(o.x-1.5, 0, o.z+1.5, -PI/4)
	s.box(-0.5, 0, -0.1, 0.5, 1.6, 0.05, Shaper.WOOD, CLOTH_RED)
	s.box(-0.4, 0.1, 0.05, 0.4, 1.5, 0.07, Shaper.WOOD, Color("d88a2f"))
	s.pop()
	# 斜面触摸台
	s.solid_box(-1.6, 0, mid-0.5, -0.6, 0.85, mid+0.5, Shaper.GLOSS, WHITE)
	s.hexa([Vector3(-1.75, 0.85, mid-0.7), Vector3(-0.45, 0.85, mid-0.7), Vector3(-0.45, 0.85, mid+0.7), Vector3(-1.75, 0.85, mid+0.7), Vector3(-1.75, 0.9, mid-0.7), Vector3(-0.45, 1.15, mid-0.7), Vector3(-0.45, 1.15, mid+0.7), Vector3(-1.75, 0.9, mid+0.7)], Shaper.GLOSS, WHITE)
	_side(s)
	_screen(s, -1.8, 1, 1.8, 2.8, Color("1c5f46"), "各民族要像石榴籽一样\n紧紧抱在一起", 0.26, GOLD)
	s.pop()

# ───────── 图书阅览室 ─────────
func _library(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	for row in 4:
		var z := -deep+1.5+row*1.75
		s.solid_box(-r+0.9, 0, z-0.25, 0.2, 2.1, z+0.25, Shaper.WOOD, MAPLE)
		for side in [-1, 1]:
			for level in 5:
				var y := 0.12+level*0.4
				var x := -r+0.98
				while x < 0.05:
					var t := s.rnd(0.03, 0.07)
					s.box(x, y, z+side*0.25-0.01, x+t-0.006, y+s.rnd(0.22, 0.32), z+side*0.25+0.015, Shaper.PLAIN, s.vary([Color("3f5f86"), Color("a8423a"), Color("d8cfb8"), Color("4d7a5c"), Color("c79a4a")][int(s.rf()*5)], 0.15))
					x += t*1.6
	for i in 3:
		var z := -deep+2.1+i*2.7
		_table(s, 1.5, z-0.6, r-0.9, z+0.6, 0.75, MAPLE, FRAME, Shaper.WOOD)
		for k in 3:
			for side in [-1, 1]:
				_chair(s, 2+k*0.75, z+side*0.95, PI if side > 0 else 0.0, MAPLE)
	_back(s, r, mid)
	_say(s, 0, 2.65, 0.03, "沐浴书香    向美而行", 0.36, Color("7a4a2c"))
	_poster(s, -2.4, 1.1, 2.4, 2.2, Color("e9dfc6"), "书籍是人类进步的阶梯", 0.3, Color("5a3a22"))
	s.pop()
	s.solid_box(-r+2.4, 0, -2.2, 0, 1.05, -1.6, Shaper.WOOD, MAPLE)

# ───────── 美术书法、音乐 ─────────
func _art(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	for wall in 2:
		if wall == 0: _front(s, r, mid)
		else: _back(s, r, mid)
		var words := ["宁静致远", "厚德载物", "天道酬勤", "根深叶茂", "桃李芬芳", "敦品砺学"]
		for i in 6:
			var x := -4.4+i*1.76
			s.box(x-0.42, 0.95, 0, x+0.42, 3.05, 0.02, Shaper.CLOTH, Color("efe8d6") if (i+wall)%3 else Color("c4281f"))
			_say(s, x, 2, 0.03, "\n".join(words[(i+wall*2)%6].split("")), 0.36, DARK if (i+wall)%3 else GOLD)
		s.pop()
	for row in 2 if r < 5 else 3:
		for side in [-1, 1]:
			var x := -r+2.4+row*3.1
			var z: float = mid+side*2.5
			_table(s, x-0.75, z-1.6, x+0.75, z+1.6, 0.76, Color("a3aab2"), TRIM, Shaper.CLOTH)
			for a in [-0.95, 0.15, 1.05]:
				s.box(x-0.3, 0.76, z+a-0.22, x+0.3, 0.766, z+a+0.22, Shaper.PLAIN, Color("c4281f") if a < 0.5 else WHITE)
				_chair(s, x-1.05, z+a, PI/2, Color("e3b43c"))
				_chair(s, x+1.05, z+a, -PI/2, Color("e3b43c"))
			s.lathe(Vector3(x+0.5, 0.76, z-0.4), [[0.05, 0], [0.09, 0.06], [0.06, 0.09]], 12, Shaper.GLOSS, Color("35507e"))
			s.tube(Vector3(x+0.45, 0.78, z+0.4), Vector3(x+0.62, 0.79, z+0.65), 0.012, 0.012, 6, Shaper.WOOD, OAK)

func _music(s: Shaper, r: float, deep: float, _kind: String) -> void:
	var mid := -deep/2
	_front(s, r, mid)
	_blackboard(s, BOARD, 2.6)
	for k in 2:
		for i in 5:
			s.box(-2.3, 1.3+k*0.6+i*0.06, 0.06, 2.3, 1.306+k*0.6+i*0.06, 0.065, Shaper.PLAIN, WHITE)
		_say(s, -1.8+k*0.2, 1.43+k*0.6, 0.07, "♪  ♫    ♩  ♪  ♬", 0.28, WHITE)
	s.pop()
	# 立式钢琴和琴凳、古筝、马头琴。
	s.solid_box(-r+1, 0, mid+2.4, -r+1.6, 1.25, mid+3.95, Shaper.GLOSS, Color("17181b"))
	s.box(-r+1.6, 0.68, mid+2.45, -r+1.95, 0.76, mid+3.9, Shaper.GLOSS, Color("17181b"))
	s.box(-r+1.66, 0.76, mid+2.5, -r+1.92, 0.775, mid+3.85, Shaper.GLOSS, WHITE)
	for i in 25:
		if i%7 not in [2, 6]:
			s.box(-r+1.66, 0.775, mid+2.53+i*0.053, -r+1.82, 0.787, mid+2.555+i*0.053, Shaper.PLAIN, DARK)
	_stool(s, -r+2.4, mid+3.15, 0.5, DARK)
	s.at(-r+2, 0, mid-2.9)
	for z in [-0.6, 0.6]:
		s.box(-0.18, 0, z-0.03, 0.18, 0.62, z+0.03, Shaper.WOOD, ROSEWOOD)
	s.hexa([Vector3(-0.16, 0.62, -0.85), Vector3(0.16, 0.62, -0.85), Vector3(0.13, 0.62, 0.85), Vector3(-0.13, 0.62, 0.85), Vector3(-0.13, 0.72, -0.85), Vector3(0.13, 0.72, -0.85), Vector3(0.1, 0.72, 0.85), Vector3(-0.1, 0.72, 0.85)], Shaper.WOOD, MAPLE)
	for i in 12:
		s.box(-0.1+i*0.018, 0.735, -0.8, -0.098+i*0.018, 0.737, 0.8, Shaper.CHROME, TRIM)
	s.col(-0.2, 0, -0.85, 0.2, 0.75, 0.85)
	s.pop()
	for row in floori((2*r-4.2)/1.05):
		for col in 8:
			_chair(s, -r+3.6+row*1.05, mid-3.7+col*1.05, -PI/2, SEAT)
	s.col(-r+3.3, 0, mid-4, r-0.9, 0.86, mid+4)
	_back(s, r, mid)
	for i in 4:
		var x := -3+i*2
		s.hexa([Vector3(x-0.16, 1.1, 0.02), Vector3(x+0.16, 1.1, 0.02), Vector3(x+0.16, 1.1, 0.12), Vector3(x-0.16, 1.1, 0.12), Vector3(x-0.1, 1.45, 0.02), Vector3(x+0.1, 1.45, 0.02), Vector3(x+0.1, 1.45, 0.12), Vector3(x-0.1, 1.45, 0.12)], Shaper.WOOD, MAPLE if i%2 else JADE)
		s.box(x-0.02, 1.45, 0.04, x+0.02, 2.25, 0.09, Shaper.WOOD, ROSEWOOD)
		s.ell(Vector3(x, 2.32, 0.08), Vector3(0.05, 0.1, 0.07), 8, 6, Shaper.WOOD, ROSEWOOD)
	_say(s, 0, 2.75, 0.03, "马 头 琴", 0.22, Color("5a3a22"))
	s.pop()
