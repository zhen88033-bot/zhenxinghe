extends RefCounted
## 农场里的家什和牲口。农具的把沿 +Y，底下是头，原点在手握的地方；筐、草捆这些原点在底面正中。
const Book := preload("res://脚本/农场账.gd")
const WOOD := Color("9a7448")
const IRON := Color("6d7276")
const WICKER := Color("b98a4e")
const STRAW := Color("c9a55c")
const CONC := Color("a19d92")
const PLASTIC := Color("dfe8e6")
static var _kept := {}
static var _cow_coat: ShaderMaterial

## 棚里、屋里不落雪、不刮风：庄稼和土换一份不看天气的材质
static var _indoor := {}
static func indoor(m: Mesh) -> Mesh:
	var key := ["棚里",m.get_rid()]
	if _kept.has(key): return _kept[key]
	var made: Mesh = m.duplicate()
	for i in made.get_surface_count():
		var mat := made.surface_get_material(i) as ShaderMaterial
		if not mat or not mat.shader: continue
		if not _indoor.has(mat):
			var copy: ShaderMaterial = mat.duplicate()
			var sh := Shader.new()
			sh.code = mat.shader.code.replace("global uniform vec4 climate;","const vec4 climate = vec4(0.);")
			copy.shader = sh
			_indoor[mat] = copy
		made.surface_set_material(i,_indoor[mat])
	_kept[key] = made
	return made

static func kept(key: Variant, draw: Callable) -> Mesh:
	if not _kept.has(key):
		var s := Shaper.quick(hash(key)%100000)
		draw.call(s)
		_kept[key] = s.mesh()
	return _kept[key]

static func show(m: Mesh, far := 60.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.visibility_range_end = far
	return n

# ───────── 手里的家什 ─────────
static func tool_mesh(kind: String) -> Mesh: return kept(kind,func(s: Shaper) -> void: _tool(s,kind))

static func _shaft(s: Shaper, down: float, up: float, r := 0.016) -> void:
	s.tube(Vector3(0,-down,0),Vector3(0,up,0),r,r*0.92,8,Shaper.WOOD,WOOD,true)

static func _tool(s: Shaper, kind: String) -> void:
	match kind:
		"锄头":
			_shaft(s,1.02,0.34)
			s.tube(Vector3(0,-1.06,0),Vector3(0,-0.95,0),0.026,0.024,8,Shaper.METAL,IRON,true)
			s.hexa([Vector3(-0.045,-1.05,-0.02),Vector3(0.045,-1.05,-0.02),Vector3(0.045,-1.0,-0.02),Vector3(-0.045,-1.0,-0.02),
				Vector3(-0.1,-1.12,-0.25),Vector3(0.1,-1.12,-0.25),Vector3(0.1,-1.112,-0.25),Vector3(-0.1,-1.112,-0.25)],Shaper.METAL,IRON)
		"点播器":   # 一根铁管，底下鸭嘴，上头横把，腰里挂个种子盒
			_shaft(s,0.95,0.3,0.02)
			s.box(-0.17,0.28,-0.02,0.17,0.32,0.02,Shaper.WOOD,WOOD)
			s.box(-0.07,-0.45,0.02,0.07,-0.2,0.12,Shaper.PAINT,Color("c8442e"))
			s.hexa([Vector3(-0.035,-0.9,-0.035),Vector3(0.035,-0.9,-0.035),Vector3(0.035,-0.9,0.035),Vector3(-0.035,-0.9,0.035),Vector3(-0.02,-1.12,-0.004),Vector3(0.02,-1.12,-0.004),Vector3(0.02,-1.12,0.004),Vector3(-0.02,-1.12,0.004)],Shaper.METAL,IRON)
		"铁锹":
			_shaft(s,0.8,0.42)
			s.box(-0.06,0.4,-0.015,0.06,0.43,0.015,Shaper.WOOD,WOOD)
			s.tube(Vector3(0,-0.9,0),Vector3(0,-0.72,0),0.026,0.02,8,Shaper.METAL,IRON,true)
			s.hexa([Vector3(-0.1,-0.86,-0.004),Vector3(0.1,-0.86,-0.004),Vector3(0.1,-0.86,0.004),Vector3(-0.1,-0.86,0.004),
				Vector3(-0.055,-1.14,-0.03),Vector3(0.055,-1.14,-0.03),Vector3(0.055,-1.14,-0.024),Vector3(-0.055,-1.14,-0.024)],Shaper.METAL,Color("8a9094"))
		"冰镩":
			_shaft(s,0.62,0.5,0.02)
			s.tube(Vector3(0,-1.1,0),Vector3(0,-0.6,0),0.004,0.026,6,Shaper.METAL,IRON,true)
			s.box(-0.2,0.44,-0.018,0.2,0.48,0.018,Shaper.WOOD,WOOD)
		"抄网":
			_shaft(s,0.72,0.4,0.013)
			var ring := []
			for i in 17: ring.append(Vector3(sin(i*TAU/16)*0.19,-0.94+cos(i*TAU/16)*0.21,0))
			s.path(ring,0.008,5,Shaper.METAL,IRON)
			for i in 9:
				var x := -0.16+i*0.04
				var y := sqrt(maxf(0,0.036-x*x))*1.1
				s.path([Vector3(x,-0.94-y,0),Vector3(x*0.6,-0.94,0.2),Vector3(x,-0.94+y,0)],0.0025,3,Shaper.PLAIN,Color("4f7f6a"))
				s.path([Vector3(-y,-0.94+x,0),Vector3(0,-0.94+x*0.6,0.2),Vector3(y,-0.94+x,0)],0.0025,3,Shaper.PLAIN,Color("4f7f6a"))
		"刷子":
			_shaft(s,0.4,0.22,0.014)
			s.box(-0.075,-0.47,-0.025,0.075,-0.39,0.025,Shaper.WOOD,WOOD)
			s.box(-0.07,-0.58,-0.02,0.07,-0.47,0.02,Shaper.STRAW,Color("eceae0"))
		"扳手":
			s.box(-0.014,-0.3,-0.006,0.014,0.06,0.006,Shaper.METAL,Color("a3a9ad"))
			for x: float in [-0.032,0.014]: s.box(x,-0.38,-0.008,x+0.018,-0.29,0.008,Shaper.METAL,Color("a3a9ad"))
			s.tube(Vector3(0,0.05,-0.007),Vector3(0,0.05,0.007),0.028,0.028,12,Shaper.METAL,Color("a3a9ad"),true)
		"梳子":
			_shaft(s,0.06,0.16,0.015)
			s.box(-0.07,-0.09,-0.01,0.07,-0.05,0.01,Shaper.METAL,IRON)
			for i in 9: s.path([Vector3(-0.064+i*0.016,-0.08,0),Vector3(-0.064+i*0.016,-0.2,-0.01),Vector3(-0.064+i*0.016,-0.21,-0.05)],0.0025,4,Shaper.METAL,IRON)

## 两手抱的
static func load_mesh(kind: String) -> Mesh: return kept(kind,func(s: Shaper) -> void: _load(s,kind))

static func _load(s: Shaper, kind: String) -> void:
	match kind:
		"草":
			s.box(-0.36,0,-0.2,0.36,0.36,0.2,Shaper.STRAW,STRAW)
			for x: float in [-0.2,0.2]: s.box(x-0.012,-0.004,-0.206,x+0.012,0.366,0.206,Shaper.PLAIN,Color("3f7a9a"))
			for i in 70:
				var p := Vector3(s.rnd(-0.36,0.36),s.rnd(0,0.36),0.2*signf(s.rnd(-1,1)))
				s.blade(p,s.rnd(0,TAU),s.rnd(0.05,0.12),0.005,s.rnd(0.1,0.6),0.3,s.vary(STRAW,0.2),0,1)
		"树苗":
			s.ell(Vector3(0,0.13,0),Vector3(0.15,0.14,0.15),10,7,Shaper.SOIL,Color("6b4c33"),0.02)
			for i in 5: s.tube(Vector3(0,0.13+i*0.025,0),Vector3(0,0.135+i*0.025,0),0.152-i*0.006,0.152-i*0.006,10,Shaper.PLAIN,Color("a8864e"))
			_sapling(s,Vector3(0,0.2,0),1.15)
		"桶", "食桶", "灰桶":
			s.lathe(Vector3.ZERO,[[0.0,0.006],[0.115,0.006],[0.15,0.28],[0.156,0.28],[0.12,0.0],[0.0,0.0]],18,Shaper.METAL if kind=="桶" else Shaper.GLOSS,Color("a9b0b4") if kind=="桶" else Color("3f7fae") if kind=="食桶" else Color("d8d2c2"))
			s.tube(Vector3(0,0.2,0),Vector3(0,0.225,0),0.139,0.142,18,Shaper.GLOSS if kind!="食桶" else Shaper.SOIL,Color("5d7f8a") if kind=="桶" else Color("8a6a3c") if kind=="食桶" else Color("f4f2ea"),true)
			s.path([Vector3(-0.15,0.27,0),Vector3(-0.11,0.42,0),Vector3(0,0.47,0),Vector3(0.11,0.42,0),Vector3(0.15,0.27,0)],0.006,5,Shaper.METAL,IRON)
		"种子":
			s.box(-0.1,0,-0.05,0.1,0.25,0.05,Shaper.CLOTH,Color("e6dcc0"))
			s.box(-0.085,0.05,0.051,0.085,0.19,0.053,Shaper.PLAIN,Color("4f8a48"))
			s.box(-0.1,0.25,-0.012,0.1,0.29,0.012,Shaper.CLOTH,Color("d8cca8"))

static func _sapling(s: Shaper, o: Vector3, tall: float) -> void:
	var bend := Vector3(s.rnd(-0.10,0.10),0,s.rnd(-0.093,0.093))
	var spin := s.rnd(0,TAU)
	var low := o+Vector3.UP*tall*0.38
	var high := o+bend*0.58+Vector3.UP*tall*0.75
	var top := o+bend+Vector3.UP*tall
	s.tube(o,low,0.014,0.011,7,Shaper.BARK,Color("80715a"))
	s.tube(low,high,0.011,0.008,7,Shaper.BARK,Color("82785b"))
	s.tube(high,top,0.008,0.003,6,Shaper.BARK,Color("8a8161"))
	for i in 10:
		var a := spin+i*2.4
		var t := 0.28+i*0.065
		var stem := o+bend*pow(t,1.85)+Vector3.UP*tall*t
		var span := tall*(0.29-0.17*t)*s.rnd(0.75,1.22)
		var end := stem+Vector3(cos(a)*span,tall*(0.11+0.07*t),sin(a)*span)
		s.tube(stem,end,0.005,0.0018,5,Shaper.BARK,Color("81765a"))
		for k in 5:
			var angle := a+(-0.78 if k%2==0 else 0.78)+s.rnd(-0.38,0.38)
			var size := s.rnd(0.066,0.116)*(1.04-0.35*t)
			s.leaf(stem.lerp(end,0.29+k*0.163),Vector3(cos(angle),s.rnd(-0.2,0.48),sin(angle)),size,size*0.70,s.vary(Color("759249") if k%3 else Color("8eac5d"),0.16),0.3,2)

## 柳条筐，里头堆着 n 份货
static func basket(what: String, n: int) -> Mesh:
	return kept(["筐",what,n],func(s: Shaper) -> void:
		s.lathe(Vector3.ZERO,[[0.0,0.02],[0.18,0.02],[0.245,0.27],[0.265,0.27],[0.2,0.0],[0.0,0.0]],16,Shaper.STRAW,WICKER)
		for k in 5: s.tube(Vector3(0,0.03+k*0.052,0),Vector3(0,0.05+k*0.052,0),0.21+k*0.013,0.212+k*0.013,16,Shaper.STRAW,Shaper.dim(WICKER,0.82 if k%2 else 1.05))
		for x: float in [-1,1]: s.path([Vector3(x*0.255,0.25,-0.07),Vector3(x*0.3,0.32,-0.035),Vector3(x*0.3,0.32,0.035),Vector3(x*0.255,0.25,0.07)],0.012,6,Shaper.STRAW,Shaper.dim(WICKER,0.8))
		if n<=0 or what=="": return
		var c := Color(Book.GOODS[what][3])
		var full: float = float(n)/Book.GOODS[what][2]
		var y := 0.05+0.17*full
		s.tube(Vector3(0,0.03,0),Vector3(0,y,0),0.17,0.18+0.05*full,14,Shaper.PLAIN,Shaper.dim(c,0.55),true)
		var count := mini(6+n*2,26)
		for i in count:
			var a := i*2.4
			var r := 0.19*sqrt((i+0.5)/count)*(0.8+0.25*full)
			item(s,what,Vector3(cos(a)*r,y+0.03+0.05*full*(1-r/0.22),sin(a)*r),a))

## 一件货，画在 o
static func item(s: Shaper, what: String, o: Vector3, a := 0.0) -> void:
	var c := s.vary(Color(Book.GOODS[what][3]),0.12)
	match what:
		"黄瓜":
			var d := Vector3(cos(a),0.06,sin(a))
			s.tube(o-d*0.11,o+d*0.09,0.022,0.016,9,Shaper.GLOSS,c,true)
			s.ell(o-d*0.11,Vector3.ONE*0.022,7,4,Shaper.GLOSS,c)
		"菠菜":
			for k in 7:
				var d := Vector3(cos(a+k*2.4),0.65+0.2*k,sin(a+k*2.4))
				s.leaf(o,d,0.18,0.072,s.vary(c,0.22),0,2)
		"红枣": s.ell(o,Vector3(0.023,0.033,0.023),8,5,Shaper.GLOSS,c)
		"香菇":
			s.tube(o,o+Vector3.UP*0.05,0.016,0.013,7,Shaper.PLAIN,Color("ecdabe"))
			s.ell(o+Vector3.UP*0.05,Vector3(0.055,0.026,0.055),10,5,Shaper.SOIL,c)
		"蜂蜜":
			s.lathe(o,[[0.0,0],[0.045,0],[0.045,0.085],[0.036,0.1],[0,0.1]],10,Shaper.GLOSS,c)
			s.tube(o+Vector3.UP*0.1,o+Vector3.UP*0.115,0.04,0.04,10,Shaper.METAL,Color("933c20"),true)
			s.tube(o+Vector3.UP*0.026,o+Vector3.UP*0.068,0.046,0.046,10,Shaper.PLAIN,Color("fff0bf"))
		"蜂蜡": s.tube(o,o+Vector3.UP*0.04,0.062,0.062,6,Shaper.PLAIN,c,true)
		"大虾":
			s.push(Transform3D(Basis(Vector3.UP,a),o))
			for i in 7:
				var r := 0.02-i*0.0017
				s.ell(Vector3(0.07-i*0.022,0,sin(i*0.52)*0.044),Vector3(0.023,r,r),7,5,Shaper.GLOSS,c)
			for e: float in [-1,1]:
				s.ell(Vector3(0.08,0.012,e*0.012),Vector3.ONE*0.005,6,4,Shaper.GLOSS,Color.BLACK)
				s.tube(Vector3(0.08,0,0),Vector3(0.17,0,e*0.05),0.002,0.001,4,Shaper.PLAIN,c)
			s.pop()
		"鲫鱼":
			s.push(Transform3D(Basis(Vector3.UP,a).scaled_local(Vector3(0.72,0.95,0.8)),o))
			_fish(s,c)
			s.pop()
		"番茄":
			s.ell(o,Vector3(0.042,0.036,0.042),9,6,Shaper.GLOSS,c)
			for k in 4: s.leaf(o+Vector3(0,0.034,0),Vector3(cos(a+k*1.57),0.2,sin(a+k*1.57)),0.03,0.012,Color("5f8a3a"),0,1)
		"土豆": s.ell(o,Vector3(0.05,0.034,0.038),8,5,Shaper.SOIL,c,0.006)
		"大白菜":
			s.push(Transform3D(Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,1.35),o))
			s.ell(Vector3.ZERO,Vector3(0.062,0.12,0.062),9,6,Shaper.LEAF,Color("dfe6b8"))
			for k in 6: s.leaf(Vector3(cos(k*1.05)*0.05,-0.08,sin(k*1.05)*0.05),Vector3(cos(k*1.05)*0.25,1,sin(k*1.05)*0.25),0.22,0.12,s.vary(Color("8fb35a"),0.12),0,2)
			s.pop()
		"大葱":
			var d := Vector3(cos(a),0.05,sin(a))
			s.tube(o-d*0.13,o+d*0.02,0.012,0.012,6,Shaper.GLOSS,Color("f0efe4"))
			s.tube(o+d*0.02,o+d*0.19,0.012,0.007,6,Shaper.LEAF,c)
		"茄子":
			var d := Vector3(cos(a),0.1,sin(a))
			s.ell(o,Vector3(0.05,0.04,0.05),9,6,Shaper.GLOSS,c)
			s.ell(o+d*0.055,Vector3(0.036,0.032,0.036),8,5,Shaper.GLOSS,c)
			s.tube(o+d*0.08,o+d*0.12,0.022,0.008,6,Shaper.LEAF,Color("5a7a3a"))
		"辣椒":
			var d := Vector3(cos(a),0.1,sin(a))
			s.tube(o-d*0.06,o+d*0.03,0.004,0.016,7,Shaper.GLOSS,c)
			s.tube(o+d*0.03,o+d*0.06,0.006,0.004,5,Shaper.LEAF,Color("5a7a3a"))
		"玉米":
			var d := Vector3(cos(a),0.12,sin(a))
			s.tube(o-d*0.08,o+d*0.08,0.028,0.012,9,Shaper.STRAW,c,true)
			for k in 3: s.leaf(o-d*0.08,(d*0.6+Vector3(cos(a+k*2.1),0.3,sin(a+k*2.1))*0.35),0.14,0.05,Color("a8b86a"),0,1)
		"鸡蛋": s.ell(o,Vector3(0.022,0.028,0.022),8,6,Shaper.CERAMIC,c)
		"鲤鱼":
			s.push(Transform3D(Basis(Vector3.UP,a),o))
			_fish(s)
			s.pop()
		"羊绒": s.ell(o,Vector3(0.075,0.05,0.07),9,6,Shaper.WOOL,c,0.012)

static func _fish(s: Shaper, c := Color("8f8050")) -> void:
	s.ell(Vector3.ZERO,Vector3(0.15,0.052,0.034),12,7,Shaper.GLOSS,c)
	s.ell(Vector3(0,-0.016,0),Vector3(0.12,0.038,0.031),10,6,Shaper.GLOSS,Color("d8cfa8"))
	for e: float in [-1,1]:
		s.quad(Vector3(-0.13,0,0),Vector3(-0.22,0.06*e,0),Vector3(-0.2,0.0,0),Vector3(-0.13,0,0),Vector3.BACK,Shaper.LEAF,Color("a8663a"))
		s.ell(Vector3(0.11,0.012,0.026*e),Vector3(0.008,0.008,0.004),6,4,Shaper.GLOSS,Color("181818"))
	s.quad(Vector3(-0.05,0.045,0),Vector3(0.05,0.045,0),Vector3(0.02,0.085,0),Vector3(-0.04,0.075,0),Vector3.BACK,Shaper.LEAF,Color("7a6a40"))

static func fish() -> Mesh: return kept("鱼",func(s: Shaper) -> void: _fish(s))
static func one(what: String) -> Mesh: return kept(["一件",what],func(s: Shaper) -> void: item(s,what,Vector3.ZERO,0.4))

# ───────── 牲口 ─────────
## 荷斯坦奶牛，头朝 -Z。part 是 身、头、前腿、后腿；k 换花斑
static func cow(part: String, k := 0) -> Mesh:
	return kept(["牛",part,k%4],func(s: Shaper) -> void: _cow(s,part,k))

static func _cow(s: Shaper, part: String, k: int) -> void:
	var white := Color("ece8de")
	var black := Color("23211f")
	var pink := Color("d8a49a")
	match part:
		"身":
			# 乳房和四个奶头
			s.ell(Vector3(0,0.66,0.42),Vector3(0.2,0.15,0.23),12,8,Shaper.PLAIN,pink)
			for x: float in [-0.08,0.08]: for z: float in [0.34,0.52]: s.tube(Vector3(x,0.55,z),Vector3(x,0.46,z),0.022,0.016,7,Shaper.PLAIN,Color("c98d84"),true)
		"头":
			s.ell(Vector3(0,0.02,-0.08),Vector3(0.135,0.16,0.2),18,12,Shaper.PLAIN,black)
			s.tube(Vector3(0,0.0,-0.16),Vector3(0,-0.11,-0.42),0.115,0.082,18,Shaper.PLAIN,white if k%3 else black)
			s.ell(Vector3(0,-0.12,-0.44),Vector3(0.101,0.066,0.057),16,10,Shaper.GLOSS,pink if k%3 else Color("4a4240"))
			s.ell(Vector3(0,0.06,-0.22),Vector3(0.05,0.09,0.09),8,6,Shaper.WOOL,white)
			for e: float in [-1,1]:
				s.ell(Vector3(e*0.112,0.02,-0.19),Vector3(0.018,0.022,0.024),7,5,Shaper.GLOSS,Color("141210"))
				s.ell(Vector3(e*0.036,-0.115,-0.497),Vector3(0.014,0.012,0.008),6,4,Shaper.PLAIN,Color("6a4a44"))
				s.ell(Vector3(e*0.2,0.05,0.0),Vector3(0.1,0.045,0.022),8,5,Shaper.WOOL,black)
				s.ell(Vector3(e*0.208,0.048,-0.017),Vector3(0.074,0.026,0.012),8,6,Shaper.WOOL,Color("695049"))
				s.tube(Vector3(e*0.07,0.15,-0.02),Vector3(e*0.12,0.24,-0.05),0.022,0.006,7,Shaper.CERAMIC,Color("d8cfb8"))
			s.box(0.21,0.0,-0.03,0.27,0.055,-0.024,Shaper.PLAIN,Color("e8b82c"))
		_:
			var back := part=="后腿"
			var c := white if k%2 or back else black
			s.tube(Vector3(0,0,0),Vector3(0,-0.42,-0.03 if back else 0.02),0.12 if back else 0.095,0.058,10,Shaper.WOOL,c)
			s.ell(Vector3(0,-0.43,0),Vector3(0.062,0.06,0.066),8,6,Shaper.WOOL,white)
			s.tube(Vector3(0,-0.42,0),Vector3(0,-0.82,0.02 if back else 0),0.052,0.046,9,Shaper.WOOL,white)
			s.tube(Vector3(0,-0.82,0),Vector3(0,-0.92,-0.015),0.052,0.068,9,Shaper.PLAIN,Color("3a332c"),true)

## 从颈根到臀部的截面：中心高度、半宽、半高、前后位置。
const COW_PROFILE := [
	Vector4(1.41,0,0,-1.24),Vector4(1.37,0.14,0.145,-1.15),
	Vector4(1.25,0.188,0.22,-0.95),Vector4(1.10,0.259,0.32,-0.74),
	Vector4(1.04,0.315,0.39,-0.54),Vector4(1.01,0.345,0.426,-0.27),
	Vector4(1.01,0.371,0.425,0.03),Vector4(1.04,0.356,0.398,0.32),
	Vector4(1.08,0.316,0.36,0.57),Vector4(1.12,0.277,0.308,0.73),
	Vector4(1.15,0.194,0.243,0.89),Vector4(1.20,0,0,0.99)
]

static func _cow_body(s: Shaper) -> void:
	const SIDES := 28
	var vertices: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for section: Vector4 in COW_PROFILE:
		for i in SIDES:
			var a := i*TAU/SIDES
			vertices.append(Vector3(cos(a)*section.y,section.x+sin(a)*section.z,section.w))
	for row in COW_PROFILE.size():
		for i in SIDES:
			var tangent := Vector3(-sin(i*TAU/SIDES),cos(i*TAU/SIDES),0)
			var span := vertices[mini(row+1,COW_PROFILE.size()-1)*SIDES+i]-vertices[maxi(0,row-1)*SIDES+i]
			normals.append(tangent.cross(span).normalized())
	for row in COW_PROFILE.size()-1:
		for i in SIDES:
			var a := row*SIDES+i
			var b := row*SIDES+(i+1)%SIDES
			s.patch(vertices[a],vertices[b],vertices[b+SIDES],vertices[a+SIDES],normals[a],normals[b],normals[b+SIDES],normals[a+SIDES],Color.WHITE,Shaper.PLAIN)

## 一头能走的牛：[根, 头, 四条腿, 尾巴]
static func make_cow(k: int, small := 1.0) -> Array:
	var root := Node3D.new()
	var body := show(kept("奶牛躯干",_cow_body),130)
	if not _cow_coat:
		_cow_coat = ShaderMaterial.new()
		_cow_coat.shader = preload("res://着色器/奶牛毛色.gdshader")
		_cow_coat.set_shader_parameter("coat_tex",preload("res://资源/贴图/噪声.res"))
	body.material_override = _cow_coat
	body.set_instance_shader_parameter("pattern",float(k%6))
	root.add_child(body)
	root.add_child(show(cow("身",k),130))
	var tail := show(kept("奶牛尾巴",func(s: Shaper) -> void:
		s.path([Vector3.ZERO,Vector3(0,-0.12,0.16),Vector3(0.02,-0.51,0.21),Vector3(0,-0.71,0.18)],0.022,8,Shaper.WOOL,Color("c9c0ac"))
		s.ell(Vector3(0,-0.75,0.18),Vector3(0.047,0.108,0.041),10,7,Shaper.WOOL,Color("302921"))),95)
	tail.position = Vector3(0,1.3,0.88)
	root.add_child(tail)
	var head := show(cow("头",k),130)
	head.position = Vector3(0,1.42,-1.16)
	root.add_child(head)
	var legs := []
	for i in 4:
		var l := show(cow("后腿" if i>1 else "前腿",k),90)
		l.position = Vector3(0.17 if i%2 else -0.17,0.92,0.6 if i>1 else -0.56)
		root.add_child(l)
		legs.append(l)
	root.scale = Vector3.ONE*small
	return [root,head,legs,tail]

# ───────── 场地上的 ─────────
## 一段木栅栏，从 a 到 b；挡人挡牲口
static func fence(s: Shaper, a: Vector2, b: Vector2, h := 1.15, c := Color("8a6a48")) -> void:
	var l := a.distance_to(b)
	s.at(a.x,0,a.y,-(b-a).angle())
	var n := maxi(1,roundi(l/2.2))
	for i in n+1: s.tube(Vector3(l*i/n,-0.1,0),Vector3(l*i/n,h+0.1,0),0.055,0.045,7,Shaper.GREY_WOOD,s.vary(c,0.12),true)
	for k in 3:
		var y := h*(0.3+0.32*k)
		for i in n: s.box(l*i/n,y-0.045,-0.02,l*(i+1)/n,y+0.045,0.02,Shaper.GREY_WOOD,s.vary(c,0.12))
	s.col(0,0,-0.06,l,h+0.1,0.06)
	s.pop()

## 栅栏门扇，铰链在原点，往 +X 伸 w 米
static func gate(w: float) -> Mesh:
	return kept(["栅门",w],func(s: Shaper) -> void:
		for y: float in [0.25,0.62,1.0]: s.box(0,y-0.045,-0.022,w,y+0.045,0.022,Shaper.GREY_WOOD,s.vary(Color("9a7850"),0.1))
		for x: float in [0.04,w-0.04]: s.box(x-0.04,0.12,-0.03,x+0.04,1.15,0.03,Shaper.GREY_WOOD,Color("84643f"))
		s.hexa([Vector3(0.06,0.2,0.022),Vector3(0.14,0.2,0.022),Vector3(0.14,0.2,0.04),Vector3(0.06,0.2,0.04),Vector3(w-0.14,1.02,0.022),Vector3(w-0.06,1.02,0.022),Vector3(w-0.06,1.02,0.04),Vector3(w-0.14,1.02,0.04)],Shaper.GREY_WOOD,Color("84643f"))
		s.box(w-0.1,0.6,0.03,w+0.05,0.66,0.06,Shaper.METAL,IRON))

## 工具架，横杆上靠着两三把
static func rack(s: Shaper, x: float, z: float, yaw: float, tools: Array) -> void:
	s.at(x,0,z,yaw)
	for e: float in [-0.7,0.7]: s.solid_box(e-0.04,0,-0.05,e+0.04,1.25,0.05,Shaper.WOOD,WOOD)
	s.box(-0.7,1.0,-0.04,0.7,1.07,0.04,Shaper.WOOD,WOOD)
	s.box(-0.7,0.06,-0.04,0.7,0.12,0.14,Shaper.WOOD,WOOD)
	for i in tools.size():
		s.push(Transform3D(Basis(Vector3.RIGHT,-0.09),Vector3(-0.45+i*0.45,1.2,0.12)))
		_tool(s,tools[i])
		s.pop()
	s.pop()

## 一面牌子，两根柱，朝 +Z
static func board(s: Shaper, x: float, z: float, w: float, h: float, low: float, c: Color, yaw := 0.0) -> void:
	s.at(x,0,z,yaw)
	for e: float in [-w/2+0.08,w/2-0.08]: s.solid_box(e-0.05,0,-0.08,e+0.05,low+h+0.1,0.0,Shaper.GREY_WOOD,Color("7a5c3c"))
	s.box(-w/2,low,0,w/2,low+h,0.05,Shaper.PAINT,c)
	s.pop()

## 粮垛那样的草堆、水槽、料槽
static func trough(s: Shaper, a: Vector3, b: Vector3, mat := Shaper.CONCRETE, c := CONC) -> void:
	s.box(a.x,a.y,a.z,b.x,a.y+0.1,b.z,mat,c)
	for q in [[a.x,a.z,b.x,a.z+0.07],[a.x,b.z-0.07,b.x,b.z],[a.x,a.z,a.x+0.07,b.z],[b.x-0.07,a.z,b.x,b.z]]: s.box(q[0],a.y,q[1],q[2],b.y,q[3],mat,c)
	s.col(a.x,0,a.z,b.x,b.y,b.z)
