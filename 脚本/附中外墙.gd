extends "res://脚本/附中内景.gd"
## 星河高级中学各栋楼的外皮：清水砖墙、成组的窗、石材腰线、玻璃幕墙、屋顶和围墙。
## 能进去的楼窗是真玻璃（_facade），只看外面的配楼用 _sham 画窗：白天是深色玻璃，天黑后有的亮有的不亮。
const RED := Color("99614f")
const STONE := Color("c6beb0")
const BLUE := Color("465d6b")
const GRASS := Color("60814c")
const STEEL := Color("b9c0c4")
const GILT := Color("c99a3c")
const PLATE := Color("59646a")      ## 窗间的深灰铝板
const LAMPLIGHT := Color("ffe2b0")

# ───────── 能进去的教学楼 ─────────
## 每间房三扇窗，和里头的隔墙对齐；窗间是深灰铝板，间与间是砖垛。局部 +Z 朝外，背面那侧是教室
func _facade(s: Shaper, w: float, door: bool) -> void:
	var classes := s.xf.basis.z.z < 0
	var count: int = _bays(w)[0]
	var span: float = _bays(w)[1]
	var pitch := span/3
	var half := minf(1.3, pitch/2-0.4)
	for side: float in [-1.0, 1.0]:
		var outer := side*w/2
		s.box(minf(side*2, outer), 0, -0.24, maxf(side*2, outer), 0.95, 0, Shaper.BRICK, RED, {nz = [Shaper.PAINT, LINING]})
		s.box(minf(side*2, outer), 2.96, -0.24, maxf(side*2, outer), 3.6, 0, Shaper.BRICK, RED, {nz = [Shaper.PAINT, LINING]})
		s.box(minf(side*2, side*3), 0.95, -0.24, maxf(side*2, side*3), 2.96, 0, Shaper.BRICK, RED, {nz = [Shaper.PAINT, LINING]})
		for j in count:
			for k in 3:
				var x := side*(3+j*span+(k+0.5)*pitch)
				s.window_s(x-half, x+half, 0.95, 2.96, -0.13, Color("8d979b"), 2)
				for q in [[x-pitch/2, x-half, k == (0 if side > 0 else 2)], [x+half, x+pitch/2, k == (2 if side > 0 else 0)]]:
					if q[2]: s.box(q[0], 0.95, -0.24, q[1], 2.96, 0, Shaper.BRICK, RED, {nz = [Shaper.PAINT, LINING]})
					else: s.box(q[0], 0.95, -0.24, q[1], 2.96, -0.045, Shaper.PAINT, PLATE, {nz = [Shaper.PAINT, LINING]})
				# 窗洞里侧四边抹白，看不见砖
				for e: float in [-1.0, 1.0]: s.box(minf(x+e*half, x+e*(half-0.012)), 0.95, -0.245, maxf(x+e*half, x+e*(half-0.012)), 2.96, -0.17, Shaper.PAINT, LINING)
				s.box(x-half, 2.948, -0.245, x+half, 2.96, -0.17, Shaper.PAINT, LINING)
				if classes and k == 1 and j%2 == 0: _aircon(s, x)
			# 一组窗上下各一道石材窗套
			var a := minf(side*(3+j*span+pitch/2-half), side*(3+(j+1)*span-pitch/2+half))
			var b := maxf(side*(3+j*span+pitch/2-half), side*(3+(j+1)*span-pitch/2+half))
			s.box(a-0.1, 2.96, 0, b+0.1, 3.08, 0.1, Shaper.PLASTER, STONE)
			s.box(a-0.1, 0.83, 0, b+0.1, 0.94, 0.12, Shaper.PLASTER, STONE)
			for e in [a-0.1, b]: s.box(e, 0.94, 0, e+0.1, 2.96, 0.06, Shaper.PLASTER, STONE)
			if j%2 == 1: _downpipe(s, side*(3+j*span), 3.6)
		s.col(minf(side*2, outer), 0, -0.24, maxf(side*2, outer), 3.6, 0)
	var base := 2.65 if door else 0.0
	s.solid_box(-2, base, -0.24, 2, 3.6, 0, Shaper.BRICK, RED, {nz = [Shaper.PAINT, LINING]})
	s.box(-w/2, 3.4, 0, w/2, 3.52, 0.07, Shaper.PLASTER, STONE)
	if door:
		for x in [-1.9, 1.9]: s.solid_box(x-0.1, 0, -0.25, x+0.1, 2.65, 0.05, Shaper.SATIN_STEEL, FRAME)
		s.box(-2.7, 2.65, 0, 2.7, 2.83, 1.7, Shaper.PAINT, STONE)
		s.box(-2.72, 2.62, 1.62, 2.72, 2.88, 1.74, Shaper.PAINT, JADE)
		Detail.lit(s, -1.2, 2.625, 0.7, 1.2, 2.645, 0.9, Color("fff0d2"), -1.6)
		# 门洞两边敞着的玻璃门扇
		for x: float in [-1.78, 1.78]:
			s.box(x-0.02, 0.05, -1.05, x+0.02, 0.13, -0.26, Shaper.SATIN_STEEL, STEEL)
			s.box(x-0.02, 2.45, -1.05, x+0.02, 2.53, -0.26, Shaper.SATIN_STEEL, STEEL)
			for z in [-1.05, -0.32]: s.box(x-0.02, 0.05, z, x+0.02, 2.53, z+0.06, Shaper.SATIN_STEEL, STEEL)
			s.glass(Vector3(x, 0.13, -1.0), Vector3(x, 0.13, -0.3), Vector3(x, 2.45, -0.3), Vector3(x, 2.45, -1.0), Vector3.RIGHT)

## 楼两头露在外面的山墙：贴砖、走廊尽头一扇窗。x 是山墙的位置，out 是朝哪边
func _gable_wall(s: Shaper, x: float, z0: float, z1: float, floors: int, out: float) -> void:
	s.at(x, 0.095, (z0+z1)/2, out*PI/2)
	var d := z1-z0
	s.box(-d/2, 0, 0, d/2, floors*3.6+0.3, 0.06, Shaper.BRICK, RED)
	for k in floors:
		s.box(-d/2, k*3.6+3.4, 0.06, d/2, k*3.6+3.52, 0.12, Shaper.PLASTER, STONE)
		for c in [-d*0.28, d*0.28]: _sham(s, c-0.95, c+0.95, k*3.6+0.95, k*3.6+2.96, 0.06)
	s.box(-d/2, 0, 0.06, d/2, 0.6, 0.11, Shaper.CONCRETE, PLINTH)
	s.pop()

# ───────── 只看外面的配楼 ─────────
## 画在墙面上的窗：窗套凸出来，玻璃退在里头，中梃和气窗，有的拉着帘子
func _sham(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	s.box(x0-0.1, y0-0.12, z, x1+0.1, y0, z+0.17, Shaper.PLASTER, STONE)
	s.box(x0-0.1, y1, z, x1+0.1, y1+0.1, z+0.12, Shaper.PLASTER, STONE)
	for x in [x0-0.1, x1]: s.box(x, y0, z, x+0.1, y1, z+0.09, Shaper.PLASTER, STONE)
	var on := s.rf() < 0.42
	var glass := s.vary(Color("33434d"), 0.14)
	var ym := lerpf(y0, y1, 0.72)
	var k := s.rnd(0.45, 0.85)
	if on:
		s.quad(Vector3(x0, y0, z+0.012), Vector3(x1, y0, z+0.012), Vector3(x1, y1, z+0.012), Vector3(x0, y1, z+0.012), Vector3.BACK, Shaper.GLOW, LAMPLIGHT, PackedVector2Array([Vector2(k*0.55, 1), Vector2(k*0.55, 1), Vector2(k, 1), Vector2(k, 1)]))
	else:
		s.quad(Vector3(x0, y0, z+0.012), Vector3(x1, y0, z+0.012), Vector3(x1, y1, z+0.012), Vector3(x0, y1, z+0.012), Vector3.BACK, Shaper.GLOSS, glass)
		if s.rf() < 0.5:
			var cloth := s.vary(Color("5e696d"), 0.12)
			var wide := (x1-x0)*s.rnd(0.12, 0.3)
			for q in [[x0, x0+wide], [x1-wide, x1]]: s.quad(Vector3(q[0], y0, z+0.016), Vector3(q[1], y0, z+0.016), Vector3(q[1], y1, z+0.016), Vector3(q[0], y1, z+0.016), Vector3.BACK, Shaper.GLOSS, cloth)
	var bar := Color("8d979b")
	for x in [x0, (x0+x1)/2-0.025, x1-0.05]: s.box(x, y0, z+0.016, x+0.05, y1, z+0.055, Shaper.PAINT, bar)
	for y in [y0, ym, y1-0.05]: s.box(x0, y, z+0.016, x1, y+0.05, z+0.05, Shaper.PAINT, bar)

## 一面配楼的墙。墙面在 z，每 4 米一扇窗；skip(起, 止, 层) 说哪扇不要
func _brickwork(s: Shaper, length: float, z: float, from: int, floors: int) -> void:
	for j in int(length/4):
		var a := j*4-length/2+0.9
		for k in range(from, floors):
			_sham(s, a, a+2.25, k*3.6+1, k*3.6+3, z)
			if k > 0 and length > 30 and (j*3+k)%5 == 0:
				s.push(Transform3D(Basis.IDENTITY, Vector3(a+1.12, k*3.6-0.02, z)))
				_aircon(s, 0)
				s.pop()
		if j%3 == 2 and a+3.1 < length/2 and from == 0: s.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, z))); _downpipe(s, a+3.1, floors*3.6); s.pop()
	for k in range(from, floors):
		s.box(-length/2-0.02, k*3.6+3.4, z, length/2+0.02, k*3.6+3.52, z+0.07, Shaper.PLASTER, STONE)

## 檐口上再起女儿墙和屋顶设备；长边不在 X 上时转过来铺
func _cap(s: Shaper, x: float, y: float, z: float, w: float, d: float) -> void:
	if w >= d: _roof(s, x, y, z, w, d)
	else: _roof(s, x, y, z, d, w, PI/2)

func _wing(s: Shaper, x: float, z: float, w: float, d: float, floors: int, roof := true) -> void:
	s.at(x, 0, z)
	var top := floors*3.6
	s.solid_box(-w/2, 0, -d/2, w/2, top, d/2, Shaper.BRICK, RED)
	s.box(-w/2-0.4, top, -d/2-0.4, w/2+0.4, top+0.5, d/2+0.4, Shaper.PLASTER, STONE, {py = [Shaper.CONCRETE, Color("7e7d78")]})
	s.box(-w/2-0.22, top-0.22, -d/2-0.22, w/2+0.22, top, d/2+0.22, Shaper.PLASTER, STONE)
	for i in 4:
		var length := w if i%2 == 0 else d
		var edge := (d if i%2 == 0 else w)/2
		s.at(0, 0, 0, i*PI/2)
		_brickwork(s, length, edge, 0, floors)
		s.box(-length/2-0.06, 0.05, edge, length/2+0.06, 0.6, edge+0.06, Shaper.CONCRETE, PLINTH)
		s.pop()
	s.pop()
	if roof: _cap(s, x, top+0.5, z, w, d)

# ───────── 幕墙 ─────────
## 一面玻璃幕墙：一格一格深浅不一，几格夜里亮。局部 +Z 朝外；holes 是 [x0, x1, y0, y1]，不铺玻璃的地方
func _curtain(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, wide: float, tall: float, holes := []) -> void:
	var nx := maxi(1, roundi((x1-x0)/wide))
	var ny := maxi(1, roundi((y1-y0)/tall))
	for i in nx:
		for j in ny:
			var a := lerpf(x0, x1, float(i)/nx)
			var b := lerpf(x0, x1, float(i+1)/nx)
			var c := lerpf(y0, y1, float(j)/ny)
			var d := lerpf(y0, y1, float(j+1)/ny)
			if holes.any(func(h): return b > h[0]+0.05 and a < h[1]-0.05 and d > h[2]+0.05 and c < h[3]-0.05): continue
			_cell(s, Vector3(a, c, z), Vector3(b, c, z), d-c, Vector3.BACK)
			s.box(a-0.03, c, z, a+0.03, d, z+0.09, Shaper.SATIN_STEEL, PLATE)
			s.box(a, c-0.03, z, b, c+0.03, z+0.06, Shaper.SATIN_STEEL, PLATE)

## 幕墙的一格：下沿一条不透明的窗间板，上头是玻璃
func _cell(s: Shaper, a: Vector3, b: Vector3, h: float, n: Vector3) -> void:
	var low := Vector3.UP*h*0.2
	var up := Vector3.UP*h
	s.quad(a, b, b+low, a+low, n, Shaper.GLOSS, s.vary(Color("3a4b56"), 0.1))
	if s.rf() < 0.3:
		var k := s.rnd(0.35, 0.8)
		s.quad(a+low, b+low, b+up, a+up, n, Shaper.GLOW, LAMPLIGHT, PackedVector2Array([Vector2(k*0.5, 1), Vector2(k*0.5, 1), Vector2(k, 1), Vector2(k, 1)]))
	else: s.quad(a+low, b+low, b+up, a+up, n, Shaper.GLOSS, s.vary(BLUE, 0.16))

# ───────── 围墙 ─────────
## 临街两段是砖垛铁艺栏杆，其余三面是带压顶的实墙，隔四米一个垛子
func _wall(s: Shaper, x: float, z: float, end_x: float, end_z: float) -> void:
	var length := Vector2(end_x-x, end_z-z).length()
	var open := z == 0 and end_z == 0
	s.at(x, 0, z, atan2(z-end_z, end_x-x))
	s.col(0, 0, -0.18, length, 2.3, 0.18)
	var tall := 0.62 if open else 2.2
	s.box(0, 0, -0.14, length, tall, 0.14, Shaper.BRICK, RED)
	s.box(0, 0.02, -0.18, length, 0.3, 0.18, Shaper.CONCRETE, PLINTH)
	s.box(0, tall, -0.2, length, tall+0.09, 0.2, Shaper.PLASTER, STONE)
	var n := maxi(1, roundi(length/4))
	for i in n+1:
		var a := length*i/n
		s.box(a-0.24, 0, -0.24, a+0.24, 2.42, 0.24, Shaper.BRICK, RED)
		s.box(a-0.3, 2.42, -0.3, a+0.3, 2.54, 0.3, Shaper.PLASTER, STONE)
		if not open or i == n: continue
		var b := length*(i+1)/n
		for y in [0.86, 2.02]: s.box(a+0.24, y, -0.02, b-0.24, y+0.05, 0.02, Shaper.PAINT, Color("2b3236"))
		var bars := roundi((b-a-0.48)/0.13)
		for k in range(1, bars):
			var u := lerpf(a+0.24, b-0.24, float(k)/bars)
			s.box(u-0.009, 0.71, -0.009, u+0.009, 2.2, 0.009, Shaper.PAINT, Color("2b3236"))
	s.pop()
