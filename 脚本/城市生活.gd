extends Node
const Profile := preload("res://脚本/市民档案.gd")
const Actor := preload("res://脚本/旅人.gd")
const PEOPLE := ["小满","阿青","林溪"]
const MEET := ["星华广场","星河大学北门","河畔营地"]
var world: Travel
var atlas: Control
var cars := {}
var crews := {}
var bus_doors := []
var bus_sign: Label3D
var decor := Node3D.new()
var festival := Node3D.new()
var tent := Node3D.new()
var market := Node3D.new()
var friends := []
var leased := false
var passengers := []
var stride := 0.0
var walking := false
var a: Dictionary:
	get: return world.player.life.data.city

func setup(map: Control) -> void:
	atlas = map
	world = map.travel
	world.player.life.expired.connect(sync)
	process_mode = PROCESS_MODE_PAUSABLE
	atlas.places["河畔营地"] = atlas._city + Vector2(-1249,-15)
	var base: Transform3D = world.city.get_node("广场皮卡").transform
	for key in ["出租","公交","私家车"]:
		var car: DriveVehicle = (preload("res://物件/跑车.tscn") if key == "私家车" else preload("res://物件/皮卡.tscn")).instantiate()
		car.name = "生活" + key
		car.model = key + ("车" if key != "私家车" else "")
		car.transform = base.translated_local(Vector3(0,0,-3.6*(cars.size()+1)))
		if key == "公交": _bus(car)
		if key == "出租":
			_box(car.get_node("车架"),Vector3(0,1.99,0),Vector3(.48,.26,.92),"ffbc36")
			_sign(car.get_node("车架"),"出租",Vector3(0,2.28,0))
		world.city.add_child(car)
		car.set_terrain(world.get_node("../村子/地面/碰撞"),world.wild.get_node("碰撞"),world.wild.get_node("公路碰撞"))
		cars[key] = car
		if key == "公交":
			for i in 4:
				var rider := Actor.new()
				rider.grown(["会计","公务员","护士","大学老师"][i],i%2==0,31+i,26+i*9,false)
				car.get_node("车架").add_child(rider)
				rider.position = Vector3(i-2.2,.58,.56)
				rider.pose(-PI/2,0,0,false,false)
				passengers.append(rider)
	world.house.add_child(decor)
	world.get_node("../东院").add_child(festival)
	for i in 7:
		var pos := Vector3(7+i*1.5,2.7,14)
		_box(festival,pos,Vector3(.05,1.4,.05),"bf843b")
		_box(festival,pos-Vector3.UP*.48,Vector3(.43,.55,.43),"e13426",true)
		_box(festival,pos-Vector3.UP*.8,Vector3(.16,.2,.16),"ffc659",true)
	_sign(festival,"春 满 东 院    ·    新 年 好",Vector3(11.5,3.4,14))
	world.city.add_child(tent)
	tent.position = Vector3(-1249,.1,-15)
	for side in [-1,1]:
		_box(tent,Vector3(side*.65,.74,0),Vector3(.07,2,2.8),"dc9945").rotation.z = side*.73
	_box(tent,Vector3(0,.05,0),Vector3(2.7,.1,2.8),"386075")
	_sign(tent,"揽月河   /   河畔营地",Vector3(0,2,0))
	world.city.add_child(market)
	var pt: Vector2 = point("望山路") - atlas._city
	market.position = Vector3(pt.x+9,.1,pt.y)
	for i in 3:
		var spot := Vector3(0,0,i*3.4)
		_box(market,spot+Vector3.UP*.5,Vector3(1,1,2.6),"844836")
		for side in [-1,1]:
			_box(market,spot+Vector3(0,1.6,side*1.18),Vector3(.08,1.6,.08),"573832")
		for j in 9:
			_box(market,spot+Vector3(0,2.45,(j-4)*.32),Vector3(2,.15,.32),"efb853" if j%2 else "d45537",true)
		_sign(market,["烤羊肉","烧 麦","奶 茶"][i],spot+Vector3.UP*2)
	for i in PEOPLE.size():
		var actor := Actor.new()
		actor.coat = Color(["a75543","48837a","796395"][i])
		actor.grown(["会计","程序员","大学老师"][i],i!=1,81+i,24+i)
		world.city.add_child(actor)
		actor.pose(0,0,0,false,false)
		_sign(actor,PEOPLE[i],Vector3.UP*2)
		friends.append(actor)
	sync()

func point(title: String) -> Vector2:
	if cars.has(title): return atlas._city + atlas.flat(cars[title].position)
	return atlas.stops.get(title,atlas.places[title])

func near(title: String, radius := 45.0) -> bool:
	return absf(world.player.global_position.y)<6 and atlas.flat(world.where()).distance_to(point(title)) <= radius

func housed() -> bool:
	return a.owned or a.lease > 0

func sync() -> void:
	for i in passengers.size():
		passengers[i].visible = a.route == "公交" and i < a.stage*2
	leased = housed()
	cars["私家车"].visible = a.car
	cars["私家车"].set_deferred("collision_layer",3 if a.car else 0)
	festival.visible = a.festival > 0
	tent.visible = a.camp
	update_market()
	for child in decor.get_children(): child.free()
	if leased:
		for item in a.items: _furniture(item)
	for i in friends.size():
		var title: String = a.date if a.guest == i else MEET[i]
		var pt: Vector2 = point(title) - atlas._city
		friends[i].position = Vector3(pt.x+3,.12,pt.y+2)
		friends[i].pose(0,0,0,false,false)
	walking = false

func update_market() -> void:
	market.visible = world.day_night.hour >= 18 or world.day_night.hour < 4

func _process(dt: float) -> void:
	update_market()
	if a.date != "河畔营地" or not world.in_city: return
	var actor: Actor = friends[a.guest]
	var diff := world.player.global_position - actor.global_position
	diff.y = 0
	if not world.player.riding and not world.player.flying and near(a.date,45) and diff.length() > 1.7:
		var step := minf(diff.length()-1.7,dt*4.3)
		actor.global_position += diff.normalized()*step
		stride += step*4.0
		actor.pose(atan2(-diff.x,-diff.z),0,stride,false,false,false,false,false,Vector3.FORWARD*1.6)
		walking = true
	elif walking:
		actor.pose(actor.rotation.y,0,0,false,false)
		walking = false

func _box(parent: Node3D, at: Vector3, extent: Vector3, tint: String, glow := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	# 家里的家具不积雪；街上的摊子、帐篷、大巴会
	var outdoor := not (decor and decor.is_ancestor_of(parent))
	mesh.material = DetailMat.paint(tint,DetailMat.guess(tint,extent),outdoor,0.0,1.0 if glow else 0.0)
	part.mesh = mesh
	part.visibility_range_end = 150
	parent.add_child(part)
	part.position = at
	return part

func _sign(parent: Node3D, words: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = words
	label.font = preload("res://资源/字体.tres")
	label.font_size = 56
	label.pixel_size = .005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 32
	parent.add_child(label)
	label.position = at

func _bus(car: DriveVehicle) -> void:
	car.max_speed = 19
	car.acceleration = 2.8
	var frame := car.get_node("车架")
	frame.get_node("车身").hide()
	frame.get_node("眼睛").position = Vector3(2,1.95,-.48)
	frame.get_node("方向盘").position = Vector3(2.44,1.54,-.48)
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.2,2.6,2.15)
	car.get_node("形状").shape = shape
	car.get_node("形状").position.y = 1.6
	car.lamp_position = Vector3(3.15,.85,0)
	_box(frame,Vector3(0,.86,0),Vector3(6.2,1,2.15),"207d81")
	_box(frame,Vector3(0,2.7,0),Vector3(6.2,.37,2.15),"ecede1")
	_box(frame,Vector3(-3,1.94,0),Vector3(.16,1.2,2.15),"345165")
	for side in [-1,1]:
		for i in 6:
			_box(frame,Vector3(i*1.2-3,1.94,side*1.02),Vector3(.1,1.2,.095),"253d50")
		_box(frame,Vector3(0,1.27,side*1.08),Vector3(6.2,.11,.02),"ffbd53")
		_box(frame,Vector3(3.11,.8,side*.75),Vector3(.05,.19,.38),"ffdf94",true)
		for i in 4:
			_box(frame,Vector3(i-2.45,1.57,side*.56),Vector3(.12,.74,.52),"446598")
	_sign(frame,"星河 01   ·   万民会堂",Vector3(3.12,2.72,0))
	bus_sign = frame.get_child(-1)
	for x: float in [2.55,0.1]:
		for side: float in [-1,1]:
			var leaf := Shaper.quick()
			leaf.box(-.19,0,-.018,.19,2,.018,Shaper.CHROME,Color("2d4a5c"))
			leaf.box(-.19,0,.019,.19,.9,.022,Shaper.PAINT,Color("207d81"))
			leaf.box(-.012,.88,.02,.012,1.6,.045,Shaper.METAL,Color("c9ced2"))
			var door := leaf.build("滑门")
			frame.add_child(door)
			door.position = Vector3(x+side*.2,.42,1.109)
			bus_doors.append([door,door.position.x,side])
	var trim := MeshInstance3D.new()
	trim.name = "车饰"
	trim.mesh = _bus_detail()
	trim.visibility_range_end = 150
	frame.add_child(trim)

## 公交的玻璃、门、雨刮、后视镜、轮拱、车牌，车里的司机座、仪表台、立柱扶手和顶灯。车头朝 +x，车门在 +z 侧
func _bus_detail() -> ArrayMesh:
	var K := preload("res://脚本/车饰.gd")
	var s := Shaper.new(64)
	var dark := Color("1d2a35")
	var steel := Color("c9ced2")
	var teal := Color("207d81")
	# 风挡、侧窗、后窗
	s.glass(Vector3(3.11,1.38,-1.0),Vector3(3.11,1.38,1.0),Vector3(3.11,2.5,1.0),Vector3(3.11,2.5,-1.0),Vector3.RIGHT)
	for d: float in [-1,1]:
		var n := Vector3(0,0,d)
		s.glass(Vector3(-2.95,1.38,d*1.04),Vector3(2.95,1.38,d*1.04),Vector3(2.95,2.5,d*1.04),Vector3(-2.95,2.5,d*1.04),n)
		K.box(s,Vector3(0,2.0,d*1.045),Vector3(5.9,.03,.02),Shaper.PAINT,dark)  # 推拉窗的横框
		# 轮拱
		for x: float in [-1.34,1.34]:
			var arc := []
			for i in 13: arc.append(Vector3(x + cos(PI*i/12)*.5,.36 + sin(PI*i/12)*.5,d*1.08))
			s.path(arc,.035,6,Shaper.PLAIN,Color("15171a"))
			K.panel(s,Vector3(x,.6,d*1.079),n,.9,.48,Color("101214"),Shaper.PLAIN,0.0)
		# 侧面线路屏、示廓灯
		K.box(s,Vector3(2.3,2.38,d*1.05),Vector3(.9,.18,.03),Shaper.PAINT,Color("101418"))
		for i in 8: K.panel(s,Vector3(1.95 + i*.1,2.38,d*1.066),n,.07,.1,Color("ffb23a"),Shaper.SCREEN,.9 if i % 3 else .4)
		for x: float in [-2.6,-1,.6,2.6]: K.panel(s,Vector3(x,1.3,d*1.079),n,.08,.03,Color("ffa21c"),Shaper.GLOW,.6)
		# 兔耳后视镜
		s.path([Vector3(3.08,2.45,d*.95),Vector3(3.35,2.5,d*1.1),Vector3(3.42,2.2,d*1.18)],.018,6,Shaper.PAINT,dark)
		K.box(s,Vector3(3.42,2.05,d*1.18),Vector3(.06,.32,.2),Shaper.PAINT,dark)
		K.box(s,Vector3(3.388,2.05,d*1.18),Vector3(.004,.28,.17),Shaper.CHROME,Color("9fb4c4"))
		# 雨刮
		s.tube(Vector3(3.13,1.42,d*.5),Vector3(3.13,2.1,d*.32),.012,.008,6,Shaper.PAINT,dark)
		# 尾灯
		K.panel(s,Vector3(-3.104,.9,d*.85),Vector3.LEFT,.2,.32,Color("ff2a1c"),Shaper.GLOW,.6)
		K.panel(s,Vector3(-3.104,.68,d*.85),Vector3.LEFT,.2,.08,Color("ffa21c"),Shaper.GLOW,.5)
	# 前门、中门：两扇玻璃门、门缝、踏步灯
	for door: float in [2.55,.1]:
		K.seam(s,Vector3(door + .39,.42,1.079),Vector3(door + .39,2.42,1.079),Vector3.BACK)
		K.seam(s,Vector3(door - .41,2.42,1.079),Vector3(door + .39,2.42,1.079),Vector3.BACK)
		K.panel(s,Vector3(door,.4,1.079),Vector3.BACK,.7,.03,Color("fff3d0"),Shaper.GLOW,.5)
	# 保险杠、车牌、前脸
	K.box(s,Vector3(3.13,.5,0),Vector3(.08,.28,2.12),Shaper.PAINT,Color("2a2f36"))
	K.plate(s,Vector3(3.18,.52,0),1)
	K.plate(s,Vector3(-3.13,.62,0),-1,K.PLATE_BLUE,true)
	K.badge(s,Vector3(3.115,1.15,0),Vector3.RIGHT,.07,steel)
	for i in 4: K.box(s,Vector3(3.112,.95 + i * .05,0),Vector3(.006,.02,1.0),Shaper.CHROME,steel)
	# 车顶：天窗、顶灯
	for x: float in [-1.6,1.4]: K.box(s,Vector3(x,2.92,0),Vector3(.7,.06,.7),Shaper.PAINT,Color("d8dcd8"))
	# 车里：地板、司机座、仪表台、投币箱
	K.box(s,Vector3(0,1.37,0),Vector3(6.1,.02,2.05),Shaper.PAINT,Color("4a4f52"))
	K.box(s,Vector3(0,1.385,0),Vector3(5.6,.005,.5),Shaper.PAINT,Color("6b7276"))
	K.seat(s,Vector3(1.9,1.58,-.48),.5,Color("2f3e52"),K.STITCH,false,.18,.44,.42)
	K.box(s,Vector3(2.85,1.5,-.4),Vector3(.45,.28,1.2),Shaper.PAINT,Color("33373d"))
	K.box(s,Vector3(2.75,1.66,-.48),Vector3(.24,.12,.5),Shaper.PAINT,Color("26292e"))
	for z: float in [-.6,-.36]: K.gauge(s,Vector3(2.625,1.66,z),Vector3.LEFT,.05,.2)
	K.column(s,Vector3(2.44,1.54,-.48))
	K.pedals(s,2.7,1.38,-.48)
	K.box(s,Vector3(2.45,1.62,.35),Vector3(.22,.5,.26),Shaper.PAINT,Color("c8a23a"))
	K.box(s,Vector3(2.45,1.88,.35),Vector3(.12,.02,.04),Shaper.PAINT,Color("15171a"))
	K.box(s,Vector3(2.3,1.85,-.15),Vector3(.04,.95,.04),Shaper.CHROME,steel)  # 司机隔挡
	K.box(s,Vector3(2.3,1.6,-.4),Vector3(.02,.45,.5),Shaper.CHROME,Color("8aa0b0"))
	# 立柱、顶部扶手杆、下车按钮、顶灯
	for x: float in [-2.2,-1,.2,1.4]:
		for z: float in [-.28,.28]:
			s.tube(Vector3(x,1.38,z),Vector3(x,2.5,z),.02,.02,8,Shaper.CHROME,steel)
			if x == .2: K.box(s,Vector3(x,1.75,z),Vector3(.05,.07,.05),Shaper.GLOW,Color("ff3a2a"))
	for z: float in [-.3,.3]:
		s.tube(Vector3(-2.8,2.42,z),Vector3(2.2,2.42,z),.018,.018,8,Shaper.CHROME,steel)
		for i in 9: s.path([Vector3(-2.4 + i * .55,2.42,z),Vector3(-2.4 + i * .55,2.26,z),Vector3(-2.37 + i * .55,2.2,z)],.012,4,Shaper.PAINT,Color("2c8e95"))
		K.panel(s,Vector3(0,2.505,z * 2.2),Vector3.DOWN,5.2,.1,Color("f4f7ff"),Shaper.SCREEN,.35)
	return s.mesh()

func _furniture(item: Array) -> void:
	var unit := Node3D.new()
	decor.add_child(unit)
	unit.position = item[1]
	unit.rotation.y = item[2]*PI*.5
	var color: String = Profile.COLORS[item[3]]
	match item[0]:
		"地毯":
			_box(unit,Vector3.UP*.01,Vector3(1.4,.02,.94),color)
			for side in [-1,1]: _box(unit,Vector3(.58*side,.022,0),Vector3(.045,.005,.94),"fff1cf")
		"落地灯":
			_box(unit,Vector3.UP*.04,Vector3(.32,.08,.32),"453934")
			_box(unit,Vector3.UP*.72,Vector3(.045,1.4,.045),"c3a26a")
			_box(unit,Vector3.UP*1.42,Vector3(.45,.38,.45),color,true)
			var light := OmniLight3D.new()
			light.light_color = Color("ffd39d")
			light.omni_range = 2.4
			unit.add_child(light)
			light.position.y = 1.4
		"盆栽":
			_box(unit,Vector3.UP*.17,Vector3(.32,.34,.32),color)
			for i in 7:
				_box(unit,Vector3.UP*.58,Vector3(.12,.6,.07),"519460").rotation = Vector3(.45,i*TAU/7,0)
		_:
			var w := .96 if item[0] == "茶几" else .44
			_box(unit,Vector3.UP*.42,Vector3(w,.09,.44),color)
			for x in [-1,1]:
				for z in [-1,1]: _box(unit,Vector3(x*(w*.5-.055),.2,z*.16),Vector3(.05,.4,.05),"754733")
