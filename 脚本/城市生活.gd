extends Node
const Profile := preload("res://脚本/市民档案.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const PEOPLE := ["小满","阿青","林溪"]
const MEET := ["星华广场","星河大学北门","河畔营地"]
var world: Travel
var atlas: Control
var cars := {}
var crews := {}
var decor := Node3D.new()
var festival := Node3D.new()
var spring_home=preload("res://脚本/东院春节年货.gd").new()
const FestivalCalendar:=preload("res://脚本/社区节日历.gd")
var festival_day:=-1000001
var tent := Node3D.new()
var market := Node3D.new()
var friends := []
var meetups := preload("res://脚本/朋友聚会.gd").new()
var leased := false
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
		var car: DriveVehicle
		match key:
			"公交": car = preload("res://脚本/公交驾驶.gd").new()
			"私家车": car = preload("res://物件/跑车.tscn").instantiate()
			_: car = preload("res://物件/皮卡.tscn").instantiate()
		car.name = "生活" + key
		car.model = key + ("车" if key != "私家车" else "")
		car.transform = base.translated_local(Vector3(0,0,-3.6*(cars.size()+1)))
		if key == "出租":
			_box(car.get_node("车架"),Vector3(0,1.99,0),Vector3(.48,.26,.92),"ffbc36")
			_sign(car.get_node("车架"),"出租",Vector3(0,2.28,0))
		world.city.add_child(car)
		car.set_terrain(world.get_node("../村子/地面/碰撞"),world.wild.get_node("碰撞"),world.wild.get_node("公路碰撞"))
		cars[key] = car
	world.house.add_child(decor)
	world.house.setup_furniture(self)
	world.get_node("../东院").add_child(festival)
	for i in 7:
		var pos := Vector3(7+i*1.5,2.7,14)
		_box(festival,pos,Vector3(.05,1.4,.05),"bf843b")
		_box(festival,pos-Vector3.UP*.48,Vector3(.43,.55,.43),"e13426",true)
		_box(festival,pos-Vector3.UP*.8,Vector3(.16,.2,.16),"ffc659",true)
	_sign(festival,"春 满 东 院    ·    新 年 好",Vector3(11.5,3.4,14))
	world.get_node("../东院").add_child(spring_home)
	spring_home.setup(self)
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
		actor.set_meta("npc_index",i)
		Spot.make(actor,Vector3.ZERO,Vector3(.7,1.8,.7),"和%s打招呼"%PEOPLE[i],friend_meet.bind(i))
		friend_profile(i)
	meetups.setup(self)
	sync()

func friend_profile(i:int)->Dictionary:
	if i<0 or i>=PEOPLE.size():return {}
	return Npc.ensure(world.player.life,"城市熟人:%d"%i,{"name":PEOPLE[i],"age":24+i,"job":["会计","程序员","大学老师"][i],"group":MEET[i]},world.day_night.date)

func friend_near(i:int)->bool:
	return i>=0 and i<friends.size() and world.in_city and not world.player.riding and friends[i].visible and friends[i].global_position.distance_to(world.player.global_position)<3.2

func friend_event(i:int,place:String,act:String,event:="聊天")->bool:
	return Npc.encounter(world.player.life,friend_profile(i),world.day_night.date,place,act,"朋友" if a.contacts[i]>0 else "",event)

func friend_meet(i:int)->void:
	if not friend_near(i):return
	if meetups.meet(i):return
	var p:=friend_profile(i)
	if friend_event(i,MEET[i],"当面问候"):
		a.contacts[i]=mini(100,a.contacts[i]+1)
		a.chat[i]="今天碰见你真好。"
	world.notice.emit(PEOPLE[i]+"："+Npc.personal_line(world.player.life,p,world.day_night.date))

func point(title: String) -> Vector2:
	if cars.has(title): return atlas._city + atlas.flat(cars[title].position)
	return atlas.stops.get(title,atlas.places[title])

func near(title: String, radius := 45.0) -> bool:
	return absf(world.player.global_position.y)<6 and atlas.flat(world.where()).distance_to(point(title)) <= radius

func housed() -> bool:
	return a.owned or a.lease > 0

func sync() -> void:
	if not crews.has("公交司机") or not crews["公交司机"].post.piece:
		cars["公交"].show_passengers(a.stage*2 if a.route == "公交" else 0)
	leased = housed()
	cars["私家车"].visible = a.car
	cars["私家车"].set_deferred("collision_layer",3 if a.car else 0)
	festival_day=world.day_night.date
	festival.visible = FestivalCalendar.event(festival_day)=="春节"
	spring_home.refresh()
	tent.visible = a.camp
	update_market()
	world.house.furniture.cancel()
	for child in decor.get_children(): child.free()
	if leased:
		for item in a.items: _furniture(item)
	world.house.furniture.refresh()
	for i in friends.size():
		if a.guest==i and meetups.dinner:
			# 保留在场朋友的实际移动位置，其他经济/住宅同步不会把人重置到起点。
			var at: Vector3=meetups.entry()
			if friends[i].global_position.distance_to(at)>35:
				friends[i].global_position=at
			friends[i].visible=true
			continue
		var pt: Vector2 = point(MEET[i]) - atlas._city
		friends[i].position = Vector3(pt.x+3,.12,pt.y+2)
		friends[i].visible=true
		for ch in friends[i].get_children():
			if ch is StaticBody3D:ch.collision_layer=2
		friends[i].pose(0,0,0,false,false)
	walking = false

func update_market() -> void:
	market.visible = world.day_night.hour >= 18 or world.day_night.hour < 4

func _process(dt: float) -> void:
	update_market()
	if festival_day!=world.day_night.date:
		festival_day=world.day_night.date
		festival.visible=FestivalCalendar.event(festival_day)=="春节"
	if meetups.dinner:meetups.update(dt)

func _box(parent: Node3D, at: Vector3, extent: Vector3, tint: String, glow := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	# 家里的家具不积雪；街上的摊子和帐篷会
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
		"纸鸢摆件":
			_box(unit,Vector3.UP*.04,Vector3(.51,.08,.32),"67452e")
			_box(unit,Vector3.UP*.48,Vector3(.034,.88,.034),"cca159")
			preload("res://脚本/河畔纸鸢.gd").paper(unit,Vector3(0,.91,.035),.45,color)
		"盆栽":
			_box(unit,Vector3.UP*.17,Vector3(.32,.34,.32),color)
			for i in 7:
				_box(unit,Vector3.UP*.58,Vector3(.12,.6,.07),"519460").rotation = Vector3(.45,i*TAU/7,0)
		_:
			var w := .96 if item[0] == "茶几" else .44
			_box(unit,Vector3.UP*.42,Vector3(w,.09,.44),color)
			for x in [-1,1]:
				for z in [-1,1]: _box(unit,Vector3(x*(w*.5-.055),.2,z*.16),Vector3(.05,.4,.05),"754733")
