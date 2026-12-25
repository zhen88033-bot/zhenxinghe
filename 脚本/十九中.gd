extends "res://脚本/初中校舍.gd"
## 楼的外形照星河中学的实景，外墙、教室陈设、操场和院里的东西用 初中校舍.gd 的。
## 原点在新华大街一侧的南界中点。OSM way 1133683969，局部 -Z 指向光华街。
const RED := Color("9a4a3c")
const SAND := Color("e2bc88")
const BASE := Color("5b3a35")
const STREET := Color("969d99")   # 临街那排楼的浅灰面砖

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(0, 0, -145)), Vector2(70, 177))
	lined = true
	facade_color = STREET
	flag_top = 12.0
	moving.bell = Vector3(0, 12, -45)
	var s := Shaper.new(19)
	s.solid_box(-47, -0.1, 0, 49, 0.055, 19, Shaper.SLAB, Color("a39d92"))
	# 西北角沿街收进，北端只覆盖田径场。
	s.solid_box(-47, -0.1, -282, 49, 0.055, 0, Shaper.SLAB, Color("b3aa9c"))
	s.solid_box(-15, -0.1, -302, 49, 0.055, -282, Shaper.SLAB, Color("b3aa9c"))
	_wall(s, -47, 0, -47, -282)
	_wall(s, -47, -282, -31, -284)
	_wall(s, -31, -284, -15, -302)
	_wall(s, -15, -302, 49, -302)
	_wall(s, 49, -302, 49, 0)
	_gate(s)
	_courts(s)
	add_child(s.build("校园"))
	# 操场离校门一百多米，另做一块，在前院时不用画它的细处
	s = Shaper.new(23)
	_hall(s)
	_field(s)
	add_child(s.build("操场"))
	_start_motion(city)

# 共用教学楼的局部 +Z 面朝院内。南楼临街的一面保留浅灰色。
func _face_color(s: Shaper) -> Color: return RED if s.xf.basis.z.z > 0 else facade_color

func _gate(s: Shaper) -> void:
	# 百度地图校门照片中，门洞穿楼而过，金字上方有六扇窄窗。
	_block(-26.5, -17, 41, 14, 5, "南楼西座", PI)
	_block(27.5, -17, 43, 14, 5, "南楼东座", PI)
	s.solid_box(-6, 5.6, -17, 6, 18.45, -3, skin, STREET)
	s.box(-6, 5.6, -3, 6, 11.65, -2.8, skin, STREET)
	for y in [5.7, 7.55, 10.1, 11.45]:
		s.box(-6, y, -2.82, 6, y + 0.035, -2.78, Shaper.PLAIN, FRAME)
	for i in 6:
		var x := (i - 2.5) * 1.36
		s.box(x - 0.31, 7.92, -2.8, x + 0.31, 9.78, -2.74, Shaper.GLOSS, GLASS)
		s.box(x - 0.31, 9.24, -2.74, x + 0.31, 9.3, -2.7, Shaper.PLAIN, TRIM)
	s.box(-4, 11.65, -3, 4, 18.46, -2.94, Shaper.GLOSS, FRAME)
	for x in [-2, 0, 2]:
		s.box(x - 0.06, 11.65, -2.94, x + 0.06, 18.46, -2.82, Shaper.METAL, TRIM)
	_sign(Vector3(0, 6.64, -2.68), "星 河 中 学", 1.04, GOLD)
	for z in [-6, -10, -14]:
		Detail.lit(s, -1.2, 5.53, z, 1.2, 5.59, z + 0.18, Color("fff0d4"), -2.0)
		for side in [-1, 1]:   # 门洞两壁的石材护角和壁灯
			s.box(minf(side*5.86, side*6), 0.055, z - 1.6, maxf(side*5.86, side*6), 1.3, z + 1.6, Shaper.QUARTZ, PLINTH)
			Detail.lit(s, minf(side*5.8, side*5.92), 2.5, z - 0.12, maxf(side*5.8, side*5.92), 2.95, z + 0.12, Color("ffdfae"), -2.2)
	_gate_front(s)
	# 院内一侧的红墙和穿楼门洞里的三盏灯笼。
	s.box(-6,5.6,-17.12,6,18.45,-17,skin,RED)
	for i in 3:
		for x in [-4.5,-1.5,1.5,4.5]:
			var y := 8.2+3.6*i
			s.box(x-1,y,-17.16,x+1,y+2,-17.12,Shaper.GLOSS,GLASS)
			s.box(x-0.04,y,-17.19,x+0.04,y+2,-17.16,Shaper.METAL,TRIM)
	for x in [-3,0,3]:
		_lantern(s,x,5.55,-5)
	# 临街底层的金属护窗和空调外机。
	for span in [[-47, 41], [6, 43]]:
		var step: float = span[1] / floorf(span[1] / 3.6)
		for i in floori(span[1] / 3.6):
			var x: float = span[0] + (i + 0.5) * step
			for bar in range(-5, 6):
				var bx := x + bar * 0.22
				s.box(bx, 0.9, -2.82, bx + 0.025, 3.05, -2.79, Shaper.METAL, FRAME)
			if i % 3 == 1:
				s.box(x - 0.5, 3.8, -3, x + 0.5, 4.42, -2.56, Shaper.PLAIN, TRIM)
				s.tube(Vector3(x, 4.1, -2.56), Vector3(x, 4.1, -2.54), 0.23, 0.23, 16, Shaper.METAL, FRAME, true)
	for x in [-41, -31, -21, -11, 12, 22, 32, 43]: _pit_tree(s, Vector3(x, 0.055, 4.2), 0.74)

## 临街一面：勒脚、窗下花坛、电子屏、岗亭、伸缩门、防撞柱
func _gate_front(s: Shaper) -> void:
	for span in [[-47.0, -6.0], [6.0, 49.0]]:
		s.box(span[0], 0.055, -2.99, span[1], 0.85, -2.92, Shaper.WALL_TILE, PLINTH)
		var a: float = span[0] + (0.6 if span[0] < 0 else 2.4)
		var b: float = span[1] - (2.4 if span[0] < 0 else 0.6)
		s.box(a, 0.055, -2.3, b, 0.3, -1.0, Shaper.KERB, GRANITE)
		_hedge(s, a + 0.1, -2.2, b - 0.1, -1.1, 0.28, 0.45)
	s.box(-3.4, 5.64, -2.8, 3.4, 6.04, -2.72, Shaper.PLAIN, Color("15181b"))
	_label(self, Vector3(0, 5.84, -2.7), "", 0.27)
	moving.led = get_child(-1)
	moving.led.modulate = Color("ff6a3c")
	moving.led.visibility_range_end = 70
	# 岗亭和收在一边的伸缩门
	s.at(-8.4, 0.055, 1.6)
	s.solid_box(-1.1, 0, -1.1, 1.1, 0.9, 1.1, Shaper.PAINT, Color("e2dfd5"))
	s.solid_box(-1.05, 0.9, -1.05, 1.05, 2.2, 1.05, Shaper.GLOSS, Color("4f6b78"))
	for x in [-1.1, 1.02]: for z in [-1.1, 1.02]: s.box(x, 0.9, z, x + 0.08, 2.2, z + 0.08, Shaper.PAINT, WHITE)
	s.box(-1.35, 2.2, -1.35, 1.35, 2.5, 1.35, Shaper.PAINT, JADE)
	Detail.lit(s, -0.6, 2.17, -0.6, 0.6, 2.2, 0.6, Color("fff0d2"), -1.8)
	s.pop()
	_label(self, Vector3(-8.4, 2.4, 2.97), "门 卫 室", 0.24)
	for i in 10:
		for k in 2: s.tube(Vector3(-5.7 + i*0.2, 0.12, -1.6 + k*0.5), Vector3(-5.7 + i*0.2, 1.2, -1.1 - k*0.5), 0.018, 0.018, 6, Shaper.SATIN_STEEL, TRIM)
	s.col(-5.8, 0, -1.7, -3.8, 1.2, -1.0)
	for x in [-3.0, -1.5, 1.5, 3.0, 4.6]:
		s.tube(Vector3(x, 0.055, 3.2), Vector3(x, 0.8, 3.2), 0.09, 0.09, 14, Shaper.SATIN_STEEL, TRIM, true)
		s.tube(Vector3(x, 0.6, 3.2), Vector3(x, 0.68, 3.2), 0.093, 0.093, 14, Shaper.PLAIN, GOLD)
	for x in [-27, 28]: _yardlamp(s, Vector3(x, 0.055, 7))
	for x in [-16, 17]: _bench(s, Vector3(x, 0.055, 1.6), 0)

## 带石框树池的行道树
func _pit_tree(s: Shaper, p: Vector3, size: float) -> void:
	for q in [[-0.75,-0.75,0.75,-0.62],[-0.75,0.62,0.75,0.75],[-0.75,-0.62,-0.62,0.62],[0.62,-0.62,0.75,0.62]]:
		s.box(p.x+q[0], p.y, p.z+q[1], p.x+q[2], p.y+0.07, p.z+q[3], Shaper.KERB, GRANITE)
	s.box(p.x-0.62, p.y, p.z-0.62, p.x+0.62, p.y+0.03, p.z+0.62, Shaper.SOIL, Color("6a523c"))
	_tree(p, size)

func _courts(s: Shaper) -> void:
	facade_color = RED
	_block(-32, -35, 34, 14, 1, "德才宇", PI/2)
	_block(30, -36, 36, 14, 5, "艺楼", -PI/2)
	for side in [-1,1]:
		_sign(Vector3(-31.8 if side<0 else 29.8, 4.92, -35), "德 才 宇" if side<0 else "艺 楼", 1.24, GOLD)
		get_child(-1).rotation.y = -side*PI/2
	_corridor_glow(-32, -35, 34, 1, PI/2)
	_corridor_glow(30, -36, 36, 5, -PI/2)
	_academic(s)
	_square(s)
	_block(40, -59, 14, 16, 5, "图书楼")
	_block(12.5, -107, 69, 15, 5, "第二教学楼", 0, true)
	_block(-39, -107, 14, 15, 5, "阅览楼")
	s.solid_box(-32, 4.8, -121, -22, 6, -107, skin, RED)
	_court_garden(s)
	_roof(s, -26.5, 18.46, -10, 41, 14)
	_roof(s, 27.5, 18.46, -10, 43, 14)
	_roof(s, 0, 18.46, -10, 12, 14)
	_roof(s, -39, 4.07, -35, 34, 14, PI/2)
	_roof(s, 37, 18.46, -36, 36, 14, PI/2)
	_roof(s, 40, 18.46, -67, 14, 16)
	_roof(s, 12.5, 18.46, -114.5, 69, 15)
	_roof(s, -39, 18.46, -114.5, 14, 15)
	# “时代楷模”长廊
	s.solid_box(-44, 3.2, -106, -37, 3.5, -76, Shaper.PAINT, Color("7d8a8c"))
	for z in range(-105, -75, 5):
		for x in [-43, -38]:
			s.solid_box(x, 0, z, x + 0.3, 3.2, z + 0.3, Shaper.PLAIN, TRIM)
	s.box(-44, 2.7, -76, -37, 3.55, -75.9, Shaper.PLAIN, Color("97332a"))
	_sign(Vector3(-40.5, 3.1, -75.85), "时代楷模", 0.56, WHITE)

func _hall(s: Shaper) -> void:
	# 运动场西侧的长条白顶建筑，分段起拱。
	s.wall_x(-45, -18, -197.15, 0.3, 0, 10, [[-34, -29, 0, 3.6]], skin, Color("c4c5bb"))
	s.solid_box(-45, 0, -274, -18, 10, -273.7, skin, Color("c4c5bb"))
	s.solid_box(-45, 0, -273.7, -44.7, 10, -197.3, skin, Color("c4c5bb"))
	s.solid_box(-18.3, 0, -273.7, -18, 4, -197.3, skin, Color("c4c5bb"))
	s.solid_box(-18.3, 9, -273.7, -18, 10, -197.3, skin, Color("c4c5bb"))
	s.solid_box(-44.7, 0.055, -273.7, -18.3, 0.09, -197.3, Shaper.BOARD, Color("c8965c"))
	for z in [-217, -254]:
		s.at(-29.5, 0.09, z, PI/2)
		_court(s)
		for offset in [-9, 0, 9]:
			_light(self, Vector3(-30, 7, z+offset), 14)
		s.pop()
	s.solid_box(-18.3, 4, -274, -18, 9, -272, skin, Color("c4c5bb"))
	s.solid_box(-18.3, 4, -198, -18, 9, -197, skin, Color("c4c5bb"))
	# 场馆高窗下的横梁、白色屋架与斜腹杆。
	for x in [-42,-37,-32,-27,-22]:
		s.box(x,8.78,-273.7,x+0.09,8.9,-197.3,Shaper.METAL,TRIM)
	for z in range(-272, -198, 4):
		s.box(-44.7,8.9,z,-18.3,9.02,z+0.11,Shaper.METAL,TRIM)
		for j in 12:
			var x := -44.6+j*2.18
			s.path([Vector3(x,9,z),Vector3(x+1.09,9.5,z),Vector3(x+2.18,9,z)],0.045,5,Shaper.METAL,TRIM)
		for x in [-18.48,-18.68]:
			s.box(x,4,z,x+0.1,9,z+0.58,Shaper.PLAIN,Color("cc9a55"))
		s.at(-18.12, 0, z, PI/2)
		s.window_s(-3.6, 0, 4, 9, 0, FRAME)
		s.solid_box(-4, 4, -0.24, -3.6, 9, 0.14, Shaper.METAL, FRAME)
		s.pop()
		s.box(-44.7, 9.45, z, -18.3, 9.8, z+0.18, Shaper.PAINT, Color("c9cdca"))
		for x in [-39, -31, -23]:
			_lamp(s, x, 9.37, z)
		for y in range(3):
			s.solid_box(-44.7+y*0.8, 0.09, z, -43.9+y*0.8, 1.14-y*0.35, z+3.95, Shaper.PAINT, Color("b9c0bd"))
			for seat in 5:
				s.box(-44.6+y*0.8, 1.14-y*0.35, z+0.8*seat, -44+y*0.8, 1.26-y*0.35, z+0.8*seat+0.68, Shaper.PLAIN, JADE)
	s.box(-35, 3.6, -197, -28, 3.83, -195.6, Shaper.METAL, JADE)
	for i in 9:
		var x := -45 + i * 3
		var h := 13.0 - 0.16 * (i - 4) * (i - 4)
		s.solid_box(x, 10, -274, x + 3, h, -197, Shaper.PAINT, Color("d6d8d3"))
	# 场内：蓝色软包护墙、上半截白墙、记分牌和横幅
	for q in [[-44.7,-273.7,-44.62,-197.3],[-18.38,-273.7,-18.3,-197.3],[-44.7,-273.7,-18.3,-273.62],[-28.9,-197.38,-18.3,-197.3],[-44.7,-197.38,-34.1,-197.3]]:
		s.box(q[0], 0.09, q[1], q[2], 1.9, q[3], Shaper.PAINT, Color("3c6f8f"))
		s.box(q[0], 1.9, q[1], q[2], 1.98, q[3], Shaper.PAINT, GOLD)
		s.box(q[0], 1.98, q[1], q[2], 3.95, q[3], Shaper.PAINT, LINING)
	for q in [[-44.7,-273.7,-44.62,-197.3],[-44.7,-273.7,-18.3,-273.62],[-44.7,-197.38,-18.3,-197.3]]: s.box(q[0], 3.95, q[1], q[2], 9.45, q[3], Shaper.PAINT, LINING)
	s.box(-34.5, 5.4, -273.62, -28.5, 8.2, -273.4, Shaper.PAINT, Color("1d2226"))
	Detail.lit(s, -34.3, 5.6, -273.4, -28.7, 8.0, -273.38, Color("2b3a44"), 0.5, Shaper.SCREEN)
	_label(self, Vector3(-31.5, 7.4, -273.34), "主 队　　客 队", 0.5)
	_label(self, Vector3(-31.5, 6.45, -273.34), "42 : 39", 1.0)
	get_child(-1).modulate = Color("ff8a4a")
	for i in 3:
		s.box(-44.6, 5.2, -266+i*24, -44.56, 6.3, -252+i*24, Shaper.CLOTH, Color("b23a2e"))
		_label(self, Vector3(-44.52, 5.75, -259+i*24), ["更快　更高　更强","团结　拼搏　进取","每天锻炼一小时"][i], 0.72, PI/2)
	for i in 3: (get_child(-1-i) as Label3D).visibility_range_end = 60
	_sign(Vector3(-31.5, 6, -196.8), "文 体 馆", 1.1, GOLD)

func _field(s: Shaper) -> void:
	_track(s, 43, 24, 6, Vector3(15, 0.055, -221))
	_ballcourt(s, Vector3(15, 0.077, -169.5))   # 南弯道内的篮球场，长边横向
	_rostrum(s, Vector3(15, 0.055, -139), 0, "全民健身　青春飞扬")
	_bars(s, Vector3(37, 0.055, -134))
	for z in [-178, -264]:
		_mast(s, Vector3(-16.9, 0.055, z), Vector3(12, 0, z+(14 if z < -200 else -14)), 14)
		_mast(s, Vector3(47.8, 0.055, z), Vector3(18, 0, z+(14 if z < -200 else -14)), 14)
	_mast(s, Vector3(47.8, 0.055, -160), Vector3(15, 0, -169))
	# 东墙根、南沿的树，夜里走的灯
	for i in 5: _pit_tree(s, Vector3([-22,-13,-3,29,46][i], 0.055, -127.5), 0.7)
	for i in 4: _pit_tree(s, Vector3(-22.5, 0.055, -136-i*15), 0.68)
	for q in [Vector3(-20, 0.055, -131), Vector3(1.5, 0.055, -137), Vector3(29, 0.055, -140), Vector3(-19.5, 0.055, -158), Vector3(-20, 0.055, -190)]: _yardlamp(s, q)
	for x in [-10, -5]: _bench(s, Vector3(x, 0.055, -143.5), PI)
	_bin(s, Vector3(-7.5, 0.055, -143.5), PI)

func _lantern(s: Shaper, x: float, y: float, z: float) -> void:
	s.ell(Vector3(x,y-0.62,z),Vector3(0.52,0.37,0.52),16,8,Shaper.PLAIN,Color("ce271b"))
	s.box(x-0.025,y-0.3,z-0.025,x+0.025,y,z+0.025,Shaper.METAL,GOLD)
	s.box(x-0.07,y-1.24,z-0.07,x+0.07,y-0.94,z+0.07,Shaper.PLAIN,GOLD)

## 前院：中轴石板路对着旗台，两边草坪绿篱、长椅、庭院灯
func _square(s: Shaper) -> void:
	s.box(-32,0.055,-59,30,0.07,-17,Shaper.SLAB,Color("cbbba6"))
	s.box(-4.4,0.07,-57,4.4,0.078,-17,Shaper.QUARTZ,Color("9f978a"))
	for x in [-4.75,4.4]: s.box(x,0.07,-57,x+0.35,0.079,-17,Shaper.QUARTZ,Color("86503f"))
	for i in 9: s.box(-4.4,0.078,-20.4-i*4,4.4,0.081,-20.1-i*4,Shaper.QUARTZ,Color("86503f"))
	for z in [-22.6,-53.4]: s.box(-30,0.07,z,28,0.078,z+0.3,Shaper.QUARTZ,Color("86503f"))
	for side in [-1,1]:
		_green(s,Rect2(-24 if side<0 else 7.5,-50,16.5,25),0.07,4,true,2+side)
		for z in [-31.5,-37.5,-43.5]: _bench(s,Vector3(side*6.5,0.078,z),-side*PI/2)
		for z in [-28.5,-46.5]: _yardlamp(s,Vector3(side*6.4,0.07,z))
		_bin(s,Vector3(side*6.5,0.078,-34.5),-side*PI/2)
		_hedge(s,minf(side*4.9,side*17.5),-58.2,maxf(side*4.9,side*17.5),-57,0.07,0.6)
		for z in [-24,-36.5,-49]: _pit_tree(s,Vector3(side*27.6,0.07,z),0.6)
	_noticeboard(s,Vector3(-13.5,0.07,-18.6),PI,["校务公开","星光榜","安全教育"])
	_noticeboard(s,Vector3(14,0.07,-18.6),PI,["团队风采","读书角","社团招新"])
	_bikeshed(s,Vector3(-41.5,0.055,-68),PI/2,5)
	_flagstand(s,Vector3(0,0.07,-40))

## 两排教学楼中间：花圃、长椅；图书楼后头是乒乓球台
func _court_garden(s: Shaper) -> void:
	s.box(-24,0.055,-105.5,34,0.068,-88.5,Shaper.SLAB,Color("c5b49d"))
	_green(s,Rect2(-21.5,-102,15.5,8.5),0.068,4,true,5)
	_green(s,Rect2(18,-102,14,8.5),0.068,4,true,8)
	for x in [-17,-10.5,22,28.5]: _bench(s,Vector3(x,0.068,-92.4),0)
	for x in [-23.2,-4.6,16.6,33.4]: _yardlamp(s,Vector3(x,0.06,-98))
	_bin(s,Vector3(-13.7,0.068,-92.4))
	_bin(s,Vector3(25.2,0.068,-92.4))
	s.box(34.6,0.055,-94.5,47.6,0.07,-84.5,Shaper.TRACK,Color("56805c"))
	for x in [37,41,45]: _pingpong(s,Vector3(x,0.07,-89.5))

func _entry_steps(s: Shaper) -> void:
	s.solid_box(-2,0,-0.1,2,1.51,2,Shaper.CONCRETE,TILE)
	s.at(0,0,2)
	for i in 8:
		s.box(-2,0,i*0.32,2,1.51-i*0.18,(i+1)*0.32,Shaper.CONCRETE,TRIM)
	var rise := Vector3(0,1.44,-2.56)
	var along := -rise.normalized()
	s.push(Transform3D(Basis(Vector3.RIGHT,along.cross(Vector3.RIGHT),along),Vector3(0,0.79,1.28)))
	s.col(-2,-0.22,-rise.length()/2,2,0,rise.length()/2)
	s.pop()
	for x in [-1.94,1.94]:
		s.path([Vector3(x,2.46,-2),Vector3(x,2.46,0),Vector3(x,1.02,2.56)],0.045,8,Shaper.METAL,TRIM)
		for i in range(-6,9):
			var y := 1.51-maxi(i,0)*0.18
			s.box(x-0.025,y,i*0.32,x+0.025,y+0.95,i*0.32+0.04,Shaper.METAL,FRAME)
		s.col(x-0.05,0,-2,x+0.05,2.46,0)
	s.pop()

func _academic(s: Shaper) -> void:
	s.at(0,0,-59)
	s.solid_box(-31,0,-25.3,31,1.33,0,Shaper.WALL_TILE,PLINTH)
	_roof(s,0,19.97,-12.65,62,25.3)
	for i in 5:
		_storey(i)
	s.solid_box(-31.2,19.33,-25.5,31.2,19.96,0.17,skin,RED)
	for x in [-21,0,21]:
		s.at(x,0,0)
		_entry_steps(s)
		s.pop()
	s.at(0,0,-25.3,PI)
	_entry_steps(s)
	s.pop()
	# 浅金色竖向线脚、两端高出屋顶的门框和挑檐。
	for side in [-1,1]:
		for i in 8:
			var x: float = side*(3+4*i)
			var tall := i==3 or i==6
			var h := 21.9 if tall else 19.96
			s.box(x-0.38,0,0,x+0.38,5.04,0.47,Shaper.WALL_TILE,BASE)
			s.box(x-0.38,5.04,0,x+0.38,h,0.47,Shaper.WALL_TILE,SAND)
			s.box(x-0.045,5.04,0.47,x+0.045,h,0.49,Shaper.PLAIN,Color("ad805a"))
		var x: float = side*21
		s.box(x-6.38,21.08,0,x+6.38,21.9,0.47,Shaper.WALL_TILE,SAND)
		s.box(x-4.6,4.35,0,x+4.6,5.57,3,Shaper.METAL,TRIM)
		for j in 23:
			s.box(x-4.6+j*0.4,4.35,3,x-4.58+j*0.4,5.57,3.02,Shaper.METAL,FRAME)
		_sign(Vector3(x,6.52,-55.94),"博 学 楼",1.38,GOLD)
		for dx in [-2.8,2.8]:
			_lantern(s,x+dx,4.35,2)
	for row in 2:
		var words: String = ["勤奋诚信严谨笃学","和谐求实文明进取"][row]
		for j in 8:
			_sign(Vector3((j-3.5)*3.67,12.43-row*3.6,-58.44),words[j],0.84,GOLD)
	s.box(-13.6,20.72,-0.34,13.6,20.8,-0.25,Shaper.METAL,FRAME)
	for i in 5:
		var x := (i-2)*3.5
		s.box(x-0.04,19.94,-0.3,x+0.04,22.24,-0.22,Shaper.METAL,FRAME)
		if i!=2:
			_sign(Vector3(x,21.65,-59.1),"星河 中学"[i],2.08,GOLD)
	var ring: Array = []
	for j in 41:
		ring.append(Vector3(cos(j*PI/20),21.6+sin(j*PI/20),-0.12))
	s.path(ring,0.09,8,Shaper.METAL,GOLD)
	_sign(Vector3(0,21.6,-59.1),"★",1.14,GOLD)
	for x in [-4.25,4.25]:
		s.box(x-0.09,1.51,0,x+0.09,4.35,0.68,Shaper.METAL,FRAME)
	s.box(-4.6,4.34,0.54,4.6,6.55,0.7,Shaper.PLAIN,FRAME)
	s.box(-4.5,4.44,0.7,4.5,6.45,0.73,Shaper.PLAIN,Color("388ba8"))
	_sign(Vector3(0,5.44,-58.22),"精彩人生　从这里开始",0.63,WHITE)
	s.pop()

# 南排进深 12 米，北排 10 米，中间留出贯通东西的走廊。
func _storey(level: int) -> void:
	var floor_node := Node3D.new()
	floor_node.name = "博学楼%d层" % (level+1)
	floor_node.position = Vector3(0,1.51+level*3.6,-59)
	add_child(floor_node)
	var s := Shaper.new()
	for rear in [false,true]:
		s.at(0,0,-25.3 if rear else 0,PI if rear else 0.0)
		var openings := []
		for x in [-29,-25,-17,-13,-9,-5,5,9,13,17,25,29]:
			openings.append([x-1.28,x+1.28,0.87,2.94])
			s.window_s(x-1.28,x+1.28,0.87,2.94,-0.09,GLASS,2)
			_drapes(s,x-1.28,x+1.28,0.87,2.94,-0.32)
			s.box(x-1.31,2.94,0,x+1.31,3.36,0.07,Shaper.PAINT,SAND)
			if rear and level>0 and int(absf(x))%8==1: _aircon(s,x)
		for x in [-21,0,21]:
			if level==0 and (not rear or x==0):
				openings.append([x-1.85,x+1.85,0,2.74])
				for dx in [-1.9,1.9]:
					s.box(x+dx-0.05,0,-0.2,x+dx+0.05,2.81,0.07,Shaper.METAL,FRAME)
			else:
				openings.append([x-1.28,x+1.28,0.87,2.94])
				s.window_s(x-1.28,x+1.28,0.87,2.94,-0.09,GLASS,2)
		openings.sort_custom(func(a,b): return a[0]<b[0])
		s.wall_x(-31,31,-0.1,0.2,0,3.6,openings,skin,BASE if level==0 else RED,{nz=[Shaper.PAINT,LINING]})
		if rear: for x in [-23,-2.6,2.6,23]: _downpipe(s,x,3.6)
		s.pop()
	s.solid_box(-31,-0.18,-25.29,31,0,-10.4,Shaper.TERRAZZO,Color("b5aea0"))
	s.solid_box(-31,-0.18,-4,31,0,-0.01,Shaper.TERRAZZO,Color("b5aea0"))
	# 楼板缩在外墙里头，层间那道灰腰线另贴一条凸出墙面的：和墙叠在一个面上会闪
	for z in [-25.32,-0.01]:
		s.box(-31,-0.18,z,31,0,z+0.03,Shaper.TERRAZZO,Color("b5aea0"))
	for span in [[-31,-22],[-20,-1],[1,20],[22,31]]:
		s.solid_box(span[0],-0.18,-10.4,span[1],0,-4,Shaper.TERRAZZO,Color("b5aea0"))
	for x in [-21,0,21]:
		s.at(x,0,0)
		if level==0:
			s.solid_box(-1,-0.18,-10.4,1,0,-4,Shaper.TERRAZZO,Color("b5aea0"))
		else:
			for dx in [-1.04,1.04]:
				s.solid_box(dx-0.04,0,-10.4,dx+0.04,1,-4,Shaper.METAL,JADE)
		if level<4:
			_stairs(s)
		else:
			s.solid_box(-1,0,-4,1,1.05,-3.91,Shaper.METAL,JADE)
		_lamp(s,0,3.32,-2)
		_lamp(s,0,3.32,-20)
		s.pop()
		_light(floor_node,Vector3(x,2.8,-2),5)
	for side in [-1,1]:
		for x in [3,11,19,23,31]:
			var a: float = side*x
			for span in [[-25.1,-15.3],[-12,-0.2]]:  # 只到外墙里皮，伸到外皮会戳出白楔子
				s.solid_box(a-0.08,0,span[0],a+0.08,3.42,span[1],Shaper.PLASTER,WHITE)
		var edge: float = side*31
		for z in [-25.3,-0.2]:  # 山墙比前后墙宽出一截，补上墙角
			s.solid_box(minf(edge,edge+side*0.08),0,z,maxf(edge,edge+side*0.08),3.42,z+0.2,skin,RED)
		s.solid_box(edge-0.08,0,-15.3,edge+0.08,3.42,-12,skin,RED,{px=[Shaper.PAINT,LINING] if side<0 else [skin,RED],nx=[Shaper.PAINT,LINING] if side>0 else [skin,RED]})
	for x in range(-28,29,4):
		_lamp(s,x,3.32,-13.65)
		if x%8==0:
			_light(floor_node,Vector3(x,2.85,-13.65),6)
	for x in range(-31,32):
		s.box(x,3.39,-15.3,x+0.012,3.41,-12,Shaper.PAINT,Color("c3c6c3"))
	for j in 4:
		s.box(-31,3.39,-15.3+j*0.825,31,3.42,-15.285+j*0.825,Shaper.PAINT,Color("c3c6c3"))
	# 参考图中的初一班号从南排东端向西，再折回北排。
	var south := [0,4,3,2,1,0] if level==0 else [14,13,12,11,10,9]
	var north := [0,5,6,7,8,0] if level==0 else [0,15,16,0,0,0]
	for rear in [false,true]:
		for j in 6:
			var x: int = [-27,-15,-7,7,15,27][j]
			if rear and absi(x)==27 and level<2:
				_washrooms(s,floor_node,x)
				continue
			var number: int = north[j] if rear else south[j]
			var kind := "教室" if number else "阅览室"
			if level>=2:
				kind = ["实验室","教室","微机室"][level-2]
			var room := _room(8,13.3 if rear else 15.3,kind)
			room.position = Vector3(x,0,-15.3 if rear else -12)
			room.rotation.y = 0 if rear else PI
			floor_node.add_child(room)
			var title := "初一（%d）班" % number if level<2 and number else "%dF %s" % [level+1,kind]
			_label(floor_node,room.position+Vector3(0,2.12,0.15 if rear else -0.15),title,0.175,room.rotation.y)
			if kind=="阅览室":
				# 宽阅览室沿用通用房间模板，替换模板自带的课程文字。
				for child in room.get_children():
					if child is Label3D and child.text == "信息技术":
						child.text = "静心阅读"
			if kind=="教室":
				_label(room,Vector3(-3.8,2.87,-5 if rear else -6),"拼搏创造奇迹　　　　奋斗书写辉煌",0.26,PI/2)
				room.get_child(-1).modulate = Color("b13c27")
			s.at(x,0,room.position.z,room.rotation.y)
			_corridor_wall(s,j+(6 if rear else 0),level)
			s.box(-1.34,1.44,0.1,-0.97,2.27,0.14,Shaper.PLAIN,TRIM)
			s.solid_box(-1.8,0.72,0.13,1.8,0.77,0.55,Shaper.WOOD,Color("b98a5a"))
			for dx in [-1.65,0,1.65]:
				s.solid_box(dx-0.04,0,0.18,dx+0.04,0.72,0.51,Shaper.SATIN_STEEL,FRAME)
			s.pop()
	floor_node.add_child(s.build("走廊与楼梯"))

## 走廊一侧的墙：下半截瓷砖墙裙、书画框、班级文化牌，楼梯口挂消火栓箱
func _corridor_wall(s: Shaper, slot: int, level: int) -> void:
	s.box(-2.08,0,0.08,2.08,1.16,0.1,Shaper.WALL_TILE,Color("c4d3c6"))
	s.box(-2.08,1.16,0.08,2.08,1.22,0.115,Shaper.PAINT,JADE)
	for i in 2:
		var x := 0.1+i*0.92
		var tone := Color(["d9a441","7ba7b8","c76b52","8fae72","b79ac0"][(slot+i*2+level)%5])
		s.box(x,1.42,0.08,x+0.78,2.02,0.105,Shaper.WOOD,Color("7c5638"))
		s.box(x+0.05,1.47,0.105,x+0.73,1.97,0.109,Shaper.PLAIN,Color("efe8d7"))
		s.box(x+0.1,1.52,0.109,x+0.68,1.7,0.112,Shaper.PLAIN,tone)
		s.ell(Vector3(x+0.24+0.16*(slot%3),1.8,0.109),Vector3(0.07,0.07,0.004),12,4,Shaper.PLAIN,tone.darkened(0.25))
		for k in 3: s.box(x+0.44,1.76+k*0.055,0.109,x+0.66,1.775+k*0.055,0.112,Shaper.PLAIN,FRAME)
	for side in [-1,1]:   # 门边两头到楼梯口
		s.box(minf(side*3.6,side*3.98),0,0.08,maxf(side*3.6,side*3.98),1.16,0.1,Shaper.WALL_TILE,Color("c4d3c6"))
	if slot%6 in [2,3]:
		var k := -1.0 if slot%6==3 else 1.0
		s.box(k*3.79-0.18,0.3,0.1,k*3.79+0.18,1.1,0.26,Shaper.PAINT,Color("b8332a"))
		s.box(k*3.79-0.13,0.55,0.26,k*3.79+0.13,1.02,0.265,Shaper.GLOSS,Color("d9e0e0"))

# 平面图北排两端为水房和卫生间，内部隔断位置按游戏尺度布置。
func _washrooms(s: Shaper, parent: Node3D, x: int) -> void:
	s.at(x,0,-15.3)
	s.wall_x(-4,4,0,0.16,0,3.42,[[-2.72,-1.28,0,2.36],[1.28,2.72,0,2.36]],Shaper.WALL_TILE,TRIM)
	s.solid_box(-0.08,0,-10,0.08,3.42,0,Shaper.WALL_TILE,TRIM)
	for side in [-1,1]:
		var water: bool = side==signi(x)
		var title := "水房" if water else ("男厕所" if x<0 else "女厕所")
		var dx: float = side*2
		_label(parent,Vector3(x+dx,2.64,-15.18),title,0.22)
		s.box(dx-0.65,2.43,0.08,dx+0.65,2.84,0.11,Shaper.PLAIN,JADE)
		s.at(dx,0,0)
		_lamp(s,0,3.32,-4)
		s.solid_box(-1.9,0,-4,-1.2,0.84,-1,Shaper.WALL_TILE,WHITE)
		for j in 3:
			var z := -1.5-j
			s.box(-1.8,0.84,z-0.32,-1.3,0.86,z+0.32,Shaper.PLAIN,FRAME)
			s.path([Vector3(-1.83,0.84,z),Vector3(-1.83,1.12,z),Vector3(-1.54,1.12,z),Vector3(-1.54,1.04,z)],0.035,6,Shaper.METAL,GLASS)
		if not water:
			for j in 4:
				s.solid_box(0,0,-5-j*1.3,1.9,2,-4.93-j*1.3,Shaper.PLAIN,JADE)
		s.pop()
	s.pop()
