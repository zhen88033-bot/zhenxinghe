extends "res://脚本/片区校舍.gd"
## 各片高中的一所：校门、前院、钟楼、五层教学楼、四层图书实验楼、食堂、两片篮球场、300 米跑道。三座楼都走得进去。
## 原点在校门正中，+Z 朝街，校园占 x -70..70、z -180..0。搭法（后台画、分帧提交）见 片区校舍.gd。
## 食堂能打饭端着找座，高一（4）班能坐下听课，都在 片区高中动静.gd。
const Lively := preload("res://脚本/片区高中动静.gd")
const HALF := 70.0
const LONG := 180.0
const TONES := [["8f4f40","ddd4c4","9fb0bd"],["a98a63","ece5d6","a5b39a"],["6f8790","e6e8e2","c4b58f"],["9a6650","ebe2d2","8ea3a8"]]
## 食堂：门朝东，屋里的坐标 x -18..18 沿墙、z -24..0 往里走
const HALL := Vector3(-44, 0.06, -85)
const TABLES := [-14.4, -4.4, 0.0, 4.4, 14.4]
const ROWS := [-3.4, -6.8, -10.2, -13.6]
const DISHES := ["家常炒菜","牛肉面","盖浇饭","手抓饼","砂锅粉"]
const TOWER := Vector3(-52.5, 0.06, -51)
const STEEL := Color("b9c0c4")

func _init() -> void:
	wide = HALF
	deep = LONG
	blocks = [[0.0,-44.0,94.0,14.0,5,"教学楼",0.0,true],[54.0,-88.0,40.0,14.0,4,"图书实验楼",-PI/2,false]]

static func hall() -> Transform3D: return Transform3D(Basis(Vector3.UP, PI/2), HALL)

func _parts() -> Array: return [["操场", _draw_field, 61],["食堂", _draw_hall, 97]]

func _paint() -> void:
	var c: Array = TONES[look%TONES.size()]
	facade_color = Color(c[0])
	trim = Color(c[1])
	curtain = Color(c[2])
	skin = Shaper.BRICK
	flag_top = 14.0
	moving.pupil = "高中生"

func _draw_yard(s: Shaper) -> void:
	_ground(s)
	_front(s)
	_gate(s)
	_label(self, Vector3(53.95, 4.35, -88), "图书实验楼", 0.72, -PI/2)
	_touch(func(label: Label3D): label.visibility_range_end = 90)
	_roof(s, 0, 18.47, -51, 94, 14)
	_roof(s, 61, 14.87, -88, 40, 14, PI/2)
	_crown(s)
	_tower(s)
	_garden(s)

# ───────── 校门、前院 ─────────
## 两座砖门楼夹一道平直的石梁，梁上刻校名
func _gate(s: Shaper) -> void:
	for side: float in [-1.0, 1.0]:
		s.at(side*7.6, 0, 0)
		s.solid_box(-0.9, 0, -0.9, 0.9, 7.2, 0.9, skin, facade_color)
		s.box(-1.0, 0, -1.0, 1.0, 0.8, 1.0, Shaper.QUARTZ, PLINTH)
		for y in [3.4, 5.2]: s.box(-0.95, y, -0.95, 0.95, y+0.12, 0.95, Shaper.PLASTER, trim)
		s.box(-1.05, 7.2, -1.05, 1.05, 7.42, 1.05, Shaper.PLASTER, trim)
		Detail.lit(s, -0.2, 2.3, 0.9, 0.2, 3.0, 1.02, Color("ffe0b0"), -2.2)
		s.pop()
	s.box(-6.7, 5.35, -0.6, 6.7, 6.95, 0.6, Shaper.PLASTER, trim)
	s.col(-6.7, 5.35, -0.6, 6.7, 6.95, 0.6)
	s.box(-6.7, 5.24, -0.66, 6.7, 5.35, 0.66, Shaper.SATIN_STEEL, FRAME)
	_sign(Vector3(0, 6.2, 0.63), title, 1.05, Color("7a4a22"))
	s.box(-3.2, 4.8, 0.3, 3.2, 5.2, 0.36, Shaper.PLAIN, Color("15181b"))
	_label(self, Vector3(0, 5.0, 0.375), "", 0.26)
	_touch(func(label: Label3D):
		moving.led = label
		label.modulate = Color("ff6a3c")
		label.visibility_range_end = 70)
	_booth(s)

func _front(s: Shaper) -> void:
	s.box(-4.5, 0.06, -41.5, 4.5, 0.068, 0, Shaper.QUARTZ, Color("9f978a"))
	for x in [-4.85, 4.5]: s.box(x, 0.06, -41.5, x+0.35, 0.069, 0, Shaper.QUARTZ, Color("86503f"))
	for side in [-1, 1]:
		_green(s, Rect2(-41 if side < 0 else 10, -36, 31, 22), 0.06, 6, true, look*2+side+1)
		for z in [-17.5, -23.5, -31]: _bench(s, Vector3(side*8.2, 0.068, z), -side*PI/2)
		_bin(s, Vector3(side*8.2, 0.068, -20.5), -side*PI/2)
		for z in [-12, -37]: _yardlamp(s, Vector3(side*8, 0.06, z))
		_yardlamp(s, Vector3(side*44, 0.06, -26))
		_hedge(s, minf(side*4.8, side*45), -42.8, maxf(side*4.8, side*45), -41.9, 0.06, 0.55)
		_noticeboard(s, Vector3(side*24, 0.06, -9.5), 0, ["高考光荣榜","选课走班","心理驿站"] if side < 0 else ["学科竞赛","社团之夜","大学风采"])
	_flagstand(s, Vector3(0, 0.06, -28))
	_bikeshed(s, Vector3(-58, 0.06, -26), PI/2, 9)
	for i in 5: _pit(s, Vector3(54, 0.06, -8-i*8), 0.62)
	_countdown(s)

## 进门右手边的高考倒计时牌，天数由 片区高中动静.gd 每天改
func _countdown(s: Shaper) -> void:
	s.at(13.5, 0.06, -6.5)
	for x in [-1.5, 1.5]: s.solid_box(x-0.07, 0, -0.07, x+0.07, 1.0, 0.07, Shaper.SATIN_STEEL, STEEL)
	s.solid_box(-1.8, 1.0, -0.1, 1.8, 2.7, 0.1, Shaper.PAINT, Color("8c2a22"))
	s.box(-1.68, 1.1, 0.1, 1.68, 2.6, 0.112, Shaper.PLAIN, Color("17191c"))
	s.pop()
	_label(self, Vector3(13.5, 1.91, -6.375), "", 0.36)
	_touch(func(label: Label3D):
		moving.countdown = label
		label.modulate = Color("ff5a34")
		label.visibility_range_end = 60)

# ───────── 教学楼、钟楼 ─────────
func _crown(s: Shaper) -> void:
	for x in [-5.0, 4.3]: s.box(x, 3.0, -44, x+0.7, 20.2, -43.2, Shaper.PLASTER, trim)
	s.box(-5.0, 19.3, -44, 5.0, 20.2, -43.2, Shaper.PLASTER, trim)
	for side in [-1, 1]:
		for i in 6:
			var x: float = side*(9.5+i*7.5)
			s.box(x-0.22, 0.7, -44, x+0.22, 18.4, -43.7, Shaper.PLASTER, trim)
	var words: String = ["博学慎思明辨笃行","格物致知求实创新","志存高远自强不息","立德树人追求卓越"][look%4]
	for j in 8: _sign(Vector3((j-3.5)*4.6+signf(j-3.5)*4.6, 14.5, -43.55), words[j], 1.05, GOLD)

## 教学楼西头的钟楼，四面有表，走的是世界里的时间
func _tower(s: Shaper) -> void:
	s.at(TOWER.x, TOWER.y, TOWER.z)
	s.solid_box(-3, 0, -3, 3, 24, 3, skin, facade_color)
	s.box(-3.25, 0, -3.25, 3.25, 0.9, 3.25, Shaper.QUARTZ, PLINTH)
	s.box(-3.3, 24, -3.3, 3.3, 24.5, 3.3, Shaper.PLASTER, trim)
	for i in 4:
		s.at(0, 0, 0, i*PI/2)
		for x in [-2.6, 2.1]: s.box(x, 0.9, 3, x+0.5, 18.2, 3.16, Shaper.PLASTER, trim)
		for k in 5:
			s.box(-1.0, 1.8+k*3.2, 3, 1.0, 4.2+k*3.2, 3.02, Shaper.GLOSS, Color("33434d"))
			for y in [1.8, 4.1]: s.box(-1.1, y+k*3.2, 3, 1.1, y+0.1+k*3.2, 3.1, Shaper.PLASTER, trim)
		s.box(-3.1, 18.2, 3, 3.1, 18.5, 3.2, Shaper.PLASTER, trim)
		s.tube(Vector3(0, 21.2, 3), Vector3(0, 21.2, 3.1), 2.2, 2.2, 40, Shaper.SATIN_STEEL, GOLD, true)
		s.tube(Vector3(0, 21.2, 3.1), Vector3(0, 21.2, 3.12), 2.02, 2.02, 40, Shaper.PAINT, Color("e6e2d6"), true)
		for j in 12:
			var v := Vector3(sin(j*PI/6), cos(j*PI/6), 0)
			s.tube(Vector3(0, 21.2, 3.14)+v*1.55, Vector3(0, 21.2, 3.14)+v*1.88, 0.07, 0.07, 6, Shaper.PLAIN, FRAME)
		s.quad(Vector3(-3.3, 24.5, 3.3), Vector3(3.3, 24.5, 3.3), Vector3(0.1, 28.2, 0.1), Vector3(-0.1, 28.2, 0.1), Vector3(0, 0.65, 0.76), Shaper.CORRUGATED, Color("5d7f76"))
		s.pop()
	s.tube(Vector3(0, 28.1, 0), Vector3(0, 29.6, 0), 0.06, 0.03, 8, Shaper.SATIN_STEEL, GOLD)
	s.pop()
	moving.tower = TOWER+Vector3.UP*21.2

# ───────── 楼后头：花圃、球场 ─────────
func _garden(s: Shaper) -> void:
	_green(s, Rect2(-36, -84, 30, 17), 0.06, 6, true, look+3)
	_green(s, Rect2(4, -84, 6, 17), 0.06, 2, true, look+6)
	for x in [-30, -20, -10]: _bench(s, Vector3(x, 0.06, -65.4), 0)
	for x in [-38.5, -1, 10.6]: _yardlamp(s, Vector3(x, 0.06, -63))
	_yardlamp(s, Vector3(-38.5, 0.06, -98))
	_bin(s, Vector3(-25, 0.06, -65.4))
	s.box(-34, 0.06, -98.5, -8, 0.075, -89.5, Shaper.TRACK, Color("56805c"))
	for x in [-30, -24, -18, -12]: _pingpong(s, Vector3(x, 0.075, -94))
	for i in 5: _pit(s, Vector3(-36+i*6, 0.06, -103), 0.5)
	# 两片挨着的球场，夜里有高杆灯
	_ballcourt(s, Vector3(38, 0.06, -88), PI/2)
	_ballcourt(s, Vector3(20.6, 0.06, -88), PI/2, Color("7a5a48"))
	for z in [-71, -105]: _mast(s, Vector3(49.6, 0.06, z), Vector3(30, 0, -88), 12)

func _draw_field(s: Shaper) -> void:
	_track(s, 33.4, 26.4, 4, Vector3(0, 0.06, -146), PI/2)
	for x in [-67, 67]: for z in [-178.2, -113.5]: _mast(s, Vector3(x, 0.06, z), Vector3(signf(x)*20, 0, -146), 15)
	_rostrum(s, Vector3(0, 0.06, -112.4), 0, "拼搏向上　青春无悔")
	_bars(s, Vector3(-54, 0.06, -108))

# ───────── 食堂 ─────────
## 一间屋子：朝东两扇敞着的门，里头四排饭桌，西头五个窗口，门边是餐盘回收台
func _draw_hall(s: Shaper) -> void:
	var t := hall()
	var inside := {nz = [Shaper.PAINT, LINING]}
	s.push(t)
	s.solid_box(-18, -0.1, -24, 18, 0.04, 0, Shaper.FLOOR_TILE, Color("b8a68a"))
	var doors := [[-10.4, -7.6, 0, 2.7], [7.6, 10.4, 0, 2.7]]
	var panes := [[-16.6, -12.0, 0.9, 3.9], [-6.2, -0.6, 0.9, 3.9], [0.6, 6.2, 0.9, 3.9], [12.0, 16.6, 0.9, 3.9]]
	var holes := doors+panes
	holes.sort_custom(func(a, b): return a[0] < b[0])   # 洞要从左到右给，不然门会被墙堵上
	s.wall_x(-18, 18, -0.12, 0.24, 0, 5.2, holes, skin, facade_color, inside)
	for q in panes: _pane(s, q, 4)
	for q in doors:
		for x in [q[0], q[1]-0.08]: s.box(x, 0, -0.26, x+0.08, 2.7, 0.04, Shaper.SATIN_STEEL, STEEL)
		s.box(q[0]-0.5, 2.8, 0, q[1]+0.5, 2.98, 1.9, Shaper.PAINT, trim)
	for side: float in [-1.0, 1.0]:
		s.at(side*18, 0, -12, side*PI/2)
		var high := [[-9.5, -5.5, 1.6, 3.9], [-2.0, 2.0, 1.6, 3.9], [5.5, 9.5, 1.6, 3.9]]
		s.wall_x(-11.76, 11.76, -0.12, 0.24, 0, 5.2, high, skin, facade_color, inside)
		for q in high: _pane(s, q, 3)
		s.pop()
	s.at(0, 0, -24, PI)
	s.solid_box(-18, 0, -0.24, 18, 5.2, 0, skin, facade_color, inside)
	s.pop()
	s.solid_box(-18.4, 5.2, -24.4, 18.4, 5.6, 0.4, Shaper.PLASTER, trim, {ny = [Shaper.PAINT, WHITE]})
	for x in [-12, -4, 4, 12]:
		for z in [-4.8, -11.4]: _lamp(s, x, 5.1, z)
		_lamp(s, x, 5.1, -21.4)
	for x in TABLES: for z in ROWS: _dining(s, x, z)
	# 墙裙和地上的两条过道
	for q in [[-17.76, -18.6, -17.72, -0.24], [17.72, -18.6, 17.76, -0.24], [-17.72, -0.28, -10.5, -0.24], [-7.5, -0.28, 7.5, -0.24], [10.5, -0.28, 17.72, -0.24]]:
		s.box(q[0], 0.04, q[1], q[2], 0.88, q[3], Shaper.WALL_TILE, Color("a9825a"))
	for x in [-9.0, 9.0]: s.box(x-1.3, 0.04, -17.4, x+1.3, 0.046, -0.3, Shaper.FLOOR_TILE, Color("8f6f55"))
	_counter(s)
	_rack(s)
	s.pop()
	_roof(s, HALL.x-12, 5.67, HALL.z, 36, 24, PI/2)
	_sign(t*Vector3(0, 4.55, 0.06), "学 生 食 堂", 0.85, GOLD)
	_touch(func(board: Label3D): board.rotation.y = PI/2)
	_label(self, t*Vector3(0, 3.56, -18.62), "一粥一饭　当思来之不易", 0.46, PI/2)
	_touch(func(label: Label3D): label.modulate = Color("7a4a22"))
	for i in 5:
		_label(self, t*Vector3(-14.2+i*7.1, 2.78, -18.62), DISHES[i], 0.4, PI/2)
	_label(self, t*Vector3(17.7, 1.75, -4.2), "餐盘回收", 0.22, 0)
	moving.hall = t

func _pane(s: Shaper, q: Array, count: int) -> void:
	s.window_s(q[0], q[1], q[2], q[3], -0.12, Color("8d979b"), count)
	s.col(q[0], q[2], -0.16, q[1], q[3], -0.08)

func _dining(s: Shaper, x: float, z: float) -> void:
	s.at(x, 0.04, z)
	s.box(-1.2, 0.72, -0.36, 1.2, 0.76, 0.36, Shaper.GLOSS, Color("d5d3c9"))
	s.box(-1.22, 0.7, -0.38, 1.22, 0.72, 0.38, Shaper.SATIN_STEEL, STEEL)
	s.col(-1.2, 0, -0.36, 1.2, 0.76, 0.36)
	for a in [-0.8, 0.8]: s.tube(Vector3(a, 0, 0), Vector3(a, 0.7, 0), 0.04, 0.04, 8, Shaper.SATIN_STEEL, STEEL)
	for a in [-0.6, 0.6]:
		for side in [-1, 1]:
			s.tube(Vector3(a, 0, side*0.72), Vector3(a, 0.4, side*0.72), 0.03, 0.03, 8, Shaper.SATIN_STEEL, STEEL)
			s.tube(Vector3(a, 0.4, side*0.72), Vector3(a, 0.43, side*0.72), 0.18, 0.18, 16, Shaper.PAINT, Color("b5653f"), true)
	s.pop()

func _counter(s: Shaper) -> void:
	s.at(0, 0.04, 0)
	s.box(-17.76, 0, -19.4, 17.76, 0.92, -18.7, Shaper.WALL_TILE, WHITE)
	s.box(-17.76, 0.92, -19.45, 17.76, 0.97, -18.6, Shaper.QUARTZ, Color("c9a878"))
	s.col(-17.76, 0, -19.4, 17.76, 5.1, -18.7)
	s.box(-17.76, 2.4, -18.85, 17.76, 3.1, -18.7, Shaper.PAINT, Color("41647d"))
	s.box(-17.76, 3.1, -18.85, 17.76, 4.0, -18.7, Shaper.PAINT, Color("e0cfae"))
	for i in 5:
		var x := -14.2+i*7.1
		s.box(x-2.2, 2.48, -18.7, x+2.2, 3.02, -18.67, Shaper.GLOSS, [Color("4f8f88"), Color("b88f3c"), Color("a8623a")][i%3])
		s.glass(Vector3(x-3.4, 1.35, -18.75), Vector3(x+3.4, 1.35, -18.75), Vector3(x+3.4, 2.4, -18.75), Vector3(x-3.4, 2.4, -18.75), Vector3.BACK)
		for k in 5:
			var a := x-2.6+k*1.1
			s.box(a, 0.94, -19.35, a+0.9, 1.03, -18.9, Shaper.CHROME, STEEL)
			s.ell(Vector3(a+0.45, 1.02, -19.12), Vector3(0.38, 0.06, 0.18), 10, 4, Shaper.PLAIN, s.vary([Color("9c4f30"), Color("6d8a3f"), Color("c79a48"), Color("e4dfd0")][(i+k)%4], 0.12))
		s.box(x-3.0, 0, -23.7, x+3.0, 1.9, -23.0, Shaper.SATIN_STEEL, STEEL)
		for k in 4: s.box(x-2.9+k*1.46, 0.3, -23.0, x-1.6+k*1.46, 1.75, -22.98, Shaper.SATIN_STEEL, Color("a7afb2"))
	for x in [-17.7, -10.65, -3.55, 3.55, 10.65, 17.66]: s.box(x-0.04, 0.97, -18.8, x+0.04, 2.4, -18.72, Shaper.SATIN_STEEL, STEEL)
	s.pop()

## 靠墙的餐盘回收台，上头摞着用过的盘子
func _rack(s: Shaper) -> void:
	s.at(17.36, 0.04, -4.2)
	s.solid_box(-0.4, 0, -1.3, 0.4, 0.9, 1.3, Shaper.SATIN_STEEL, STEEL)
	for k in 7: s.box(-0.2, 0.9+k*0.025, -1.0, 0.16, 0.918+k*0.025, -0.52, Shaper.SATIN_STEEL, Color("a7afb2"))
	s.lathe(Vector3(0, 0.9, 0.7), [[0.0,0.0],[0.2,0.0],[0.26,0.3],[0.25,0.31]], 16, Shaper.GLOSS, Color("3f7fa8"))
	s.pop()

# ───────── 房间 ─────────
const YEARS := ["高一","高一","高二","高二","高三"]
func _plan(block: String, floor_index: int, _slot: int, _floors: int, _span: float) -> String:
	return ["阅览室","实验室","实验室","微机室"][floor_index] if block == "图书实验楼" else "教室"

func _name_room(block: Node3D, at: Vector3, building: String, floor_index: int, slot: int, kind: String) -> void:
	var words := "%d0%d  %s" % [floor_index+1, slot+1, kind]
	if building == "教学楼": words = "%s（%d）班" % [YEARS[floor_index], slot+1+(8 if floor_index in [1, 3] else 0)]
	_label(block, at+Vector3(0, 2.12, 0.15), words, 0.17)

func _room(w: float, d: float, kind: String) -> Node3D:
	var node: Node3D = super(w, d, kind)
	if kind == "教室":
		for label in node.get_children():
			if label is Label3D and label.text.begins_with("观沧海"): label.text = "劝学　〔战国〕荀子\n不积跬步，无以至千里；\n不积小流，无以成江海。"
	return node

## 走廊的灯从院里就看得见；人进了楼由 片区高中动静.gd 收起来，露出真的走廊
func _corridor_glow(x: float, z: float, w: float, floors: int, yaw := 0.0) -> void:
	super(x, z, w, floors, yaw)
	get_child(-1).visibility_range_begin = 0

func _start_motion(in_city: City) -> void:
	for x in [-9, 9]:
		for z in [-5, -13, -21]:
			_light(self, hall()*Vector3(x, 3.9, z), 11)
			get_child(-1).set_meta("hall", true)
	var m := Lively.new()
	add_child(m)
	m.setup(self, in_city, moving)
