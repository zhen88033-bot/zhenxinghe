extends RefCounted
## 车里车外的小零件：座椅、仪表、出风口、屏幕、踏板、挡把、后视镜、门板、车牌、门缝、安全带。
## 都画进传进来的 Shaper。车头朝 +x，y 向上，驾驶位在 -z 侧，单位米。
## 工具/皮卡.gd、工具/跑车.gd、工具/破晓.gd 造网格时用，天隼、公交、共享车在运行时也用。
## 仪表盘面用 GLOW：白天是黑表盘，开车灯后背光亮起；屏幕用 SCREEN，一直亮。

const INK := Color("141619")
const CHROME := Color("c9ced2")
const RUBBER := Color("1d1d1f")
const STITCH := Color("b9ae98")
const PLATE_BLUE := Color("1f4fb8")
const PLATE_GREEN := Color("4fb36a")

## 以中心和尺寸画方块
static func box(s: Shaper, c: Vector3, size: Vector3, mat: int, col: Color) -> void:
	s.box(c.x - size.x / 2, c.y - size.y / 2, c.z - size.z / 2, c.x + size.x / 2, c.y + size.y / 2, c.z + size.z / 2, mat, col)

static func _axes(n: Vector3) -> Array[Vector3]:
	var u := (Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).cross(n).normalized()
	return [u, n.cross(u)]

## 圆片，正面朝 n；light 只对 GLOW、SCREEN 有用
static func disc(s: Shaper, o: Vector3, n: Vector3, r: float, col: Color, mat := Shaper.PLAIN, light := 0.0, sides := 18) -> void:
	var a := _axes(n)
	for i in sides:
		var p := float(i) / sides * TAU
		var q := float(i + 1) / sides * TAU
		for k: Vector3 in [o, o + (a[1] * cos(p) + a[0] * sin(p)) * r, o + (a[1] * cos(q) + a[0] * sin(q)) * r]:
			s.v(k, n, col, mat, light)

## 圆环，轴朝 n
static func ring(s: Shaper, o: Vector3, n: Vector3, r: float, t: float, col: Color, mat := Shaper.CHROME, sides := 20) -> void:
	var a := _axes(n)
	var pts := []
	for i in sides + 1:
		var p := float(i) / sides * TAU
		pts.append(o + (a[1] * cos(p) + a[0] * sin(p)) * r)
	s.path(pts, t, 4, mat, col)

## 长方形灯片或贴面，正面朝 n，w 横、h 竖
static func panel(s: Shaper, c: Vector3, n: Vector3, w: float, h: float, col: Color, mat := Shaper.GLOW, light := 0.8) -> void:
	var a := _axes(n)
	var x := a[0] * w / 2
	var y := a[1] * h / 2
	for k: Vector3 in [c - x - y, c + x - y, c + x + y, c - x - y, c + x + y, c - x + y]:
		s.v(k, n, col, mat, light)

## 车身上的一道缝：两点之间的细黑线，沿法线 n 浮出一点免得闪
static func seam(s: Shaper, a: Vector3, b: Vector3, n: Vector3, col := INK) -> void:
	s.tube(a + n * 0.002, b + n * 0.002, 0.0045, 0.0045, 4, Shaper.PLAIN, col)

## 圆表。表面朝 n（一般是 -x，对着司机），value 0..1 是指针的位置
static func gauge(s: Shaper, o: Vector3, n: Vector3, r: float, value := 0.3, face := Color("cfe6ff")) -> void:
	var a := _axes(n)
	s.tube(o - n * 0.03, o, r * 1.14, r * 1.1, 20, Shaper.PLAIN, INK, true)
	disc(s, o + n * 0.002, n, r, face, Shaper.GLOW, 0.22, 24)
	ring(s, o + n * 0.004, n, r * 1.06, 0.005, CHROME, Shaper.CHROME, 24)
	for k in 11:
		var t := deg_to_rad(225.0 - k * 27.0)
		var d := a[0] * cos(t) + a[1] * sin(t)
		s.tube(o + n * 0.004 + d * r * (0.74 if k % 2 == 0 else 0.82), o + n * 0.004 + d * r * 0.93, 0.0035, 0.0035, 3, Shaper.PLAIN, Color("eef1f2"))
	var t := deg_to_rad(225.0 - value * 270.0)
	var tip := a[0] * cos(t) + a[1] * sin(t)
	s.tube(o + n * 0.007 - tip * r * 0.15, o + n * 0.007 + tip * r * 0.85, 0.004, 0.002, 4, Shaper.GLOW, Color("ff4a2a"))
	disc(s, o + n * 0.009, n, r * 0.12, INK, Shaper.PLAIN, 0.0, 10)

## 圆出风口
static func vent(s: Shaper, o: Vector3, n: Vector3, r: float) -> void:
	var a := _axes(n)
	disc(s, o - n * 0.006, n, r, INK, Shaper.PLAIN, 0.0, 16)
	ring(s, o, n, r, 0.007, CHROME, Shaper.CHROME, 18)
	for k: float in [-0.5, 0.0, 0.5]:
		var half := r * sqrt(1.0 - k * k) * 0.9
		s.tube(o - n * 0.002 + a[1] * k * r - a[0] * half, o - n * 0.002 + a[1] * k * r + a[0] * half, 0.005, 0.005, 4, Shaper.PLAIN, Color("2b2e33"))

## 方出风口，面朝 -x
static func vent_box(s: Shaper, c: Vector3, w: float, h: float) -> void:
	box(s, c, Vector3(0.02, h + 0.016, w + 0.016), Shaper.CHROME, CHROME)
	box(s, c + Vector3(-0.004, 0, 0), Vector3(0.016, h, w), Shaper.PLAIN, INK)
	for i in 4:
		box(s, c + Vector3(-0.012, -h / 2 + h * (i + 0.5) / 4, 0), Vector3(0.006, 0.006, w * 0.96), Shaper.PLAIN, Color("30343a"))

## 屏幕，面朝 -x；tilt 绕 z 后仰的角度。上面画几块亮条当界面
static func screen(s: Shaper, c: Vector3, w: float, h: float, glow: Color, tilt := 0.0) -> void:
	s.push(Transform3D(Basis(Vector3.BACK, tilt), c))
	box(s, Vector3.ZERO, Vector3(0.022, h + 0.024, w + 0.024), Shaper.PLAIN, INK)
	panel(s, Vector3(-0.0115, 0, 0), Vector3.LEFT, w, h, Shaper.dim(glow, 0.35), Shaper.SCREEN, 0.5)
	panel(s, Vector3(-0.012, h * 0.36, 0), Vector3.LEFT, w * 0.92, h * 0.12, glow, Shaper.SCREEN, 0.9)
	panel(s, Vector3(-0.012, -h * 0.08, -w * 0.22), Vector3.LEFT, w * 0.4, h * 0.5, Shaper.dim(glow, 0.7), Shaper.SCREEN, 0.7)
	for i in 3:
		panel(s, Vector3(-0.012, h * (0.1 - i * 0.14), w * 0.22), Vector3.LEFT, w * 0.36, h * 0.07, glow, Shaper.SCREEN, 0.8)
	s.pop()

## 座椅。at 是坐垫顶面中心，面朝 +x。sport 时两侧包裹更高、头枕和靠背连成一体
static func seat(s: Shaper, at: Vector3, w: float, main: Color, trim := STITCH, sport := false, recline := 0.24, depth := 0.5, back_h := 0.6) -> void:
	var side := w * (0.2 if sport else 0.15)
	var dark := Shaper.dim(main, 0.72)
	# 滑轨和座架
	for z: float in [-1, 1]:
		box(s, at + Vector3(0, -0.2, z * (w / 2 - 0.07)), Vector3(depth * 1.05, 0.03, 0.035), Shaper.METAL, Color("55595e"))
		box(s, at + Vector3(0, -0.15, z * (w / 2 - 0.07)), Vector3(depth * 0.7, 0.07, 0.025), Shaper.PLAIN, INK)
	# 坐垫：中间一块，两侧鼓起，前缘圆润
	box(s, at + Vector3(0, -0.055, 0), Vector3(depth, 0.11, w - 2 * side), Shaper.PAINT, main)
	for z: float in [-1, 1]:
		box(s, at + Vector3(0, -0.04 + (0.025 if sport else 0.0), z * (w / 2 - side / 2)), Vector3(depth, 0.14 + (0.05 if sport else 0.0), side), Shaper.PAINT, dark)
		box(s, at + Vector3(0, 0.002, z * (w / 2 - side - 0.004)), Vector3(depth * 0.94, 0.004, 0.006), Shaper.PLAIN, trim)
	s.tube(at + Vector3(depth / 2, -0.06, -w / 2 + side), at + Vector3(depth / 2, -0.06, w / 2 - side), 0.052, 0.052, 10, Shaper.PAINT, main)
	for i in 3:
		box(s, at + Vector3(-depth / 2 + depth * (i + 1) / 4, 0.002, 0), Vector3(0.006, 0.004, w - 2 * side), Shaper.PLAIN, trim)
	box(s, at + Vector3(depth * 0.2, -0.1, w / 2 + 0.012), Vector3(0.1, 0.025, 0.02), Shaper.PLAIN, INK)  # 调节把手
	# 靠背，绕坐垫后缘往后仰
	s.push(Transform3D(Basis(Vector3.BACK, recline), at + Vector3(-depth / 2 + 0.05, -0.03, 0)))
	box(s, Vector3(-0.06, back_h / 2, 0), Vector3(0.1, back_h, w - 2 * side), Shaper.PAINT, main)
	box(s, Vector3(-0.125, back_h / 2, 0), Vector3(0.035, back_h, w * 0.96), Shaper.PLAIN, Shaper.dim(main, 0.5))
	for z: float in [-1, 1]:
		var bh := back_h * (0.86 if sport else 0.78)
		box(s, Vector3(-0.05 + (0.02 if sport else 0.0), bh / 2 + 0.02, z * (w / 2 - side / 2)), Vector3(0.14 + (0.07 if sport else 0.0), bh, side), Shaper.PAINT, dark)
		box(s, Vector3(-0.009, back_h * 0.45, z * (w / 2 - side - 0.004)), Vector3(0.004, back_h * 0.8, 0.006), Shaper.PLAIN, trim)
	for y: float in [0.22, 0.36, 0.5]:
		box(s, Vector3(-0.009, back_h * y / 0.6, 0), Vector3(0.004, 0.006, w - 2 * side), Shaper.PLAIN, trim)
	if sport:
		box(s, Vector3(-0.06, back_h + 0.12, 0), Vector3(0.11, 0.24, w * 0.56), Shaper.PAINT, main)
		box(s, Vector3(-0.004, back_h * 0.5, 0), Vector3(0.003, back_h * 0.86, 0.05), Shaper.PLAIN, trim)
		for z: float in [-0.08, 0.08]:
			box(s, Vector3(-0.003, back_h - 0.02, z), Vector3(0.004, 0.07, 0.035), Shaper.PLAIN, INK)  # 安全带穿孔
	else:
		for z: float in [-0.08, 0.08]:
			s.tube(Vector3(-0.07, back_h - 0.02, z), Vector3(-0.07, back_h + 0.08, z), 0.007, 0.007, 6, Shaper.CHROME, CHROME)
		box(s, Vector3(-0.06, back_h + 0.15, 0), Vector3(0.11, 0.15, w * 0.52), Shaper.PAINT, main)
		box(s, Vector3(-0.004, back_h + 0.15, 0), Vector3(0.003, 0.004, w * 0.44), Shaper.PLAIN, trim)
	s.pop()

## 收着的安全带：从上面的出口垂到下面的卡扣
static func belt(s: Shaper, top: Vector3, bottom: Vector3, col := Color("2a2c30")) -> void:
	box(s, top, Vector3(0.05, 0.07, 0.03), Shaper.PLAIN, INK)
	s.tube(top, bottom, 0.012, 0.012, 4, Shaper.CLOTH, col)
	box(s, bottom, Vector3(0.05, 0.03, 0.025), Shaper.CHROME, CHROME)

## 踏板，floor 是脚下地板的高度。manual 多一块离合
static func pedals(s: Shaper, x: float, floor: float, z: float, manual := false) -> void:
	box(s, Vector3(x - 0.02, floor + 0.006, z), Vector3(0.36, 0.012, 0.42), Shaper.PLAIN, RUBBER)  # 脚垫
	var list := [[0.1, 0.06, 0.07], [-0.06, 0.08, 0.06]]  # 油门、刹车：横向位置、宽、高
	if manual: list.append([-0.17, 0.06, 0.06])
	for p: Array in list:
		var pz: float = z + p[0]
		s.tube(Vector3(x + 0.1, floor + 0.3, pz), Vector3(x + 0.01, floor + 0.11, pz), 0.009, 0.009, 6, Shaper.METAL, Color("4a4d52"))
		box(s, Vector3(x, floor + 0.1, pz), Vector3(0.02, p[2] + 0.02, p[1]), Shaper.PLAIN, RUBBER)
		for i in 3:
			box(s, Vector3(x - 0.011, floor + 0.08 + i * 0.02, pz), Vector3(0.004, 0.006, p[1] * 0.85), Shaper.CHROME, CHROME)

## 挡把，at 是中控台面上的位置。auto 时短把加挡位板
static func shifter(s: Shaper, at: Vector3, auto := true, knob := INK) -> void:
	if auto:
		box(s, at + Vector3(0, 0.005, 0), Vector3(0.16, 0.012, 0.08), Shaper.CHROME, Color("3a3e44"))
		for i in 4:
			box(s, at + Vector3(0.05 - i * 0.03, 0.012, 0.03), Vector3(0.012, 0.003, 0.012), Shaper.GLOW, Color("f4f6ff") if i else Color("ff5533"))
		s.tube(at, at + Vector3(-0.01, 0.07, 0), 0.01, 0.009, 8, Shaper.CHROME, CHROME)
		s.ell(at + Vector3(-0.012, 0.1, 0), Vector3(0.028, 0.04, 0.026), 12, 8, Shaper.PAINT, knob)
	else:
		s.tube(at, at + Vector3(0, 0.05, 0), 0.045, 0.022, 10, Shaper.PAINT, INK)  # 防尘套
		s.tube(at + Vector3(0, 0.04, 0), at + Vector3(-0.03, 0.2, 0), 0.008, 0.008, 8, Shaper.CHROME, CHROME)
		s.ell(at + Vector3(-0.032, 0.22, 0), Vector3(0.03, 0.03, 0.03), 12, 8, Shaper.PAINT, knob)
		disc(s, at + Vector3(-0.032, 0.251, 0), Vector3.UP, 0.016, CHROME, Shaper.CHROME, 0.0, 10)

## 手刹
static func handbrake(s: Shaper, at: Vector3) -> void:
	box(s, at, Vector3(0.12, 0.02, 0.05), Shaper.PAINT, INK)
	s.tube(at + Vector3(0.05, 0.01, 0), at + Vector3(-0.17, 0.08, 0), 0.016, 0.014, 8, Shaper.PAINT, Color("26282c"))
	s.tube(at + Vector3(-0.17, 0.08, 0), at + Vector3(-0.19, 0.088, 0), 0.008, 0.008, 6, Shaper.CHROME, CHROME)

## 车内后视镜，at 是镜子中心
static func mirror(s: Shaper, at: Vector3) -> void:
	s.tube(at + Vector3(0.03, 0.07, 0), at + Vector3(0.01, 0.0, 0), 0.008, 0.008, 6, Shaper.PLAIN, INK)
	box(s, at, Vector3(0.03, 0.065, 0.24), Shaper.PLAIN, INK)
	box(s, at + Vector3(-0.016, 0, 0), Vector3(0.003, 0.05, 0.22), Shaper.CHROME, Color("aab9c6"))

## 遮阳板，at 是转轴中点
static func visor(s: Shaper, at: Vector3, w: float, col: Color) -> void:
	s.tube(at + Vector3(0, 0, -w / 2), at + Vector3(0, 0, w / 2), 0.008, 0.008, 6, Shaper.PLAIN, INK)
	box(s, at + Vector3(-0.07, -0.01, 0), Vector3(0.14, 0.014, w), Shaper.PAINT, col)
	box(s, at + Vector3(-0.07, -0.0175, w * 0.3), Vector3(0.03, 0.002, 0.05), Shaper.PLAIN, INK)  # 收起时朝下的卡扣

## 转向柱护罩和两根拨杆，at 是方向盘中心
static func column(s: Shaper, at: Vector3) -> void:
	s.tube(at + Vector3(0.05, 0, 0), at + Vector3(0.26, -0.04, 0), 0.045, 0.055, 10, Shaper.PAINT, INK)
	for z: float in [-1, 1]:
		s.tube(at + Vector3(0.09, 0.01, z * 0.04), at + Vector3(0.07, 0.0, z * 0.17), 0.007, 0.006, 6, Shaper.PAINT, INK)
		box(s, at + Vector3(0.07, 0.0, z * 0.17), Vector3(0.02, 0.016, 0.03), Shaper.PLAIN, INK)
	disc(s, at + Vector3(0.14, -0.02, 0.06), Vector3.LEFT, 0.018, CHROME, Shaper.CHROME, 0.0, 12)  # 点火锁

## 门板，贴在 z 处的内壁上；inward 是朝车里的方向（+1 或 -1）
static func door_card(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, inward: float, col: Color, trim := CHROME) -> void:
	var n := Vector3(0, 0, inward)
	var mid := (x0 + x1) / 2
	var h := y1 - y0
	box(s, Vector3(mid, (y0 + y1) / 2, z + inward * 0.012), Vector3(x1 - x0, h, 0.024), Shaper.PAINT, col)
	box(s, Vector3(mid, y1 - 0.02, z + inward * 0.028), Vector3(x1 - x0, 0.04, 0.012), Shaper.PAINT, Shaper.dim(col, 0.7))
	box(s, Vector3(mid, y0 + h * 0.66, z + inward * 0.026), Vector3((x1 - x0) * 0.86, 0.006, 0.008), Shaper.CHROME if trim == CHROME else Shaper.PLAIN, trim)
	# 扶手、拉手、开门把手、车窗按钮
	box(s, Vector3(mid - 0.05, y0 + h * 0.5, z + inward * 0.05), Vector3((x1 - x0) * 0.5, 0.04, 0.06), Shaper.PAINT, Shaper.dim(col, 0.8))
	box(s, Vector3(mid + (x1 - x0) * 0.22, y0 + h * 0.58, z + inward * 0.04), Vector3(0.12, 0.03, 0.025), Shaper.PLAIN, INK)
	box(s, Vector3(x1 - 0.12, y0 + h * 0.74, z + inward * 0.03), Vector3(0.07, 0.02, 0.012), Shaper.CHROME, CHROME)
	for i in 2:
		box(s, Vector3(mid - 0.12 + i * 0.05, y0 + h * 0.5 + 0.022, z + inward * 0.06), Vector3(0.03, 0.006, 0.02), Shaper.PLAIN, INK)
	# 喇叭网
	var spk := Vector3(x1 - 0.14, y0 + h * 0.22, z + inward * 0.025)
	disc(s, spk, n, minf(0.07, h * 0.18), Color("2a2c30"), Shaper.PLAIN, 0.0, 16)
	ring(s, spk + n * 0.002, n, minf(0.07, h * 0.18), 0.004, trim, Shaper.CHROME, 16)

## 车牌：底色、白边和七个字（黄牌传黑色 ink）。facing 是 +1（车头）或 -1（车尾），车牌立在 x 处
static func plate(s: Shaper, c: Vector3, facing: float, col := PLATE_BLUE, light := false, ink := Color("f3f5f7")) -> void:
	var n := Vector3(facing, 0, 0)
	box(s, c - n * 0.006, Vector3(0.012, 0.16, 0.47), Shaper.PLAIN, INK)
	panel(s, c + n * 0.001, n, 0.44, 0.14, col, Shaper.PAINT, 0.0)
	var white := ink
	for y: float in [-0.064, 0.064]:
		box(s, c + n * 0.002 + Vector3(0, y, 0), Vector3(0.002, 0.005, 0.425), Shaper.PLAIN, white)
	for z: float in [-0.21, 0.21]:
		box(s, c + n * 0.002 + Vector3(0, 0, z), Vector3(0.002, 0.13, 0.005), Shaper.PLAIN, white)
	# 七个字用几笔横竖拼，远看像字就行
	for i in 7:
		var zc := -0.168 + i * 0.053 + (0.016 if i >= 2 else 0.0)
		zc *= -facing
		var at := c + n * 0.003 + Vector3(0, 0, zc)
		box(s, at + Vector3(0, 0.035, 0), Vector3(0.002, 0.007, 0.036), Shaper.PLAIN, white)
		box(s, at - Vector3(0, 0.035, 0), Vector3(0.002, 0.007, 0.036), Shaper.PLAIN, white)
		box(s, at + Vector3(0, 0, -0.015 if (i * 7 + 3) % 3 else 0.015), Vector3(0.002, 0.075, 0.007), Shaper.PLAIN, white)
		if i % 2 == 0: box(s, at, Vector3(0.002, 0.007, 0.03), Shaper.PLAIN, white)
		if i == 0: box(s, at + Vector3(0, 0, 0.012), Vector3(0.002, 0.075, 0.006), Shaper.PLAIN, white)
	box(s, c + n * 0.003 + Vector3(0, 0, facing * 0.088), Vector3(0.002, 0.012, 0.012), Shaper.PLAIN, white)  # 省字母后的圆点
	for z: float in [-0.17, 0.17]:
		disc(s, c + n * 0.004 + Vector3(0, 0.05, z), n, 0.008, CHROME, Shaper.CHROME, 0.0, 8)  # 螺钉
	if light:
		box(s, c + n * 0.02 + Vector3(0, 0.09, 0), Vector3(0.03, 0.02, 0.12), Shaper.PLAIN, INK)
		panel(s, c + n * 0.02 + Vector3(0, 0.079, 0), Vector3.DOWN, 0.1, 0.02, Color("fff6dc"), Shaper.GLOW, 0.4)

## 车标：一块圆章，面朝 n
static func badge(s: Shaper, c: Vector3, n: Vector3, r: float, col := CHROME) -> void:
	disc(s, c, n, r, Shaper.dim(col, 0.5), Shaper.CHROME, 0.0, 16)
	ring(s, c + n * 0.003, n, r * 0.92, r * 0.12, col, Shaper.CHROME, 16)
	var a := _axes(n)
	s.tube(c + n * 0.004 - a[0] * r * 0.55 - a[1] * r * 0.3, c + n * 0.004 + a[1] * r * 0.5, r * 0.1, r * 0.1, 4, Shaper.CHROME, col)
	s.tube(c + n * 0.004 + a[0] * r * 0.55 - a[1] * r * 0.3, c + n * 0.004 + a[1] * r * 0.5, r * 0.1, r * 0.1, 4, Shaper.CHROME, col)

## 车轮细节：刹车盘、轮毂盖上的螺母、气门嘴。原点在轴心，轴是 z，d 是外侧（+1 或 -1）
static func hub_bolts(s: Shaper, d: float, r: float, z: float, count := 5) -> void:
	for i in count:
		var a := i * TAU / count + 0.3
		var p := Vector3(cos(a) * r, sin(a) * r, z * d)
		s.tube(p, p + Vector3(0, 0, d * 0.014), 0.011, 0.009, 6, Shaper.CHROME, CHROME, true)

static func brake_disc(s: Shaper, r: float, half: float) -> void:
	s.tube(Vector3(0, 0, -half), Vector3(0, 0, half), r, r, 28, Shaper.METAL, Color("7d8084"), true, Shaper.METAL, Color("8a8d91"))
	s.tube(Vector3(0, 0, -half - 0.003), Vector3(0, 0, half + 0.003), r * 0.45, r * 0.45, 16, Shaper.PLAIN, Color("2a2b2e"), true)
