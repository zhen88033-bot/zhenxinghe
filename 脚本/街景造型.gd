extends RefCounted
## 模型面朝 -Z，原点在脚底。相同款式共用网格。
const DARK := Color("252937")
const Figure := preload("res://脚本/人物造型.gd")

const Vehicle := preload("res://脚本/街车造型.gd")

static func car(paint: Color, wagon: bool) -> Mesh:
	return Vehicle.model("越野" if wagon else "轿车",paint).mesh

static func van(paint: Color, cargo: bool) -> Mesh:
	return Vehicle.model("货车" if cargo else "面包",paint).mesh

static func bus(paint: Color) -> Mesh:
	return Vehicle.model("公交",paint).mesh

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

static func bag_color(role: String, style: int) -> Color:
	if role=="快递员": return Color("bb824a")
	if role=="上班族": return DARK.lightened(.08)
	return Color(["cb6243","346a88","693f68","295653"][style%4])

static func walker(coat: Color, long_hair: bool, role := "", pants := DARK, style := 0, separate_bag := false) -> Array[Mesh]:
	var s := Figure.new()
	var pupil := role in ["小学生","初中生","高中生","大学生","学生"]
	var senior := role == "退休居民"
	var skin := Color("f2bf99").lerp(Color("b87959"),(style%7)*.11)
	var hair := Color(["47302f","292435","533b32","272731"][style%4])
	if senior: hair = hair.lerp(Color("d9d4c9"),.42+.12*(style%5))
	if role == "小学生": s.push(Transform3D(Basis.from_scale(Vector3(1.13,1.1,1.13)),Vector3.DOWN*.14))
	s.head(skin,hair,long_hair,false)
	s.portrait(hair,style,long_hair,senior)
	if role == "小学生": s.pop()
	s.jacket(coat)
	if not separate_bag and (pupil or role in ["快递员","上班族"]):
		s.pack(bag_color(role,style))
	if role == "小学生":
		for side in [-1,1]:
			s.path([Vector3(side*.115,1.38,-.064),Vector3(0,1.29,-.162),Vector3(side*.048,1.16+side*.034,-.17)],.023,7,Shaper.CLOTH,Color("ce2531"))
	if role in ["上班族","教师"]:
		for side in [-1,1]:
			s.path([Vector3(side*.105,1.38,-.07),Vector3(side*.064,1.29,-.16),Vector3(0,1.14,-.17)],.009,6,Shaper.CLOTH,Color("298d99"))
		s.box(-.054,1.05,-.177,.054,1.15,-.16,Shaper.PLAIN,Color.WHITE)
		s.box(-.04,1.08,-.18,-.005,1.135,-.177,Shaper.PLAIN,coat)
	if senior: s.scarf()
	if pupil: role = "学生"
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
	preload("res://脚本/街边造型.gd").block(node,"摊子",Transform3D.IDENTITY)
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
