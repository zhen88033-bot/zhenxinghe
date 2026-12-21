extends RefCounted
## 模型面朝 -Z，原点在脚底。相同款式共用网格。
const DARK := Color("252937")
const Figure := preload("res://脚本/人物造型.gd")

static func car(paint: Color, wagon: bool) -> Mesh:
	var s := Shaper.new()
	var roof := 1.58 if wagon else 1.42
	var rear := 1.68 if wagon else 1.06
	s.box(-0.87,0.26,-2.1,0.87,0.87,2.1,Shaper.METAL,paint)
	s.box(-0.82,0.85,-1.14,0.82,0.94,1.78,Shaper.METAL,paint)
	var glass := Color("344758")
	s.box(-0.78,0.93,-0.76,0.78,roof,rear,Shaper.METAL,glass)
	s.box(-0.8,0.86,-1.34,0.8,0.94,-1.14,Shaper.METAL,paint)
	s.box(-0.79,roof,-0.77,0.79,roof+0.07,rear,Shaper.METAL,paint)
	s.box(-0.54,0.39,-2.12,0.54,0.65,-2.1,Shaper.PLAIN,DARK)
	s.box(-0.21,0.43,2.1,0.21,0.56,2.12,Shaper.PLAIN,Shaper.C.blue)
	for k: float in [-1.0,1.0]:
		var x: float = k*0.78
		var n := Vector3.RIGHT*k
		var a := Vector3(x,0.94,-1.32)
		var b := Vector3(x,roof,-0.76)
		var c := Vector3(x,0.94,-0.76)
		s.quad(a,b,c,c,n,Shaper.METAL,glass)
		s.tube(a,b,0.045,0.045,6,Shaper.METAL,paint)
		s.tube(Vector3(x,0.91,0.24),Vector3(x,roof,0.24),0.052,0.052,6,Shaper.PLAIN,DARK)
		s.ell(Vector3(k*0.94,1.01,-0.85),Vector3(0.15,0.075,0.085),8,4,Shaper.METAL,paint)
		for z in [-1.36,1.36]:
			var hub := Vector3(x,0.32,z)
			s.tube(hub-n*0.14,hub+n*0.15,0.32,0.32,16,Shaper.PLAIN,DARK,true)
			s.tube(hub+n*0.15,hub+n*0.16,0.2,0.2,12,Shaper.METAL,Shaper.C.alu,true)
		for end: int in [-1,1]:
			var p := Vector3(k*0.61,0.71,end*2.105)
			var u := Vector3.RIGHT*end*0.2
			var v := Vector3.UP*0.075
			var color := Color("fff2ce") if end < 0 else Color("ff3020")
			s.quad(p-u-v,p+u-v,p+u+v,p-u+v,Vector3.BACK*end,Shaper.GLOW,color,
				PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))
	s.quad(Vector3(-0.78,0.94,-1.32),Vector3(-0.78,roof,-0.76),Vector3(0.78,roof,-0.76),Vector3(0.78,0.94,-1.32),Vector3.ZERO,Shaper.METAL,glass)
	return s.mesh()

# 面包车和小货车：车身更高更方，货车后面是厢体。长 4.6 米。
static func van(paint: Color, cargo: bool) -> Mesh:
	var s := Shaper.new()
	var glass := Color("344758")
	s.box(-0.9,0.3,-2.3,0.9,0.95,2.3,Shaper.METAL,paint)
	if cargo:
		s.box(-0.88,0.95,-2.3,0.88,1.9,-0.7,Shaper.METAL,paint)
		s.box(-0.8,1.3,-2.32,0.8,1.78,-2.3,Shaper.METAL,glass)
		s.box(-0.98,0.95,-0.55,0.98,2.35,2.3,Shaper.METAL,Color("e9e6dc"))
		s.box(-0.99,1.45,-0.3,0.99,1.85,2.0,Shaper.PLAIN,paint)
	else:
		s.box(-0.9,0.95,-1.9,0.9,1.95,2.3,Shaper.METAL,paint)
		s.box(-0.82,1.25,-2.3,0.82,1.85,-1.9,Shaper.METAL,glass)
		for k in [-1.0,1.0]: s.box(k*0.905-0.01,1.3,-1.6,k*0.905+0.01,1.82,1.7,Shaper.METAL,glass)
	s.box(-0.6,0.42,-2.32,0.6,0.7,-2.3,Shaper.PLAIN,DARK)
	for k: float in [-1.0,1.0]:
		var n := Vector3.RIGHT*k
		for z in [-1.5,1.5]:
			var hub := Vector3(k*0.8,0.34,z)
			s.tube(hub-n*0.14,hub+n*0.15,0.34,0.34,16,Shaper.PLAIN,DARK,true)
			s.tube(hub+n*0.15,hub+n*0.16,0.2,0.2,12,Shaper.METAL,Shaper.C.alu,true)
		for end: int in [-1,1]:
			var p := Vector3(k*0.66,0.8,end*2.305)
			var u := Vector3.RIGHT*end*0.18
			var v := Vector3.UP*0.08
			var color := Color("fff2ce") if end < 0 else Color("ff3020")
			s.quad(p-u-v,p+u-v,p+u+v,p-u+v,Vector3.BACK*end,Shaper.GLOW,color,
				PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))
	return s.mesh()

# 街上跑的公交，只作街景。长 11 米。
static func bus(paint: Color) -> Mesh:
	var s := Shaper.new()
	var glass := Color("2d3d4c")
	s.box(-1.25,0.35,-5.5,1.25,1.15,5.5,Shaper.METAL,paint)
	s.box(-1.25,1.15,-5.5,1.25,2.95,5.5,Shaper.METAL,Color("eef0ea"))
	s.box(-1.27,1.3,-4.6,1.27,2.55,5.1,Shaper.METAL,glass)
	s.box(-1.1,1.0,-5.52,1.1,2.7,-5.5,Shaper.METAL,glass)
	var sign := Vector3(0,2.82,-5.53)
	var su := Vector3.LEFT*0.95
	var sv := Vector3.UP*0.09
	s.quad(sign-su-sv,sign+su-sv,sign+su+sv,sign-su+sv,Vector3.FORWARD,Shaper.GLOW,Color("ffb347"),
		PackedVector2Array([Vector2(2,0),Vector2(2,0),Vector2(2,0),Vector2(2,0)]))
	s.box(-1.2,2.95,-3.5,1.2,3.15,2.5,Shaper.METAL,Shaper.C.alu)
	s.box(-1.27,0.35,-4.9,-1.25,2.5,-3.9,Shaper.METAL,glass)
	s.box(-1.27,0.35,0.2,-1.25,2.5,1.2,Shaper.METAL,glass)
	for k: float in [-1.0,1.0]:
		var n := Vector3.RIGHT*k
		for z in [-3.6,3.4]:
			var hub := Vector3(k*1.1,0.48,z)
			s.tube(hub-n*0.16,hub+n*0.17,0.48,0.48,16,Shaper.PLAIN,DARK,true)
			s.tube(hub+n*0.17,hub+n*0.18,0.28,0.28,12,Shaper.METAL,Shaper.C.alu,true)
		for end: int in [-1,1]:
			var p := Vector3(k*0.95,0.75,end*5.505)
			var u := Vector3.RIGHT*end*0.2
			var v := Vector3.UP*0.1
			var color := Color("fff2ce") if end < 0 else Color("ff3020")
			s.quad(p-u-v,p+u-v,p+u+v,p-u+v,Vector3.BACK*end,Shaper.GLOW,color,
				PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))
	return s.mesh()

const Gait := preload("res://脚本/步态.gd")

static func pedestrian(parent: Node3D, parts: Array, cutoff := 0.0) -> Array[MeshInstance3D]:
	var limbs: Array[MeshInstance3D] = []
	for side in [-1,1]:
		for arm in [true,false]:
			var limb := MeshInstance3D.new()
			limb.mesh = parts[1 if arm else 2]
			limb.position = Vector3(side*.241,1.295,0) if arm else Vector3(side*.1,.846,0)
			limb.visibility_range_end = cutoff
			parent.add_child(limb)
			limbs.append(limb)
			if parts.size() == 3: continue
			if arm:
				var elbow := MeshInstance3D.new()
				elbow.mesh = parts[5]
				elbow.position.y = -.29
				elbow.visibility_range_end = cutoff
				limb.add_child(elbow)
			else:
				Gait.attach(limb,parts[3],parts[4],.846,cutoff)
	return limbs

static func walk_cycle(limbs: Array[MeshInstance3D], phase: float, weight: float) -> float:
	var span := .274*weight
	var drop := Gait.drop_at(phase,span,.846)
	for i in 2:
		var leg := limbs[i*2+1]
		var knee := leg.get_child(0) as Node3D
		leg.position.y = .846-drop
		var cycle := phase+i*PI
		Gait.step(leg,knee,knee.get_child(0),cycle,span,.846)
		var arm := limbs[i*2]
		var wave := cos(cycle)*weight
		arm.rotation = Vector3(.39*wave-.105,0,(i*2-1)*.095)
		arm.get_child(0).rotation.x = .21+.14*weight+.12*wave
	return drop

static func walker(coat: Color, long_hair: bool, role := "", pants := DARK) -> Array[Mesh]:
	var s := Figure.new()
	var skin := Color("eab18a").lerp(Color("bc795c"),coat.r*.57)
	s.head(skin,Color("47302f") if long_hair else DARK,long_hair,false)
	s.jacket(coat)
	if role in ["学生","快递员","上班族"]:
		s.pack(Color("bb824a") if role == "快递员" else DARK.lightened(.08))
	_gear(s,role,coat)
	var arm := Figure.new()
	var leg := Figure.new()
	if role == "外卖骑手":
		arm.form([[-.518,.044,.046,-.045],[-.29,.067,.071,.013],[-.1,.079,.085,0],[0,.073,.072,0],[.055,.001,.001,0]],coat,10)
		arm.ell(Vector3(0,-.56,-.05),Vector3(.046,.076,.05),8,5,Shaper.PLAIN,skin)
		leg.trousers(pants,false)
		return [s.mesh(),arm.mesh(),leg.mesh()]
	arm.form([[-.34,.023,.024,0],[-.29,.07,.072,0],[-.1,.079,.085,0],[0,.083,.085,0],[.054,.05,.05,0],[.065,.001,.001,0]],coat,10)
	var fore := Figure.new()
	fore.form([[-.245,.052,.055,0],[-.186,.066,.066,0],[0,.07,.072,0],[.05,.024,.024,0]],coat,10)
	fore.tube(Vector3.DOWN*.25,Vector3.DOWN*.193,.058,.067,10,Shaper.PLAIN,coat.darkened(.24),true)
	fore.ell(Vector3(0,-.284,-.01),Vector3(.043,.071,.048),8,5,Shaper.PLAIN,skin)
	fore.ell(Vector3(0,-.27,-.05),Vector3(.021,.038,.021),6,4,Shaper.PLAIN,skin)
	leg.trousers(pants,true)
	var calf := Figure.new()
	calf.shin(pants,0,0)
	var boot := Figure.new()
	boot.boot(-Gait.ANKLE)
	return [s.mesh(),arm.mesh(),leg.mesh(),calf.mesh(),boot.mesh(),fore.mesh()]

static func _gear(s: Shaper, role: String, coat: Color) -> void:
	if role in ["保安","交警","快递员","环卫工人","外卖骑手"]:
		var cap := Color.WHITE if role == "交警" else coat
		s.ell(Vector3(0,1.72,0),Vector3(0.18,0.125,0.19),12,6,Shaper.PLAIN,cap)
		s.box(-0.14,1.66,-0.245,0.14,1.69,0,Shaper.PLAIN,cap.darkened(.32))
	if role in ["交警","环卫工人","外卖骑手","学生"]:
		s.push(Transform3D(Basis.from_scale(Vector3(1,1,.71)),Vector3.ZERO))
		s.tube(Vector3.UP*1.01,Vector3.UP*1.05,.208,.214,16,Shaper.CLOTH,Color.WHITE)
		s.tube(Vector3.UP*1.24,Vector3.UP*1.28,.239,.239,16,Shaper.CLOTH,Color.WHITE)
		s.pop()
	if role == "医生":
		s.box(0.045,1.17,-0.16,0.15,1.3,-0.095,Shaper.PLAIN,Color("39aea9"))
		s.box(-0.115,1.444,-0.18,0.115,1.536,-0.106,Shaper.PLAIN,Color("99d7ee"))
	if role == "环卫工人":
		s.tube(Vector3(0.21,1.29,-0.08),Vector3(0.32,0.17,-0.61),0.021,0.021,6,Shaper.PLAIN,DARK)
		s.box(0.09,0,-0.69,0.55,0.18,-0.56,Shaper.PLAIN,Color("b88643"))
	if role == "外卖骑手":
		for z in [-0.67,0.59]:
			s.tube(Vector3(-0.07,0.26,z),Vector3(0.07,0.26,z),0.26,0.26,16,Shaper.PLAIN,DARK,true)
			s.tube(Vector3(-0.08,0.26,z),Vector3(0.08,0.26,z),0.155,0.155,12,Shaper.METAL,Shaper.C.alu,true)
		s.box(-0.165,0.2,-0.56,0.165,0.33,0.62,Shaper.METAL,coat)
		s.box(-0.17,0.28,0,0.17,0.78,0.62,Shaper.PLAIN,DARK)
		s.box(-0.28,0.79,0.29,0.28,1.31,0.89,Shaper.PLAIN,coat)
		s.box(-0.3,1.29,0.27,0.3,1.35,0.91,Shaper.PLAIN,DARK)
		s.tube(Vector3(0,0.3,-0.67),Vector3(0,1.09,-0.52),0.05,0.05,8,Shaper.METAL,coat)
		s.tube(Vector3(-0.31,1.09,-0.52),Vector3(0.31,1.09,-0.52),0.025,0.025,8,Shaper.PLAIN,DARK)

static func signboard(parent: Node3D, words: String, at: Vector3, size: float) -> void:
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.font_size = 56
	label.pixel_size = size/56.0
	label.text = words
	label.position = at
	label.visibility_range_end = 70
	parent.add_child(label)

static func stall(title: String, cloth: Color) -> Node3D:
	var s := Shaper.new()
	s.box(-1.54,0,0.15,1.54,0.92,0.93,Shaper.PLAIN,cloth)
	s.box(-1.6,0.91,0.1,1.6,0.98,1,Shaper.PLAIN,Color("efc88c"))
	for x in [-1.46,1.46]:
		s.tube(Vector3(x,0,-0.72),Vector3(x,2.52,-0.72),0.05,0.05,8,Shaper.METAL,DARK)
		s.tube(Vector3(x,0,0.81),Vector3(x,2.52,0.81),0.05,0.05,8,Shaper.METAL,DARK)
		s.ell(Vector3(x*0.84,2,0.85),Vector3(0.16,0.22,0.16),12,8,Shaper.GLOW,Color("ff682e"))
	for i in 9:
		var x := i*0.4-1.8
		s.box(x,2.41,-1,x+0.4,2.53,1.12,Shaper.CLOTH,cloth if i%2==0 else Color("ffedbd"))
	s.box(-1.76,2.13,1,1.76,2.43,1.12,Shaper.PLAIN,cloth)
	for i in 5:
		var x := i*0.57-1.14
		s.tube(Vector3(x,0.98,0.54),Vector3(x,1.08,0.54),0.21,0.26,12,Shaper.PLAIN,DARK,true)
		for j in 3:
			s.ell(Vector3(x+0.115*(j-1),1.125,0.54),Vector3.ONE*0.093,8,5,Shaper.PLAIN,[Color("ffc571"),Color("c94d22"),Color("b9cf6b")][i%3])
	var node := s.build(title)
	signboard(node,title,Vector3(0,2.28,1.14),0.23)
	var light := OmniLight3D.new()
	light.position = Vector3(0,2.05,0.94)
	light.light_color = Color("ffca85")
	light.omni_range = 6
	light.light_energy = 2
	node.add_child(light)
	return node

static func umbrella(color: Color) -> Mesh:
	var s := Shaper.new()
	var pole := Vector3(-.226,0,-.32)
	var tip := pole+Vector3.UP*2.12
	s.tube(pole+Vector3.UP*.78,tip,.013,.012,7,Shaper.METAL,DARK,true)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/12)
		var l := tip+a*.43-Vector3.UP*.09
		var r := tip+b*.43-Vector3.UP*.09
		var edge := tip+a*.76-Vector3.UP*.29
		var paint := color if i%2 else color.lightened(.23)
		s.quad(tip,l,r,tip,Vector3.UP,Shaper.CLOTH,paint)
		s.quad(l,edge,tip+b*.76-Vector3.UP*.29,r,Vector3.UP,Shaper.CLOTH,paint)
		s.tube(l,edge,.009,.006,5,Shaper.PLAIN,DARK)
	return s.mesh()
