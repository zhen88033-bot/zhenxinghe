extends RefCounted
## 模型面朝 -Z，原点在脚底。相同款式共用网格。
const DARK := Color("252937")
const Figure := preload("res://脚本/人物造型.gd")

const Vehicle := preload("res://脚本/街车造型.gd")

static func car(paint: Color, wagon: bool) -> Mesh:
	return Vehicle.model("越野" if wagon else "轿车",paint).mesh

static func van(paint: Color, cargo: bool) -> Mesh:
	return Vehicle.model("货车" if cargo else "面包",paint).mesh

const Gait := preload("res://脚本/步态.gd")

const Crowd := preload("res://脚本/人群底模.gd")

## 原来走路、跌倒和坐姿用的关节只传递动作，外观交给底模。
static func pedestrian(parent: Node3D, parts: Dictionary, cutoff := 0.0) -> Array[MeshInstance3D]:
	var limbs: Array[MeshInstance3D] = []
	for side in [-1,1]:
		var arm := MeshInstance3D.new()
		arm.position = Vector3(side*parts.shoulder,1.285,0)
		parent.add_child(arm)
		var elbow := Node3D.new()
		elbow.position.y = -.29
		arm.add_child(elbow)
		var leg := MeshInstance3D.new()
		leg.position = Vector3(side*.1,.846,0)
		parent.add_child(leg)
		Gait.attach(leg,null,null,.846)
		limbs.append_array([arm,leg])
	Crowd.bind_to(parent,parts,limbs,cutoff)
	return limbs

const STRIDE := .274
static func walk_drop(phase: float, weight: float) -> float:
	return Gait.drop_at(phase,STRIDE*weight,.846)

static func walk_cycle(limbs: Array[MeshInstance3D], phase: float, weight: float) -> float:
	var span := STRIDE*weight
	var drop := walk_drop(phase,weight)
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

static func walker(coat: Color, long_hair: bool, role := "", pants := DARK, style := 0, separate_bag := false) -> Dictionary:
	var s := Figure.new()
	var pupil := role in ["小学生","初中生","高中生","大学生","学生"]
	var senior := role == "退休居民"
	var skin := Color("f2bf99").lerp(Color("b87959"),(style%7)*.11)
	var hair := Color(["47302f","292435","533b32","272731"][style%4])
	if senior: hair = hair.lerp(Color("d9d4c9"),.42+.12*(style%5))
	s.fine = false
	var cap: Array = {"保安":["保安帽",coat.darkened(.2)],"交警":["警帽",Color("e9ecef")],"快递员":["棒球帽",coat],"环卫工人":["棒球帽",coat],"外卖骑手":["头盔",coat],"护士":["护士帽",Color.WHITE]}.get(role,["",Color.WHITE])
	if role == "护士" and not long_hair: cap = ["",Color.WHITE]
	s.person(skin,hair,long_hair,{"hat":cap[0],"hat_color":cap[1],"gear":["眼镜"] if style%4 == 0 or senior and style%2 == 1 else [],"age":68 if senior else 16 if pupil else 28,
		"eyes":1.08 if pupil else .9 if senior else .98,"seed":style*37,"temper":style%4,"beard":"山羊胡" if senior and not long_hair and style%3 == 0 else "",
		"style":["短发","低髻"][style%2] if senior and long_hair else ["偏分","背头","秃顶"][style%3] if senior else (Figure.GIRLS if pupil else ["长直发","马尾","波波头","低髻","大波浪"])[style%5] if long_hair else Figure.BOYS[style%4]})
	if not separate_bag and (pupil or role in ["快递员","上班族"]):
		s.pack(bag_color(role,style))
	if role == "小学生":
		for side in [-1,1]:
			s.seam([Vector3(side*.088,1.395,.01),s.front(side*.062,1.345,.026),s.front(0,1.285,.030),s.front(side*.034,1.20+side*.020,.026)],.017,Color("e0303c"),Shaper.CLOTH,.022)
		s.ell(s.front(0,1.287,.034),Vector3(.020,.017,.014),10,6,Shaper.CLOTH,Color("c22430"))
	if role in ["上班族","教师"]:
		for side in [-1,1]:
			s.seam([Vector3(side*.082,1.395,-.01),s.front(side*.066,1.32,.026),s.front(side*.034,1.22,.028),s.front(0,1.135,.028)],.0045,Color("298d99"),Shaper.CLOTH)
		s.tag(0,1.09,.066,.088,.031,Color.WHITE,Shaper.GLOSS)
		s.tag(-.014,1.10,.026,.036,.034,coat.lightened(.2))
		s.tag(0,1.064,.046,.006,.034,DARK)
	if senior:
		s.push(Transform3D(Basis.from_scale(Vector3(.91,.91,.91)),Vector3.UP*(.062 if long_hair else .12)))
		s.scarf()
		s.pop()
	_gear(s,role,coat)
	var look := {}
	if not pupil:
		look = preload("res://脚本/父母造型.gd").look(int(long_hair)+2*int(senior),role,1,style%4,s.look.age,style)
		look.merge(s.look,true)
		look.merge({"top":"毛衣" if long_hair else "衬衫","legs":"裤","sleeves":"长","color":coat,"sleeve":coat,"pants":pants},true)
	return {"coat":coat,"pants":pants,"look":look,"hair":hair,"tone":skin,"male":not long_hair,"shoulder":.190 if long_hair else .212,
		"extras":s.mesh() if s._p else null,"style":s.look.style,"seed":style,"school":{"初中生":"初中","高中生":"高中"}.get(role,"")}

static func _gear(s: Figure, role: String, coat: Color) -> void:
	if role in ["交警","环卫工人","外卖骑手"]:  # 反光条
		for y in [.985,1.13]: s.shell(s.trunk,y,y+.034,.021,Color("eef1ec"),Shaper.GLOSS,Callable(),22)
		for side in [-1,1]:
			for back in [false,true]: s.strap(side*.115,.028,1.16,1.32,.021,Color("eef1ec"),Shaper.GLOSS,back)
	if role == "医生":
		s.tag(.095,1.2,.066,.070,.021,Color("e8eeee"))
		for k in 2: s.seam([s.front(.085+k*.016,1.21,.024),s.front(.085+k*.016,1.25,.024)],.0036,[Color("2c4f9a"),Color("b83a34")][k])
		for side in [-1,1]: s.seam([Vector3(side*.082,1.395,0),s.front(side*.062,1.30,.028),s.front(side*.03,1.18,.028),s.front(0,1.12,.028)],.006,Color("2d3d52"),Shaper.GLOSS)
		s.ell(s.front(0,1.105,.030),Vector3(.019,.019,.008),14,6,Shaper.CHROME,Color("b9bec4"))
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
