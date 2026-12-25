extends "res://脚本/附中外墙.gd"
## 星河高级中学能走进去的单体建筑：科创中心、体育馆、食堂、美育中心礼堂、天文台、生态温室。
## 每座馆的陈设各做一个网格，坐标以建筑中心为原点，走远后不画。

func _queue_halls() -> void:
	var steam := Vector3(220, 0, 130)
	var gym := Vector3(135.5, 0, 139.5)
	for q in [["科创中心", _steam_core, 2001, steam, 80.0], ["科技探索馆", _explore, 77, steam, 60.0], ["学术报告厅", _lecture, 202, steam, 60.0], ["创客空间", _makers, 303, steam, 60.0],
			["笼式足球场", _football, 11, gym, 130.0], ["篮球馆", _basketball, 12, gym, 130.0], ["学生食堂", _canteen, 31, Vector3(295, 0, 265), 95.0],
			["美育中心礼堂", _auditorium, 41, Vector3(220, 0, 257), 110.0], ["天文台", _dome_room, 51, Vector3(302, 0, 118), 70.0], ["生态温室", _greenhouse, 61, Vector3(297, 0, 208), 95.0]]:
		_jobs.append([q[0], q[1], Shaper.new(q[2]), q[3], q[4]])

# 算好的几何体交给主线程：房间进缓存等着复制，场馆直接摆上。
func _place_jobs() -> void:
	for q in _jobs:
		var node := _done(q[2], q[0], q[4])
		if q[3] is Array:
			_rooms[q[3]] = node
			_finish(node, q[3][0], q[3][1], q[3][2])
		else:
			node.position = q[3]
			add_child(node)
	_jobs.clear()

func _north(pos: Vector3, words: String, height: float, color := GOLD) -> void:
	_sign(pos, words, height, color)
	(get_child(-1) as Label3D).rotation.y = PI

func _pane(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, c := TRIM) -> void:
	s.glass(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK)
	s.col(x0, y0, z-0.05, x1, y1, z+0.05)
	for x in [x0, (x0+x1)/2-0.025, x1-0.05]:
		s.box(x, y0, z-0.05, x+0.05, y1, z+0.05, Shaper.METAL, c)
	for y in [y0, y1-0.05]:
		s.box(x0, y, z-0.05, x1, y+0.05, z+0.05, Shaper.METAL, c)

# 外观同 _wing，下面 hollow 层掏空成大厅。doors：第几面墙 -> [起, 止, 高]，0 南 1 东 2 北 3 西。
func _open_wing(s: Shaper, x: float, z: float, w: float, d: float, floors: int, hollow: int, doors: Dictionary) -> void:
	var high := hollow*3.6
	s.at(x, 0, z)
	s.solid_box(-w/2, high, -d/2, w/2, floors*3.6, d/2, Shaper.BRICK, RED)
	s.box(-w/2-0.4, floors*3.6, -d/2-0.4, w/2+0.4, floors*3.6+0.5, d/2+0.4, Shaper.PLASTER, STONE)
	s.box(-w/2-0.22, floors*3.6-0.22, -d/2-0.22, w/2+0.22, floors*3.6, d/2+0.22, Shaper.PLASTER, STONE)
	for i in 4:
		var length := w if i%2==0 else d
		var edge := (d if i%2==0 else w)/2
		var door: Array = doors.get(i, [])
		var gaps := []
		s.at(0, 0, 0, i*PI/2)
		_brickwork(s, length, edge, hollow, floors)
		var plinths := [[-length/2-0.06, length/2+0.06]] if door.is_empty() else [[-length/2-0.06, door[0]-0.1], [door[1]+0.1, length/2+0.06]]
		for q in plinths: s.box(q[0], 0.05, edge, q[1], 0.6, edge+0.06, Shaper.CONCRETE, PLINTH)
		for j in int(length/4):
			var a := j*4-length/2+0.9
			if not door.is_empty() and a+2.25 > door[0] and a < door[1]:
				continue
			gaps.append([a, a+2.25, 1.0, (hollow-1)*3.6+3])
			for k in hollow:
				_pane(s, a, a+2.25, k*3.6+1, k*3.6+3, edge-0.1)
				s.box(a-0.1, k*3.6+0.88, edge, a+2.35, k*3.6+1, edge+0.18, Shaper.PLASTER, STONE)
				s.box(a-0.1, k*3.6+3, edge, a+2.35, k*3.6+3.1, edge+0.12, Shaper.PLASTER, STONE)
				for e in [a-0.1, a+2.25]: s.box(e, k*3.6+1, edge, e+0.1, k*3.6+3, edge+0.09, Shaper.PLASTER, STONE)
				for e in [a, a+2.238]: s.box(e, k*3.6+1, edge-0.25, e+0.012, k*3.6+3, edge-0.15, Shaper.PAINT, LINING)
				if k > 0:
					s.solid_box(a, k*3.6-0.6, edge-0.24, a+2.25, k*3.6+1, edge, Shaper.BRICK, RED, {nz = [Shaper.PLASTER, WHITE]})
		if not door.is_empty():
			gaps.append([door[0], door[1], 0.0, door[2]])
			s.box(door[0]-0.5, door[2], edge, door[1]+0.5, door[2]+0.18, edge+1.8, Shaper.PAINT, STONE)
			s.box(door[0]-0.52, door[2]-0.03, edge+1.74, door[1]+0.52, door[2]+0.21, edge+1.84, Shaper.PAINT, JADE)
			Detail.lit(s, door[0]+0.8, door[2]-0.025, edge+0.8, door[1]-0.8, door[2]-0.005, edge+1.0, Color("fff0d2"), -1.6)
			for a in [door[0], door[1]]:
				s.box(a-0.08, 0, edge-0.26, a+0.08, door[2], edge+0.04, Shaper.METAL, FRAME)
		gaps.sort_custom(func(p, q): return p[0] < q[0])
		s.wall_x(-length/2, length/2, edge-0.12, 0.24, 0, high, gaps, Shaper.BRICK, RED, {nz = [Shaper.PLASTER, WHITE]})
		s.pop()
	s.pop()
	_cap(s, x, floors*3.6+0.5, z, w, d)

# 一段 3.6 米高的楼梯，从 start 朝转过 yaw 的 -Z 方向上；占地长 6.4、宽 2。
func _flight(s: Shaper, start: Vector3, yaw: float) -> void:
	s.at(start.x, start.y, start.z, yaw)
	s.at(0, 0, 4)
	_stairs(s)
	s.pop()
	s.pop()

func _rail(s: Shaper, a: Vector3, b: Vector3, c := WHITE) -> void:
	var length := a.distance_to(b)
	s.at(a.x, a.y, a.z, atan2(a.z-b.z, b.x-a.x))
	s.col(0, 0, -0.04, length, 1.05, 0.04)
	for y in [0.1, 1.02]:
		s.box(0, y, -0.025, length, y+0.05, 0.025, Shaper.METAL, c)
	for i in maxi(1, floori(length/0.16)):
		s.box(i*0.16, 0.1, -0.01, i*0.16+0.02, 1.02, 0.01, Shaper.METAL, c)
	s.pop()

func _halls(s: Shaper) -> void:
	_steam(s)
	_gym(s)
	_open_wing(s, 295, 265, 36, 14, 4, 2, {2: [-12.0, -8.0, 3.0]})
	_north(Vector3(305, 3.75, 257.9), "学 生 食 堂", 0.7)
	_open_wing(s, 220, 257, 80, 18, 5, 3, {2: [-28.0, -24.0, 3.0]})
	_north(Vector3(246, 3.8, 247.9), "美 育 中 心", 0.8)
	_observatory(s)
	_sign(Vector3(286.8, 3.0, 208), "智能化生态实践中心", 0.42, GOLD)
	(get_child(-1) as Node3D).rotation.y = -PI/2

# ───────── 科创教育（STEAM）中心 ─────────
# 一层科技探索馆，二层学术报告厅，再上一层是创客空间和理化生数字化探究实验室。
func _steam(out: Shaper) -> void:
	var o := Vector3(220, 0, 130)
	var inner := {pz = [Shaper.PAINT, WHITE]}
	out.at(o.x, 0, o.z)
	# 正面：中间开门，上层一段真玻璃。
	for side in [-1, 1]:
		out.solid_box(minf(side*5.9, side*13), 0, -7, maxf(side*5.9, side*13), 15, -6.76, Shaper.GLOSS, BLUE, inner)
	out.wall_x(-5.9, 5.9, -6.88, 0.24, 0, 11.7, [[-2, 2, 0, 3]], Shaper.GLOSS, BLUE, inner)
	out.solid_box(-5.9, 14, -7, 5.9, 15, -6.76, Shaper.GLOSS, BLUE, inner)
	_pane(out, -5.9, 5.9, 11.7, 14, -6.9, FRAME)
	out.solid_box(-13, 0, 9.76, 13, 15, 10, Shaper.GLOSS, BLUE, {nz = [Shaper.PAINT, WHITE]})
	out.solid_box(-13, 0, -7, -12.76, 15, 10, Shaper.GLOSS, BLUE, {px = [Shaper.PAINT, WHITE]})
	out.solid_box(12.76, 0, -7, 13, 15, 10, Shaper.GLOSS, BLUE, {nx = [Shaper.PAINT, WHITE]})
	out.solid_box(-13, 14.6, -7, 13, 15, 10, Shaper.PLAIN, BLUE)
	out.at(0, 0, 0, PI)
	_curtain(out, -5.9, 5.9, 0, 15, 7.01, 1.97, 3, [[-2, 2, 0, 3.1], [-5.9, 5.9, 11.7, 14]])
	out.pop()
	out.at(0, 0, 0)
	_curtain(out, -13, 13, 0, 15, 10.01, 2.17, 3)
	out.pop()
	for side: float in [-1.0, 1.0]:
		out.at(0, 0, 1.5, side*PI/2)
		_curtain(out, -8.5, 8.5, 0, 15, 13.01, 2.13, 3)
		out.pop()
	out.box(-13.3, 14.9, -7.2, 13.3, 15.35, 10.3, Shaper.PAINT, TRIM, {py = [Shaper.CONCRETE, Color("7e7d78")]})
	for x in [-2, 2]:
		out.box(x-0.07, 0, -7.2, x+0.07, 3, -6.74, Shaper.METAL, TRIM)
	out.box(-4, 3, -8.6, 4, 3.2, -7, Shaper.METAL, FRAME)
	Detail.lit(out, -1.6, 2.97, -8.2, 1.6, 2.995, -7.9, Color("fff0d2"), -1.6)
	# 两侧玻璃圆塔只做露在墙外的那半圈。
	for x in [-11, 11]:
		for i in 32:
			var a := Vector3(5, 0, 0).rotated(Vector3.UP, i*TAU/32)+Vector3(x, 0, -7)
			var b := Vector3(5, 0, 0).rotated(Vector3.UP, (i+1)*TAU/32)+Vector3(x, 0, -7)
			var m := (a+b)/2
			if absf(m.x) < 13 and m.z > -7:
				continue
			for k in 5: _cell(out, a+Vector3.UP*k*3, b+Vector3.UP*k*3, 3, (m-Vector3(x, 0, -7)).normalized())
			for y in [3, 6, 9, 12, 14.8]:
				out.tube(a+Vector3.UP*y, b+Vector3.UP*y, 0.07, 0.07, 4, Shaper.SATIN_STEEL, PLATE)
			out.tube(a, a+Vector3.UP*15, 0.045, 0.045, 4, Shaper.SATIN_STEEL, PLATE)
		out.tube(Vector3(x, 14.9, -7), Vector3(x, 15.3, -7), 5.15, 5.15, 32, Shaper.PAINT, TRIM, true, Shaper.CONCRETE, Color("7e7d78"))
		out.tube(Vector3(x, 0.05, -7), Vector3(x, 0.4, -7), 5.12, 5.12, 32, Shaper.CONCRETE, PLINTH)
		for i in 8:
			out.at(x, 0, -7, PI/2+(i+0.5)*PI/8)
			out.col(-1, 0, 4.7, 1, 15, 5)
			out.pop()
	out.pop()

func _steam_core(s: Shaper) -> void:
	# 楼板在西南角给楼梯井留空。
	for y in [3.6, 10.8]:
		s.solid_box(-12.76, y-0.2, -6.76, 12.76, y, 5.7, Shaper.PLAIN, WHITE)
		s.solid_box(-4.6, y-0.2, 5.7, 12.76, y, 9.76, Shaper.PLAIN, WHITE)
	s.solid_box(-12.76, 7, 5.7, -11, 7.2, 9.76, Shaper.PLAIN, WHITE)
	_flight(s, Vector3(-11, 0.02, 6.8), -PI/2)
	_flight(s, Vector3(-4.6, 3.6, 8.75), PI/2)
	_flight(s, Vector3(-11, 7.2, 6.8), -PI/2)
	_rail(s, Vector3(-4.6, 10.8, 7.85), Vector3(-4.6, 10.8, 9.7))
	s.box(-12.7, 0.05, 5.82, 12.7, 0.07, 9.7, Shaper.FLOOR_TILE, Color("d3c8b2"))
	for y in [3.6, 10.8]:
		s.box(-4.55, y, 5.82, 12.7, y+0.015, 9.7, Shaper.FLOOR_TILE, Color("d3c8b2"))
	s.wall_x(-12.76, 12.76, 5.7, 0.2, 0, 3.4, [[-2.6, 0.2, 0, 2.6], [8, 10.6, 0, 2.6]], Shaper.PAINT, WHITE)
	s.wall_x(-12.76, 12.76, 5.7, 0.2, 3.6, 10.6, [[9.6, 12.2, 3.6, 6.2]], Shaper.PAINT, WHITE)
	s.wall_x(-12.76, 12.76, 5.7, 0.2, 10.8, 14.6, [[-2.6, -1, 10.8, 13.1], [1, 2.6, 10.8, 13.1], [9.5, 11.1, 10.8, 13.1]], Shaper.PAINT, WHITE)
	for q in [[0, 3.38, -4.55], [3.6, 6.6, -4.55], [10.8, 14.5, -12.7]]:
		_ceiling(s, q[2], 5.82, 12.7, 9.7, q[1])
		for x in [-8, 1, 9]:
			_shine(s, x, q[0]+2.6, 7.7, 8)
	for q in [["1F  科技探索馆", 0], ["2F  学术报告厅", 3.6], ["3F  创客空间 · 理化生数字化探究实验室", 10.8]]:
		s.at(3.5, q[1], 9.72, PI)
		_say(s, 0, 1.9, 0, q[0], 0.34, Color("245a9c"))
		s.pop()

func _curve_table(s: Shaper, x: float, z: float, yaw: float, trim: Color) -> void:
	s.at(x, 0, z, yaw)
	for i in 10:
		var a := -0.75+i*0.15
		var p := []
		for q in [[a, 2.2], [a, 3.1], [a+0.15, 3.1], [a+0.15, 2.2]]:
			p.append(Vector3(sin(q[0])*q[1], 0, cos(q[0])*q[1]-2.65))
		var from := _count(s)
		for q in [[0.78, 0.82, 1.05, Shaper.GLOW, trim], [0.06, 0.78, 1.0, Shaper.GLOSS, Color("dfe6ec")], [0.82, 0.88, 1.04, Shaper.GLOSS, WHITE]]:
			var grow := Vector3(q[2], 1, q[2])
			s.hexa(p.map(func(v): return v*grow+Vector3.UP*q[0])+p.map(func(v): return v*grow+Vector3.UP*q[1]), q[3], q[4])
			if q[3] == Shaper.GLOW:
				_ignite(s, from)
	s.col(-2, 0, -0.75, 2, 0.88, 0.45)
	s.pop()

func _bubble(s: Shaper, x: float, y: float, z: float, r: float, c: Color) -> void:
	s.tube(Vector3(x, y, z), Vector3(x, y+0.05, z), r*1.25, r*1.2, 28, Shaper.GLOSS, c, true)
	s.tube(Vector3(x, y+0.05, z), Vector3(x, y+0.07, z), r*0.9, r*0.85, 28, Shaper.GLOSS, DARK, true)
	for i in 7:
		s.ell(Vector3(x+cos(i*2.4)*r*0.1*i, y+0.12, z+sin(i*2.4)*r*0.1*i), Vector3.ONE*0.035, 8, 5, Shaper.CHROME, TRIM)
	for j in 5:
		for i in 20:
			var p := []
			for q in [[i, j], [i+1, j], [i+1, j+1], [i, j+1]]:
				var a: float = q[0]*TAU/20
				var b: float = q[1]*PI/10
				p.append(Vector3(x+cos(a)*cos(b)*r, y+0.06+sin(b)*r, z+sin(a)*cos(b)*r))
			s.glass(p[0], p[1], p[2], p[3], ((p[0]+p[2])/2-Vector3(x, y, z)).normalized())

func _explore(s: Shaper) -> void:
	var sky := Color("2f7dff")
	s.box(-12.7, 0.05, -6.7, 12.7, 0.075, 5.6, Shaper.FLOOR_TILE, Color("3a5d86"))
	_grille(s, -12.7, -6.7, 12.7, 5.6, 3.39)
	# 弯曲的蓝色灯带。
	for k in 3:
		var line: Array = []
		for i in 41:
			var x := -12+i*0.6
			line.append(Vector3(x, 3.16, -3.6+k*3.2+1.1*sin(x*0.35+k)))
		var from := _count(s)
		s.path(line, 0.035, 5, Shaper.GLOW, sky)
		_ignite(s, from)
	for q in [[-12.72, PI/2, "科技开创未来"], [12.72, -PI/2, "探索 · 发现 · 创造"]]:
		s.at(q[0], 0, -0.55, q[1])
		s.box(-6, 0.1, 0, 6, 3.2, 0.05, Shaper.GLOSS, Color("1c4e94"))
		_lit(s, -5.6, 0.7, 5.6, 2.9, 0.055, Color("235fb5"), 0.55)
		for i in 26:
			var x := -5.4+i*0.42
			_lit(s, x, 1.3+0.5*sin(i*0.5), x+0.3, 1.36+0.5*sin(i*0.5), 0.06, Color("5fc0ff"), 1.0)
		_say(s, 0, 2.2, 0.08, q[2], 0.55)
		s.pop()
	# 圆柱包着灯箱，顶上一圈亮边。
	for x in [-6.5, 6.5]:
		s.tube(Vector3(x, 0, -0.6), Vector3(x, 3.3, -0.6), 0.5, 0.5, 24, Shaper.GLOSS, Color("2c66b0"))
		s.tube(Vector3(x, 2.75, -0.6), Vector3(x, 3.1, -0.6), 0.75, 1.5, 28, Shaper.GLOSS, Color("dbe7f2"), true)
		var from := _count(s)
		s.tube(Vector3(x, 2.72, -0.6), Vector3(x, 2.76, -0.6), 0.8, 0.8, 28, Shaper.GLOW, sky)
		_ignite(s, from)
		s.col(x-0.45, 0, -1.05, x+0.45, 3.3, -0.15)
	_curve_table(s, -9, -3.6, 0.5, sky)
	_bubble(s, -9, 0.88, -3.7, 0.5, Color("e79a2c"))
	_curve_table(s, 9, -3.6, -0.5, sky)
	_bubble(s, 9, 0.88, -3.7, 0.5, Color("e79a2c"))
	_curve_table(s, -4.2, 2.4, PI, Color("f0a030"))
	_curve_table(s, 4, 2.4, 2.7, Color("f0a030"))
	for q in [[-4.8, 2.4], [-3.7, 2.4], [3.4, 2.5]]:
		s.box(q[0]-0.28, 0.88, q[1]-0.2, q[0]+0.28, 1.08, q[1]+0.2, Shaper.GLOSS, Color("e8b92c"))
		s.box(q[0]-0.28, 1.08, q[1]+0.16, q[0]+0.28, 1.45, q[1]+0.2, Shaper.GLOSS, DARK)
	_bubble(s, 4.6, 0.88, 2.4, 0.3, Color("e79a2c"))
	# 橙色操作台上的等离子球，红色拱形展架。
	s.solid_box(-11.8, 0, 1.6, -10.6, 0.9, 3.6, Shaper.GLOSS, Color("e8742c"))
	var orb := _count(s)
	s.ell(Vector3(-11.2, 1.25, 2.6), Vector3.ONE*0.32, 18, 12, Shaper.GLOW, Color("b06cff"))
	_ignite(s, orb)
	var arch: Array = []
	for i in 17:
		arch.append(Vector3(10.6+0.75*cos(i*PI/16), 0.9+1.2*sin(i*PI/16), 2.6))
	s.path(arch, 0.1, 8, Shaper.GLOSS, Color("d8281f"))
	s.solid_box(9.6, 0, 2.1, 11.6, 0.9, 3.1, Shaper.GLOSS, WHITE)
	for i in 5:
		s.ell(Vector3(10.1+i*0.25, 1.15+0.2*(i%2), 2.6), Vector3.ONE*0.07, 10, 7, Shaper.CHROME, TRIM)
	for q in [[-9, -3], [0, -4], [9, -3], [-5, 3], [5, 3]]:
		_shine(s, q[0], 2.6, q[1], 7, Color("a9ccff"), 1.2)

func _podium(s: Shaper, x: float, y: float, z: float, yaw: float) -> void:
	s.at(x, y, z, yaw)
	s.solid_box(-0.45, 0, -0.28, 0.45, 1.05, 0.28, Shaper.WOOD, Color("6a231b"))
	s.hexa([Vector3(-0.6, 1.02, -0.4), Vector3(0.6, 1.02, -0.4), Vector3(0.6, 1.02, 0.36), Vector3(-0.6, 1.02, 0.36), Vector3(-0.6, 1.22, -0.4), Vector3(0.6, 1.22, -0.4), Vector3(0.6, 1.1, 0.36), Vector3(-0.6, 1.1, 0.36)], Shaper.GLOSS, Color("7d2a20"))
	_say(s, 0, 0.75, 0.3, "星河高级中学", 0.072, GOLD)
	s.tube(Vector3(0.1, 1.15, -0.2), Vector3(0.05, 1.5, 0.02), 0.008, 0.008, 5, Shaper.METAL, DARK)
	s.pop()

func _lecture(s: Shaper) -> void:
	var wood := Color("9a5f35")
	s.at(0, 3.6, 0)
	s.box(-12.7, 0, -6.7, 12.7, 0.015, 5.6, Shaper.FLOOR_TILE, Color("b9ab97"))
	# 木饰面墙到顶，后墙留出门；白色叠级吊顶。
	for i in 23:
		var x := -12.6+i*1.1
		s.box(x, 0, -6.74, x+1.06, 4.9, -6.7, Shaper.WOOD, s.vary(wood, 0.06))
		s.box(x, 2.62 if x+1.06 > 9.6 and x < 12.2 else 0.0, 5.56, x+1.06, 4.9, 5.6, Shaper.WOOD, s.vary(wood, 0.06))
	s.box(12.7, 0, -6.7, 12.74, 4.9, 5.6, Shaper.WOOD, wood)
	s.box(-12.7, 4.9, -6.7, 12.7, 4.95, 5.6, Shaper.PAINT, WHITE)
	for i in 5:
		s.box(-7.4+i*4, 4.6, -6.7, -6.9+i*4, 4.9, 5.6, Shaper.PAINT, Color("e9e4d8"))
		for j in 5:
			_lamp_panel(s, -9.1+i*4, -5.4+j*2.3, 0.9, 0.35, 4.88, Color("fff0d8"))
	# 讲台、背景屏和金色幕布。
	s.solid_box(-12.7, 0, -6.7, -9.2, 0.32, 5.6, Shaper.PLANK, MAPLE)
	s.at(-12.7, 0.32, -0.55, PI/2)
	s.box(-5.2, 0.3, 0, 5.2, 3.5, 0.1, Shaper.GLOSS, DARK)
	_lit(s, -5.1, 0.4, 5.1, 3.4, 0.105, Color("2b62bd"))
	_say(s, 0, 2.35, 0.13, "书院西街10号学术讲座", 0.62)
	_say(s, 0, 1.45, 0.13, "星河高级中学科创中心学术报告厅", 0.3)
	s.box(-6, 3.75, 0, 6, 4.3, 0.1, Shaper.PLAIN, DARK)
	_say(s, 0, 4.02, 0.12, "星 河 高 级 中 学", 0.36, Color("ff4b30"))
	_drape(s, -6.1, -5.2, 0, 3.75, 0.15, GILT)
	_drape(s, 5.2, 6.1, 0, 3.75, 0.15, GILT)
	s.pop()
	s.solid_box(-11.3, 0.32, -2.6, -10.7, 1.08, 2.4, Shaper.WOOD, Color("5a2a1e"))
	s.at(0, 0.32, 0)
	for i in 5:
		_chair(s, -11.7, -2+i*1.0, PI/2, Color("5a3a2a"), true)
	s.pop()
	_podium(s, -10, 0.32, 4.2, PI/2)
	# 一排排红棕长桌，米色软椅，中间和两边留走道。
	for row in 15:
		var x := -6.6+row*1.2
		for side in [-1, 1]:
			var z0: float = -5.4 if side < 0 else 0.3
			s.box(x-0.2, 0, z0, x-0.14, 0.72, z0+4.1, Shaper.WOOD, Color("5f2c20"))
			s.box(x-0.22, 0.72, z0-0.04, x+0.2, 0.76, z0+4.14, Shaper.WOOD, Color("74382a"))
			s.col(x-0.2, 0, z0, x+0.72, 0.8, z0+4.1)
			for i in 7:
				var z := z0+0.3+i*0.585
				s.box(x+0.28, 0.4, z-0.24, x+0.68, 0.47, z+0.24, Shaper.CLOTH, Color("c8ae87"))
				s.box(x+0.64, 0.47, z-0.25, x+0.71, 0.96, z+0.25, Shaper.WOOD, Color("74382a"), {nx = [Shaper.CLOTH, Color("c8ae87")]})
				s.box(x+0.44, 0, z-0.2, x+0.5, 0.4, z+0.2, Shaper.METAL, DARK)
			if side > 0 and row%2 == 0:
				s.at(x+0.715, 0, z0+2.05, PI/2)
				_say(s, 0, 0.75, 0, "%02d" % (row+1), 0.12, Color("7fd8ff"))
				s.pop()
	# 吊屏朝着后排。
	for x in [-5, 3]:
		for z in [-4.6, 3.6]:
			s.at(x, 3.4, z, PI/2)
			s.box(-0.6, 0, 0, 0.6, 0.7, 0.06, Shaper.GLOSS, DARK)
			_lit(s, -0.56, 0.04, 0.56, 0.66, 0.065, Color("2b62bd"), 0.6)
			s.box(-0.02, 0.7, 0, 0.02, 1.5, 0.04, Shaper.METAL, FRAME)
			s.pop()
	for x in [-9, -2, 5, 11]:
		for z in [-3, 2]:
			_shine(s, x, 3.7, z, 7.5, Color("ffe9c8"), 1.0)
	s.pop()

func _makers(s: Shaper) -> void:
	s.at(0, 10.8, 0)
	s.solid_box(-0.1, 0, -6.76, 0.1, 3.7, 5.6, Shaper.PAINT, WHITE)
	s.box(-12.7, 0, -6.7, -0.1, 0.015, 5.6, Shaper.FLOOR_TILE, Color("d3c8b2"))
	s.box(0.1, 0, -6.7, 12.7, 0.015, 5.6, Shaper.FLOOR_TILE, Color("7f93a8"))
	_ceiling(s, -12.7, -6.7, -0.1, 5.6, 3.69)
	_grille(s, 0.1, -6.7, 12.7, 5.6, 3.69)
	# 西间：数字化探究实验室，深绿台面配传感器和平板。
	s.at(-12.72, 0, -0.55, PI/2)
	_screen(s, -2, 1.1, 2, 2.7, Color("e3edf5"), "理化生数字化探究实验室", 0.3, Color("245a9c"))
	s.pop()
	for i in 4:
		for side in [-1, 1]:
			var x := -10+i*2.5
			var z: float = -0.6+side*2.4
			_lab_bench(s, x, z, 1.6)
			s.at(x, 0.83, z)
			s.box(-0.3, 0, -0.25, -0.05, 0.02, 0.25, Shaper.GLOSS, DARK)
			s.box(0.1, 0, -1.2, 0.25, 0.12, -0.9, Shaper.GLOSS, Color("2c6fb0"))
			s.tube(Vector3(0.18, 0, 0.9), Vector3(0.18, 0.5, 0.9), 0.012, 0.012, 6, Shaper.CHROME, TRIM)
			s.tube(Vector3(0.05, 0.12, 0.9), Vector3(0.05, 0.24, 0.9), 0.05, 0.05, 10, Shaper.GLOSS, CRYSTAL[(i+side+4)%4], true)
			s.pop()
	# 东间：创客空间。3D 打印机和小车机器人。
	s.at(12.72, 0, -0.55, -PI/2)
	s.box(-5.8, 0, 0, 5.8, 3.3, 0.04, Shaper.PAINT, Color("1f5c8f"))
	_say(s, 0, 2.6, 0.06, "创 客 空 间", 0.5)
	s.solid_box(-5, 0, 0.04, 5, 0.82, 0.6, Shaper.GLOSS, WHITE)
	for i in 5:
		var x := -4+i*2.0
		for a in [-0.3, 0.26]:
			s.box(x+a, 0.82, 0.1, x+a+0.04, 1.4, 0.14, Shaper.METAL, DARK)
			s.box(x+a, 0.82, 0.5, x+a+0.04, 1.4, 0.54, Shaper.METAL, DARK)
		s.box(x-0.3, 1.36, 0.1, x+0.3, 1.42, 0.54, Shaper.GLOSS, Color("e8742c"))
		s.box(x-0.22, 0.88, 0.16, x+0.22, 0.9, 0.48, Shaper.METAL, STEEL)
		_solid(s, x, 0.9, 0.32, 0.24, i)
	s.pop()
	for i in 3:
		for side in [-1, 1]:
			var x := 2.6+i*3.0
			var z: float = -0.6+side*2.6
			_table(s, x-0.7, z-1.3, x+0.7, z+1.3, 0.76, WHITE, Color("e8a12c"))
			for q in [[-1, -0.5, PI/2], [-1, 0.6, PI/2], [1, -0.5, -PI/2], [1, 0.6, -PI/2]]:
				_chair(s, x+q[0], z+q[1], q[2], [Color("e8742c"), JADE, SEAT][i])
			s.box(x-0.16, 0.8, z-0.1, x+0.16, 0.87, z+0.12, Shaper.GLOSS, CRYSTAL[(i+side+1)%4])
			for a in [-0.12, 0.12]:
				for b in [-0.12, 0.14]:
					s.tube(Vector3(x+a, 0.8, z+b-0.02), Vector3(x+a, 0.8, z+b+0.02), 0.045, 0.045, 10, Shaper.PLAIN, DARK, true)
			s.tube(Vector3(x, 0.87, z), Vector3(x+0.05, 1.05, z), 0.02, 0.015, 6, Shaper.CHROME, TRIM)
	for x in [-9, -3.5, 4, 9.5]:
		_shine(s, x, 3, -0.6, 8, Color("ffe4bd"), 0.8)
	s.pop()

# ───────── 体育馆：一层室内笼式足球场，二层篮球馆 ─────────
func _gym(out: Shaper) -> void:
	var gaps := []
	for j in 11:
		gaps.append([103+j*6.8, 108+j*6.8, 10.0, 14.2])
	out.wall_z(101, 178, 119.12, 0.24, 0, 16, gaps, Shaper.PLASTER, TRIM, {px = [Shaper.PAINT, WHITE]})
	out.wall_z(101, 178, 151.88, 0.24, 0, 16, [[169.5, 173.5, 0, 3]], Shaper.PLASTER, TRIM, {nx = [Shaper.PAINT, WHITE]})
	out.solid_box(119, 0, 101, 152, 16, 101.24, Shaper.PLASTER, TRIM, {pz = [Shaper.PAINT, WHITE]})
	out.solid_box(119, 0, 177.76, 152, 16, 178, Shaper.PLASTER, TRIM, {nz = [Shaper.PAINT, WHITE]})
	out.solid_box(116, 16, 99, 154, 16.6, 180, Shaper.PAINT, TRIM)
	# 金属拱屋面，隔一跨一条采光带；两头封山花
	var rise := func(k: int) -> float: return 16.6+2.6*sin(k*PI/14)
	for k in 14:
		var a := 116+k*38.0/14
		var b := a+38.0/14
		var n := Vector3(-(rise.call(k+1)-rise.call(k)), b-a, 0).normalized()
		out.quad(Vector3(a, rise.call(k), 99), Vector3(b, rise.call(k+1), 99), Vector3(b, rise.call(k+1), 180), Vector3(a, rise.call(k), 180), n, Shaper.CORRUGATED, Color("8b979c"))
		for z in [99.0, 180.0]: out.quad(Vector3(a, 16.6, z), Vector3(b, 16.6, z), Vector3(b, rise.call(k+1), z), Vector3(a, rise.call(k), z), Vector3.FORWARD if z == 99 else Vector3.BACK, Shaper.PAINT, TRIM)
		if k in [3, 4, 9, 10]:
			for i in 9: out.quad(Vector3(a, rise.call(k), 103+i*8.4)+n*0.04, Vector3(b, rise.call(k+1), 103+i*8.4)+n*0.04, Vector3(b, rise.call(k+1), 107+i*8.4)+n*0.04, Vector3(a, rise.call(k), 107+i*8.4)+n*0.04, n, Shaper.GLOSS, Color("5b7482"))
	# 勒脚、蓝灰腰带、东墙的竖线条，免得几十米白墙光秃秃
	for q in [[118.94, 100.94, 119, 178.06], [118.94, 100.94, 152.06, 101], [118.94, 178, 152.06, 178.06], [152, 100.94, 152.06, 169.4], [152, 173.6, 152.06, 178.06]]:
		out.box(q[0], 0.05, q[1], q[2], 1.0, q[3], Shaper.CONCRETE, PLINTH)
	for q in [[118.95, 100.95, 119, 178.05], [118.95, 100.95, 152.05, 101], [118.95, 178, 152.05, 178.05], [152, 100.95, 152.05, 178.05]]:
		out.box(q[0], 8.7, q[1], q[2], 9.5, q[3], Shaper.PAINT, BLUE)
	for i in 11:
		var z := 104+i*7.0
		if z > 167 and z < 176: continue
		out.box(152, 1, z-0.25, 152.3, 16, z+0.25, Shaper.PLASTER, STONE)
		if i < 9:
			out.at(152, 0, z+3.5, PI/2)
			_sham(out, -1.6, 1.6, 11, 14, 0)
			out.pop()
	for side in [[101.0, PI], [178.0, 0.0]]:
		out.at(135.5, 0, side[0], side[1])
		for i in 4: _sham(out, -13.5+i*7.6, -10.3+i*7.6, 11, 14, 0)
		out.pop()
	out.box(113, 3.1, 99, 119, 3.4, 180, Shaper.METAL, JADE)
	out.box(152, 3, 168.5, 154.4, 3.2, 174.5, Shaper.METAL, JADE)
	for z in [169.5, 173.5]:
		out.box(151.7, 0, z-0.08, 152.05, 3, z+0.08, Shaper.METAL, FRAME)
	for j in 11:
		out.at(119, 0, 105.5+j*6.8, -PI/2)
		_sham(out, -2.5, -0.1, 4, 8.2, 0)
		_sham(out, 0.1, 2.5, 4, 8.2, 0)
		out.pop()
		out.at(119.1, 0, 105.5+j*6.8, PI/2)
		_pane(out, -2.5, 2.5, 10, 14.2, 0, FRAME)
		out.pop()
		for y in [10]:
			for k in 6:
				out.box(118.7, y+k*0.7, 103+j*6.8, 119, y+k*0.7+0.14, 108+j*6.8, Shaper.METAL, TRIM)
	_sign(Vector3(152.1, 4.1, 171.5), "体 育 馆", 1.0, GOLD)
	(get_child(-1) as Node3D).rotation.y = PI/2

func _athlete(s: Shaper, size: float, pose: int, c: Color) -> void:
	s.push(Transform3D(Basis.from_scale(Vector3(size, size, 0.12)), Vector3.ZERO))
	var joints: Array = [
		[Vector3(0.05, 1.32, 0), Vector3(0, 0.82, 0), Vector3(0.36, 0.6, 0), Vector3(0.3, 0.12, 0), Vector3(-0.28, 0.5, 0), Vector3(-0.62, 0.42, 0), Vector3(0.4, 1.12, 0), Vector3(0.55, 1.36, 0), Vector3(-0.3, 1.1, 0), Vector3(-0.42, 0.86, 0)],
		[Vector3(-0.05, 1.32, 0), Vector3(0, 0.82, 0), Vector3(0.28, 0.46, 0), Vector3(0.66, 0.32, 0), Vector3(-0.12, 0.42, 0), Vector3(-0.22, 0, 0), Vector3(0.34, 1.36, 0), Vector3(0.6, 1.5, 0), Vector3(-0.38, 1.06, 0), Vector3(-0.6, 1.26, 0)]][pose%2]
	for q in [[0, 1, 0.13, 0.1], [1, 2, 0.1, 0.075], [2, 3, 0.07, 0.045], [1, 4, 0.1, 0.075], [4, 5, 0.07, 0.045], [0, 6, 0.065, 0.05], [6, 7, 0.05, 0.035], [0, 8, 0.065, 0.05], [8, 9, 0.05, 0.035]]:
		s.tube(joints[q[0]], joints[q[1]], q[2], q[3], 8, Shaper.PLAIN, c, true)
		s.ell(joints[q[1]], Vector3.ONE*q[3], 8, 5, Shaper.PLAIN, c)
	s.ell(joints[0]+Vector3(0.02, 0.24, 0), Vector3(0.11, 0.14, 0.11), 10, 7, Shaper.PLAIN, c)
	s.ell(Vector3(0.8, 0.1+0.1*(pose%2), 0), Vector3.ONE*0.1, 10, 7, Shaper.PLAIN, c)
	s.pop()

func _football(s: Shaper) -> void:
	var y := 0.085
	s.box(-16.2, 0.055, -38.2, 13, 0.08, 27.3, Shaper.PLAIN, Color("4c8a3c"))
	for i in 9:
		s.box(-16.2, 0.08, -38.2+i*7.4, 13, 0.083, -34.5+i*7.4, Shaper.PLAIN, Color("437c36"))
	for q in [[-15, -36.5, 11.5, -36.5], [-15, 25.5, 11.5, 25.5], [-15, -36.5, -15, 25.5], [11.5, -36.5, 11.5, 25.5], [-15, -5.5, 11.5, -5.5]]:
		s.box(q[0]-0.05, y, q[1]-0.05, q[2]+0.05, y+0.012, q[3]+0.05, Shaper.PLAIN, WHITE)
	for q in [[-1.75, -5.5, 3.5, 0.0, TAU], [-1.75, -36.5, 7.0, 0.0, PI], [-1.75, 25.5, 7.0, PI, TAU]]:
		var ring: Array = []
		for i in 41:
			var a: float = lerpf(q[3], q[4], i/40.0)
			ring.append(Vector3(q[0]+q[2]*cos(a), y, q[1]+q[2]*sin(a)))
		s.path(ring, 0.04, 4, Shaper.PLAIN, WHITE)
	for side in [-1, 1]:
		var z: float = -5.5+side*31.0
		for x in [-3.3, -0.2]:
			s.solid_box(x-0.05, 0, z-0.05, x+0.05, 2.1, z+0.05, Shaper.METAL, WHITE)
			s.tube(Vector3(x, 2.1, z), Vector3(x, 0.1, z+side*1.1), 0.03, 0.03, 6, Shaper.METAL, WHITE)
		s.box(-3.35, 2.05, z-0.05, -0.15, 2.15, z+0.05, Shaper.METAL, WHITE)
		for i in 15:
			s.tube(Vector3(-3.3+i*0.22, 2.05, z), Vector3(-3.3+i*0.22, 0.1, z+side*1.1), 0.006, 0.006, 4, Shaper.PLAIN, WHITE)
	# 东侧看台：米色软包墙、蓝条、白栏杆和白柱，墙上是灰色球员剪影。
	s.solid_box(13, 0, -38.2, 16.26, 3.3, 27.3, Shaper.PAINT, Color("c9b183"))
	for i in 32:
		s.box(12.98, 0.1, -38.1+i*2.05, 13, 3.2, -38.06+i*2.05, Shaper.PLAIN, Color("a88f62"))
	s.box(12.96, 3.3, -38.2, 13.06, 3.75, 27.3, Shaper.PLAIN, Color("2f67ad"))
	_rail(s, Vector3(13.05, 3.5, -38.2), Vector3(13.05, 3.5, 27.2))
	for i in 9:
		var z := -37+i*7.9
		s.solid_box(13.2, 0, z-0.3, 13.8, 6.9, z+0.3, Shaper.PAINT, WHITE)
		s.box(12.9, 0.1, z-0.35, 13, 1.6, z+0.35, Shaper.CLOTH, Color("4d5658"))
	for i in 14:
		s.at(16.24, 4.3, -35+i*4.5, -PI/2)
		_athlete(s, 1.3, i, Color("8c949b"))
		s.pop()
	# 另外两面木色吸音板。
	for i in 30:
		s.box(-16.26, 0.1, -38.1+i*2.18, -16.2, 4, -36+i*2.18, Shaper.PAINT, s.vary(Color("c2a878"), 0.04))
	for i in 13:
		s.box(-16.2+i*2.25, 0.1, -38.26, -14+i*2.25, 4, -38.2, Shaper.PAINT, s.vary(Color("c2a878"), 0.04))
	s.wall_x(-16.26, 16.26, 27.5, 0.24, 0, 6.9, [[4, 7, 0, 2.8]], Shaper.PAINT, WHITE)
	# 二层楼板，给楼梯留洞。
	for q in [[-16.26, -38.26, 16.26, 34.9], [-16.26, 37.1, 16.26, 38.26], [-16.26, 34.9, -3.8, 37.1], [11, 34.9, 16.26, 37.1]]:
		s.solid_box(q[0], 6.9, q[1], q[2], 7.2, q[3], Shaper.BOARD, Color("b98a58"), {ny = [Shaper.PLAIN, Color("2a2f35")]})
	for i in 109:
		s.box(-16.2, 6.72, -38.1+i*0.6, 13, 6.88, -37.95+i*0.6, Shaper.PLAIN, Color("2d3238"))
	for i in 7:
		for j in 16:
			_lamp_panel(s, -14.6+i*4, -36+j*4, 1.3, 0.16, 6.7)
	for z in [-30, -18, -6, 6, 18]:
		for x in [-8, 4]:
			_shine(s, x, 5.6, z, 13, Color("f3f8ff"), 1.3)
	# 门厅和上二层的楼梯。
	s.box(-16.2, 0.055, 27.7, 16.2, 0.08, 38.2, Shaper.FLOOR_TILE, Color("d3c8b2"))
	_flight(s, Vector3(10.5, 0.03, 36), PI/2)
	s.solid_box(2.6, 3.42, 35, 4.1, 3.6, 37, Shaper.CONCRETE, TRIM)
	_flight(s, Vector3(2.6, 3.6, 36), PI/2)
	for z in [35.02, 36.98]:
		_rail(s, Vector3(2.6, 3.6, z), Vector3(4.1, 3.6, z))
	s.at(12.5, 0, 38.2, PI)
	_say(s, 0, 2.3, 0, "一层  笼式足球场\n二层  篮球馆", 0.4, Color("2f67ad"))
	s.pop()
	for x in [-9, 1, 11]:
		_shine(s, x, 4.6, 32, 9)

func _basketball(s: Shaper) -> void:
	s.at(0, 7.2, 0)
	# 场边一圈蓝色缓冲带，中间才是枫木地板
	s.box(-16.2, 0, -38.2, 13.1, 0.006, 27.4, Shaper.BOARD, Color("b98a58"))
	for z in [-21.5, 10.5]:
		s.box(-10.4, 0.006, z-15.4, 7.4, 0.008, z+15.4, Shaper.PAINT, Color("41647d"))
		s.box(-9.1, 0.008, z-14.1, 6.1, 0.0095, z+14.1, Shaper.BOARD, Color("cfa169"))
		s.at(-1.5, 0.01, z, PI/2)
		_court(s)
		s.pop()
	# 东侧蓝色座椅，墙上一排剪影。
	for row in 3:
		s.solid_box(13.2+row*1.0, 0, -36, 14.2+row*1.0, 0.35+row*0.35, 27, Shaper.CONCRETE, STONE)
		for i in 84:
			var x := 13.5+row*1.0
			var y := 0.35+row*0.35
			var dye := Color("44749a") if i%12 > 1 else Color("c9cfd0")
			var a := -35.6+i*0.74
			s.box(x, y+0.05, a, x+0.42, y+0.1, a+0.5, Shaper.PAINT, dye)
			s.hexa([Vector3(x+0.38, y+0.1, a), Vector3(x+0.43, y+0.1, a), Vector3(x+0.43, y+0.1, a+0.5), Vector3(x+0.38, y+0.1, a+0.5), Vector3(x+0.45, y+0.42, a+0.03), Vector3(x+0.49, y+0.42, a+0.03), Vector3(x+0.49, y+0.42, a+0.47), Vector3(x+0.45, y+0.42, a+0.47)], Shaper.PAINT, dye)
	for i in 14:
		s.at(16.24, 3.4, -35+i*4.8, -PI/2)
		_athlete(s, 1.6, i+1, Color("8c949b"))
		s.pop()
	for i in 34:
		for z in [-38.24, 38.2]:
			s.box(-16.2+i*0.95, 0, z, -15.3+i*0.95, 4, z+0.04, Shaper.WOOD, s.vary(MAPLE, 0.05))
	for q in [[-3.8, 34.9, 11, 34.9], [11, 34.9, 11, 37.1], [-3.8, 37.1, 11, 37.1]]:
		_rail(s, Vector3(q[0], 0, q[1]), Vector3(q[2], 0, q[3]))
	# 拱形屋面和钢桁架。
	var rise := func(x: float) -> float: return 8.65-0.0042*x*x
	for i in 12:
		var a := -16.26+i*2.71
		var b := a+2.71
		s.quad(Vector3(a, rise.call(a), -38.2), Vector3(b, rise.call(b), -38.2), Vector3(b, rise.call(b), 38.2), Vector3(a, rise.call(a), 38.2), Vector3.DOWN, Shaper.CORRUGATED, Color("d9dcda"))
	for j in 13:
		var top: Array = []
		for i in 13:
			var a := -16.26+i*2.71
			top.append(Vector3(a, rise.call(a)-0.1, -36+j*6))
		var low := top.map(func(v): return v-Vector3.UP*0.55)
		s.path(top, 0.05, 6, Shaper.METAL, WHITE)
		s.path(low, 0.05, 6, Shaper.METAL, WHITE)
		for i in 12:
			s.tube(top[i], low[i+1], 0.025, 0.025, 5, Shaper.METAL, WHITE)
		for x in [-10, -4, 2, 8]:
			var from := _count(s)
			s.tube(Vector3(x, 7.2, -33+j*6), Vector3(x, 7.4, -33+j*6), 0.3, 0.14, 14, Shaper.GLOW, WHITE, true)
			_ignite(s, from)
	for z in [-31, -19, -7, 5, 17, 31]:
		for x in [-8, 5]:
			_shine(s, x, 6, z, 14, Color("fff0d2"), 1.3)
	s.pop()

# ───────── 食堂：两层通高，白柱蓝色吉祥结，金线吊顶 ─────────
func _knot(s: Shaper, y: float, size: float) -> void:
	for i in 3:
		var k := size*(1-i*0.3)
		s.push(Transform3D(Basis(Vector3.BACK, PI/4), Vector3(0, y, 0)))
		for q in [[-k, -k, k, -k], [-k, k, k, k], [-k, -k, -k, k], [k, -k, k, k]]:
			s.box(q[0]-0.02, q[1]-0.02, 0, q[2]+0.02, q[3]+0.02, 0.02, Shaper.PLAIN, Color("2a74c0"))
		s.pop()

func _chandelier(s: Shaper, x: float, y: float, z: float) -> void:
	s.tube(Vector3(x, y, z), Vector3(x, y-0.7, z), 0.03, 0.03, 6, Shaper.METAL, GILT)
	for ring in 2:
		var n := 10-ring*4
		for i in n:
			var d := Vector3(cos(i*TAU/n), 0, sin(i*TAU/n))*(0.85-ring*0.35)
			var c := Vector3(x, y-0.85+ring*0.32, z)
			s.path([c-Vector3.UP*0.15, c+d*0.55-Vector3.UP*0.22, c+d], 0.02, 5, Shaper.METAL, GILT)
			var from := _count(s)
			s.tube(c+d, c+d+Vector3.UP*0.16, 0.05, 0.09, 8, Shaper.GLOW, Color("ffdfa0"), true)
			_ignite(s, from)

# 连体不锈钢餐桌，四个红圆凳。
func _diner(s: Shaper, x: float, z: float) -> void:
	s.col(x-0.65, 0, z-0.75, x+0.65, 0.76, z+0.75)
	s.box(x-0.65, 0.73, z-0.34, x+0.65, 0.76, z+0.34, Shaper.GLOSS, Color("d5d3c9"))
	s.box(x-0.67, 0.715, z-0.36, x+0.67, 0.735, z+0.36, Shaper.SATIN_STEEL, STEEL)
	# 有的桌上还放着餐盘：不锈钢托盘、米饭、两格菜、一碗汤、一双筷子
	for side in [-1, 1]:
		for a in [-0.17, 0.17]:
			if s.rf() < 0.8: continue
			var o := Vector3(x+side*0.33, 0.76, z+a)
			s.box(o.x-0.17, o.y, o.z-0.13, o.x+0.17, o.y+0.018, o.z+0.13, Shaper.SATIN_STEEL, STEEL)
			s.ell(o+Vector3(-0.08, 0.02, 0.05), Vector3(0.055, 0.03, 0.05), 8, 4, Shaper.PLAIN, Color("e8e6dc"))
			s.ell(o+Vector3(0.05, 0.018, 0.06), Vector3(0.06, 0.018, 0.045), 8, 4, Shaper.PLAIN, s.vary(Color("6d8a3f"), 0.15))
			s.ell(o+Vector3(0.05, 0.018, -0.05), Vector3(0.06, 0.02, 0.045), 8, 4, Shaper.PLAIN, s.vary(Color("9c4f30"), 0.15))
			s.lathe(o+Vector3(-0.09, 0.018, -0.06), [[0.025, 0.0], [0.05, 0.04]], 10, Shaper.CERAMIC, WHITE)
	for side in [-1, 1]:
		s.tube(Vector3(x+side*0.4, 0.05, z), Vector3(x+side*0.4, 0.72, z), 0.035, 0.035, 6, Shaper.CHROME, STEEL)
		for a in [-1, 1]:
			var p := Vector3(x+side*0.4, 0, z+a*0.6)
			s.path([Vector3(p.x, 0.05, z), Vector3(p.x, 0.12, p.z), Vector3(p.x, 0.42, p.z)], 0.028, 5, Shaper.SATIN_STEEL, STEEL)
			s.tube(p+Vector3.UP*0.42, p+Vector3.UP*0.46, 0.16, 0.16, 14, Shaper.PAINT, Color("a9503c"), true)

func _canteen(s: Shaper) -> void:
	s.box(-17.7, 0.055, -6.7, 17.7, 0.08, 6.7, Shaper.FLOOR_TILE, Color("d9cbb2"))
	s.quad(Vector3(-17.76, 7.18, -6.76), Vector3(17.76, 7.18, -6.76), Vector3(17.76, 7.18, 6.76), Vector3(-17.76, 7.18, 6.76), Vector3.DOWN, Shaper.PAINT, WHITE)
	for i in 5:
		var x := -14+i*7.0
		for q in [[x-2.8, -5.6, x+2.8, -5.5], [x-2.8, 1.5, x+2.8, 1.6], [x-2.8, -5.6, x-2.7, 1.6], [x+2.7, -5.6, x+2.8, 1.6]]:
			s.box(q[0], 7.12, q[1], q[2], 7.18, q[3], Shaper.METAL, GILT)
		for a in [-1.6, 1.6]:
			_lamp_panel(s, x+a-0.3, -2.3, 0.6, 0.6, 7.15, Color("fff0cf"))
	for x in [-10.5, 0, 10.5]:
		_chandelier(s, x, 7.16, -2)
	# 墙裙：米色瓷砖到一人高，压一道木线
	for q in [[-17.76, -6.76, 7.9, -6.72], [12.1, -6.76, 17.76, -6.72], [-17.76, -6.72, -17.72, 6.7], [17.72, -6.72, 17.76, 6.7]]:
		s.box(q[0], 0.05, q[1], q[2], 0.98, q[3], Shaper.WALL_TILE, Color("c9b48f"))
	for q in [[-17.76, -6.76, 7.9, -6.7], [12.1, -6.76, 17.76, -6.7]]: s.box(q[0], 0.98, q[1], q[2], 1.03, q[3], Shaper.WOOD, Color("8a6040"))
	# 二层回廊。
	s.solid_box(-17.76, 3.42, 2.8, 17.76, 3.6, 6.76, Shaper.FLOOR_TILE, Color("d9cbb2"), {ny = [Shaper.PAINT, WHITE], nz = [Shaper.PAINT, WHITE]})
	_rail(s, Vector3(-15.3, 3.6, 2.85), Vector3(17.7, 3.6, 2.85))
	_flight(s, Vector3(-16.45, 0.03, -3.6), PI)
	for i in 6:
		var x := -12.5+i*5.8
		s.solid_box(x-0.3, 0, 2.6, x+0.3, 7.18, 3.1, Shaper.PAINT, WHITE)
		s.at(x, 0, 2.6, PI)
		for y in [2.2, 4.7, 5.6]:
			_knot(s, y, 0.15)
		s.pop()
	# 打饭窗口。
	s.box(-15.2, 0, 4.9, 17.7, 0.95, 5.4, Shaper.WALL_TILE, WHITE)
	s.box(-15.2, 0.95, 4.75, 17.7, 1, 5.45, Shaper.QUARTZ, Color("c9a878"))
	var menu := ["面食", "炒菜", "米饭套餐", "蒙餐", "麻辣烫", "包子粥铺", "水饺", "风味小吃"]
	for i in 8:
		var x := -15.2+i*4.11
		s.box(x, 2.3, 4.9, x+4.05, 2.9, 4.98, Shaper.GLOSS, [Color("4f8f88"), Color("b88f3c"), Color("a8623a")][i%3])
		s.glass(Vector3(x, 1.25, 4.95), Vector3(x+4.05, 1.25, 4.95), Vector3(x+4.05, 2.3, 4.95), Vector3(x, 2.3, 4.95), Vector3.FORWARD)
		s.box(x-0.04, 1, 4.9, x+0.04, 3.42, 5, Shaper.METAL, STEEL)
		s.at(x+2.05, 0, 4.88, PI)
		_say(s, 0, 2.6, 0, menu[i], 0.36)
		s.pop()
		for k in 4:
			s.box(x+0.4+k*0.9, 0.97, 5.15, x+1.1+k*0.9, 1.06, 5.4, Shaper.CHROME, STEEL)
	s.box(-15.2, 2.9, 4.9, 17.7, 3.1, 5, Shaper.PAINT, Color("41647d"))
	# 窗口里：挂着的灯、后墙白瓷砖和一排蒸柜；窗口外排队的栏杆和餐盘车
	for i in 8:
		var x := -15.2+i*4.11
		_lamp_panel(s, x+0.7, 5.6, 2.6, 0.3, 3.3, Color("fff0d4"))
		s.box(x+0.3, 0.05, 6.1, x+3.7, 1.9, 6.7, Shaper.SATIN_STEEL, STEEL)
		for k in 3: s.box(x+0.4+k*1.12, 0.3, 6.08, x+1.4+k*1.12, 1.75, 6.1, Shaper.SATIN_STEEL, Color("a7afb2"))
		for k in 4: s.ell(Vector3(x+0.75+k*0.9, 1.05, 5.28), Vector3(0.3, 0.05, 0.1), 9, 4, Shaper.PLAIN, s.vary([Color("9c4f30"), Color("6d8a3f"), Color("c79a48"), Color("e4dfd0")][(i+k)%4], 0.12))
	for i in 4:
		var x := -12.6+i*8.2
		for a in [0.0, 1.5]: s.tube(Vector3(x+a, 0.05, 4.1), Vector3(x+a, 1.0, 4.1), 0.025, 0.025, 8, Shaper.SATIN_STEEL, STEEL)
		for y in [0.55, 0.98]: s.tube(Vector3(x, y, 4.1), Vector3(x+1.5, y, 4.1), 0.02, 0.02, 8, Shaper.SATIN_STEEL, STEEL)
		s.col(x, 0, 4.06, x+1.5, 1, 4.14)
	s.col(-17.7, 0, 4.75, 17.7, 3.42, 5.4)
	for i in 12:
		for j in 4:
			var x := -12.8+i*2.5
			if absf(x-10) > 1.4:
				_diner(s, x, -5.4+j*1.95)
	s.at(0, 3.6, 0)
	for i in range(1, 8):
		_diner(s, -14.5+i*4.2, 5.4)
	s.pop()
	for x in [-12, -4, 4, 12]:
		_shine(s, x, 5.6, -2, 10, Color("ffe9c4"), 1.3)
		_shine(s, x, 2.6, 3.8, 5.5, Color("fff3dd"), 0.8)
	s.at(0, 0, -6.74)
	_say(s, 0, 3.8, 0, "一粥一饭  当思来之不易", 0.42, Color("2a5ea8"))
	s.pop()

# ───────── 美育中心：礼堂和书画展厅 ─────────
func _auditorium(s: Shaper) -> void:
	s.box(-39.7, 0.055, -8.7, 12, 0.08, 8.7, Shaper.PAINT, Color("7a4a38"))
	s.box(12, 0.055, -8.7, 39.7, 0.08, 8.7, Shaper.FLOOR_TILE, Color("d3cdbf"))
	s.wall_z(-8.76, 8.76, 12, 0.24, 0, 10.8, [[-6.5, -4.3, 0, 2.6], [4.3, 6.5, 0, 2.6]], Shaper.PAINT, Color("7fa898"), {px = [Shaper.PAINT, WHITE]})
	# 金色藻井。
	s.quad(Vector3(-39.76, 10.5, -8.76), Vector3(12, 10.5, -8.76), Vector3(12, 10.5, 8.76), Vector3(-39.76, 10.5, 8.76), Vector3.DOWN, Shaper.PAINT, Color("b99a62"))
	for i in 16:
		s.box(-29.3+i*2.75, 10.2, -8.76, -28.9+i*2.75, 10.5, 8.76, Shaper.PAINT, Color("f0e3c0"))
		for j in 6:
			if i < 15:
				_lamp_panel(s, -28.0+i*2.75, -7.3+j*2.85-0.3, 0.9, 0.9, 10.48, Color("ffd98a"))
	for j in 7:
		s.box(-29.3, 10.2, -8.6+j*2.85, 12, 10.5, -8.2+j*2.85, Shaper.PAINT, Color("f0e3c0"))
	# 绿色侧墙夹在窗间。
	for j in 19:
		for q in [[-36.85+j*4, 8.74], [35.1-j*4, -8.74]]:
			if q[0] < 10:
				s.box(q[0], 0, q[1]-0.02, q[0]+1.75, 10.2, q[1]+0.02, Shaper.PAINT, Color("8fa396"))
				# 扩声用的木条扩散板和一盏壁灯
				for k in 6: s.box(q[0]+0.16+k*0.25, 1.1, q[1]-0.07, q[0]+0.3+k*0.25, 5.2, q[1]+0.07, Shaper.WOOD, Color("8a5f3f"))
				var from := _count(s)
				s.tube(Vector3(q[0]+0.875, 5.7, q[1]-signf(q[1])*0.12), Vector3(q[0]+0.875, 6.3, q[1]-signf(q[1])*0.12), 0.07, 0.1, 10, Shaper.GLOW, Color("ffdca0"), true)
				_ignite(s, from)
	# 窗户挂豆沙红的落地帘。
	for j in 20:
		for q in [[-39.1+j*4, 8.45], [36.85-j*4, -8.5]]:
			if q[0] > -29 and q[0] < 9:
				_drape(s, q[0]-0.1, q[0]+0.65, 0.5, 10.1, q[1], Color("7d4a45"))
				_drape(s, q[0]+1.6, q[0]+2.35, 0.5, 10.1, q[1], Color("7d4a45"))
	# 舞台、幕布和大屏。
	s.solid_box(-39.76, 0, -8.76, -29.5, 1, 8.76, Shaper.PLANK, MAPLE, {px = [Shaper.WOOD, ROSEWOOD]})
	for side in [-1, 1]:
		for i in 3:
			s.solid_box(-29.5, 0, side*5.4-0.9, -27.7-i*0.6, 0.25+i*0.25, side*5.4+0.9, Shaper.WOOD, ROSEWOOD)
	s.box(-39.74, 1, -8.7, -39.62, 10.5, 8.7, Shaper.CLOTH, Color("3a1a1c"))
	s.at(-39.6, 1, 0, PI/2)
	_screen(s, -5.4, 0.8, 5.4, 6.2, Color("2c5fb8"), "为学生可持续发展和一生幸福奠基", 0.6)
	_say(s, 0, 2.4, 0.08, "星河高级中学", 0.42)
	for side in [-1, 1]:
		_drape(s, side*7.2-1.5, side*7.2+1.5, 0, 9, 0.6, CLOTH_RED)
		_drape(s, side*7.6-1.1, side*7.6+1.1, 0, 9, 5, CLOTH_RED)
	s.pop()
	s.at(-29.6, 0, 0, PI/2)
	_drape(s, -8.7, 8.7, 8.4, 10.5, 0.1, CLOTH_RED)
	s.box(-8.7, 7.7, 0, 8.7, 8.4, 0.2, Shaper.PLAIN, DARK)
	_say(s, 0, 8.05, 0.22, "星 河 高 级 中 学 美 育 中 心", 0.5, Color("ff5a32"))
	for side in [-1, 1]:
		_drape(s, side*7.8-0.9, side*7.8+0.9, 1, 8.4, 0.1, Color("8f1c18"))
	s.pop()
	_podium(s, -31, 1, 3.9, PI/2)
	# 白色座椅，椅背有红色座号。
	for row in 32:
		var x := -25.5+row*1.05
		for seat in 20:
			var z := -3.64+seat*0.56
			if seat >= 17: z = 7.1+(seat-17)*0.56
			elif seat >= 14: z = -8.2+(seat-14)*0.56
			var cloth := s.vary(Color("c9c3b6"), 0.05)
			# 坐垫前低后高，靠背往后仰、上头收窄；木扶手，背板是木的，正中一块红座号
			s.hexa([Vector3(x-0.3, 0.3, z-0.22), Vector3(x+0.14, 0.3, z-0.22), Vector3(x+0.14, 0.3, z+0.22), Vector3(x-0.3, 0.3, z+0.22), Vector3(x-0.28, 0.46, z-0.22), Vector3(x+0.14, 0.43, z-0.22), Vector3(x+0.14, 0.43, z+0.22), Vector3(x-0.28, 0.46, z+0.22)], Shaper.CLOTH, cloth)
			s.hexa([Vector3(x+0.1, 0.36, z-0.23), Vector3(x+0.2, 0.36, z-0.23), Vector3(x+0.2, 0.36, z+0.23), Vector3(x+0.1, 0.36, z+0.23), Vector3(x+0.19, 1.0, z-0.19), Vector3(x+0.27, 1.0, z-0.19), Vector3(x+0.27, 1.0, z+0.19), Vector3(x+0.19, 1.0, z+0.19)], Shaper.CLOTH, cloth)
			s.hexa([Vector3(x+0.2, 0.3, z-0.22), Vector3(x+0.225, 0.3, z-0.22), Vector3(x+0.225, 0.3, z+0.22), Vector3(x+0.2, 0.3, z+0.22), Vector3(x+0.265, 0.94, z-0.18), Vector3(x+0.29, 0.94, z-0.18), Vector3(x+0.29, 0.94, z+0.18), Vector3(x+0.265, 0.94, z+0.18)], Shaper.WOOD, Color("70503a"))
			s.box(x-0.24, 0.58, z-0.3, x+0.2, 0.62, z-0.25, Shaper.WOOD, Color("70503a"))
			s.box(x-0.06, 0, z-0.29, x+0.1, 0.58, z-0.26, Shaper.PAINT, Color("4a4541"))
			s.box(x+0.27, 0.78, z-0.035, x+0.283, 0.84, z+0.035, Shaper.PLAIN, Color("8f3a30"))
	for q in [[-3.95, 3.92], [-8.5, -6.8], [6.8, 8.5]]:
		s.col(-25.8, 0, q[0], 7.35, 0.98, q[1])
	for x in [-33, -23, -13, -3, 7]:
		for z in [-4, 4]:
			_shine(s, x, 8, z, 12, Color("ffdf9e"), 1.3)
	# 门厅做书画展厅。
	_ceiling(s, 12.15, -8.7, 39.7, 8.7, 4.4)
	s.at(12.14, 0, 0, PI/2)
	_say(s, 0, 2.5, 0.02, "美 育 中 心", 0.75, CLOTH_RED)
	_say(s, 0, 1.75, 0.02, "以美育人    以文化人", 0.3, DARK)
	s.pop()
	for i in 4:
		var x := 16.5+i*5.6
		s.solid_box(x-0.07, 0, 1.2, x+0.07, 2.9, 5.6, Shaper.PAINT, WHITE)
		for side in [-1, 1]:
			s.at(x+side*0.075, 0, 3.4, side*PI/2)
			for k in 2:
				var a := -1.7+k*1.85
				var c := s.vary([Color("7fa5b8"), Color("c9a25c"), Color("8fa86a"), Color("b86f52")][(i+k)%4], 0.1)
				s.box(a, 0.95, 0, a+1.55, 2.45, 0.04, Shaper.WOOD, Color("4a3526"))
				s.box(a+0.08, 1.03, 0.04, a+1.47, 2.37, 0.045, Shaper.PLAIN, Color("efe8d6"))
				s.ell(Vector3(a+0.77, 1.45, 0.045), Vector3(0.6, 0.3, 0.01), 14, 6, Shaper.PLAIN, c)
				s.ell(Vector3(a+0.95, 1.75, 0.045), Vector3(0.35, 0.28, 0.01), 12, 6, Shaper.PLAIN, c.darkened(0.25))
				s.ell(Vector3(a+0.4, 2.15, 0.045), Vector3(0.1, 0.1, 0.01), 12, 6, Shaper.PLAIN, CLOTH_RED)
			s.pop()
	for x in [17, 25, 33]:
		for z in [-4, 4]:
			_shine(s, x, 3.6, z, 8)

# ───────── 天文台：东配楼屋顶，从南端蓝色玻璃梯间上去 ─────────
func _observatory(out: Shaper) -> void:
	var roof := 18.5
	var o := Vector3(302, roof, 118)
	out.col(293.6, 18, 57.1, 310.4, roof, 128.9)
	for q in [[293.7, 100, 293.7, 128.8], [310.3, 128.8, 310.3, 100], [310.3, 100, 293.7, 100], [293.7, 128.8, 300.8, 128.8], [304.5, 128.8, 310.3, 128.8]]:
		_rail(out, Vector3(q[0], roof, q[1]), Vector3(q[2], roof, q[3]), DARK)
	# 梯间：五段同向楼梯叠着，上完一段从旁边走廊回到起步处。
	out.at(302, 0, 140.9)
	for i in 6:
		var y := i*3.6 if i else 0.06
		out.solid_box(-1.15, y-0.18, -4, 2.45, y, -2.4, Shaper.CONCRETE, TRIM)
		out.solid_box(-1.15, y-0.18, -12, 2.45, y, -10.4, Shaper.CONCRETE, TRIM)
		out.solid_box(1.02, y-0.18, -10.4, 2.45, y, -4, Shaper.CONCRETE, TRIM)
		if i:
			_rail(out, Vector3(1.07, y, -4), Vector3(1.07, y, -10.4), DARK)
		if i < 5:
			out.at(0, i*3.6, 0)
			_stairs(out)
			out.pop()
	# 从顶层平台到屋面还有半米高差。和楼梯一样用连续坡面碰撞，慢走也能迈上去。
	out.box(-1.15, 18, -12, 2.45, 18.25, -11.1, Shaper.CONCRETE, TRIM)
	var rise := Vector3(0, 0.5, -1.0)
	var along := -rise.normalized()
	out.push(Transform3D(Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along), Vector3(0, 18.25, -11.5)))
	out.col(-1.15, -0.18, -rise.length()/2, 2.45, 0, rise.length()/2)
	out.pop()
	_rail(out, Vector3(-1.1, 18, -4), Vector3(1.02, 18, -4), DARK)
	for x in [-1.2, 2.5]:
		out.col(x-0.05, 0, -12, x+0.05, 21, -2.3)
		for i in 5:
			out.box(x-0.04, 0, -12+i*2.4, x+0.04, 21, -11.92+i*2.4, Shaper.METAL, FRAME)
			out.box(x-0.05, 3.4+i*3.6, -12, x+0.05, 3.6+i*3.6, -2.3, Shaper.METAL, FRAME)
		out.glass(Vector3(x, 0, -12), Vector3(x, 0, -2.3), Vector3(x, 21, -2.3), Vector3(x, 21, -12), Vector3.RIGHT)
	out.glass(Vector3(-1.2, 2.7, -2.3), Vector3(2.5, 2.7, -2.3), Vector3(2.5, 21, -2.3), Vector3(-1.2, 21, -2.3), Vector3.BACK)
	out.col(-1.2, 2.7, -2.35, 2.5, 21, -2.25)
	for i in 8:  # 拱形蓝顶
		var a := i*PI/8
		var b := (i+1)*PI/8
		var p := Vector3(0.65+1.9*cos(a), 21+0.8*sin(a), -12)
		var q := Vector3(0.65+1.9*cos(b), 21+0.8*sin(b), -12)
		var n := Vector3(cos((a+b)/2), sin((a+b)/2), 0)
		var deep := Vector3(0, 0, 9.8)
		out.quad(p, q, q+deep, p+deep, n, Shaper.GLOSS, Color("2fa6cf"))
		out.quad(p-n*0.02, q-n*0.02, q-n*0.02+deep, p-n*0.02+deep, -n, Shaper.GLOSS, Color("2fa6cf"))
	out.pop()
	for i in 5:
		_light(self, Vector3(302.6, 2.9+i*3.6, 133), 6)
	_sign(Vector3(302.7, 3.2, 138.7), "天 文 台", 0.55, GOLD)
	# 圆顶：下面一圈矮墙，上面半球，朝北留天窗。门朝南。
	out.at(o.x, o.y, o.z)
	for i in 24:
		out.at(0, 0, 0, i*TAU/24)
		if i != 0:
			out.solid_box(-0.8, 0, 5.75, 0.8, 2.2, 6, Shaper.PLASTER, STONE, {nz = [Shaper.PAINT, WHITE]})
		out.box(-0.82, 2.2, 5.7, 0.82, 2.45, 6.08, Shaper.GLOSS, TRIM)
		out.pop()
	for i in 32:
		for j in 10:
			if i in [17, 18, 19] and j > 1 and j < 9:
				continue
			var p := []
			for q in [[i, j], [i+1, j], [i+1, j+1], [i, j+1]]:
				var a: float = q[0]*TAU/32
				var b: float = q[1]*PI/20
				p.append(Vector3(sin(a)*cos(b), sin(b), cos(a)*cos(b)))
			var n: Vector3 = ((p[0]+p[2])/2).normalized()
			var up := Vector3.UP*2.4
			out.quad(p[0]*6+up, p[1]*6+up, p[2]*6+up, p[3]*6+up, n, Shaper.METAL, out.vary(Color("eceeec"), 0.035))
			out.quad(p[0]*5.9+up, p[1]*5.9+up, p[2]*5.9+up, p[3]*5.9+up, -n, Shaper.PAINT, WHITE)
	out.pop()

func _dome_room(s: Shaper) -> void:
	s.at(0, 18.5, 0)
	s.tube(Vector3.ZERO, Vector3(0, 0.02, 0), 5.75, 5.75, 32, Shaper.PLANK, MAPLE, true)
	var names := ["太阳", "水星", "金星", "地球", "火星", "木星", "土星", "天王星", "海王星", "月球", "银河", "星云"]
	for i in range(1, 24):
		s.at(0, 0, 0, i*TAU/24)
		s.box(-0.77, 0.02, 5.7, 0.77, 0.75, 5.75, Shaper.WOOD, MAPLE)
		if i%2:
			s.at(0, 0, 5.72, PI)
			s.box(-0.4, 1, 0, 0.4, 2, 0.04, Shaper.PLAIN, WHITE)
			s.box(-0.35, 1.3, 0.04, 0.35, 1.95, 0.045, Shaper.PLAIN, Color("1c2747"))
			s.ell(Vector3(0, 1.62, 0.045), Vector3(0.2, 0.2, 0.02), 16, 8, Shaper.PLAIN, [Color("d9752f"), Color("d8c79a"), Color("c0452f"), Color("5f8fc9")][(i/2)%4])
			_say(s, 0, 1.14, 0.05, names[i/2], 0.11, DARK)
			s.pop()
		s.pop()
	# 赤道仪望远镜，指向天窗。
	s.solid_box(-0.45, 0, -0.45, 0.45, 1.35, 0.45, Shaper.GLOSS, WHITE)
	s.box(-0.22, 0.75, 0.45, 0.22, 1.05, 0.46, Shaper.METAL, GILT)
	s.tube(Vector3(0, 1.35, 0), Vector3(0, 1.7, 0.1), 0.42, 0.36, 16, Shaper.GLOSS, WHITE, true)
	var yaw := 18.5*TAU/32
	var aim := Vector3(sin(yaw)*cos(0.8), sin(0.8), cos(yaw)*cos(0.8))
	var seat := Vector3(0, 2.15, 0)
	s.ell(seat-Vector3(0, 0.2, 0), Vector3.ONE*0.42, 16, 10, Shaper.GLOSS, WHITE)
	s.tube(seat-aim*1.0, seat+aim*1.9, 0.3, 0.3, 24, Shaper.GLOSS, WHITE, true)
	s.tube(seat+aim*1.2, seat+aim*2.1, 0.34, 0.34, 24, Shaper.GLOSS, WHITE, true, Shaper.GLOSS, DARK)
	s.tube(seat-aim*1.0, seat-aim*1.35, 0.12, 0.1, 14, Shaper.PLAIN, DARK, true)
	s.tube(seat-aim*0.7+Vector3(0.4, 0.1, 0), seat+aim*0.5+Vector3(0.4, 0.1, 0), 0.07, 0.07, 12, Shaper.GLOSS, WHITE, true)
	s.col(-0.6, 1.3, -0.6, 0.6, 2.8, 0.6)
	# 木台阶，给够不着目镜的人踩。
	for i in 4:
		s.solid_box(-3.4, 0, -2.6-i*0.4, -1.9, 0.25+i*0.25, -2.2-i*0.4, Shaper.WOOD, MAPLE)
	_shine(s, 0, 4.2, 2.5, 9, Color("fff3dd"), 1.0)
	_shine(s, 2.5, 2.3, -2, 7, Color("fff3dd"), 0.8)
	s.pop()

# ───────── 智能化生态实践中心：玻璃温室 ─────────
func _greenhouse(s: Shaper) -> void:  # 20×11 米
	s.box(-10, 0.055, -5.5, 10, 0.08, 5.5, Shaper.FLOOR_TILE, Color("9a8a70"))
	for side in 4:
		var length := 20.0 if side%2 == 0 else 11.0
		var edge := 5.5 if side%2 == 0 else 10.0
		var n := roundi(length/2.2)
		s.at(0, 0, 0, side*PI/2)
		for i in n:
			var a := -length/2+i*length/n
			var b := a+length/n
			if side == 3 and i == 2:  # 西面正中是门
				s.box(a, 2.6, edge-0.05, b, 2.7, edge+0.05, Shaper.METAL, WHITE)
				continue
			s.solid_box(a, 0, edge-0.08, b, 0.5, edge+0.08, Shaper.BRICK, RED)
			_pane(s, a, b, 0.5, 3.2, edge, WHITE)
		s.box(-length/2, 3.2, edge-0.1, length/2, 3.35, edge+0.1, Shaper.METAL, WHITE)
		s.pop()
	for side in [-1, 1]:
		s.glass(Vector3(-10, 3.3, side*5.5), Vector3(10, 3.3, side*5.5), Vector3(10, 4.7, 0), Vector3(-10, 4.7, 0), Vector3(0, 1, side*0.25).normalized())
		for i in 11:
			s.tube(Vector3(-10+i*2, 3.3, side*5.5), Vector3(-10+i*2, 4.7, 0), 0.04, 0.04, 6, Shaper.METAL, WHITE)
	s.tube(Vector3(-10, 4.7, 0), Vector3(10, 4.7, 0), 0.06, 0.06, 6, Shaper.METAL, WHITE)
	# 人字形水培架，孔里插着菜苗。
	for i in 3:
		var x := -4+i*4.6
		s.col(x-1.7, 0, 1.2, x+1.7, 1.8, 3.6)
		s.box(x-1.72, 0, 1.25, x+1.72, 0.2, 3.55, Shaper.CONCRETE, TRIM)
		for side in [-1, 1]:
			s.hexa([Vector3(x-1.7, 0.2, 2.4), Vector3(x+1.7, 0.2, 2.4), Vector3(x+1.7, 0.2, 2.4+side*1.15), Vector3(x-1.7, 0.2, 2.4+side*1.15), Vector3(x-1.7, 1.8, 2.4), Vector3(x+1.7, 1.8, 2.4), Vector3(x+1.7, 1.8, 2.4+side*0.25), Vector3(x-1.7, 1.8, 2.4+side*0.25)], Shaper.GLOSS, WHITE)
			for row in 6:
				for k in 10:
					var t := row/6.0+0.08
					var p := Vector3(x-1.5+k*0.33+(row%2)*0.15, 0.2+1.6*t, 2.4+side*lerpf(1.15, 0.25, t))
					s.ell(p, Vector3.ONE*0.045, 6, 4, Shaper.PLAIN, DARK)
					for l in 3:
						s.leaf(p, Vector3(s.rnd(-0.7, 0.7), 0.8, side), 0.17, 0.08, s.vary(Color("8fbf4a"), 0.2), 0.05)
		s.at(x+1.1, 1.0, 1.55, PI)
		_poster(s, -0.25, -0.3, 0.25, 0.3, Color("d8e05a"), "水培\n蔬菜", 0.11, Color("2f6040"))
		s.pop()
	# 靠墙的层架、棕榈和长椅。
	for i in 2:
		var x := 2.0+i*4.0
		s.col(x-1.6, 0, -5.2, x+1.6, 2.2, -4.6)
		for level in 5:
			var y := 0.35+level*0.45
			s.box(x-1.6, y, -5.2, x+1.6, y+0.08, -4.6, Shaper.GLOSS, WHITE)
			for k in 11:
				for l in 4:
					s.leaf(Vector3(x-1.5+k*0.3, y+0.08, -4.9), Vector3(s.rnd(-1, 1), 0.9, s.rnd(-1, 1)), 0.2, 0.1, s.vary(Color("a8c24a") if level%2 else GREEN, 0.2), 0.05)
		for a in [-1.6, 1.56]:
			s.box(x+a, 0, -5.2, x+a+0.04, 2.5, -5.16, Shaper.METAL, STEEL)
	for q in [[8.9, -4.2], [8.9, 4.5], [-8.6, 4.2]]:
		s.tube(Vector3(q[0], 0, q[1]), Vector3(q[0], 0.5, q[1]), 0.35, 0.42, 16, Shaper.CERAMIC, TRIM, true)
		s.tube(Vector3(q[0], 0.5, q[1]), Vector3(q[0], 2, q[1]), 0.07, 0.05, 8, Shaper.WOOD, Shaper.C.wood)
		s.col(q[0]-0.35, 0, q[1]-0.35, q[0]+0.35, 1.8, q[1]+0.35)
		for k in 22:
			s.blade(Vector3(q[0], 1.95, q[1]), k*0.7, s.rnd(0.8, 1.2), 0.07, s.rnd(0.6, 1.3), 0.45, s.vary(GREEN, 0.2), 0.1)
	s.solid_box(-7.6, 0, -4.9, -4.4, 0.44, -4.4, Shaper.PLANK, OAK)
	for x in [-5, 5]:
		_shine(s, x, 3, 0, 8)
