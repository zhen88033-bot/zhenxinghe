extends "res://脚本/校园.gd"
## 原点在新华大街一侧的南界中点。OSM way 1133683969，局部 -Z 指向光华街。
const RED := Color("994b43")
const SAND := Color("e2bc88")
const BASE := Color("643b38")

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(0, 0, -145)), Vector2(70, 177))
	var s := Shaper.new(19)
	s.solid_box(-47, -0.1, 0, 49, 0.055, 19, Shaper.PAVE, Color("938f86"))
	# 西北角沿街收进，北端只覆盖田径场。
	s.solid_box(-47, -0.1, -282, 49, 0.055, 0, Shaper.PAVE, Color("b7b1a7"))
	s.solid_box(-15, -0.1, -302, 49, 0.055, -282, Shaper.PAVE, Color("b7b1a7"))
	_wall(s, -47, 0, -47, -282)
	_wall(s, -47, -282, -31, -284)
	_wall(s, -31, -284, -15, -302)
	_wall(s, -15, -302, 49, -302)
	_wall(s, 49, -302, 49, 0)
	_gate(s)
	_courts(s)
	_hall(s)
	_field(s)
	add_child(s.build("校园"))

# 共用教学楼的局部 +Z 面朝院内。南楼临街的一面保留浅灰色。
func _facade(s: Shaper, w: float, door: bool) -> void:
	var exterior := facade_color
	if s.xf.basis.z.z > 0:
		facade_color = RED
	super._facade(s, w, door)
	facade_color = exterior

func _gate(s: Shaper) -> void:
	# 百度地图校门照片中，门洞穿楼而过，金字上方有六扇窄窗。
	_block(-26.5, -17, 41, 14, 5, "南楼西座", PI)
	_block(27.5, -17, 43, 14, 5, "南楼东座", PI)
	s.solid_box(-6, 5.6, -17, 6, 18.45, -3, Shaper.PLASTER, PANEL)
	s.box(-6, 5.6, -3, 6, 11.65, -2.8, Shaper.PLAIN, PANEL)
	for y in [5.7, 7.55, 10.1, 11.45]:
		s.box(-6, y, -2.82, 6, y + 0.035, -2.78, Shaper.PLAIN, FRAME)
	for i in 6:
		var x := (i - 2.5) * 1.36
		s.box(x - 0.31, 7.92, -2.8, x + 0.31, 9.78, -2.74, Shaper.GLOSS, GLASS)
		s.box(x - 0.31, 9.24, -2.74, x + 0.31, 9.3, -2.7, Shaper.PLAIN, TRIM)
	s.box(-4, 11.65, -3, 4, 18.46, -2.94, Shaper.GLOSS, FRAME)
	for x in [-2, 0, 2]:
		s.box(x - 0.06, 11.65, -2.94, x + 0.06, 18.46, -2.82, Shaper.METAL, TRIM)
	_sign(Vector3(0, 6.64, -2.68), "呼 市 第 十 九 中 学", 1.04, GOLD)
	for z in [-6, -10, -14]:
		s.box(-1.2, 5.53, z, 1.2, 5.6, z + 0.18, Shaper.GLOW, WHITE)
	# 院内一侧的红墙和穿楼门洞里的三盏灯笼。
	s.box(-6,5.6,-17.12,6,18.45,-17,Shaper.PLASTER,RED)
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
	for x in [-37, -23, -12, 12, 23, 37]:
		s.poplar(x, 1, 10, 65)

func _courts(s: Shaper) -> void:
	facade_color = RED
	_block(-32, -35, 34, 14, 1, "德才宇", PI/2)
	_block(30, -36, 36, 14, 5, "艺楼", -PI/2)
	for side in [-1,1]:
		_sign(Vector3(-31.8 if side<0 else 29.8, 4.92, -35), "德 才 宇" if side<0 else "艺 楼", 1.24, GOLD)
		get_child(-1).rotation.y = -side*PI/2
	_academic(s)
	_square(s)
	_block(40, -59, 14, 16, 5, "图书楼")
	_block(12.5, -107, 69, 15, 5, "第二教学楼", 0, true)
	_block(-39, -107, 14, 15, 5, "阅览楼")
	s.solid_box(-32, 4.8, -121, -22, 6, -107, Shaper.PLASTER, TRIM)
	for x in [-17,25]:
		s.poplar(x,-98,9,65)
	# “时代楷模”长廊
	s.solid_box(-44, 3.2, -106, -37, 3.5, -76, Shaper.METAL, FRAME)
	for z in range(-105, -75, 5):
		for x in [-43, -38]:
			s.solid_box(x, 0, z, x + 0.3, 3.2, z + 0.3, Shaper.PLAIN, TRIM)
	s.box(-44, 2.7, -76, -37, 3.55, -75.9, Shaper.PLAIN, Color("97332a"))
	_sign(Vector3(-40.5, 3.1, -75.85), "时代楷模", 0.56, WHITE)

func _hall(s: Shaper) -> void:
	# 运动场西侧的长条白顶建筑，分段起拱。
	s.wall_x(-45, -18, -197.15, 0.3, 0, 10, [[-34, -29, 0, 3.6]], Shaper.PLASTER, PANEL)
	s.solid_box(-45, 0, -274, -18, 10, -273.7, Shaper.PLASTER, PANEL)
	s.solid_box(-45, 0, -273.7, -44.7, 10, -197.3, Shaper.PLASTER, PANEL)
	s.solid_box(-18.3, 0, -273.7, -18, 4, -197.3, Shaper.PLASTER, PANEL)
	s.solid_box(-18.3, 9, -273.7, -18, 10, -197.3, Shaper.PLASTER, PANEL)
	s.solid_box(-44.7, 0.055, -273.7, -18.3, 0.09, -197.3, Shaper.PLANK, OAK)
	for z in [-217, -254]:
		s.at(-29.5, 0.09, z, PI/2)
		_court(s)
		for offset in [-9, 0, 9]:
			_light(self, Vector3(-30, 7, z+offset), 14)
		s.pop()
	s.solid_box(-18.3, 4, -274, -18, 9, -272, Shaper.PLASTER, PANEL)
	s.solid_box(-18.3, 4, -198, -18, 9, -197, Shaper.PLASTER, PANEL)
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
		s.box(-44.7, 9.45, z, -18.3, 10, z+0.25, Shaper.METAL, FRAME)
		for x in [-39, -31, -23]:
			_lamp(s, x, 9.37, z)
		for y in range(3):
			s.solid_box(-44.7+y*0.8, 0.09, z, -43.9+y*0.8, 1.14-y*0.35, z+3.95, Shaper.CONCRETE, TRIM)
			for seat in 5:
				s.box(-44.6+y*0.8, 1.14-y*0.35, z+0.8*seat, -44+y*0.8, 1.26-y*0.35, z+0.8*seat+0.68, Shaper.PLAIN, JADE)
	s.box(-35, 3.6, -197, -28, 3.83, -195.6, Shaper.METAL, JADE)
	for i in 9:
		var x := -45 + i * 3
		var h := 13.0 - 0.16 * (i - 4) * (i - 4)
		s.solid_box(x, 10, -274, x + 3, h, -197, Shaper.METAL, WHITE)
	_sign(Vector3(-31.5, 6, -196.8), "文 体 馆", 1.1, GOLD)

func _field(s: Shaper) -> void:
	s.at(15, 0, -221)
	s.box(-24, 0.05, -43, 24, 0.08, 43, Shaper.PLAIN, Color("417554"))
	for side in [-1, 1]:
		s.tube(Vector3(0, 0.055, side * 43), Vector3(0, 0.079, side * 43), 24, 24, 80, Shaper.PLAIN, Color("bd5946"), true)
	# 两条直道接半圆弯道，白线分出六条跑道。
	for lane in 7:
		var r := 24.0 + lane * 1.2
		for side in [-1, 1]:
			var path: Array = []
			for i in 41:
				var angle := PI * i / 40.0
				path.append(Vector3(side * r * cos(angle), 0.11, side * (43 + r * sin(angle))))
			path.append(Vector3(-side * r, 0.11, -side * 43))
			if lane < 6:
				for j in range(path.size() - 1):
					var a: Vector3 = path[j]
					var b: Vector3 = path[j + 1]
					var offset := (b - a).normalized().cross(Vector3.UP) * 1.2
					s.quad(a, b, b - offset, a - offset, Vector3.UP, Shaper.PLAIN, Color("bd5946"))
			s.path(path, 0.05, 5, Shaper.PLAIN, Color.WHITE)
	for z in [-41, 0, 41]:
		s.box(-21, 0.08, z - 0.06, 21, 0.105, z + 0.06, Shaper.PLAIN, Color.WHITE)
	for x in [-21, 21]:
		s.box(x - 0.06, 0.08, -41, x + 0.06, 0.105, 41, Shaper.PLAIN, Color.WHITE)
	var circle: Array = []
	for i in 49:
		var a := TAU * i / 48
		circle.append(Vector3(6 * cos(a), 0.1, 6 * sin(a)))
	s.path(circle, 0.05, 5, Shaper.PLAIN, Color.WHITE)
	for z in [-41, 41]:
		for x in [-3, 3]:
			s.solid_box(x - 0.06, 0, z - 0.06, x + 0.06, 2.3, z + 0.06, Shaper.METAL, Color.WHITE)
		s.solid_box(-3.06, 2.3, z - 0.06, 3.06, 2.42, z + 0.06, Shaper.METAL, Color.WHITE)
	# 南弯道内的篮球场，长边横向。
	s.box(-14, 0.079, 44, 14, 0.090, 59, Shaper.PLAIN, Color("497e79"))
	for z in [44, 59]:
		s.box(-14, 0.09, z - 0.05, 14, 0.102, z + 0.05, Shaper.PLAIN, WHITE)
	for x in [-14, 0, 14]:
		s.box(x - 0.05, 0.09, 44, x + 0.05, 0.102, 59, Shaper.PLAIN, WHITE)
	s.at(0, 0, 51.5)
	_hoops(s)
	s.pop()
	s.pop()

func _lantern(s: Shaper, x: float, y: float, z: float) -> void:
	s.ell(Vector3(x,y-0.62,z),Vector3(0.52,0.37,0.52),16,8,Shaper.PLAIN,Color("ce271b"))
	s.box(x-0.025,y-0.3,z-0.025,x+0.025,y,z+0.025,Shaper.METAL,GOLD)
	s.box(x-0.07,y-1.24,z-0.07,x+0.07,y-0.94,z+0.07,Shaper.PLAIN,GOLD)

func _square(s: Shaper) -> void:
	s.box(-32,0.055,-59,30,0.07,-17,Shaper.PAVE,Color("d9c8b9"))
	for z in [-24,-48]:
		s.box(-26,0.07,z,26,0.083,z+0.27,Shaper.PLAIN,FRAME)
	for side in [-1,1]:
		var x: float = side*26
		s.box(x,0.07,-48,x+0.27,0.083,-24,Shaper.PLAIN,FRAME)
		for i in 3:
			s.poplar(side*(6+i*4.4),-56.6,6+i*0.7,310)
		for z in [-23,-29,-43,-49]:
			s.poplar(side*28,z,8,320)
		s.at(side*10.5,0,-57)
		s.solid_box(-6.6,0,-1,6.6,0.28,1,Shaper.CONCRETE,TRIM)
		for j in 32:
			s.ell(Vector3(j*0.4-6.2,0.44,0),Vector3(0.5,s.rnd(0.32,0.58),0.8),6,4,Shaper.PLAIN,Color("53723e"))
		s.pop()
	# 白石旗台、两翼栏板和旗杆。
	s.at(0,0,-42)
	s.solid_box(-2.6,0,-1.3,2.6,0.86,1.3,Shaper.CONCRETE,WHITE)
	for i in 5:
		s.solid_box(-0.8,0,1.3+i*0.32,0.8,0.86-i*0.16,1.62+i*0.32,Shaper.CONCRETE,TRIM)
	for x in [-2.4,-1,1,2.4]:
		s.box(x-0.13,0.86,1,x+0.13,1.67,1.26,Shaper.CONCRETE,WHITE)
		s.ell(Vector3(x,1.72,1.13),Vector3.ONE*0.15,8,5,Shaper.PLAIN,WHITE)
		s.box(x-0.13,0.86,-1.2,x+0.13,1.53,1,Shaper.CONCRETE,WHITE)
	for x in [-2.4,1]:
		s.box(x,1.37,1,x+1.4,1.5,1.26,Shaper.CONCRETE,WHITE)
		for j in 4:
			var a: float = x+0.28*(j+1)
			s.box(a,0.86,1.1,a+0.09,1.37,1.2,Shaper.CONCRETE,WHITE)
	# 将旗面降至从门洞望去不遮挡屋顶校名的位置。
	s.at(0,-2.9,0)
	s.tube(Vector3.UP*3.7,Vector3.UP*15,0.107,0.054,12,Shaper.METAL,TRIM,true)
	s.ell(Vector3.UP*15,Vector3.ONE*0.12,10,6,Shaper.METAL,GOLD)
	for i in 16:
		var a := Vector3(i*0.195,14.85-i*0.013,0.15*sin(i*0.64))
		var b := Vector3((i+1)*0.195,14.85-(i+1)*0.013,0.15*sin((i+1)*0.64))
		s.quad(a,a-Vector3.UP*2.08,b-Vector3.UP*2.08,b,Vector3.BACK,Shaper.CLOTH,Color("e31e15"))
	for star in [Vector3(0.52,14.28,0.31),Vector3(1.04,14.72,0.104),Vector3(1.25,14.51,0.104),Vector3(1.25,14.19,0.104),Vector3(1.04,13.98,0.104)]:
		for face in [-1,1]:
			var center: Vector3 = Vector3(star.x,star.y,0.15*sin(star.x/0.195*0.64)+face*0.04)
			for j in 5:
				var a := TAU*j/5
				var tip := Vector3(sin(a),cos(a),0)
				var edge := Vector3(tip.y,-tip.x,0)
				s.quad(center,center+(tip*0.31-edge*0.225)*star.z,center+tip*star.z,center+(tip*0.31+edge*0.225)*star.z,Vector3.BACK*face,Shaper.PLAIN,GOLD)
	s.pop()
	s.pop()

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
	s.solid_box(-31,0,-25.3,31,1.33,0,Shaper.BRICK,BASE)
	for i in 5:
		_storey(i)
	s.solid_box(-31.2,19.33,-25.5,31.2,19.96,0.17,Shaper.PLAIN,RED)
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
			s.box(x-0.38,0,0,x+0.38,5.04,0.47,Shaper.BRICK,BASE)
			s.box(x-0.38,5.04,0,x+0.38,h,0.47,Shaper.PLAIN,SAND)
			s.box(x-0.045,5.04,0.47,x+0.045,h,0.49,Shaper.PLAIN,Color("ad805a"))
		var x: float = side*21
		s.box(x-6.38,21.08,0,x+6.38,21.9,0.47,Shaper.PLAIN,SAND)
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
	for i in 11:
		var x := (i-5)*2.58
		s.box(x-0.04,19.94,-0.3,x+0.04,22.24,-0.22,Shaper.METAL,FRAME)
		if i!=5:
			_sign(Vector3(x,21.65,-59.1),"呼和浩特市 第十九中学"[i],2.08,GOLD)
	var ring: Array = []
	for j in 41:
		ring.append(Vector3(cos(j*PI/20),21.6+sin(j*PI/20),-0.12))
	s.path(ring,0.09,8,Shaper.METAL,GOLD)
	_sign(Vector3(0,21.6,-59.1),"19",1.14,GOLD)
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
			s.box(x-1.31,2.94,0,x+1.31,3.36,0.07,Shaper.PLAIN,SAND)
		for x in [-21,0,21]:
			if level==0 and (not rear or x==0):
				openings.append([x-1.85,x+1.85,0,2.74])
				for dx in [-1.9,1.9]:
					s.box(x+dx-0.05,0,-0.2,x+dx+0.05,2.81,0.07,Shaper.METAL,FRAME)
			else:
				openings.append([x-1.28,x+1.28,0.87,2.94])
				s.window_s(x-1.28,x+1.28,0.87,2.94,-0.09,GLASS,2)
		openings.sort_custom(func(a,b): return a[0]<b[0])
		s.wall_x(-31,31,-0.1,0.2,0,3.6,openings,Shaper.PLASTER,BASE if level==0 else RED)
		s.pop()
	s.solid_box(-31,-0.18,-25.3,31,0,-10.4,Shaper.FLOOR_TILE,TILE)
	s.solid_box(-31,-0.18,-4,31,0,0,Shaper.FLOOR_TILE,TILE)
	for span in [[-31,-22],[-20,-1],[1,20],[22,31]]:
		s.solid_box(span[0],-0.18,-10.4,span[1],0,-4,Shaper.FLOOR_TILE,TILE)
	for x in [-21,0,21]:
		s.at(x,0,0)
		if level==0:
			s.solid_box(-1,-0.18,-10.4,1,0,-4,Shaper.FLOOR_TILE,TILE)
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
			for span in [[-25.3,-15.3],[-12,0]]:
				s.solid_box(a-0.08,0,span[0],a+0.08,3.42,span[1],Shaper.PLASTER,WHITE)
		var edge: float = side*31
		s.solid_box(edge-0.08,0,-15.3,edge+0.08,3.42,-12,Shaper.PLASTER,RED)
	for x in range(-28,29,4):
		_lamp(s,x,3.32,-13.65)
		if x%8==0:
			_light(floor_node,Vector3(x,2.85,-13.65),6)
	for x in range(-31,32):
		s.box(x,3.39,-15.3,x+0.015,3.42,-12,Shaper.PLAIN,FRAME)
	for j in 4:
		s.box(-31,3.39,-15.3+j*0.825,31,3.42,-15.28+j*0.825,Shaper.PLAIN,FRAME)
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
			s.box(-2.08,1.24,0.09,2.08,1.31,0.11,Shaper.PLAIN,JADE)
			s.box(-1.34,1.44,0.1,-0.97,2.27,0.14,Shaper.PLAIN,TRIM)
			s.solid_box(-1.8,0.72,0.13,1.8,0.79,0.59,Shaper.PLAIN,Color("7595bd"))
			for dx in [-1.65,0,1.65]:
				s.solid_box(dx-0.04,0,0.18,dx+0.04,0.72,0.55,Shaper.METAL,FRAME)
			s.pop()
	floor_node.add_child(s.build("走廊与楼梯"))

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
