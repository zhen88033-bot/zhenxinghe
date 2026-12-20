extends Area3D
## 原点在新华大街一侧的南界中点。OSM way 1133683969，局部 -Z 指向光华街。
const PANEL := Color("94a2a4")
const TRIM := Color("e4e6df")
const GLASS := Color("3d5167")
const FRAME := Color("63717c")
const GOLD := Color("ffcf70")
const WHITE := Color("f6f3e9")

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

func _wall(s: Shaper, x: float, z: float, end_x: float, end_z: float) -> void:
	var length := Vector2(end_x - x, end_z - z).length()
	s.at(x, 0, z, atan2(z - end_z, end_x - x))
	s.solid_box(0, 0, -0.18, length, 2.2, 0.18, Shaper.PLASTER, PANEL)
	s.box(0, 2.2, -0.25, length, 2.32, 0.25, Shaper.PLAIN, FRAME)
	s.pop()

func _sign(pos: Vector3, words: String, size_m: float, ink: Color) -> void:
	var board := Label3D.new()
	board.text = words
	board.font_size = 96
	board.pixel_size = size_m / 96
	board.outline_size = 5 if ink == GOLD else 0
	board.outline_modulate = Color("664725")
	board.modulate = ink
	board.position = pos
	board.visibility_range_end = 220
	add_child(board)

# 局部 +Z 面向院子。楼层共用网格和碰撞资源，楼梯井贯通，首层与院坪齐平。
const JADE := Color("59918a")
const OAK := Color("d9ac71")
const TILE := Color("d4d2c4")
var _rooms := {}

func _label(parent: Node3D, pos: Vector3, words: String, size: float, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = pos
	label.rotation.y = yaw
	label.font_size = 64
	label.pixel_size = size / 64
	label.outline_size = 0
	label.modulate = WHITE
	label.visibility_range_end = 26
	parent.add_child(label)

# 距离淡出，只在相机附近保留室内照明。
func _light(parent: Node3D, pos: Vector3, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color("fff3dd")
	light.light_energy = 1.3
	light.omni_range = reach
	light.omni_attenuation = 0.65
	light.distance_fade_enabled = true
	light.distance_fade_begin = reach*1.5
	light.distance_fade_length = reach
	parent.add_child(light)

func _lamp(s: Shaper, x: float, y: float, z: float) -> void:
	s.box(x-0.7, y+0.006, z-0.14, x+0.7, y+0.08, z+0.14, Shaper.METAL, FRAME)
	s.quad(Vector3(x-0.66, y, z-0.11), Vector3(x+0.66, y, z-0.11), Vector3(x+0.66, y, z+0.11), Vector3(x-0.66, y, z+0.11), Vector3.DOWN, Shaper.GLOW, WHITE, PackedVector2Array([Vector2.ONE, Vector2.ONE, Vector2.ONE, Vector2.ONE]))

func _facade(s: Shaper, w: float, door: bool) -> void:
	var n := maxi(1, roundi((w-4)/7.4))
	var pitch := (w-4)/(2*n)
	for side in [-1, 1]:
		for i in n:
			var x: float = side * (2 + (i+0.5)*pitch)
			s.window_s(x-1.2, x+1.2, 0.95, 2.96, -0.08, TRIM, 2)
			s.box(x-pitch/2, 0, -0.24, x+pitch/2, 0.95, 0, Shaper.PLASTER, PANEL)
			s.box(x-pitch/2, 2.96, -0.24, x+pitch/2, 3.6, 0, Shaper.PLASTER, PANEL)
			for edge in [x-pitch/2, x+1.2]:
				s.box(edge, 0.95, -0.24, edge+pitch/2-1.2, 2.96, 0, Shaper.PLASTER, PANEL)
		s.col(minf(side*2, side*w/2), 0, -0.24, maxf(side*2, side*w/2), 3.6, 0)
	var base := 2.65 if door else 0.0
	s.solid_box(-2, base, -0.24, 2, 3.6, 0, Shaper.PLASTER, PANEL)
	s.box(-w/2, 3.32, 0, w/2, 3.48, 0.06, Shaper.PLAIN, TRIM)
	if door:
		for x in [-1.9, 1.9]:
			s.solid_box(x-0.1, 0, -0.25, x+0.1, 2.65, 0.05, Shaper.METAL, FRAME)
		s.box(-2.6, 2.65, 0, 2.6, 2.81, 1.35, Shaper.METAL, JADE)

func _stairs(s: Shaper) -> void:
	# 20 级，碰撞用连续斜面，避免奔跑下楼时卡在踢面。
	var rise := Vector3(0, 3.6, -6.4)
	var along := -rise.normalized()
	var basis := Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along)
	s.push(Transform3D(basis, Vector3(0, 1.8, -7.2)))
	s.solid_box(-1, -0.22, -rise.length()/2, 1, 0, rise.length()/2, Shaper.CONCRETE, TRIM)
	for x in [-0.96, 0.96]:
		s.box(x-0.045, 0.83, -3.68, x+0.045, 0.91, 3.68, Shaper.WOOD, OAK)
		s.col(x-0.04, -0.17, -3.65, x+0.04, 0.91, 3.65)
	s.pop()
	for i in 20:
		var z := -4.0-i*0.32
		var y := (i+1)*0.18
		s.box(-1, y-0.23, z-0.32, 1, y, z, Shaper.CONCRETE, TILE)
		s.box(-1, y-0.02, z-0.04, 1, y+0.005, z, Shaper.PLAIN, FRAME)
		for x in [-0.96, 0.96]:
			s.box(x-0.02, y, z-0.18, x+0.02, y+0.94, z-0.14, Shaper.METAL, FRAME)

func _block(x: float, z: float, w: float, d: float, floors: int, title: String, yaw := 0.0, through := false) -> void:
	var block := Node3D.new()
	block.name = title
	block.position = Vector3(x, 0.095, z)
	block.rotation.y = yaw
	add_child(block)
	var count := maxi(1, roundi((w-6)/20))
	var span := (w-6)/(count*2)
	var typical: Node3D
	for i in floors:
		var floor_node: Node3D
		if i > 1 and i < floors-1:
			floor_node = typical.duplicate()
		else:
			var s := Shaper.new()
			_facade(s, w, i == 0)
			s.at(0, 0, -d, PI)
			_facade(s, w, i == 0 and through)
			s.pop()
			for side in [-1, 1]:
				var edge: float = side*w/2
				s.solid_box(edge-0.09, 0, -d, edge+0.09, 3.6, 0, Shaper.PLASTER, PANEL)
				s.solid_box(minf(edge, side), -0.18, -d, maxf(edge, side), 0, 0, Shaper.FLOOR_TILE, TILE)
				for j in count:
					var wall: float = side*(3+j*span)
					s.solid_box(wall-0.08, 0, -d+0.24, wall+0.08, 3.42, -3.3, Shaper.PLASTER, WHITE)
					_lamp(s, wall+side*span/2, 3.32, -1.65)
				if i > 0:
					var a: float = side*1.08
					s.solid_box(a-0.04, 0, -10.4, a+0.04, 1.05, -4, Shaper.METAL, JADE)
			s.solid_box(-1, -0.18, -4, 1, 0, 0, Shaper.FLOOR_TILE, TILE)
			s.solid_box(-1, -0.18, -d, 1, 0, -10.4, Shaper.FLOOR_TILE, TILE)
			_lamp(s, 0, 3.32, -1.6)
			_lamp(s, 0, 3.32, -11.6)
			if i == 0:
				s.solid_box(-1, -0.18, -10.4, 1, 0, -4, Shaper.FLOOR_TILE, TILE)
				s.box(-2, 2.83, 0, 2, 3.32, 0.1, Shaper.PLAIN, JADE)
			elif i == floors-1:
				s.solid_box(-1.1, 0, -4, 1.1, 1.05, -3.92, Shaper.METAL, JADE)
			if i < floors-1:
				_stairs(s)
			else:
				s.solid_box(-w/2-0.22, 3.42, -d-0.22, w/2+0.22, 3.96, 0.22, Shaper.PLAIN, TRIM)
			floor_node = s.build("楼层")
			if i == 1:
				typical = floor_node
		floor_node.name = "%d层" % (i+1)
		floor_node.position.y = i*3.6
		block.add_child(floor_node)
		_light(block, Vector3(0, i*3.6+2.86, -2), 5)
		_light(block, Vector3(0, i*3.6+2.86, -11.6), 5)
		if i == 0:
			_label(floor_node, Vector3(0, 3.06, 0.11), title, 0.32)
		_label(block, Vector3(2, i*3.6+1.8, -d+0.27), "%d F" % (i+1), 0.32)
		for side in [-1, 1]:
			for j in count:
				var kind := "阅览室" if span < 6 else ("微机室" if i == floors-1 else ("实验室" if i == 2 else "教室"))
				var room := _room(span, d, kind)
				room.position = Vector3(side*(3+(j+0.5)*span), i*3.6, -3.3)
				block.add_child(room)
				var number: int = count-j if side < 0 else count+j+1
				_label(block, room.position+Vector3(0, 2.12, 0.14), "%d0%d  %s" % [i+1, number, kind], 0.15)

# 房间原点在走廊侧墙中点。按尺寸和用途复用整间家具。
func _room(w: float, d: float, kind: String) -> Node3D:
	var key := [w, d, kind]
	if _rooms.has(key):
		return _rooms[key].duplicate()
	var s := Shaper.new()
	var r := w/2
	var openings := [[-r+0.45, -r+1.85, 0, 2.35]]
	if w > 6:
		openings.append([r-1.85, r-0.45, 0, 2.35])
	s.wall_x(-r, r, 0, 0.16, 0, 3.42, openings, Shaper.PLASTER, WHITE)
	for hole in openings:
		for x in [hole[0], hole[1]]:
			s.box(x-0.045, 0, -0.1, x+0.045, 2.42, 0.1, Shaper.WOOD, OAK)
		s.box(hole[0], 2.35, -0.1, hole[1], 2.42, 0.1, Shaper.WOOD, OAK)
	s.box(-0.84, 1.95, 0.08, 0.84, 2.29, 0.13, Shaper.PLAIN, JADE)
	var mid := -(d-3.3)/2
	for z in [mid-3, mid, mid+3]:
		_lamp(s, 0, 3.32, z)
	if kind == "阅览室":
		for j in 4:
			var z := -2.5-j*2
			s.solid_box(-r+0.1, 0, z-0.92, -r+0.52, 2.1, z+0.92, Shaper.WOOD, OAK)
			for row in 5:
				for k in 9:
					var y := 0.1+row*0.4
					var a := z-0.81+k*0.18
					s.box(-r+0.52, y, a, -r+0.56, y+s.rnd(0.22, 0.35), a+0.17, Shaper.PLAIN, [FRAME, TRIM, JADE, Shaper.C.red][(k+row+j)%4])
			_desk(s, 0.92, z, "阅览室")
	else:
		s.box(-r+0.08, 0.87, mid-2.6, -r+0.16, 2.51, mid+2.6, Shaper.METAL, FRAME)
		s.box(-r+0.16, 0.95, mid-2.52, -r+0.18, 2.43, mid+2.52, Shaper.PLAIN, Color("21483e"))
		s.box(-r+0.14, 0.86, mid-2.6, -r+0.29, 0.91, mid+2.6, Shaper.METAL, TRIM)
		s.solid_box(-r+1, 0, mid-1, -r+1.68, 1, mid+1, Shaper.WOOD, OAK)
		s.box(-r+0.95, 1, mid-1.05, -r+1.73, 1.05, mid+1.05, Shaper.WOOD, Shaper.C.wood_dark)
		# 钟面、指针和粉笔槽。
		s.tube(Vector3(-r+0.09, 2.94, mid), Vector3(-r+0.15, 2.94, mid), 0.26, 0.26, 24, Shaper.PLAIN, FRAME, true)
		s.tube(Vector3(-r+0.15, 2.94, mid), Vector3(-r+0.16, 2.94, mid), 0.225, 0.225, 24, Shaper.PLAIN, WHITE, true)
		s.box(-r+0.16, 2.93, mid-0.012, -r+0.17, 3.12, mid+0.012, Shaper.PLAIN, FRAME)
		s.box(-r+0.16, 2.93, mid, -r+0.17, 2.95, mid+0.13, Shaper.PLAIN, FRAME)
		s.box(-r+0.19, 0.91, mid+1, -r+0.27, 0.97, mid+1.18, Shaper.WOOD, OAK)
		for row in floori((w-4.5)/1.3)+1:
			for col in 3:
				_desk(s, -r+2.55+row*1.3, mid+(col-1)*2.65, kind)
	var node := s.build(kind)
	node.visibility_range_end = 75
	_light(node, Vector3(0, 2.85, mid), 6.5)
	if w > 6:
		_label(node, Vector3(-r+0.19, 1.72, mid), "静夜思\n床前明月光，疑是地上霜。\n举头望明月，低头思故乡。" if kind == "教室" else ("光的折射" if kind == "实验室" else "信息技术"), 0.19, PI/2)
	_rooms[key] = node
	return node

func _desk(s: Shaper, x: float, z: float, kind: String) -> void:
	s.at(x, 0, z)
	var lab := kind == "实验室"
	s.col(-0.3, 0, -0.69, 0.69, 0.8, 0.69)
	s.box(-0.3, 0.72, -0.69, 0.3, 0.78, 0.69, Shaper.WOOD, FRAME if lab else OAK)
	for side in [-1, 1]:
		var a: float = side*0.34
		s.box(-0.23, 0, side*0.62-0.025, 0.23, 0.72, side*0.62+0.025, Shaper.METAL, FRAME)
		s.box(0.4, 0, a-0.16, 0.59, 0.43, a+0.16, Shaper.METAL, FRAME)
		s.box(0.32, 0.43, a-0.2, 0.7, 0.48, a+0.2, Shaper.WOOD, OAK)
		s.box(0.66, 0.48, a-0.2, 0.7, 0.82, a+0.2, Shaper.WOOD, OAK)
		if kind == "微机室":
			s.box(-0.2, 0.78, a-0.04, -0.14, 1, a+0.04, Shaper.METAL, FRAME)
			s.box(-0.21, 0.91, a-0.24, -0.15, 1.23, a+0.24, Shaper.PLAIN, Shaper.C.black)
			s.box(0.05, 0.78, a-0.19, 0.2, 0.81, a+0.19, Shaper.PLAIN, FRAME)
		elif lab:
			s.tube(Vector3(0, 0.78, a), Vector3(0, 1.05, a), 0.09, 0.03, 8, Shaper.GLOSS, JADE, true)
		elif s.rf() > 0.45:
			s.box(-0.13, 0.78, a-0.1, 0.14, 0.81, a+0.1, Shaper.PLAIN, TRIM)
	s.pop()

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

func _court(s: Shaper) -> void:
	for z in [-7.5, 7.5]:
		s.box(-14, 0, z-0.05, 14, 0.012, z+0.05, Shaper.PLAIN, WHITE)
	for x in [-14, 0, 14]:
		s.box(x-0.05, 0, -7.5, x+0.05, 0.012, 7.5, Shaper.PLAIN, WHITE)
	for x in [-8.2, 0, 8.2]:
		var ring: Array = []
		for j in 41:
			var a := TAU*j/40
			ring.append(Vector3(x+1.8*cos(a), 0.012, 1.8*sin(a)))
		s.path(ring, 0.04, 5, Shaper.PLAIN, WHITE)
		if x != 0:
			s.box(minf(x, signf(x)*14), 0, -2.45, maxf(x, signf(x)*14), 0.008, 2.45, Shaper.PLAIN, JADE)
	_hoops(s)

func _hoops(s: Shaper) -> void:
	for side in [-1, 1]:
		s.at(side * 14.6, 0, 0, -side * PI / 2)
		s.solid_box(-0.1, 0, -0.1, 0.1, 3.4, 0.1, Shaper.METAL, FRAME)
		s.box(-0.08, 3.24, 0, 0.08, 3.4, 1.7, Shaper.METAL, FRAME)
		s.box(-0.9, 2.95, 1.7, 0.9, 4, 1.8, Shaper.PLAIN, WHITE)
		var hoop: Array = []
		for i in 17:
			var angle := TAU * i / 16
			hoop.append(Vector3(0.23 * cos(angle), 3.1, 2.03 + 0.23 * sin(angle)))
		s.path(hoop, 0.025, 6, Shaper.METAL, Color("d04b24"))
		s.pop()
