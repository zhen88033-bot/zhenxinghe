extends RefCounted

const INK := "233846"
const OAK := "bd865c"
const CREAM := "f2e8d6"
var materials := {}

class Counter extends StaticBody3D:
	var service: String
	var street: Node3D
	func prompt() -> String:
		return street.prompt(service)
	func use() -> void:
		street.use_service(service)

func box(root: Node3D,p: Vector3,size: Vector3,tint: String,solid := false) -> void:
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.emission_enabled = true
		mat.emission = Color(tint)
		mat.emission_energy_multiplier = 0.32
		materials[tint] = mat
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = materials[tint]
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

func sign_text(root: Node3D,p: Vector3,title: String,scale_px: float) -> void:
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.text = title
	label.position = p
	label.pixel_size = scale_px
	label.font_size = 64
	label.outline_size = 7
	label.visibility_range_end = 100
	root.add_child(label)

func build(room: StaticBody3D,title: String,spec: Array,street: Node3D) -> void:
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
	sign_text(room,Vector3(0,3.16,5.2),title,0.007)
	for j in range(1,spec.size()):
		var action: String = spec[j]
		if action == "上楼":
			mall(room,tint,street)
			continue
		if action == "推车":
			cart(room,street)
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
	if title in ["医院","饭店","火车站","银行","酒店","网吧"]:
		for side in [-1,1]:
			box(room,Vector3(4.7*side,0.32,1),Vector3(1,0.55,3),tint,true)
			box(room,Vector3(5.1*side,0.78,1),Vector3(0.2,0.8,3),OAK,true)
	if title == "医院":
		for size in [Vector3(0.3,1.2,0.1),Vector3(1.2,0.3,0.1)]:
			box(room,Vector3(-3.4,1.8,5.25),size,"ea534c")
	if title in ["便利店","超市","商场","加油站"]:
		var x := -4.85 if title == "商场" else 4.85
		box(room,Vector3(x,0.9,0.4),Vector3(0.8,1.8,3.2),INK,true)
		for row in 3:
			box(room,Vector3(x,0.38+row*0.49,0.4),Vector3(1.1,0.07,3.2),CREAM)
			for j in 9:
				box(room,Vector3(x-signf(x)*0.44,0.61+row*0.49,j*0.34-0.95),Vector3(0.24,0.38,0.27),[tint,"e7ad32","b6553a","73ad9b"][(j/3+row)%4])
	if title == "汽修店":
		box(room,Vector3(-4.4,0.7,1),Vector3(1.2,1.4,3),tint,true)
		for j in 3:
			var tire := MeshInstance3D.new()
			tire.mesh = TorusMesh.new()
			tire.mesh.inner_radius = 0.24
			tire.mesh.outer_radius = 0.46
			tire.mesh.material = materials[INK]
			tire.position = Vector3(-4.4,1.85,j)
			tire.rotation.z = PI/2
			tire.visibility_range_end = 100
			room.add_child(tire)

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
				box(desk,Vector3((i-3)*0.29,1.25,0),Vector3(0.22,0.4,0.33),["e0a337","51a3b3","b53f37"][i%3])
				box(desk,Vector3((i-3)*0.29,1.25,0.17),Vector3(0.18,0.12,0.02),CREAM)
		"睡觉","回家休息":
			box(desk,Vector3(-0.8,0.69,0),Vector3(0.45,0.18,0.8),"fffafa")
			box(desk,Vector3(0.4,0.68,0),Vector3(1.4,0.15,1),tint)
		"候车":
			box(desk,Vector3(0,0.92,-0.4),Vector3(2.25,0.75,0.18),tint,true)
		"用餐","美食街":
			var plates := Node3D.new()
			desk.add_child(plates)
			if action == "用餐": street.dinner = plates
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
	counter(room,Vector3(-3.5,0,1.2),"推车",INK,street)
	var trolley := Node3D.new()
	room.add_child(trolley)
	street.cart = trolley
	street.goods = Node3D.new()
	trolley.add_child(street.goods)
	box(street.goods,Vector3(0,0.8,0),Vector3(0.51,0.38,0.5),"e4aa55")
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
