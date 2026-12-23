extends RefCounted

const INK := "233846"
const PLAIN := ["商场","火车站","小区住宅"]  # 不是铺子，门头照旧；别的挂 招牌.gd 里的招牌
var signs := preload("res://脚本/招牌.gd").new()
const OAK := "bd865c"
const CREAM := "f2e8d6"

class Counter extends StaticBody3D:
	var service: String
	var street: Node3D
	func prompt() -> String:
		return street.prompt(service)
	func use() -> void:
		street.use_service(service)

func box(root: Node3D,p: Vector3,size: Vector3,tint: String,solid := false) -> MeshInstance3D:
	var kind := DetailMat.guess(tint,size)
	if tint == INK and size.y <= 0.2 and size.x > 10: kind = DetailMat.CEILING
	elif tint == "526e79": kind = DetailMat.GLASS
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = DetailMat.paint(tint,kind,false,0.32)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = p
	part.visibility_range_end = 160
	root.add_child(part)
	if solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		shape.position = p
		root.add_child(shape)
	return part

func sign_text(root: Node3D,p: Vector3,title: String,scale_px: float) -> Label3D:
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.text = title
	label.position = p
	label.pixel_size = scale_px
	label.font_size = 64
	label.outline_size = 7
	label.visibility_range_end = 100
	root.add_child(label)
	return label

func build(room: StaticBody3D,title: String,spec: Array,street: Node3D,solo := true) -> void:
	var tint: String = spec[0]
	var h := 7.2 if title == "商场" else 3.6
	box(room,Vector3(0,h/2,-5),Vector3(11,h,0.2),CREAM,true)
	box(room,Vector3(0,h,0),Vector3(11.2,0.2,10.5),INK,true)
	box(room,Vector3(0,-0.02,0),Vector3(11,0.05,10),"cfb899")
	box(room,Vector3(0,0.015,3.9),Vector3(2.8,0.02,1.6),tint)
	for side in [-1,1]:
		box(room,Vector3(5.45*side,h/2,0),Vector3(0.2,h,10),CREAM,true)
		box(room,Vector3(3.45*side,1.4,5),Vector3(4,2.8,0.18),"526e79",true)
		box(room,Vector3(3.45*side,0.45,5.12),Vector3(4,0.9,0.13),OAK)
		for x in [1.5,3.45,5.4]:
			box(room,Vector3(x*side,1.4,5.13),Vector3(0.12,2.8,0.14),INK)
		box(room,Vector3(side*5.32,1,-0.1),Vector3(0.08,0.17,9.8),tint)
		box(room,Vector3(side*2.6,h-0.16,0),Vector3(0.3,0.08,6),"fff6cf")
	box(room,Vector3(0,2.7+(h-2.7)/2,5),Vector3(11,h-2.7,0.3),tint,true)
	box(room,Vector3(0,2.68,5.32),Vector3(11,0.09,0.58),"ffd694")
	if title == "商场":  # 门脸高，招牌做成立体大字
		var word := preload("res://脚本/楼房细部.gd").letters("百 货 · 扶 梯",.82,Color("fff0cf"),500)
		word.position = Vector3(0,5.0,5.3)
		room.add_child(word)
	elif title in PLAIN: sign_text(room,Vector3(0,3.16,5.2),title,0.0098)
	else: signs.mount(room,Transform3D(Basis.IDENTITY,Vector3(0,2.76,5.15)),title,11.0,0.82)
	_front(room,tint,h,solo,title in PLAIN)
	for j in range(1,spec.size()):
		var action: String = spec[j]
		if title in ["便利店","超市","饭店","网吧","汽修店"] or action in ["买药","加油"]: continue
		if action == "上楼":
			mall(room,tint,street)
			continue
		var x := (j-2)*3.4 if spec.size()>=4 else -2.4 if j==1 else 2.4
		var at := Vector3(x,0,-4)
		if action == "回家休息": at = Vector3(-3.5,0,0.8)
		counter(room,at,action,tint,street)
	if title == "小区住宅":
		var art := Node3D.new()
		room.add_child(art)
		street.decor = art
		box(art,Vector3(0,0.065,0),Vector3(4,0.03,4),"993e37")
		box(art,Vector3(0,0.085,0),Vector3(3.6,0.02,3.6),"e4ab65")
		box(art,Vector3(5.3,1.8,0),Vector3(0.1,1.7,2.5),INK)
		box(art,Vector3(5.23,1.8,0),Vector3(0.05,1.45,2.25),"5697ae")
		box(art,Vector3(5.19,2.1,0.5),Vector3(0.04,0.45,0.45),"ffcf73")
	if title in ["火车站","银行","酒店"]:
		for side in [-1,1]:
			box(room,Vector3(4.7*side,0.32,1),Vector3(1,0.55,3),tint,true)
			box(room,Vector3(5.1*side,0.78,1),Vector3(0.2,0.8,3),OAK,true)
	if title == "便民药房":
		for size in [Vector3(0.3,1.2,0.1),Vector3(1.2,0.3,0.1)]:
			box(room,Vector3(-3.4,1.8,5.25),size,"ea534c")
	if title in ["商场","加油站"]:
		var x := -4.85 if title == "商场" else 4.85
		box(room,Vector3(x,0.9,0.4),Vector3(0.8,1.8,3.2),INK,true)
		for row in 3:
			box(room,Vector3(x,0.38+row*0.49,0.4),Vector3(1.1,0.07,3.2),CREAM)
			for j in 9:
				var pack := box(room,Vector3(x-signf(x)*0.44,0.61+row*0.49,j*0.34-0.95),Vector3(0.24,0.38,0.27),[tint,"e7ad32","b6553a","73ad9b"][(j/3+row)%4])
				if title!="加油站":
					var items: Array = street.catalog(title).goods.keys()
					street.display(pack,items[(j+row)%items.size()])
	if title == "汽修店":
		box(room,Vector3(-4.4,0.7,1),Vector3(1.2,1.4,3),tint,true)
		for j in 3:
			var tire := MeshInstance3D.new()
			tire.mesh = TorusMesh.new()
			tire.mesh.inner_radius = 0.24
			tire.mesh.outer_radius = 0.46
			tire.mesh.material = DetailMat.paint(INK,DetailMat.PAINT,false,0.32)
			tire.position = Vector3(-4.4,1.85,j)
			tire.rotation.z = PI/2
			tire.visibility_range_end = 100
			room.add_child(tire)

# 店面外观：招牌边框、檐口、橱窗分格、弧面布篷、壁灯、花箱、屋顶设备。正面在 z=5，朝 +Z
func _front(room: StaticBody3D,tint: String,h: float,solo: bool,framed := true) -> void:
	var s := Shaper.new(absi(hash(tint)))
	var trim := Color("ded5c6")
	var dark := Color(INK)
	var gold := Color("e9c983")
	for q in [[0.1,0.22,0.1],[0.22,0.36,0.2],[0.36,0.54,0.32]] if solo else []:
		s.box(-5.6-q[2],h+q[0],-5.25-q[2],5.6+q[2],h+q[1],5.25+q[2],Shaper.CONCRETE,trim)
	for q in [[-5.6,-5.25,5.6,-5.05],[-5.6,5.05,5.6,5.25],[-5.6,-5.05,-5.4,5.05],[5.4,-5.05,5.6,5.05]] if solo else []:
		s.box(q[0],h+0.54,q[1],q[2],h+1.0,q[3],Shaper.CONCRETE,Color(CREAM))
		s.box(q[0]-0.05,h+1.0,q[1]-0.05,q[2]+0.05,h+1.07,q[3]+0.05,Shaper.METAL,dark)
	for y: float in [2.76,h-0.14] if framed else []: s.box(-5.5,y,5.13,5.5,y+0.08,5.26,Shaper.GLOSS,gold)
	for x: float in [-5.5,5.42] if framed else []: s.box(x,2.76,5.13,x+0.08,h-0.06,5.26,Shaper.GLOSS,gold)
	for x: float in [-3.6,0,3.6]:
		s.path([Vector3(x,h-0.03,5.2),Vector3(x,h+0.12,5.62),Vector3(x,h+0.08,5.86),Vector3(x,h,5.94)],0.018,8,Shaper.METAL,dark)
		s.tube(Vector3(x,h+0.02,5.93),Vector3(x,h-0.13,5.82),0.045,0.12,14,Shaper.METAL,dark,true,Shaper.PLAIN,Color("fff3d6"))
	for side: float in [-1,1]:
		var a := minf(side*1.5,side*5.4)
		for i in 5:
			var x := side*(1.62+i*0.93)
			s.box(x-0.025,0.92,5.08,x+0.025,2.66,5.15,Shaper.GLOSS,dark)
		s.box(a,0.88,5.08,a+3.9,0.96,5.28,Shaper.WOOD,Color(OAK))
		s.box(a,2.12,5.08,a+3.9,2.16,5.14,Shaper.GLOSS,dark)
		for i in 4:  # 木裙板上的线脚
			var x := a+0.12+i*0.96
			for q in [[x,0.14,x+0.78,0.19],[x,0.73,x+0.78,0.78],[x,0.19,x+0.05,0.73],[x+0.73,0.19,x+0.78,0.73]]:
				s.box(q[0],q[1],5.18,q[2],q[3],5.215,Shaper.WOOD,Color(OAK).lightened(0.15))
		_awning(s,a,a+3.9,Color(tint))
		for x: float in [a+0.03,a+3.87]:
			s.tube(Vector3(x,2.14,5.1),Vector3(x,2.16,6.08),0.018,0.018,8,Shaper.METAL,dark)
		# 侧墙：壁柱、勒脚、落水管
		for i in 4 if solo else 0:
			var z := -4.9+i*3.25
			s.box(side*5.6-0.08,0,z-0.16,side*5.6+0.08,h+0.1,z+0.16,Shaper.CONCRETE,trim)
		s.box(side*5.6-0.07,0,-5.1,side*5.6+0.07,0.5,5.0,Shaper.CONCRETE,Color("9c978c"))
		s.tube(Vector3(side*5.66,0.1,-3.6),Vector3(side*5.66,h+0.2,-3.6),0.055,0.055,10,Shaper.PLAIN,Color("b9b8b0"))
		box(room,Vector3(side*2.2,0.21,5.5),Vector3(1.0,0.42,0.42),"8f6a4c",true)
		for i in 60:  # 花箱里的矮灌木
			var o := Vector3(side*2.2+s.rnd(-0.42,0.42),0.42+s.rnd(0,0.28),5.5+s.rnd(-0.15,0.15))
			var dir := Vector3(s.rnd(-1,1),s.rnd(0.2,1),s.rnd(-1,1))
			for k in 3: s.leaf(o,dir.rotated(Vector3.UP,k*2.1),s.rnd(0.1,0.18),0.07,s.vary(Shaper.C.leaf,0.3),0.15,1)
	var props := preload("res://脚本/街边造型.gd").new()
	for x: float in [-3.2,-1.6] if solo else []: props._outdoor_unit(s,Vector3(x,h+0.1,-2))
	if solo: s.tube(Vector3(3,h,-2),Vector3(3,h+1.2,-2),0.2,0.2,14,Shaper.CHROME,Shaper.C.alu)
	if solo: s.lathe(Vector3(3,h+1.2,-2),[[0.21,0],[0.38,0.07],[0.38,0.16],[0.01,0.4]],14,Shaper.CHROME,Shaper.C.alu)
	var mi := MeshInstance3D.new()
	mi.name = "店面"
	mi.mesh = s.mesh()
	mi.visibility_range_end = 220
	room.add_child(mi)

## 新华里：步廊顶上的过梁和两头、背后的墙，楼上的住宅压在它上面。at 是这排店的正中，朝 +X
func row(street: Node3D,at: Vector3,length: float) -> void:
	var s := Shaper.new(11)
	var l := length/2
	var wall := Color("c9b79a")
	s.solid_box(-6.05,3.7,-l,6.05,4.25,l,Shaper.CONCRETE,Color("ded5c6"))
	s.box(6.05,3.95,-l,6.2,4.2,l,Shaper.METAL,Color("534a44"))
	s.solid_box(-6.05,0,-l,-5.15,3.7,l,Shaper.WALL_TILE,wall)
	for side: float in [-1.0,1.0]: s.solid_box(-5.15,0,minf(side*l,side*(l-0.95)),5.6,3.7,maxf(side*l,side*(l-0.95)),Shaper.WALL_TILE,wall)
	var mi := s.build("新华里门脸")
	street.add_child(mi)
	mi.position = at
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.text = "新  华  里"
	label.font_size = 80
	label.pixel_size = 0.02
	label.modulate = Color("f6cc83")
	label.position = at+Vector3(6.3,5.4,0)
	label.rotation.y = PI/2
	label.visibility_range_end = 400
	street.add_child(label)

## 加油站门前的罩棚、加油机和进出车道
func forecourt(room: Node3D) -> void:
	var s := Shaper.new(12)
	for x: float in [-6.0,6.0]:
		s.solid_box(x-0.3,0,10.7,x+0.3,5,11.3,Shaper.METAL,Color("d8dbdc"))
		s.solid_box(x-1.6,0,10.2,x+1.6,0.2,11.8,Shaper.CONCRETE,Color("b9b2a4"))
		for k: float in [-1.0,1.0]:
			s.solid_box(x+k*1.1-0.35,0.2,10.7,x+k*1.1+0.35,1.9,11.3,Shaper.PAINT,Color("e8e6de"))
			s.box(x+k*1.1-0.3,1.25,11.3,x+k*1.1+0.3,1.75,11.33,Shaper.SCREEN,Color("7fc4d8"))
			s.box(x+k*1.1-0.35,0.2,11.3,x+k*1.1+0.35,0.6,11.32,Shaper.PAINT,Color("23659c"))
	s.solid_box(-11,5,7,11,5.9,15,Shaper.PAINT,Color("23659c"))
	s.box(-11.05,5.05,6.95,11.05,5.3,15.05,Shaper.PAINT,Color("f2f0de"))
	for x: float in [-7.0,0,7.0]: s.box(x-0.6,4.95,10,x+0.6,5,12,Shaper.GLOW,Color("fff6df"))
	s.box(-11,0.0,5.6,11,0.03,30,Shaper.SLAB,Color("6b6c6e"))
	var mi := s.build("加油站罩棚")
	room.add_child(mi)
	sign_text(room,Vector3(0,5.45,15.1),"新 华 加 油 站",0.012)

# 弧面布篷，前沿是一片片圆边
func _awning(s: Shaper,x0: float,x1: float,color: Color) -> void:
	for j in 10:
		var a := lerpf(x0,x1,j/10.0)*Vector3.RIGHT
		var b := lerpf(x0,x1,(j+1)/10.0)*Vector3.RIGHT
		var cloth := Color(CREAM) if j%2 else color
		for m in 6:
			var u := Vector3(0,cos(m*PI/12),sin(m*PI/12))
			var v := Vector3(0,cos((m+1)*PI/12),sin((m+1)*PI/12))
			var p := Vector3(0,2.16,5.2)+u*Vector3(0,0.48,0.9)
			var q := Vector3(0,2.16,5.2)+v*Vector3(0,0.48,0.9)
			s.patch(p+a,p+b,q+b,q+a,u,u,v,v,cloth,Shaper.CLOTH)
			var c := a.lerp(b,m/6.0)
			var d := a.lerp(b,(m+1)/6.0)
			s.quad(c+Vector3(0,2.16,6.1),d+Vector3(0,2.16,6.1),d+Vector3(0,2.06-0.06*sin((m+1)*PI/6),6.11),c+Vector3(0,2.06-0.06*sin(m*PI/6),6.11),Vector3.BACK,Shaper.CLOTH,cloth)

func counter(root: Node3D,at: Vector3,action: String,tint: String,street: Node3D) -> void:
	var desk := Counter.new()
	desk.name = action
	desk.service = action
	desk.street = street
	root.add_child(desk)
	desk.position = at
	var width := 1.4 if action in ["返程","上楼","下楼"] else 2.25
	var bed := action in ["睡觉","回家休息"]
	var seat := action == "候车"
	var height := 0.55 if bed or seat else 1.0
	box(desk,Vector3(0,height/2,0),Vector3(width,height,1),OAK,true)
	box(desk,Vector3(0,height,0),Vector3(width+0.06,0.1,1.06),CREAM)
	box(desk,Vector3(0,0.31,0.51),Vector3(width,0.4,0.04),tint)
	box(desk,Vector3(0,1.72,-0.43),Vector3(width,0.48,0.1),tint,true)
	sign_text(desk,Vector3(0,1.72,-0.365),action,0.004)
	match action:
		"零食","饮料","洗漱包","买药","选便当","选矿泉水","购物","补给":
			for i in 7:
				var pack := Node3D.new()
				desk.add_child(pack)
				if action!="补给": street.display(pack,action)
				box(pack,Vector3((i-3)*0.29,1.25,0),Vector3(0.22,0.4,0.33),["e0a337","51a3b3","b53f37"][i%3])
				box(pack,Vector3((i-3)*0.29,1.25,0.17),Vector3(0.18,0.12,0.02),CREAM)
		"睡觉","回家休息":
			box(desk,Vector3(-0.8,0.69,0),Vector3(0.45,0.18,0.8),"fffafa")
			box(desk,Vector3(0.4,0.68,0),Vector3(1.4,0.15,1),tint)
		"候车":
			box(desk,Vector3(0,0.92,-0.4),Vector3(2.25,0.75,0.18),tint,true)
		"用餐","美食街":
			var plates := Node3D.new()
			desk.add_child(plates)
			for x in [-0.55,0.0,0.55]:
				box(plates,Vector3(x,1.1,0),Vector3(0.43,0.12,0.43),"ffffff")
				box(plates,Vector3(x,1.2,0),Vector3(0.32,0.12,0.32),"bb552a")
		"加油":
			box(desk,Vector3(0,1.25,-0.1),Vector3(1.25,0.5,0.48),tint,true)
			box(desk,Vector3(0,1.25,0.16),Vector3(0.97,0.36,0.04),INK)
			sign_text(desk,Vector3(0,1.25,0.2),"92#   95#",0.002)
			box(desk,Vector3(0.79,0.88,0.56),Vector3(0.08,1.2,0.08),INK)
			box(desk,Vector3(0.79,1.4,0.56),Vector3(0.22,0.3,0.14),"45b887")
		"淋浴":
			box(desk,Vector3(0,1.7,-0.53),Vector3(0.07,2,0.07),INK)
			box(desk,Vector3(0,2.68,-0.18),Vector3(0.52,0.08,0.8),INK)
		_:
			box(desk,Vector3(0,1.28,-0.1),Vector3(0.86,0.45,0.12),INK,true)
			box(desk,Vector3(0,1.28,-0.03),Vector3(0.78,0.36,0.02),"54bec6")
			box(desk,Vector3(0,1.08,0.28),Vector3(0.73,0.05,0.24),INK)

func cart(room: Node3D,street: Node3D) -> void:
	var trolley := Node3D.new()
	room.add_child(trolley)
	street.cart = trolley
	street.goods = Node3D.new()
	trolley.add_child(street.goods)

	box(trolley,Vector3(0,0.48,0),Vector3(0.65,0.08,0.79),INK)
	for side in [-1,1]:
		box(trolley,Vector3(0.31*side,0.69,0),Vector3(0.04,0.42,0.78),"93a5af")
		box(trolley,Vector3(0,0.69,side*0.38),Vector3(0.65,0.42,0.04),"93a5af")
		for z in [-0.29,0.29]:
			box(trolley,Vector3(0.24*side,0.25,z),Vector3(0.1,0.42,0.14),INK)
	box(trolley,Vector3(0,0.92,0.4),Vector3(0.8,0.08,0.08),"c64231")

func mall(room: Node3D,tint: String,street: Node3D) -> void:
	box(room,Vector3(-1.7,3.5,0),Vector3(7.5,0.2,10),OAK,true)
	box(room,Vector3(3.75,3.5,-3.5),Vector3(3.4,0.2,3),OAK,true)
	for i in 16:
		box(room,Vector3(3.4,0.11+0.22*i,2.65-0.3*i),Vector3(1.75,0.22,0.31),"647482",true)
	counter(room,Vector3(1.55,0,2.3),"上楼",tint,street)
	counter(room,Vector3(3.4,3.6,-4.2),"下楼",tint,street)
	counter(room,Vector3(-2,3.6,-4),"美食街",tint,street)

func storefront(room: StaticBody3D,hours: String) -> Dictionary:
	var shutter := StaticBody3D.new()
	shutter.name = "卷帘门"
	room.add_child(shutter)
	shutter.position.z = 5.0
	box(shutter,Vector3(0,1.35,0),Vector3(2.9,2.7,0.12),"536677",true)
	for i in 19:
		box(shutter,Vector3(0,0.1+i*0.14,0.075),Vector3(2.88,0.028,0.04),"879aa6")
	box(shutter,Vector3(0,1.56,0.12),Vector3(2.1,0.83,0.07),"793b35")
	sign_text(shutter,Vector3(0,1.7,0.18),"已打烊",0.005)
	sign_text(shutter,Vector3(0,1.37,0.18),hours,0.00275)
	box(room,Vector3(2.5,1.53,5.2),Vector3(1.82,0.72,0.08),INK)
	var status := sign_text(room,Vector3(2.5,1.66,5.26),"营业中",0.0038)
	sign_text(room,Vector3(2.5,1.4,5.26),hours,0.00235)
	var lights := Node3D.new()
	room.add_child(lights)
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = Color("ffdc94")
	mat.emission_energy_multiplier = 2.4
	for x in [-2.6,2.6]:
		var strip := box(lights,Vector3(x,3.35,0),Vector3(0.32,0.08,6),"fff6cf")
		strip.material_override = mat
	var rail := box(lights,Vector3(0,2.64,5.6),Vector3(10.7,0.05,0.04),"ffe6a6")
	rail.material_override = mat
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,2.45,2)
	lamp.light_color = Color("ffedcc")
	lamp.omni_range = 6
	lamp.light_energy = 3
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 36
	lights.add_child(lamp)
	return {door=shutter,lights=lights,status=status}
