extends "res://脚本/校园.gd"
## 原点在新华大街一侧的南界中点。OSM way 1133683969，局部 -Z 指向光华街。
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
	# 临街楼背后的院子、两排横楼及西侧通道。
	_block(-32, -38, 42, 14, 4, "西楼", PI/2)
	_block(33, -38, 42, 14, 4, "东楼", -PI/2)
	_block(12.5, -59, 69, 16, 5, "第一教学楼", 0, true)
	_block(-39, -59, 14, 16, 5, "图书楼")
	_block(12.5, -107, 69, 15, 5, "第二教学楼", 0, true)
	_block(-39, -107, 14, 15, 5, "阅览楼")
	for z in [-59, -107]:
		s.solid_box(-32, 4.8, z - 14, -22, 6, z, Shaper.PLASTER, TRIM)
	_sign(Vector3(9, 7.65, -58.8), "养儒雅之气　求卓雅之学　育博雅之才　铸和雅名校", 0.85, Color("aa3025"))
	for z in [-27, -47, -85, -98]:
		for x in [-17, 25]:
			s.poplar(x, z, s.rnd(7, 10), 65)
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
	for z in range(-272, -198, 4):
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
