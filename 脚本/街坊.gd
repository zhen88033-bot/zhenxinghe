extends Node3D
## 地点统一转到村庄坐标。按游戏时钟排班，步态和信号用物理秒，暂停天色时仍能过街。
const Resident := preload("res://脚本/居民.gd")
const Models := preload("res://脚本/街景造型.gd")
const PAL := ["b8424c","38798b","c79457","615586","467258","963f67","5375a4","e68b6e"]
var world: Travel
var residents: Array[Resident] = []
var sites := {}
var stalls: Array[Node3D] = []
var road := Node3D.new()
var lights: Array[MeshInstance3D] = []
var half := 0.0
var seconds := 0.0
var stop_cars := false
var active := false

func _person(title: String, job: String, room: int, coat := "", height := 1.0) -> Resident:
	var person := Resident.new()
	person.setup(world,title,job,room,Color(coat if coat else PAL[residents.size()%PAL.size()]),height)
	add_child(person)
	residents.append(person)
	return person

func setup(travel: Travel, flow) -> void:
	world = travel
	name = "街坊"
	flow.add_child(self)
	var city := world.city
	var base := city.transform
	sites["新华广场"] = base*city.get_node("地标/新华广场").transform*Transform3D(Basis.IDENTITY,Vector3.UP*0.16)
	var schools := ["呼和浩特市第十九中学","内蒙古师范大学附属中学","内蒙古大学南校区"]
	for index in schools.size():
		var school: String = schools[index]
		var node: Node3D = city.get_node(school)
		var gate: Node3D = node.get_node("北门" if school.ends_with("南校区") else "校门口")
		var at := base*node.transform*gate.transform
		at.origin.y -= 0.17
		_school(["十九中","附中","内大北门"][index],at,index)
	var home: Transform3D = base*world.house.transform*world.house.get_node("家楼下").transform
	home.origin.y -= 0.04
	sites["城市的家"] = home
	sites["附属医院"] = base*city.get_node("地铁_附属医院").transform
	var doctor := _person("白宁","医生",601,"f7f9fc")
	doctor.plan(8,18,"附属医院","出诊",Vector2(-5,4),Vector2(5,4))
	var courier := _person("赵原","快递员",602,"326dbc")
	courier.plan(8,18,"城市的家","派件",Vector2(1,5),Vector2(1,-5))
	_plaza()
	_crosswalk(flow)
	# 同一户的人从同一栋楼出发。只模拟楼外可见的路程。
	for i in residents.size():
		var r := residents[i]
		var first := 24.0
		var last := 0.0
		for event in r.schedule:
			first = minf(first,event.begin)
			last = maxf(last,event.end)
		var x := (i%9-4)*0.87
		r.plan(first-0.45,first,"城市的家","出门",Vector2(x,-5),Vector2(x,6),1.1,i%3,true)
		r.plan(last,last+0.45,"城市的家","回家",Vector2(x,6),Vector2(x,-5),1.1,i%3,true)

func _school(title: String, at: Transform3D, index: int) -> void:
	sites[title] = at
	var guard := _person(["周师傅","刘师傅","吴师傅"][index],"保安",701+index,"283750")
	guard.plan(6,22,title,"看门",Vector2(4,-9))
	for i in 6:
		var student := _person(["许","孟","苏"][index]+["晴","朗","小宇","辰","小雨","宁"][i],"学生",101+index*100+i,"3163a3" if i%2==0 else "e4ebfb",0.91+i*0.012)
		var x := (i%3-1)*0.94
		var outside := Vector2(x,1.5)
		var inside := Vector2(x,-29)
		var delay := 10.0*floori(i/3.0)
		student.plan(6.75,8.5,title,"上学",outside,inside,1.42,delay,true)
		student.plan(16,18.5,title,"放学",inside,outside,1.27,delay,true)

func _plaza() -> void:
	var plaza := "新华广场"
	for i in 3:
		var x := 5.0+i*5
		var stall := Models.stall(["草原烧麦","炭火烤串","青城奶茶"][i],Color(["a03129","2d6872","905428"][i]))
		add_child(stall)
		stall.transform = sites[plaza]*Transform3D(Basis.IDENTITY,Vector3(x,0,21))
		stall.hide()
		stalls.append(stall)
		var vendor := _person(["燕姐","马叔","小夏"][i],"店员",801+i,"a4372c")
		vendor.plan(8 if i==0 else 18,22.5,plaza,"出摊",Vector2(x,20.71))
		var buyer := _person(["方平","沈月","何音"][i],"顾客",901+i)
		buyer.plan(18.25,22.5,plaza,"买夜宵",Vector2(x,22.6))
		buyer.plan(8.5,11.5,plaza,"购物",Vector2(4+i,22.6))
	for i in 6:
		var worker := _person(["郑秋","安然","李乐","曹晨","乔溪","阿木"][i],"上班族",1001+i)
		var start := Vector2(-5+(i%3),48)
		var metro := Vector2(start.x,31)
		var delay := floori(i/3.0)*5.2
		worker.plan(7,9.5,plaza,"上班",start,metro,1.6,delay,true)
		worker.plan(11.5,14,plaza,"吃午饭",Vector2(3.8+(i%3)*1.1,22.65+floori(i/3.0)*1.25))
		worker.plan(17,18.75,plaza,"下班",metro,start,1.3,delay,true)
		var dancer := _person(["韩姨","兰姨","孙姨","乌兰","张叔","杨姨"][i],"街坊",1101+i)
		dancer.plan(18.5,22,plaza,"广场舞",Vector2(-15+(i%3)*2.4,15+floori(i/3.0)*2.7))
	for i in 5:
		var pair := i<2
		var guest := _person(["唐禾","林川","王岩","豆豆","宋蕊"][i],"情侣" if pair else "一家三口",1201 if pair else 1202,"",0.66 if i==3 else 1.0)
		var z := 26.0+i*0.91
		guest.plan(18,22.5,plaza,"逛街",Vector2(1,z),Vector2(22,z),1.05,0 if pair else 12)
	var rider := _person("陈驰","外卖骑手",401,"ffc325")
	# 从广场停车和商业街银行的南侧绕过去。
	rider.plan(10,14,plaza,"送餐",Vector2(9,40.5),Vector2(41,40.5),4.7)
	rider.plan(17,22,plaza,"送餐",Vector2(9,40.5),Vector2(41,40.5),4.7)
	var dance_light := OmniLight3D.new()
	dance_light.omni_range = 10
	dance_light.light_color = Color("ffe4bc")
	dance_light.light_energy = 1.5
	add_child(dance_light)
	dance_light.position = sites[plaza]*Vector3(-12.6,4,19)
	dance_light.hide()
	dance_light.name = "舞灯"
	var cleaner := _person("金姐","环卫工人",402,"ff7522")
	cleaner.plan(5,16,plaza,"清扫",Vector2(-19,36),Vector2(2,36),0.63)

func _crosswalk(flow) -> void:
	# 在广场附近选平直地面道路，中段设斑马线，避免跨路口、桥面和匝道。
	var plaza: Vector3 = sites["新华广场"].origin
	var best := INF
	var divided := false
	for i in flow.net.widths.size():
		var w: float = flow.net.widths[i]
		if w<7 or w>24 or not flow._allowed(i*2,true) or flow.levels[i].abs().length()>0.4: continue
		var a: Vector2 = flow._start(i*2)
		var b: Vector2 = flow._start(i*2+1)
		if a.distance_to(b)<26: continue
		var p := (a+b)*0.5
		var dist := p.distance_squared_to(Vector2(plaza.x,plaza.z))
		if dist >= best: continue
		best = dist
		divided = bool(flow.kinds[i]&8)
		half = w/2
		road.transform = Transform3D(Basis(Vector3.UP,atan2(b.x-a.x,b.y-a.y)),Vector3(p.x,0.095,p.y))
	# 分向道路在路网里是两条单行线，取两幅车道的外沿作为过街端点。
	if divided:
		var center := Vector2(road.position.x,road.position.z)
		var axis := Vector2(road.basis.z.x,road.basis.z.z)
		var across := Vector2(road.basis.x.x,road.basis.x.z)
		var nearest := INF
		var extension := 0.0
		for i in flow.net.widths.size():
			if not (flow.kinds[i]&8) or flow.levels[i].abs().length()>0.4: continue
			var a: Vector2 = flow._start(i*2)
			if a.distance_squared_to(center)>80*80: continue
			var b: Vector2 = flow._start(i*2+1)
			if a.direction_to(b).dot(axis)>-0.98: continue
			var offset := Geometry2D.get_closest_point_to_segment(center,a,b)-center
			if absf(offset.dot(axis))>1 or offset.length()>=nearest or offset.length()>half+flow.net.widths[i]*0.5+5: continue
			nearest = offset.length()
			extension = signf(offset.dot(across))*(nearest+flow.net.widths[i]*0.5-half)
		road.position += road.basis.x*extension*0.5
		half += absf(extension)*0.5
	add_child(road)
	road.hide()
	if half == 0: return
	sites["广场公交站"] = road.transform
	var s := Shaper.new()
	for i in range(-int(half)+1,int(half)):
		s.box(i-0.27,0,-1.55,i+0.27,0.01,1.55,Shaper.PLAIN,Color.WHITE)
	for side in [-1,1]:
		var x: float = (half+0.5)*side
		s.box(x-0.055,0,1.94,x+0.055,2.7,2.06,Shaper.METAL,Models.DARK)
		s.box(x-0.18,1.94,1.81,x+0.18,2.76,2.19,Shaper.PLAIN,Models.DARK)
		for i in 2:
			var lamp := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.14
			ball.height = 0.28
			lamp.mesh = ball
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("ff3022" if i==0 else "23ff86")
			lamp.material_override = mat
			lamp.position = Vector3(x-0.19*side,2.55-i*0.39,2)
			road.add_child(lamp)
			lights.append(lamp)
	s.box(half+0.94,0,8,half+1.05,2.82,8.1,Shaper.METAL,Models.DARK)
	s.box(half-0.1,2,7.95,half+2.1,2.78,8.15,Shaper.PLAIN,Color("22695d"))
	Models.signboard(road,"新华广场\n公交站",Vector3(half+1,2.4,8.17),0.28)
	road.add_child(s.build("斑马线"))
	var police := _person("郝警官","交警",501,"c1df31")
	police.plan(7,19,"广场公交站","执勤",Vector2(-half-1,4))
	for i in 3:
		var passenger := _person(["鲁文","钱丽","高原"][i],"乘客",502+i)
		passenger.plan(6,21,"广场公交站","等公交",Vector2(half+0.8,5+i))
	for i in 2:
		var walker := _person(["徐青","谢明"][i],"街坊",505+i)
		walker.plan(6,22,"广场公交站","过马路",Vector2(-half-0.6,i-0.5),Vector2(half+0.6,i-0.5))

func tick(dt: float, player: Vector3, awake: bool) -> void:
	if not active and (not awake or not world.in_city): return
	var nearby := {}
	if awake and world.in_city:
		seconds += dt
		for title in sites:
			if player.distance_squared_to(sites[title].origin)<180*180: nearby[title] = sites[title]
	if not active and nearby.is_empty(): return
	active = not nearby.is_empty()
	var hour := world.day_night.hour
	for i in stalls.size():
		stalls[i].visible = nearby.has("新华广场") and hour >= (8 if i==0 else 18) and hour<22.5
	$舞灯.visible = nearby.has("新华广场") and hour>=18.5 and hour<22
	road.visible = nearby.has("广场公交站")
	# 先给车流两秒清空，绿灯期间走完一程，下一轮反向走回。
	var duration := (2*half+1.2)/1.48
	var cycle := 13+duration
	var phase := fposmod(seconds,cycle)
	var green := phase>=11 and phase<11+duration
	stop_cars = road.visible and phase>=9
	for i in lights.size(): lights[i].visible = green == (i%2==1)
	var progress := clampf((phase-11)/duration,0,1)
	var returning := int(seconds/cycle)%2 == 1
	for person in residents:
		if nearby.is_empty(): person.retire()
		else: person.update(hour,seconds,nearby,progress,returning)

func stop_distance(car: Node3D) -> float:
	if not stop_cars: return INF
	var local := road.transform.affine_inverse()*car.position
	var forward := road.basis.inverse()*(-car.basis.z)
	if absf(local.x)>half or absf(local.y)>1.8 or absf(forward.z)<0.8 or local.z*forward.z>=0: return INF
	return absf(local.z)-2.5 if absf(local.z)>3.8 else INF
