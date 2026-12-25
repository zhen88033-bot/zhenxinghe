extends "res://脚本/校园.gd"
## 初中共用的校舍：在 校园.gd 的教学楼上换一套更细的外墙、教室和走廊，再加操场、旗台、车棚、球桌这些院里的东西。
## 星河中学（十九中.gd）、各片初中（片区校舍.gd）和星河高级中学（附中.gd）都从这里来。会动的、能玩的登记在 moving 里，交给 初中动静.gd。
const Trees := preload("res://脚本/树木.gd")
const Park := preload("res://脚本/公园造型.gd")
const Detail := preload("res://脚本/楼房细部.gd")
const Motion := preload("res://脚本/初中动静.gd")
const CHALK := Color("cfd0c7")      ## 地上的白线。纯白在太阳底下会发光晕
const RUBBER := Color("a4503d")
const TURF := [Color("3f6d45"), Color("4b7a4c")]
const PLINTH := Color("5d5753")
const CURTAIN := Color("9fb6bd")
const LINING := Color("eceae2")
const GRANITE := Color("a9a49a")
var skin := Shaper.WALL_TILE        ## 外墙贴什么
var trim := TRIM                    ## 腰线、窗套
var curtain := CURTAIN
var rubber := RUBBER                ## 跑道的颜色
var turf := TURF                    ## 草坪、球场草皮的一深一浅
var hedge := Color("2f4a28")        ## 绿篱里头的底色
var flag_top := 13.0
## 交给 初中动静.gd 的：灯、旗、座位、球、跑道、球桌……
var moving := {lamps = PackedVector3Array(), masts = [], seats = [], balls = [], hoops = [], tables = [], track = {}, flag = Vector3.INF, clock = Vector3.INF, clock_yaw = 0.0, bell = Vector3.ZERO}

# ───────── 外墙 ─────────
## 局部 +Z 朝外。背面那一侧是教室，挂窗帘；一层贴深色勒脚
func _facade(s: Shaper, w: float, door: bool) -> void:
	var tint := _face_color(s)
	var classes := s.xf.basis.z.z < 0
	var n := maxi(1, roundi((w-4)/7.4))
	var pitch := (w-4)/(2*n)
	for side in [-1, 1]:
		for i in n:
			var x: float = side*(2+(i+0.5)*pitch)
			s.window_s(x-1.2, x+1.2, 0.95, 2.96, -0.12, TRIM, 2)
			if classes: _drapes(s, x-1.2, x+1.2, 0.95, 2.96, -0.33)
			s.box(x-pitch/2, 0, -0.24, x+pitch/2, 0.95, 0, skin, tint)
			s.box(x-pitch/2, 2.96, -0.24, x+pitch/2, 3.6, 0, skin, tint)
			for edge in [x-pitch/2, x+1.2]:
				s.box(edge, 0.95, -0.24, edge+pitch/2-1.2, 2.96, 0, skin, tint)
				s.box(edge, 0.95, -0.26, edge+pitch/2-1.2, 2.96, -0.24, Shaper.PAINT, LINING)
			s.box(x-pitch/2, 0, -0.26, x+pitch/2, 0.95, -0.24, Shaper.PAINT, LINING)
			s.box(x-pitch/2, 2.96, -0.26, x+pitch/2, 3.42, -0.24, Shaper.PAINT, LINING)
			# 窗套、窗下的空调位、隔几跨一根落水管
			for e in [-1.29, 1.2]: s.box(x+e, 0.95, 0, x+e+0.09, 3.05, 0.05, Shaper.PAINT, trim)
			s.box(x-1.29, 2.96, 0, x+1.29, 3.07, 0.09, Shaper.PAINT, trim)
			if i%2 == 1: _downpipe(s, x+side*pitch/2, 3.6)
			elif classes: _aircon(s, x)
		s.col(minf(side*2, side*w/2), 0, -0.24, maxf(side*2, side*w/2), 3.6, 0)
	var base := 2.65 if door else 0.0
	s.solid_box(-2, base, -0.24, 2, 3.6, 0, skin, tint)
	s.box(-2, base, -0.26, 2, 3.42, -0.24, Shaper.PAINT, LINING)
	s.box(-w/2, 3.34, 0, w/2, 3.46, 0.07, Shaper.PAINT, trim)
	if door:
		for side in [-1, 1]: s.box(minf(side*2.1, side*w/2), 0, 0, maxf(side*2.1, side*w/2), 0.62, 0.06, Shaper.WALL_TILE, PLINTH)
	if door:
		for x in [-1.9, 1.9]: s.solid_box(x-0.1, 0, -0.25, x+0.1, 2.65, 0.05, Shaper.SATIN_STEEL, FRAME)
		s.box(-2.7, 2.65, 0, 2.7, 2.83, 1.7, Shaper.PAINT, trim)
		s.box(-2.72, 2.62, 1.62, 2.72, 2.88, 1.74, Shaper.PAINT, JADE)
		Detail.lit(s, -1.2, 2.625, 0.7, 1.2, 2.645, 0.9, Color("fff0d2"), -1.6)

func _face_color(_s: Shaper) -> Color: return facade_color

## 两片收到边上的窗帘。远看只要有褶子就够，一片六道
func _drapes(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	for k in [0, 1]:
		var a := x1-0.46 if k else x0-0.06
		for i in 6:
			var d := 0.025 if i%2 else -0.025
			s.quad(Vector3(a+i*0.087, y0-0.12, z-d), Vector3(a+i*0.087+0.087, y0-0.12, z+d), Vector3(a+i*0.087+0.087, y1+0.1, z+d), Vector3(a+i*0.087, y1+0.1, z-d), Vector3(-d*20, 0, 1), Shaper.CLOTH, curtain)
	s.box(x0-0.12, y1+0.1, z-0.012, x1+0.12, y1+0.124, z+0.012, Shaper.SATIN_STEEL, TRIM)

func _downpipe(s: Shaper, x: float, h: float) -> void:
	s.tube(Vector3(x, 0, 0.09), Vector3(x, h, 0.09), 0.05, 0.05, 8, Shaper.PAINT, Color("b9b6ac"))
	s.box(x-0.075, h*0.5, 0, x+0.075, h*0.5+0.05, 0.14, Shaper.METAL, FRAME)

func _aircon(s: Shaper, x: float) -> void:
	s.box(x-0.42, 0.2, 0.05, x+0.42, 0.78, 0.36, Shaper.PAINT, Color("d9d8d0"))
	s.tube(Vector3(x-0.1, 0.49, 0.36), Vector3(x-0.1, 0.49, 0.372), 0.23, 0.23, 14, Shaper.METAL, Color("4b5258"), true)
	for a in [-0.36, 0.32]: s.box(x+a, 0.12, 0, x+a+0.04, 0.2, 0.38, Shaper.METAL, FRAME)

## 楼顶：防水层、女儿墙压顶、排气管、太阳能。x、z 是屋顶正中，y 是檐口高
func _roof(s: Shaper, x: float, y: float, z: float, w: float, d: float, yaw := 0.0) -> void:
	s.at(x, y, z, yaw)
	s.box(-w/2-0.2, 0, -d/2-0.2, w/2+0.2, 0.012, d/2+0.2, Shaper.CONCRETE, Color("7e7d78"))
	for side in [-1, 1]:
		s.box(-w/2-0.24, 0, side*(d/2+0.1)-0.13, w/2+0.24, 0.62, side*(d/2+0.1)+0.13, Shaper.PLASTER, trim)
		s.box(side*(w/2+0.1)-0.13, 0, -d/2, side*(w/2+0.1)+0.13, 0.62, d/2, Shaper.PLASTER, trim)
	for i in floori(w/9):
		var a := -w/2+5+i*9.0
		s.tube(Vector3(a, 0, d*0.22), Vector3(a, 0.75, d*0.22), 0.09, 0.09, 8, Shaper.METAL, Color("9a9c98"))
		s.tube(Vector3(a, 0.75, d*0.22), Vector3(a, 0.86, d*0.22), 0.17, 0.04, 8, Shaper.METAL, Color("9a9c98"), true)
		if i%2: continue
		s.quad(Vector3(a+1, 0.2, 1), Vector3(a+3.4, 0.2, 1), Vector3(a+3.4, 1.3, -0.6), Vector3(a+1, 1.3, -0.6), Vector3(0, 0.82, 0.57), Shaper.GLOSS, Color("26364a"))
		s.tube(Vector3(a+0.9, 1.4, -0.65), Vector3(a+3.5, 1.4, -0.65), 0.2, 0.2, 12, Shaper.PAINT, Color("d5d8d8"), true)
	s.solid_box(-w*0.2, 0, -d*0.32, -w*0.2+3.4, 2.4, -d*0.32+3.2, Shaper.PLASTER, trim)
	s.box(-w*0.2-0.15, 2.4, -d*0.32-0.15, -w*0.2+3.55, 2.55, -d*0.32+3.35, Shaper.CONCRETE, Color("7e7d78"))
	s.pop()

# ───────── 教室里 ─────────
func _room(w: float, d: float, kind: String) -> Node3D:
	var fresh := not _rooms.has([w, d, kind])
	var node: Node3D = super._room(w, d, kind)
	if fresh:
		_dress(node, w, d, kind)
		if kind == "教室":
			for label in node.get_children():
				if label is Label3D and label.text.begins_with("静夜思"): label.text = "观沧海　〔东汉〕曹操\n东临碣石，以观沧海。\n水何澹澹，山岛竦峙。"
	return node

## 护墙、后黑板、储物柜、暖气、吊扇、喇叭；夜里远看窗里亮着的灯
func _dress(node: Node3D, w: float, d: float, kind: String) -> void:
	var mid := -(d-3.3)/2
	var trimmings := _make(["陈设", w, d, kind], "陈设", _draw_dress.bind(w, d, kind), hash(kind))
	trimmings.visibility_range_end = 34
	trimmings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(trimmings)
	for z in [mid-1.5, mid+1.5]:
		var fan := _fan()
		fan.position = Vector3(0.6, 2.96, z)
		node.add_child(fan, true)
	# 离得远了屋里的灯照不出来，窗后头换成一片片暖光；走近就撤掉，看见真的教室
	var night := _make(["夜窗", w, d], "夜窗", _draw_night.bind(w, d))
	night.visibility_range_begin = 17
	night.visibility_range_end = 700
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	night.visible = false
	node.add_child(night)

func _draw_dress(s: Shaper, w: float, d: float, kind: String) -> void:
	var r := w/2
	var deep := d-3.3
	var far := -deep+0.3
	var mid := -deep/2
	for x in [-r+0.08, r-0.1]:
		s.box(x, 0, far, x+0.02, 0.86, -0.1, Shaper.PAINT, Color("a9c4b4"))
		s.box(x, 0.86, far, x+0.03, 0.91, -0.1, Shaper.PAINT, JADE)
	# 窗下的暖气片，窗台上的绿萝
	for i in 12:
		var x := -r+1.1+i*0.11
		s.box(x, 0.16, far+0.02, x+0.08, 0.74, far+0.13, Shaper.PAINT, Color("e8e8e2"))
	s.tube(Vector3(-r+0.15, 0.2, far+0.07), Vector3(-r+1.1, 0.2, far+0.07), 0.022, 0.022, 6, Shaper.PAINT, Color("e8e8e2"))
	for x in [-r*0.35, r*0.45]:
		s.lathe(Vector3(x, 0.97, far+0.12), [[0.0,0.0],[0.07,0.0],[0.1,0.15],[0.09,0.16]], 12, Shaper.GLOSS, Color("b5653f"))
		s.at(x, 1.1, far+0.12)
		_sprig(s, 0.15, 0.24, Color("4d7a3a"), 34)
		s.pop()
	if kind == "教室" or kind == "实验室" or kind == "微机室":
		# 后墙：黑板报、荣誉角；下头一排带锁的柜子
		var b := r-0.1
		s.box(b-0.05, 1.12, mid-2.1, b, 2.42, mid+2.1, Shaper.WOOD, OAK)
		s.box(b-0.06, 1.18, mid-2.04, b-0.05, 2.36, mid+2.04, Shaper.PLAIN, Color("26493f"))
		for i in 7:
			var z := mid-1.8+i*0.6
			var y := 1.3+0.34*(i%3)
			s.box(b-0.066, y, z-0.2, b-0.06, y+0.3, z+0.2, Shaper.PLAIN, Color(["e9c46a","e8e4d4","d9805f","8fb8c9","b9cf8f"][i%5]))
			for k in 3: s.box(b-0.069, y+0.07+k*0.07, z-0.15, b-0.066, y+0.082+k*0.07, z+0.1, Shaper.PLAIN, Color("55616a"))
		for i in 8:
			var z := mid-2.0+i*0.5
			s.box(b-0.38, 0.06, z, b, 0.94, z+0.48, Shaper.PAINT, Color("c8d3d6") if i%2 else Color("9db8bd"))
			s.box(b-0.392, 0.5, z+0.38, b-0.38, 0.58, z+0.42, Shaper.CHROME, Color("c9ced0"))
			for k in 3: s.box(b-0.385, 0.78+k*0.04, z+0.12, b-0.38, 0.79+k*0.04, z+0.34, Shaper.PLAIN, FRAME)
		s.col(b-0.38, 0, mid-2, b, 0.94, mid+2)
		# 讲台一级高的木台、多媒体屏、国旗、课程表、喇叭
		var a := -r+0.08
		s.box(a, 2.62, mid-0.3, a+0.02, 2.66, mid+0.3, Shaper.WOOD, OAK)
		s.box(a, 2.5, mid+2.75, a+0.24, 2.78, mid+3.1, Shaper.WOOD, Color("7a5a3c"))
		s.box(a+0.24, 2.52, mid+2.77, a+0.25, 2.76, mid+3.08, Shaper.CLOTH, Color("3a3634"))
		for q in [[mid-3.5, Color("f2ead6"), Color("4d7f9a")], [mid+3.05, Color("f6efe0"), Color("b2543f")]]:
			s.box(a, 1.2, q[0]-0.32, a+0.02, 2.1, q[0]+0.32, Shaper.PLAIN, q[1])
			s.box(a+0.02, 1.96, q[0]-0.32, a+0.024, 2.1, q[0]+0.32, Shaper.PLAIN, q[2])
			for row in 6: s.box(a+0.02, 1.3+row*0.1, q[0]-0.26, a+0.023, 1.31+row*0.1, q[0]+0.26, Shaper.PLAIN, FRAME)
		# 墙角的拖把和水桶
		s.tube(Vector3(b-0.2, 0, -0.35), Vector3(b-0.08, 1.35, -0.28), 0.014, 0.014, 6, Shaper.WOOD, OAK)
		s.lathe(Vector3(b-0.24, 0, -0.75), [[0.0,0.0],[0.13,0.0],[0.16,0.26],[0.15,0.27]], 14, Shaper.GLOSS, Color("3f7fa8"))
	# 课桌上的书本笔盒
	if kind == "教室" and not primary_desks:
		for row in floori((w-4.5)/1.3)+1:
			for col in 3:
				for side in [-1, 1]:
					var x := -r+2.55+row*1.3
					var z: float = mid+(col-1)*2.65+side*0.34
					for k in 1+int(s.rf()*3): s.box(x-0.22, 0.78+k*0.022, z+side*0.12-0.09, x+0.02, 0.8+k*0.022, z+side*0.12+0.09, Shaper.PLAIN, Color(["c5533f","3f74a3","e0b04a","5b8f5f","ece6d4"][int(s.rf()*5)]))
					s.box(x+0.08, 0.78, z-0.1, x+0.13, 0.815, z+0.1, Shaper.PLAIN, Color(["42627f","a84f5d","6f8f4d"][int(s.rf()*3)]))

func _draw_night(s: Shaper, w: float, d: float) -> void:
	var r := w/2
	var far := -(d-3.3)+0.3
	for i in 9:
		var x0 := -r+0.12+i*(w-0.24)/9
		var k: float = [0.62,0.8,0.7,0.5,0.76,0.66,0.84,0.58,0.72][i]
		s.quad(Vector3(x0, 1.35, far-0.02), Vector3(x0+(w-0.24)/9, 1.35, far-0.02), Vector3(x0+(w-0.24)/9, 3.3, far-0.02), Vector3(x0, 3.3, far-0.02), Vector3.FORWARD, Shaper.GLOW, Color("ffe1ae"),
			PackedVector2Array([Vector2(k*0.55,1), Vector2(k*0.55,1), Vector2(k,1), Vector2(k,1)]))

func _draw_fan(s: Shaper) -> void:
	s.tube(Vector3(0,0,0), Vector3(0,0.46,0), 0.02, 0.02, 8, Shaper.PAINT, TRIM)
	s.tube(Vector3(0,-0.06,0), Vector3(0,0.06,0), 0.1, 0.12, 16, Shaper.PAINT, TRIM, true)
	for i in 3:
		s.at(0, 0, 0, i*TAU/3)
		s.box(0.1, -0.012, -0.065, 0.62, 0.0, 0.065, Shaper.PAINT, Color("dfe3e0"))
		s.pop()

var _fan_mesh: Mesh
func _fan() -> MeshInstance3D:
	if _fan_mesh == null:
		var first := _make("吊扇", "吊扇", _draw_fan)
		_fan_mesh = first.mesh
		first.free()
	var mi := MeshInstance3D.new()
	mi.name = "吊扇"
	mi.mesh = _fan_mesh
	mi.visibility_range_end = 26
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## 教学楼朝走廊那一面，天黑后远看透出走廊的灯。参数和 _block() 的一样
func _corridor_glow(x: float, z: float, w: float, floors: int, yaw := 0.0) -> void:
	var glow := _make(["夜廊", w, floors], "夜廊", _draw_corridor.bind(w, floors))
	glow.transform = Transform3D(Basis(Vector3.UP,yaw), Vector3(x,0.095,z))
	glow.visibility_range_begin = w*0.5+6
	glow.visibility_range_end = 700
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visible = false
	add_child(glow, true)   # 名字要留着“夜廊”开头，初中动静.gd 按名字找

func _draw_corridor(s: Shaper, w: float, floors: int) -> void:
	for i in floors:
		var n := roundi(w/6)
		for k in n:
			var a := -w/2+0.3+k*(w-0.6)/n
			var b := a+(w-0.6)/n
			var m := 0.62 if (k*7+i*3)%5 else 0.4
			for q in [[a,(a+b)/2,m*0.6,m],[(a+b)/2,b,m,m*0.6]]:
				s.quad(Vector3(q[0],i*3.6+0.9,-3.12), Vector3(q[1],i*3.6+0.9,-3.12), Vector3(q[1],i*3.6+3.3,-3.12), Vector3(q[0],i*3.6+3.3,-3.12), Vector3.BACK, Shaper.GLOW, Color("ffe7bd"),
					PackedVector2Array([Vector2(q[2]*0.6,1), Vector2(q[3]*0.6,1), Vector2(q[3],1), Vector2(q[2],1)]))

# ───────── 院里 ─────────
## 在线程里画的时候，院里的字先记下来，回主线程再立。平时是 null，当场立
var _later: Variant = null

func _label(parent: Node3D, pos: Vector3, words: String, size: float, yaw := 0.0) -> void:
	if _later != null: _later.append(_label_now.bind(parent, pos, words, size, yaw))
	else: super._label(parent, pos, words, size, yaw)

func _sign(pos: Vector3, words: String, size_m: float, ink: Color) -> void:
	if _later != null: _later.append(_sign_now.bind(pos, words, size_m, ink))
	else: super._sign(pos, words, size_m, ink)

func _label_now(parent: Node3D, pos: Vector3, words: String, size: float, yaw: float) -> void: super._label(parent, pos, words, size, yaw)
func _sign_now(pos: Vector3, words: String, size_m: float, ink: Color) -> void: super._sign(pos, words, size_m, ink)

## 对刚立的那块字再做点什么
func _touch(change: Callable) -> void:
	if _later != null: _later.append(func(): change.call(get_child(-1)))
	else: change.call(get_child(-1))

func _tree(p: Vector3, size := 0.72, turn := 0.0) -> void:
	Trees.plant(self, Transform3D(Basis(Vector3.UP, turn+p.x*1.7+p.z).scaled(Vector3.ONE*size), p), 420)

func _line(s: Shaper, a: Vector3, b: Vector3, w := 0.05) -> void:
	var side := (b-a).normalized().cross(Vector3.UP)*w/2
	s.quad(a-side, b-side, b+side, a+side, Vector3.UP, Shaper.PLAIN, CHALK)

func _arc(s: Shaper, c: Vector3, r: float, from: float, to: float, steps: int, w := 0.05) -> void:
	for i in steps:
		var a := lerpf(from, to, float(i)/steps)
		var b := lerpf(from, to, float(i+1)/steps)
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		s.quad(c+u*(r-w/2), c+v*(r-w/2), c+v*(r+w/2), c+u*(r+w/2), Vector3.UP, Shaper.PLAIN, CHALK)

## 跑道长边沿 Z，half 是直道的一半，r 是内圈半径。标线是平的，道次写在起点
func _track(s: Shaper, half: float, r: float, lanes: int, at: Vector3, yaw := 0.0) -> void:
	const LANE := 1.2
	var y := at.y
	s.push(Transform3D(Basis(Vector3.UP, yaw), at))
	for i in 12:   # 剪草留下的深浅条纹
		var z := -half+i*half/6
		s.box(-r, 0, z, r, 0.02, z+half/6, Shaper.LAWN, turf[i%2])
	for side in [-1, 1]:
		for i in 40:
			var a := PI*i/40
			var b := PI*(i+1)/40
			var u := Vector3(cos(a), 0, side*sin(a))
			var v := Vector3(cos(b), 0, side*sin(b))
			var o := Vector3(0, 0.02, side*half)
			s.quad(o, o+u*r, o+v*r, o, Vector3.UP, Shaper.TRACK, rubber.darkened(0.12))
			s.quad(o+u*r, o+v*r, o+v*(r+lanes*LANE), o+u*(r+lanes*LANE), Vector3.UP, Shaper.TRACK, rubber)
		s.quad(Vector3(side*r, 0.02, -half), Vector3(side*r, 0.02, half), Vector3(side*(r+lanes*LANE), 0.02, half), Vector3(side*(r+lanes*LANE), 0.02, -half), Vector3.UP, Shaper.TRACK, rubber)
	for lane in lanes+1:
		var q := r+lane*LANE
		for side in [-1, 1]:
			_line(s, Vector3(side*q, 0.032, -half), Vector3(side*q, 0.032, half))
			_arc(s, Vector3(0, 0.032, side*half), q, 0, side*PI, 48)
	_line(s, Vector3(r, 0.034, half), Vector3(r+lanes*LANE, 0.034, half), 0.08)   # 起点、终点
	for i in 2: for j in lanes*3: if (i+j)%2 == 0: s.box(r+j*0.4, 0.03, half-0.7+i*0.3, r+j*0.4+0.4, 0.034, half-0.4+i*0.3, Shaper.PLAIN, CHALK)
	# 场内的足球场
	var gx := r-3.0
	var gz := half-2.0
	for z in [-gz, 0.0, gz]: _line(s, Vector3(-gx, 0.03, z), Vector3(gx, 0.03, z), 0.1)
	for x in [-gx, gx]: _line(s, Vector3(x, 0.03, -gz), Vector3(x, 0.03, gz), 0.1)
	_arc(s, Vector3(0, 0.03, 0), minf(6, r*0.35), 0, TAU, 48, 0.1)
	for side in [-1, 1]:
		_line(s, Vector3(-r*0.5, 0.03, side*(gz-7)), Vector3(r*0.5, 0.03, side*(gz-7)), 0.1)
		for x in [-r*0.5, r*0.5]: _line(s, Vector3(x, 0.03, side*(gz-7)), Vector3(x, 0.03, side*gz), 0.1)
		s.at(0, 0, side*gz, 0.0 if side > 0 else PI)
		_goal(s)
		s.pop()
	s.pop()
	var basis := Basis(Vector3.UP, yaw)
	for lane in lanes:
		_ground_label(str(lane+1), at+basis*Vector3(r+(lane+0.5)*LANE, 0.04, half-1.7), yaw)
	moving.track = {at = Transform3D(basis, Vector3(at.x, y+0.02, at.z)), half = half, r = r, lanes = lanes}
	moving.balls.append({kind = "足球", at = at+basis*Vector3(1.5, 0.14, half*0.3), area = Vector3(r+2, 0, half+r*0.6)})
	for side in [-1, 1]: moving.hoops.append({kind = "球门", at = at+basis*Vector3(0, 1.1, side*(gz+0.5)), size = basis*Vector3(2.9, 1.2, 0.7)})

func _ground_label(words: String, at: Vector3, yaw: float) -> void:
	_label(self, at, words, 0.5)
	_touch(func(label: Label3D):
		label.basis = Basis(Vector3.UP, yaw)*Basis(Vector3.RIGHT, -PI/2)
		label.modulate = CHALK
		label.pixel_size = 0.012)

## 球门开口朝 -Z，网子是斜拉的细线
func _goal(s: Shaper) -> void:
	for x in [-3.0, 3.0]:
		s.tube(Vector3(x, 0, 0), Vector3(x, 2.3, 0), 0.055, 0.055, 10, Shaper.PAINT, Color("e3e4de"))
		s.col(x-0.06, 0, -0.06, x+0.06, 2.3, 0.06)
		s.path([Vector3(x, 2.3, 0), Vector3(x, 2.2, 0.7), Vector3(x, 0.03, 1.7)], 0.025, 6, Shaper.PAINT, Color("c4c8c6"))
	s.tube(Vector3(-3, 2.3, 0), Vector3(3, 2.3, 0), 0.055, 0.055, 10, Shaper.PAINT, Color("e3e4de"), true)
	s.col(-3, 2.25, -0.05, 3, 2.36, 0.05)
	s.col(-3, 0, 1.6, 3, 0.9, 1.7)
	for i in 21:
		var x := -3+i*0.3
		s.path([Vector3(x, 2.3, 0.02), Vector3(x, 2.2, 0.7), Vector3(x, 0.03, 1.7)], 0.006, 3, Shaper.PLAIN, CHALK)
	for i in 7: s.tube(Vector3(-3, 0.03+i*0.31, 1.7-i*0.143), Vector3(3, 0.03+i*0.31, 1.7-i*0.143), 0.006, 0.006, 3, Shaper.PLAIN, CHALK)

## 篮球场：塑胶面、标线、两个带网的篮架。长边沿 X，y 是地面高；edge 是塑胶面的半宽，几片挨着时收窄些免得叠上
func _ballcourt(s: Shaper, at: Vector3, yaw := 0.0, tone := Color("3f6f86"), edge := 8.6) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	s.push(t)
	s.box(-15.4, 0, -edge, 15.4, 0.018, edge, Shaper.TRACK, Color("56805c"))
	s.box(-14, 0.018, -7.5, 14, 0.024, 7.5, Shaper.TRACK, tone)
	for z in [-7.5, 7.5]: _line(s, Vector3(-14, 0.03, z), Vector3(14, 0.03, z))
	for x in [-14, 0, 14]: _line(s, Vector3(x, 0.03, -7.5), Vector3(x, 0.03, 7.5))
	_arc(s, Vector3(0, 0.03, 0), 1.8, 0, TAU, 32)
	for side in [-1, 1]:
		s.box(minf(side*8.2, side*14), 0.024, -2.45, maxf(side*8.2, side*14), 0.028, 2.45, Shaper.TRACK, RUBBER)
		for z in [-2.45, 2.45]: _line(s, Vector3(side*8.2, 0.032, z), Vector3(side*14, 0.032, z))
		_line(s, Vector3(side*8.2, 0.032, -2.45), Vector3(side*8.2, 0.032, 2.45))
		_arc(s, Vector3(side*8.2, 0.032, 0), 1.8, PI/2, PI/2+side*PI, 20)
		_arc(s, Vector3(side*12.42, 0.03, 0), 6.75, PI/2+side*0.2, PI/2+side*(PI-0.2), 36)
		s.at(side*14.6, 0, 0, -side*PI/2)
		_stand(s)
		s.pop()
		moving.hoops.append({kind = "篮筐", at = t*Vector3(side*(14.6-2.03), 3.05, 0), size = Vector3(0.24, 0, 0)})
	s.pop()
	moving.balls.append({kind = "篮球", at = t*Vector3(9.4, 0.14, 1.1), area = Vector3(15, 0, 8.4), home = t})

## 篮架，立柱在原点，篮板朝 +Z
func _stand(s: Shaper) -> void:
	s.solid_box(-0.45, 0, -0.75, 0.45, 0.42, 0.45, Shaper.PAINT, Color("2d5c78"))
	s.tube(Vector3(0, 0.4, -0.15), Vector3(0, 3.3, 0.25), 0.11, 0.09, 12, Shaper.PAINT, Color("2d5c78"))
	s.col(-0.14, 0, -0.2, 0.14, 3.3, 0.3)
	for y in [2.95, 3.35]: s.tube(Vector3(0, y, 0.2), Vector3(0, y+0.12, 1.72), 0.045, 0.045, 8, Shaper.PAINT, Color("2d5c78"))
	s.box(-0.9, 2.9, 1.72, 0.9, 3.95, 1.76, Shaper.GLOSS, Color("d9dedb"))
	for q in [[-0.9,2.9,0.9,2.95],[-0.9,3.9,0.9,3.95],[-0.9,2.9,-0.85,3.95],[0.85,2.9,0.9,3.95],[-0.3,3.05,0.3,3.09],[-0.3,3.46,0.3,3.5],[-0.3,3.05,-0.26,3.5],[0.26,3.05,0.3,3.5]]:
		s.box(q[0], q[1], 1.76, q[2], q[3], 1.768, Shaper.PLAIN, Color("b8452f"))
	var ring := []
	for i in 25: ring.append(Vector3(0.23*cos(i*TAU/24), 3.05, 2.03+0.23*sin(i*TAU/24)))
	s.path(ring, 0.014, 6, Shaper.PAINT, Color("d0532c"))
	for i in 12:
		var a := i*TAU/12
		for k in [-1, 1]:
			var b: float = a+k*TAU/12
			s.path([Vector3(0.23*cos(a), 3.04, 2.03+0.23*sin(a)), Vector3(0.18*cos(b), 2.84, 2.03+0.18*sin(b)), Vector3(0.14*cos(a), 2.64, 2.03+0.14*sin(a))], 0.004, 3, Shaper.PLAIN, CHALK)

## 旗台和旗杆，国旗由 初中动静.gd 升降
func _flagstand(s: Shaper, at: Vector3, rich := true) -> void:
	s.at(at.x, at.y, at.z)
	s.solid_box(-3, 0, -2, 3, 0.45, 2, Shaper.QUARTZ, Color("cfc9bd"))
	s.solid_box(-2.1, 0.45, -1.3, 2.1, 0.86, 1.3, Shaper.QUARTZ, Color("ddd8cd"))
	# 红边只围一圈，不盖住台面：整块叠在台面上会闪
	for q in [[-3.04,-2.04,3.04,-2.0],[-3.04,2.0,3.04,2.04],[-3.04,-2.0,-3.0,2.0],[3.0,-2.0,3.04,2.0]]:
		s.box(q[0], 0.39, q[1], q[2], 0.45, q[3], Shaper.QUARTZ, Color("8f4a3c"))
	# 台阶分两截：下台面上两级，下台外头两级，哪一级都不插进台子里
	for q in [[1.3,1.65,0.45,0.72],[1.65,2.0,0.45,0.58],[2.04,2.36,0.0,0.3],[2.36,2.68,0.0,0.15]]:
		s.solid_box(-0.8, q[2], q[0], 0.8, q[3], q[1], Shaper.QUARTZ, TRIM)
	if rich:
		for x: float in [-2.05, -1.0, 1.0, 2.05]:
			for z: float in [-1.22, 1.22]:
				if absf(x) < 1.5 and z < 0: continue
				s.box(x-0.09, 0.86, z-0.09, x+0.09, 1.52, z+0.09, Shaper.QUARTZ, WHITE)
				s.ell(Vector3(x, 1.6, z), Vector3.ONE*0.1, 10, 6, Shaper.QUARTZ, WHITE)
		for q in [[-2.05,1.22,-1.0,1.22],[1.0,1.22,2.05,1.22],[-2.05,-1.22,2.05,-1.22],[-2.05,-1.22,-2.05,1.22],[2.05,-1.22,2.05,1.22]]:
			s.box(minf(q[0],q[2])-0.03, 1.36, minf(q[1],q[3])-0.03, maxf(q[0],q[2])+0.03, 1.44, maxf(q[1],q[3])+0.03, Shaper.QUARTZ, WHITE)
	s.tube(Vector3.UP*0.86, Vector3.UP*1.0, 0.2, 0.16, 16, Shaper.CHROME, TRIM, true)
	s.tube(Vector3.UP*0.9, Vector3.UP*flag_top, 0.075, 0.045, 14, Shaper.SATIN_STEEL, Color("c9ced0"), true)
	s.col(-0.1, 0.86, -0.1, 0.1, flag_top, 0.1)
	s.ell(Vector3.UP*(flag_top+0.08), Vector3.ONE*0.12, 12, 8, Shaper.CHROME, GOLD)
	s.tube(Vector3(0.09, 1.2, 0), Vector3(0.07, flag_top-0.1, 0), 0.006, 0.006, 4, Shaper.PLAIN, CHALK)
	s.pop()
	moving.flag = at+Vector3(0.06, flag_top, 0)

## 草坪：路缘石、修剪过的绿篱、几棵树。r 是 x0,z0,x1,z1
func _green(s: Shaper, r: Rect2, y: float, trees: int, fenced := true, seed_id := 1) -> void:
	var a := r.position
	var b := r.end
	s.box(a.x, y, a.y, b.x, y+0.1, b.y, Shaper.LAWN, turf[1])
	for q in [[a.x-0.14,a.y-0.14,b.x+0.14,a.y],[a.x-0.14,b.y,b.x+0.14,b.y+0.14],[a.x-0.14,a.y,a.x,b.y],[b.x,a.y,b.x+0.14,b.y]]:
		s.box(q[0], y, q[1], q[2], y+0.15, q[3], Shaper.KERB, GRANITE)
	if fenced:
		for q in [[a.x+0.15,a.y+0.15,b.x-0.15,a.y+0.6],[a.x+0.15,b.y-0.6,b.x-0.15,b.y-0.15]]: _hedge(s, q[0], q[1], q[2], q[3], y+0.1, 0.55)
	var n := maxi(trees, 0)
	for i in n:
		var u := (i+0.5)/n
		var side := -0.17 if i%2 else 0.17
		var c := r.get_center()
		_tree(Vector3(lerpf(a.x, b.x, u), y+0.08, c.y+side*r.size.y) if r.size.x > r.size.y else Vector3(c.x+side*r.size.x, y+0.08, lerpf(a.y, b.y, u)), 0.44+0.12*fposmod(i*0.37+seed_id*0.21, 1.0), seed_id)
	# 树底下几丛花
	for i in n+1:
		s.at(lerpf(a.x+1, b.x-1, (i+0.3)/(n+1)), y+0.08, lerpf(a.y+1.2, b.y-1.2, fposmod(i*0.618+0.2, 1.0)))
		_sprig(s, 0.42, 0.55, Color("4f7339"), 90, Color(["d0486c","e8e2ea","e0a92f"][(i+seed_id)%3]))
		s.pop()

## 黄杨、冬青这类四季常青的，用不随秋天变黄的材质
func _hedge(s: Shaper, x0: float, z0: float, x1: float, z1: float, y: float, h: float) -> void:
	s.box(x0+0.04, y, z0+0.04, x1-0.04, y+h*0.92, z1-0.04, Shaper.PLAIN, hedge)
	s.col(x0, y, z0, x1, y+h, z1)
	var n := int((x1-x0+z1-z0)*20)
	for i in n:   # 面上一层碎叶
		var p := Vector3(s.rnd(x0, x1), y+h*0.92, s.rnd(z0, z1))
		var d := Vector3(s.rnd(-1, 1), 0.7, s.rnd(-1, 1))
		if i%2 == 0:
			p = Vector3(s.rnd(x0, x1), y+s.rnd(0.06, h*0.92), z1-0.04 if i%4 else z0+0.04)
			d = Vector3(s.rnd(-1, 1), 0.6, 0.8 if i%4 else -0.8)
		_blade(s, p, d, s.rnd(0.09, 0.15), s.vary(Color("4a6e38"), 0.22))

func _blade(s: Shaper, p: Vector3, d: Vector3, l: float, c: Color) -> void:
	d = d.normalized()*l
	var w := d.cross(Vector3.UP+Vector3(0.1, 0, 0.2)).normalized()*l*0.32
	s.quad(p, p+d*0.5+w, p+d, p+d*0.5-w, (Vector3.UP*l+d*0.6).normalized(), Shaper.PLAIN, c)

func _sprig(s: Shaper, r: float, h: float, green: Color, leaves: int, flower := Color(0,0,0,0)) -> void:
	s.ell(Vector3(0, h*0.45, 0), Vector3(r*0.72, h*0.42, r*0.72), 7, 5, Shaper.PLAIN, green.darkened(0.45))
	for i in leaves:
		var a := i*2.4
		var up := s.rnd(-0.1, 1.0)
		var u := Vector3(cos(a)*sqrt(1-up*up*0.9), up, sin(a)*sqrt(1-up*up*0.9))
		_blade(s, Vector3(0, h*0.45, 0)+u*Vector3(r*0.68, h*0.42, r*0.68), u+Vector3.UP*0.25, r*s.rnd(0.3, 0.48), s.vary(green, 0.25))
		if flower.a > 0 and i%5 == 0 and up > 0.1: s.ell(Vector3(0, h*0.47, 0)+u*Vector3(r, h*0.55, r)*0.93, Vector3.ONE*r*0.1, 6, 4, Shaper.PLAIN, s.vary(flower, 0.15))

func _bench(s: Shaper, at: Vector3, yaw: float) -> void:
	s.at(at.x, at.y, at.z, yaw)
	Park.bench(s)
	s.col(-0.92, 0, -0.3, 0.92, 0.42, 0.26)
	s.pop()
	moving.seats.append([at+Vector3.UP*0.42, Basis(Vector3.UP, yaw)*Vector3.BACK])

func _bin(s: Shaper, at: Vector3, yaw := 0.0) -> void:
	s.at(at.x, at.y, at.z, yaw)
	Park.bin(s)
	s.col(-0.56, 0, -0.24, 0.54, 0.92, 0.24)
	s.pop()

## 庭院灯：真的灯光由 园灯.gd 只点身边几盏
func _yardlamp(s: Shaper, at: Vector3) -> void:
	s.at(at.x, at.y, at.z)
	Park.lamp(s)
	s.col(-0.12, 0, -0.12, 0.12, 3, 0.12)
	s.pop()
	moving.lamps.append(at+Vector3.UP*Park.LAMP_Y)

## 球场边的高杆灯，照向 aim
func _mast(s: Shaper, at: Vector3, aim: Vector3, h := 15.0) -> void:
	s.tube(at, at+Vector3.UP*h, 0.17, 0.09, 12, Shaper.PAINT, Color("8c9599"), true)
	s.solid_box(at.x-0.35, at.y, at.z-0.35, at.x+0.35, at.y+0.5, at.z+0.35, Shaper.CONCRETE, GRANITE)
	s.col(at.x-0.17, at.y, at.z-0.17, at.x+0.17, at.y+h, at.z+0.17)
	var flat := aim-at
	s.at(at.x, at.y+h, at.z, atan2(flat.x, flat.z))
	s.box(-1.5, -0.05, -0.05, 1.5, 0.05, 0.05, Shaper.METAL, FRAME)
	for i in 4:
		var x := -1.2+i*0.8
		s.push(Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(x, 0, 0.1)))
		s.box(-0.3, -0.24, -0.12, 0.3, 0.24, 0.1, Shaper.PAINT, Color("4b5358"))
		Detail.lit(s, -0.27, -0.21, 0.1, 0.27, 0.21, 0.112, Color("eaf2ff"), -3.0)
		s.pop()
	s.pop()
	moving.masts.append([at+Vector3.UP*h, aim])

## 自行车棚：弧形阳光板，车架上停着车。长边沿 X，朝 +Z
func _bikeshed(s: Shaper, at: Vector3, yaw: float, bays: int) -> void:
	s.at(at.x, at.y, at.z, yaw)
	var w := bays*3.0
	s.box(-w/2, 0, -1.5, w/2, 0.02, 1.3, Shaper.CONCRETE, Color("8b8a84"))
	for i in bays+1:
		var x := -w/2+i*3.0
		s.tube(Vector3(x, 0, -1.3), Vector3(x, 2.3, -1.3), 0.05, 0.05, 10, Shaper.PAINT, Color("e1e4e0"))
		s.col(x-0.06, 0, -1.36, x+0.06, 2.3, -1.24)
		var rib := []
		for k in 9: rib.append(Vector3(x, 2.3+0.5*sin(k*PI/9), -1.5+k*0.37))
		s.path(rib, 0.03, 6, Shaper.PAINT, Color("e1e4e0"))
	for k in 8:
		var a := Vector3(0, 2.34+0.5*sin(k*PI/9), -1.5+k*0.37)
		var b := Vector3(0, 2.34+0.5*sin((k+1)*PI/9), -1.5+(k+1)*0.37)
		s.quad(Vector3(-w/2, a.y, a.z), Vector3(w/2, a.y, a.z), Vector3(w/2, b.y, b.z), Vector3(-w/2, b.y, b.z), Vector3(0, 1, 0.1), Shaper.GLOSS, Color("4f86a0"))
	s.tube(Vector3(-w/2, 0.42, -0.72), Vector3(w/2, 0.42, -0.72), 0.03, 0.03, 8, Shaper.SATIN_STEEL, TRIM)
	for i in bays*4:
		if s.rf() < 0.2: continue
		s.at(-w/2+0.45+i*0.74, 0.02, -0.1, s.rnd(-0.06, 0.06))
		_bike(s, Color(["b9473b","2f6b93","3f7c5a","30363c","d0a13c"][int(s.rf()*5)]))
		s.pop()
	s.col(-w/2, 0, -1, w/2, 0.95, 0.75)
	s.pop()

func _bike(s: Shaper, tint: Color) -> void:
	for z in [-0.52, 0.52]:
		var rim := []
		for i in 19: rim.append(Vector3(0, 0.33+0.31*cos(i*TAU/18), z+0.31*sin(i*TAU/18)))
		s.path(rim, 0.02, 5, Shaper.PLAIN, Color("202326"))
		for i in 6: s.tube(Vector3(0, 0.33, z), Vector3(0, 0.33+0.3*cos(i*TAU/6), z+0.3*sin(i*TAU/6)), 0.003, 0.003, 3, Shaper.CHROME, TRIM)
	s.path([Vector3(0,0.33,0.52), Vector3(0,0.36,0.08), Vector3(0,0.82,0.2), Vector3(0,0.33,0.52)], 0.016, 6, Shaper.PAINT, tint)
	s.path([Vector3(0,0.36,0.08), Vector3(0,0.78,-0.34), Vector3(0,0.76,0.18)], 0.018, 6, Shaper.PAINT, tint)
	s.path([Vector3(0,0.33,-0.52), Vector3(0,0.96,-0.32)], 0.016, 6, Shaper.PAINT, tint)
	s.tube(Vector3(-0.27,0.98,-0.28), Vector3(0.27,0.98,-0.28), 0.013, 0.013, 6, Shaper.CHROME, TRIM)
	s.ell(Vector3(0,0.88,0.22), Vector3(0.07,0.035,0.13), 8, 5, Shaper.PLAIN, Color("202326"))
	s.box(-0.13, 0.72, -0.72, 0.13, 0.92, -0.46, Shaper.METAL, FRAME)

## 乒乓球台，长边沿 Z
func _pingpong(s: Shaper, at: Vector3) -> void:
	s.at(at.x, at.y, at.z)
	s.solid_box(-0.76, 0.7, -1.37, 0.76, 0.76, 1.37, Shaper.PAINT, Color("2c6382"))
	for x in [-0.75, 0.0, 0.73]: s.box(x, 0.76, -1.37, x+0.02, 0.763, 1.37, Shaper.PLAIN, CHALK)
	for z in [-1.37, 1.35]: s.box(-0.76, 0.76, z, 0.76, 0.763, z+0.02, Shaper.PLAIN, CHALK)
	s.box(-0.84, 0.76, -0.012, 0.84, 0.91, 0.012, Shaper.SATIN_STEEL, Color("9aa2a4"))
	for z in [-0.85, 0.85]: s.solid_box(-0.5, 0, z-0.09, 0.5, 0.7, z+0.09, Shaper.CONCRETE, GRANITE)
	s.pop()
	moving.tables.append(at)

## 宣传橱窗，正面朝 +Z。words 是一栏一个标题
func _noticeboard(s: Shaper, at: Vector3, yaw: float, words: Array) -> void:
	s.at(at.x, at.y, at.z, yaw)
	var w := words.size()*1.7
	for x in [-w/2-0.05, w/2+0.05]: s.solid_box(x-0.06, 0, -0.08, x+0.06, 2.5, 0.08, Shaper.SATIN_STEEL, Color("b7bcbd"))
	s.solid_box(-w/2, 0.75, -0.07, w/2, 2.2, 0.04, Shaper.PAINT, Color("8c3a30"))
	s.box(-w/2-0.25, 2.5, -0.35, w/2+0.25, 2.58, 0.45, Shaper.PAINT, Color("8c3a30"))
	Detail.lit(s, -w/2+0.1, 2.47, 0.3, w/2-0.1, 2.5, 0.36, Color("fff2d8"), -1.8)
	for i in words.size():
		var x := -w/2+0.08+i*1.7
		s.box(x, 0.83, 0.04, x+1.54, 2.12, 0.05, Shaper.PLAIN, Color("ece7d8"))
		s.box(x, 1.9, 0.05, x+1.54, 2.12, 0.054, Shaper.PLAIN, [Color("2f6d85"), Color("b0503c"), Color("4b7d55"), Color("a57a2c")][i%4])
		for k in 6:
			var u := x+0.1+(k%3)*0.47
			var v := 0.92+(k/3)*0.47
			s.box(u, v, 0.05, u+0.4, v+0.38, 0.053, Shaper.PLAIN, Color(["c9dbe0","ead9a6","dfb9a3","c9d8b2","d8cfe0"][(k+i)%5]))
			for q in 3: s.box(u+0.04, v+0.08+q*0.09, 0.053, u+0.34-0.05*q, v+0.095+q*0.09, 0.055, Shaper.PLAIN, Color("59636a"))
	s.pop()
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	for i in words.size(): _label(self, t*Vector3(-w/2+0.85+i*1.7, 2.01, 0.07), words[i], 0.15, yaw)

## 单杠和双杠
func _bars(s: Shaper, at: Vector3) -> void:
	s.at(at.x, at.y, at.z)
	s.box(-6.5, 0, -2.4, 6.5, 0.02, 2.4, Shaper.TRACK, Color("56805c"))
	for i in 4:
		var x := -5.6+i*1.5
		s.tube(Vector3(x, 0, 0), Vector3(x, 2.1, 0), 0.04, 0.04, 10, Shaper.PAINT, Color("3a6f93"))
		s.col(x-0.05, 0, -0.05, x+0.05, 2.1, 0.05)
		if i < 3: s.tube(Vector3(x, 2.05-i*0.22, 0), Vector3(x+1.5, 2.05-i*0.22, 0), 0.018, 0.018, 8, Shaper.CHROME, TRIM)
	for k in 2:
		for z in [-0.28, 0.28]:
			var x := 1.2+k*2.6
			s.tube(Vector3(x, 1.4, z), Vector3(x+2.1, 1.4, z), 0.022, 0.022, 8, Shaper.CHROME, TRIM, true)
			for a in [0.3, 1.8]:
				s.tube(Vector3(x+a, 0, z), Vector3(x+a, 1.4, z), 0.035, 0.035, 8, Shaper.PAINT, Color("c58f33"))
				s.col(x+a-0.04, 0, z-0.04, x+a+0.04, 1.4, z+0.04)
	s.pop()

## 主席台：台子、幕墙、膜结构的顶。面朝 -Z（向着操场）
func _rostrum(s: Shaper, at: Vector3, yaw: float, words: String) -> void:
	s.at(at.x, at.y, at.z, yaw)
	s.solid_box(-8, 0, 0, 8, 0.9, 6, Shaper.QUARTZ, Color("b9b2a5"))
	s.box(-8.1, 0.82, -0.1, 8.1, 0.92, 6.1, Shaper.QUARTZ, Color("8a4a3d"))
	for x in [-6.6, 6.6]:
		for i in 5: s.solid_box(x-0.9, 0, -0.32*(5-i), x+0.9, 0.17*(i+1), -0.32*(4-i), Shaper.QUARTZ, TRIM)
	s.solid_box(-7.6, 0.9, 5.6, 7.6, 4.3, 5.85, Shaper.PAINT, Color("a63f33"))
	s.box(-7.6, 3.5, 5.56, 7.6, 4.3, 5.6, Shaper.PAINT, Color("8a2f27"))
	for x in [-7.5, 7.5]:
		s.tube(Vector3(x, 0.9, 0.7), Vector3(x, 4.9, 0.7), 0.13, 0.1, 14, Shaper.PAINT, TRIM)
		s.tube(Vector3(x, 0.9, 5.4), Vector3(x, 4.5, 5.4), 0.13, 0.1, 14, Shaper.PAINT, TRIM)
		s.col(x-0.13, 0.9, 0.57, x+0.13, 4.9, 0.83)
	for i in 16:   # 膜顶中间鼓、两头垂
		var a := -9.0+i*1.125
		var h0 := 5.3-0.013*a*a
		var h1 := 5.3-0.013*(a+1.125)*(a+1.125)
		var n := Vector3(0.025*(a+0.5), 1, -0.1)
		s.quad(Vector3(a, h0+0.3, -1.2), Vector3(a+1.125, h1+0.3, -1.2), Vector3(a+1.125, h1-0.35, 6.4), Vector3(a, h0-0.35, 6.4), n, Shaper.PAINT, Color("e4e3dc"))
		s.quad(Vector3(a, h0+0.27, -1.2), Vector3(a+1.125, h1+0.27, -1.2), Vector3(a+1.125, h1-0.38, 6.4), Vector3(a, h0-0.38, 6.4), -n, Shaper.PAINT, Color("cfcec6"))
	s.box(-0.45, 0.9, 1.2, 0.45, 2.0, 1.7, Shaper.WOOD, Color("8a5a38"))
	s.col(-0.45, 0.9, 1.2, 0.45, 2.0, 1.7)
	s.tube(Vector3(0.1, 2.0, 1.4), Vector3(0.05, 2.3, 1.25), 0.008, 0.012, 6, Shaper.PLAIN, FRAME)
	s.pop()
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	_label(self, t*Vector3(0, 3.9, 5.54), words, 0.62, yaw+PI)
	_touch(func(label: Label3D): label.visibility_range_end = 130)


func _start_motion(city: City) -> void:
	var m := Motion.new()
	add_child(m)
	m.setup(self, city, moving)
