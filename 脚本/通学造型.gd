extends RefCounted
## 上学坐的两种车：通学公交（里外一体，门真的会开，人能在过道里走）和爸妈的车的车厢内饰（外壳用街车的越野）。
## 车头朝 -Z，车门在 +X（右手）一侧，和街上的车一致。
const K := preload("res://脚本/车饰.gd")
const HALF := 4.3
const WIDE := 1.22
const FLOOR := 0.5
const ROOF := 2.62
const DOOR := Vector2(-3.55, -2.6)    ## 车门在 z 上的起止
const ROWS := [-0.95, -0.1, 0.75, 1.6, 2.45, 3.3]
const SEAT := 0.42                    ## 座面离车厢地板多高
const PAINT := Color("e8a51e")
const TRIM := Color("1f6e5a")
const PALE := Color("eceae0")
const DARK := Color("1b2229")
const STEEL := Color("c9ced2")
const WHEELS := [-1.75, 2.55]
const R := 0.42
static var _bus: ArrayMesh
static var _leaf: ArrayMesh
static var _cabin := {}      # 车漆颜色 -> 车厢

static func bus() -> ArrayMesh:
	if _bus: return _bus
	var s := Shaper.new(311)
	var h := HALF
	var w := WIDE
	# 地板、车顶、底盘
	s.box(-w + .05, FLOOR - .08, -h + .05, w - .05, FLOOR, h - .05, Shaper.PAINT, Color("5b6266"))
	s.box(-.24, FLOOR, -2.4, .24, FLOOR + .006, h - .3, Shaper.PAINT, Color("7b8388"))
	s.box(-.95, .28, -h + .4, .95, FLOOR - .08, h - .4, Shaper.PLAIN, DARK)
	s.box(-w, ROOF, -h, w, ROOF + .14, h, Shaper.PAINT, PALE)
	s.box(-w + .1, ROOF + .14, -h + .25, w - .1, ROOF + .19, h - .25, Shaper.PAINT, PALE)
	s.box(-.7, ROOF + .19, -.6, .7, ROOF + .36, 1.5, Shaper.PAINT, STEEL)
	# 两侧：下半截车身让开轮子，上半截是窗和立柱
	for side: float in [-1, 1]:
		var a := minf(side * w, side * (w - .06))
		var b := maxf(side * w, side * (w - .06))
		var cuts := []
		for z: float in WHEELS: cuts.append(Vector2(z - .52, z + .52))
		if side > 0: cuts.append(DOOR)
		cuts.sort_custom(func(p, q): return p.x < q.x)
		var from := -h
		for c: Vector2 in cuts + [Vector2(h, h)]:
			s.box(a, .32, from, b, .98, c.x, Shaper.PAINT, PAINT)
			from = c.y
		from = -h
		for c: Vector2 in ([DOOR] if side > 0 else []) + [Vector2(h, h)]:
			s.box(a, .98, from, b, 1.36, c.x, Shaper.PAINT, PAINT)
			s.box(a - .004, 1.1, from, b + .004, 1.2, c.x, Shaper.PAINT, TRIM)
			s.box(a, 2.32, from, b, ROOF, c.x, Shaper.PAINT, PAINT)
			from = c.y
		if side > 0: s.box(a, 2.45, DOOR.x, b, ROOF, DOOR.y, Shaper.PAINT, PAINT)
		var posts := [-h + .04, DOOR.x, DOOR.y, -1.3, 0.0, 1.3, 2.6, h - .04]
		for z: float in posts: s.box(a, 1.36, z - .04, b, 2.32, z + .04, Shaper.PAINT, DARK)
		for i in posts.size() - 1:
			if side > 0 and i == 1: continue
			var x := side * (w - .03)
			for n: float in [-1, 1]:
				s.glass(Vector3(x, 1.36, posts[i]), Vector3(x, 1.36, posts[i + 1]), Vector3(x, 2.32, posts[i + 1]), Vector3(x, 2.32, posts[i]), Vector3(n, 0, 0))
		for z: float in WHEELS:   # 轮拱
			s.box(minf(side * w, side * (w - .4)), .9, z - .52, maxf(side * w, side * (w - .4)), .98, z + .52, Shaper.PAINT, DARK)
			for d: float in [-1, 1]: s.box(minf(side * w, side * (w - .4)), .3, z + d * .52 - .02, maxf(side * w, side * (w - .4)), .98, z + d * .52 + .02, Shaper.PAINT, DARK)
			s.box(minf(side * (w - .4), side * (w - .44)), .3, z - .52, maxf(side * (w - .4), side * (w - .44)), .98, z + .52, Shaper.PAINT, Color("5b6266"))
		# 后视镜
		s.path([Vector3(side * 1.1, 2.45, -h), Vector3(side * 1.35, 2.42, -h - .22), Vector3(side * 1.38, 2.2, -h - .24)], .02, 6, Shaper.PAINT, DARK)
		s.box(side * 1.38 - .1, 1.8, -h - .28, side * 1.38 + .1, 2.2, -h - .22, Shaper.PAINT, DARK)
		s.box(side * 1.38 - .08, 1.83, -h - .22, side * 1.38 + .08, 2.17, -h - .215, Shaper.CHROME, Color("9fb4c4"))
		# 灯
		s.box(side * .92 - .17, .7, -h - .02, side * .92 + .17, .88, -h, Shaper.CHROME, Color("fff3dc"))
		s.box(side * 1.0 - .1, .8, h, side * 1.0 + .1, 1.2, h + .02, Shaper.PAINT, Color("b5202c"))
	# 车头车尾
	s.box(-w, .32, -h, w, 1.2, -h + .06, Shaper.PAINT, PAINT)
	s.box(-w, 2.3, -h, w, ROOF, -h + .06, Shaper.PAINT, DARK)
	s.box(-w, .32, h - .06, w, 1.4, h, Shaper.PAINT, PAINT)
	s.box(-w, 2.25, h - .06, w, ROOF, h, Shaper.PAINT, PAINT)
	s.box(-w, .3, -h - .05, w, .5, -h + .02, Shaper.PAINT, DARK)
	s.box(-w, .3, h - .02, w, .5, h + .05, Shaper.PAINT, DARK)
	for n: float in [-1, 1]:
		s.glass(Vector3(-w, 1.2, -h + .03), Vector3(w, 1.2, -h + .03), Vector3(w, 2.3, -h + .03), Vector3(-w, 2.3, -h + .03), Vector3(0, 0, n))
		s.glass(Vector3(-w, 1.4, h - .03), Vector3(w, 1.4, h - .03), Vector3(w, 2.25, h - .03), Vector3(-w, 2.25, h - .03), Vector3(0, 0, n))
	# 司机这块：座椅、仪表台、方向盘、投币箱、隔挡
	s.box(-1.12, FLOOR, -h + .1, .75, 1.18, -h + .5, Shaper.PAINT, Color("33383e"))
	s.box(-1.05, 1.18, -h + .28, -.3, 1.3, -h + .5, Shaper.PAINT, DARK)
	for x: float in [-.85, -.55]: s.box(x - .07, 1.2, -h + .5, x + .07, 1.29, -h + .505, Shaper.SCREEN, Color("bfe4ff"))
	s.box(-.95, .72, -3.3, -.45, .98, -2.85, Shaper.PAINT, Color("2f3e52"))
	s.box(-.95, .98, -2.9, -.45, 1.75, -2.8, Shaper.PAINT, Color("2f3e52"))
	s.push(Transform3D(Basis(Vector3.RIGHT, -.55), Vector3(-.7, 1.28, -3.62)))
	var rim := []
	for i in 21: rim.append(Vector3(cos(TAU * i / 20) * .2, sin(TAU * i / 20) * .2, 0))
	s.path(rim, .015, 6, Shaper.PAINT, DARK)
	s.box(-.19, -.02, -.01, .19, .02, .01, Shaper.PAINT, DARK)
	s.pop()
	s.box(-1.1, FLOOR, -2.62, -.3, 1.6, -2.58, Shaper.PAINT, TRIM)
	s.box(.18, FLOOR, -3.62, .4, 1.25, -3.4, Shaper.PAINT, Color("c8a23a"))
	s.box(.75, FLOOR, -2.56, 1.14, 1.35, -2.52, Shaper.PAINT, TRIM)
	# 座椅：过道两边各一排双人座
	for z: float in ROWS:
		for side: float in [-1, 1]:
			var a := minf(side * .32, side * 1.14)
			var b := maxf(side * .32, side * 1.14)
			s.box(a, FLOOR + SEAT - .1, z - .22, b, FLOOR + SEAT, z + .2, Shaper.PAINT, Color("2f6f9c"))
			s.box(a, FLOOR + SEAT, z + .2, b, FLOOR + SEAT + .44, z + .28, Shaper.PAINT, Color("2f6f9c"))
			s.box(a + .02, FLOOR + SEAT + .34, z + .185, b - .02, FLOOR + SEAT + .44, z + .2, Shaper.PAINT, Color("e8a51e"))
			s.box(side * .72 - .3, FLOOR, z - .03, side * .72 + .3, FLOOR + SEAT - .1, z + .03, Shaper.PLAIN, DARK)
			s.tube(Vector3(side * .34, FLOOR + SEAT + .44, z + .24), Vector3(side * .34, FLOOR + SEAT + .54, z + .24), .018, .018, 8, Shaper.CHROME, STEEL, true)
	# 立柱、扶手、顶灯
	for z: float in [-2.3, .33, 2.03]:
		for side: float in [-1, 1]: s.tube(Vector3(side * .3, FLOOR, z), Vector3(side * .3, ROOF, z), .018, .018, 8, Shaper.CHROME, Color("e8c23a"))
	for side: float in [-1, 1]:
		s.tube(Vector3(side * .3, 2.3, -2.3), Vector3(side * .3, 2.3, h - .4), .016, .016, 8, Shaper.CHROME, STEEL)
		for i in 8: s.path([Vector3(side * .3, 2.3, -2 + i * .7), Vector3(side * .3, 2.05, -2 + i * .7), Vector3(side * .3 - .05, 1.98, -2 + i * .7), Vector3(side * .3 + .05, 1.98, -2 + i * .7), Vector3(side * .3, 2.05, -2 + i * .7)], .009, 4, Shaper.PAINT, TRIM)
		s.box(side * .75 - .06, ROOF - .02, -2.2, side * .75 + .06, ROOF, h - .4, Shaper.PAINT, Color("fbfaf2"))
	# 车轮
	for z: float in WHEELS:
		for side: float in [-1, 1]:
			var c := Vector3(side * (w - .04), R, z)
			var n := Vector3(side, 0, 0)
			s.tube(c - n * .26, c, R, R, 28, Shaper.PLAIN, Color("20232b"), true)
			s.tube(c, c + n * .012, R * .62, R * .58, 24, Shaper.CHROME, STEEL, true)
			for i in 8:
				var u := Vector3(0, sin(TAU * i / 8), cos(TAU * i / 8)) * R * .36
				s.tube(c + u + n * .01, c + u + n * .022, .022, .02, 6, Shaper.PLAIN, DARK, true)
	_bus = s.mesh()
	return _bus

## 往后滑开的门扇，原点在关着时门洞前下角
static func leaf() -> ArrayMesh:
	if _leaf: return _leaf
	var s := Shaper.new(312)
	var l := DOOR.y - DOOR.x
	s.box(0, 0, 0, .04, .5, l, Shaper.PAINT, PAINT)
	s.box(0, 1.88, 0, .04, 1.97, l, Shaper.PAINT, DARK)
	for z: float in [0.0, l / 2 - .02, l - .05]: s.box(0, .5, z, .04, 1.88, z + .05, Shaper.PAINT, DARK)
	for n: float in [-1, 1]: s.glass(Vector3(.02, .5, 0), Vector3(.02, .5, l), Vector3(.02, 1.88, l), Vector3(.02, 1.88, 0), Vector3(n, 0, 0))
	s.tube(Vector3(.06, .7, .1), Vector3(.06, 1.3, .1), .014, .014, 8, Shaper.CHROME, STEEL, true)
	_leaf = s.mesh()
	return _leaf

## 爸妈车里头：坐在后排右边往前看。尺寸照着街车「越野」的外壳
static func cabin(paint: Color) -> ArrayMesh:
	if _cabin.has(paint): return _cabin[paint]
	var s := Shaper.new(313)
	var hide := Color("8d6a4c")
	var ink := Color("22262b")
	var lining := Color("d9d3c6")
	# 地板、车顶、两侧门板
	s.box(-.84, .34, -1.05, .84, .4, 1.45, Shaper.PAINT, Color("2c2f34"))
	s.box(-.66, 1.58, -.3, .66, 1.64, 1.6, Shaper.PAINT, lining)
	s.box(-.7, 1.62, -.3, .7, 1.67, 1.6, Shaper.PAINT, paint)
	for side: float in [-1, 1]:
		s.box(minf(side * .8, side * .92), .4, -1.05, maxf(side * .8, side * .92), 1.04, 1.5, Shaper.PAINT, ink)
		s.box(minf(side * .79, side * .82), .62, -.8, maxf(side * .79, side * .82), .84, .06, Shaper.PAINT, hide)
		s.box(minf(side * .79, side * .82), .62, .24, maxf(side * .79, side * .82), .84, 1.1, Shaper.PAINT, hide)
		s.box(minf(side * .72, side * .8), .82, .3, maxf(side * .72, side * .8), .87, .8, Shaper.PAINT, ink)
		s.box(minf(side * .78, side * .8), .94, -.55, maxf(side * .78, side * .8), .965, -.42, Shaper.CHROME, STEEL)
		s.box(minf(side * .78, side * .8), .94, .42, maxf(side * .78, side * .8), .965, .55, Shaper.CHROME, STEEL)
		# 前中后三根柱子，往里倾
		for q in [[-1.0, -.28, .035], [.16, .2, .045], [1.42, 1.5, .07]]:
			s.tube(Vector3(side * .86, 1.02, q[0]), Vector3(side * .67, 1.62, q[1]), q[2], q[2], 8, Shaper.PAINT, ink)
		s.tube(Vector3(side * .67, 1.62, -.28), Vector3(side * .67, 1.62, 1.5), .035, .035, 8, Shaper.PAINT, ink)
		for n: float in [-1, 1]:
			s.glass(Vector3(side * .86, 1.04, -.95), Vector3(side * .86, 1.04, 1.45), Vector3(side * .68, 1.6, 1.5), Vector3(side * .68, 1.6, -.28), Vector3(n, 0, 0))
	# 引擎盖、仪表台、中控
	s.hexa([Vector3(-.88, .7, -2.2), Vector3(.88, .7, -2.2), Vector3(.86, .7, -.95), Vector3(-.86, .7, -.95), Vector3(-.8, .92, -2.2), Vector3(.8, .92, -2.2), Vector3(.84, 1.03, -.98), Vector3(-.84, 1.03, -.98)], Shaper.GLOSS, paint)
	s.box(-.8, .62, -1.02, .8, 1.0, -.7, Shaper.PAINT, ink)
	s.box(-.8, .84, -.7, .8, .9, -.685, Shaper.PAINT, hide)
	s.box(-.12, .4, -.75, .12, .66, .3, Shaper.PAINT, ink)
	s.box(-.16, .98, -.72, .16, 1.14, -.69, Shaper.PLAIN, DARK)
	s.box(-.15, .99, -.689, .15, 1.13, -.687, Shaper.PAINT, Color("3f7fa8"))
	s.box(-.55, 1.0, -.74, -.25, 1.1, -.7, Shaper.PLAIN, DARK)
	for x: float in [-.68, -.06, .06, .68]: s.box(x - .05, .92, -.69, x + .05, .97, -.68, Shaper.CHROME, STEEL)
	s.push(Transform3D(Basis(Vector3.RIGHT, -.35), Vector3(-.4, 1.0, -.52)))
	var rim := []
	for i in 21: rim.append(Vector3(cos(TAU * i / 20) * .17, sin(TAU * i / 20) * .17, 0))
	s.path(rim, .014, 6, Shaper.PAINT, ink)
	s.box(-.16, -.02, -.01, .16, .02, .01, Shaper.PAINT, ink)
	s.box(-.05, -.05, -.015, .05, .05, .015, Shaper.PAINT, ink)
	s.pop()
	s.box(-.13, 1.5, -.35, .13, 1.57, -.32, Shaper.PLAIN, ink)
	for n: float in [-1, 1]:
		s.glass(Vector3(-.84, 1.03, -.98), Vector3(.84, 1.03, -.98), Vector3(.66, 1.6, -.3), Vector3(-.66, 1.6, -.3), Vector3(0, 0, n))
		s.glass(Vector3(-.8, 1.1, 2.1), Vector3(.8, 1.1, 2.1), Vector3(.64, 1.58, 1.65), Vector3(-.64, 1.58, 1.65), Vector3(0, 0, n))
	# 前排两把椅子、后排长椅
	for x: float in [-.4, .4]:
		s.box(x - .23, .5, -.3, x + .23, .68, .16, Shaper.PAINT, hide)
		s.push(Transform3D(Basis(Vector3.RIGHT, .16), Vector3(x, .66, .14)))
		s.box(-.23, 0, 0, .23, .56, .1, Shaper.PAINT, hide)
		s.box(-.18, .06, .1, .18, .4, .115, Shaper.PAINT, Shaper.dim(hide, .7))
		for d: float in [-.06, .06]: s.tube(Vector3(d, .56, .05), Vector3(d, .64, .05), .007, .007, 6, Shaper.CHROME, STEEL)
		s.box(-.13, .62, .01, .13, .78, .09, Shaper.PAINT, hide)
		s.pop()
	s.box(-.76, .5, .62, .76, .7, 1.12, Shaper.PAINT, hide)
	s.push(Transform3D(Basis(Vector3.RIGHT, .22), Vector3(0, .68, 1.1)))
	s.box(-.76, 0, 0, .76, .6, .14, Shaper.PAINT, hide)
	for x: float in [-.42, .42]: s.box(x - .13, .6, .02, x + .13, .74, .12, Shaper.PAINT, hide)
	s.pop()
	s.box(-.76, .6, 1.4, .76, 1.08, 2.15, Shaper.PAINT, ink)
	_cabin[paint] = s.mesh()
	return _cabin[paint]
