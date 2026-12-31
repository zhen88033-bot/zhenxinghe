extends Area3D
## 校园共用的围墙、可进入教学楼和球场。
const PANEL := Color("94a2a4")
const TRIM := Color("e4e6df")
const GLASS := Color("3d5167")
const FRAME := Color("63717c")
const GOLD := Color("ffcf70")
const WHITE := Color("f6f3e9")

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

var facade_color := PANEL
var primary_desks := false
var lined := false  ## 外墙内侧刷白，不露外墙色

func _facade(s: Shaper, w: float, door: bool) -> void:
	var n := maxi(1, roundi((w-4)/7.4))
	var pitch := (w-4)/(2*n)
	for side in [-1, 1]:
		for i in n:
			var x: float = side * (2 + (i+0.5)*pitch)
			s.window_s(x-1.2, x+1.2, 0.95, 2.96, -0.08, TRIM, 2)
			s.box(x-pitch/2, 0, -0.24, x+pitch/2, 0.95, 0, Shaper.PLASTER, facade_color)
			s.box(x-pitch/2, 2.96, -0.24, x+pitch/2, 3.6, 0, Shaper.PLASTER, facade_color)
			for edge in [x-pitch/2, x+1.2]:
				s.box(edge, 0.95, -0.24, edge+pitch/2-1.2, 2.96, 0, Shaper.PLASTER, facade_color)
			if lined:
				s.box(x-pitch/2, 0, -0.26, x+pitch/2, 0.95, -0.24, Shaper.PLASTER, WHITE)
				s.box(x-pitch/2, 2.96, -0.26, x+pitch/2, 3.42, -0.24, Shaper.PLASTER, WHITE)
				for edge in [x-pitch/2, x+1.2]:
					s.box(edge, 0.95, -0.26, edge+pitch/2-1.2, 2.96, -0.24, Shaper.PLASTER, WHITE)
		s.col(minf(side*2, side*w/2), 0, -0.24, maxf(side*2, side*w/2), 3.6, 0)
	var base := 2.65 if door else 0.0
	s.solid_box(-2, base, -0.24, 2, 3.6, 0, Shaper.PLASTER, facade_color)
	if lined:
		s.box(-2, base, -0.26, 2, 3.42, -0.24, Shaper.PLASTER, WHITE)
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

## 画好还没提交显卡的东西：名目 -> Shaper。走近才搭的学校先在线程里画进来（见 片区校舍.gd），别处都是空的，当场画
var _drawn := {}
func _make(key: Variant, title: String, draw: Callable, random_seed := 20240817) -> MeshInstance3D:
	var s: Shaper = _drawn.get(key)
	if s == null:
		s = Shaper.new(random_seed)
		draw.call(s)
	return s.build(title)

## 一座楼里每侧几间、每间多宽
static func _bays(w: float) -> Array:
	var count := maxi(1, roundi((w-6)/20))
	return [count, (w-6)/(count*2)]

func _block(x: float, z: float, w: float, d: float, floors: int, title: String, yaw := 0.0, through := false, terrace := false) -> void:
	var block := Node3D.new()
	block.name = title
	block.set_meta("building_shell","1层")
	block.position = Vector3(x, 0.095, z)
	block.rotation.y = yaw
	add_child(block)
	var count: int = _bays(w)[0]
	var span: float = _bays(w)[1]
	# 带平台的二层有额外外门，三层起才是可复制的标准层。
	var typical_index := 2 if terrace else 1
	var typical: Node3D
	for i in floors:
		var floor_node: Node3D
		if i > typical_index and i < floors-1:
			floor_node = typical.duplicate()
		else:
			floor_node = _make([title, i], "楼层", _draw_storey.bind(w, d, i, floors, title, through, terrace))
			if i == typical_index:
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
				var slot: int = count-j-1 if side < 0 else count+j  # 正对楼门，从左往右数
				var kind := _plan(title, i, slot, floors, span)
				var room := _room(span, d, kind)
				room.position = Vector3(side*(3+(j+0.5)*span), i*3.6, -3.3)
				block.add_child(room)
				_name_room(block, room.position, title, i, slot, kind)

func _draw_storey(s: Shaper, w: float, d: float, i: int, floors: int, _title: String, through: bool, terrace: bool) -> void:
	var count: int = _bays(w)[0]
	var span: float = _bays(w)[1]
	_facade(s, w, i == 0 or (terrace and i == 1))
	s.at(0, 0, -d, PI)
	_facade(s, w, i == 0 and through)
	s.pop()
	for side in [-1, 1]:
		var edge: float = side*w/2
		s.solid_box(edge-0.09, 0, -d, edge+0.09, 3.6, 0, Shaper.PLASTER, facade_color)
		if lined:
			s.box(edge-0.11, 0, -d+0.24, edge+0.11, 3.42, -0.24, Shaper.PLASTER, facade_color, {px = [Shaper.PLASTER, WHITE if side<0 else facade_color], nx = [Shaper.PLASTER, WHITE if side>0 else facade_color]})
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

# 每间房派什么用场、门口写什么，各校可以另写。
func _plan(_title: String, floor_index: int, _slot: int, floors: int, span: float) -> String:
	return "阅览室" if span < 6 else ("微机室" if floor_index == floors-1 else ("实验室" if floor_index == 2 else "教室"))

func _name_room(block: Node3D, at: Vector3, _title: String, floor_index: int, slot: int, kind: String) -> void:
	_label(block, at+Vector3(0, 2.12, 0.14), "%d0%d  %s" % [floor_index+1, slot+1, kind], 0.15)

# 房间原点在走廊侧墙中点。按尺寸和用途复用整间家具。
func _room(w: float, d: float, kind: String) -> Node3D:
	var key := [w, d, kind]
	if _rooms.has(key):
		return _rooms[key].duplicate()
	var r := w/2
	var mid := -(d-3.3)/2
	var node := _make(key, kind, _draw_room.bind(w, d, kind))
	node.visibility_range_end = 75
	_light(node, Vector3(0, 2.85, mid), 6.5)
	if w > 6:
		_label(node, Vector3(-r+0.19, 1.72, mid), "静夜思\n床前明月光，疑是地上霜。\n举头望明月，低头思故乡。" if kind == "教室" else ("光的折射" if kind == "实验室" else "信息技术"), 0.19, PI/2)
	_rooms[key] = node
	return node

func _draw_room(s: Shaper, w: float, d: float, kind: String) -> void:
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
		if primary_desks and kind == "教室":
			for row in 5:
				for col in 5:
					_desk(s,-r+2.55+row*1.3,mid+(col-2)*2.02,kind)
		else:
			for row in floori((w-4.5)/1.3)+1:
				for col in 3:
					_desk(s, -r+2.55+row*1.3, mid+(col-1)*2.65, kind)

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
