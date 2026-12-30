extends Node3D
## 地点统一转到村庄坐标。按游戏时钟排班，步态和信号用物理秒，暂停天色时仍能过街。
const Story := preload("res://脚本/人生档案.gd")
const Resident := preload("res://脚本/街坊日程.gd")
const Actor := preload("res://脚本/居民.gd")
@export var enter_radius := 110.0
@export var exit_margin := 18.0
@export var actor_limit := 40
@export var spawn_budget := 3
var residents: Array[Actor] = []
var _day := -1000002
var _until := -1.0
var _previous := -1.0
var _festival := false
var _poll := 0.0
var _center := Vector3.INF
var _outdoors := {}
var _extent := {}
var _walking_seconds := 0.0
var batches := 0
const Npc := preload("res://脚本/NPC人生接入.gd")
const Models := preload("res://脚本/街景造型.gd")
const PAL := ["b8424c","38798b","c79457","615586","467258","963f67","5375a4","e68b6e"]
var world: Travel
var roster: Array[Resident] = []
var sites := {}
var stalls: Array[Node3D] = []
var road := Node3D.new()
var lights: Array[MeshInstance3D] = []
var half := 0.0
var seconds := 0.0
var stop_cars := false
var active := false
var _npc_stamp := ""
var festival:Node3D

func register_npcs(date:int)->void:
	var life=world.player.life
	var stamp:=Npc.player_id(life)+":"+str(life.npc_generation)
	if stamp==_npc_stamp:return
	while not residents.is_empty(): _retire(residents.back())
	_npc_stamp=stamp
	_until = -1.0
	var groups:Dictionary={}
	var plaza_family:Dictionary={}
	for r in roster:
		r.last_chat = -10000
		var p:=r.register_npc(date)
		if p.is_empty():continue
		if not r.npc_group.is_empty():groups.get_or_add(r.npc_group,[]).append(r)
		if r.npc_room in [1201,1202]:plaza_family.get_or_add(r.npc_room,[]).append(r)
	for rlist in groups.values():
		for i in rlist.size():
			for j in range(i+1,rlist.size()):
				var a=rlist[i];var b=rlist[j]
				var role:="学生" if a.job=="教师" else "教师" if b.job=="教师" else "同学"
				Npc.link(life,a.npc_profile.id,b.npc_profile.id,role,date)
	for room in plaza_family:
		var group:Array=plaza_family[room]
		if room==1201 and group.size()==2:Npc.link(life,group[0].npc_profile.id,group[1].npc_profile.id,"伴侣",date)
		elif room==1202 and group.size()==3:
			Npc.link(life,group[0].npc_profile.id,group[2].npc_profile.id,"伴侣",date)
			Npc.link(life,group[1].npc_profile.id,group[0].npc_profile.id,"父母",date)
			Npc.link(life,group[1].npc_profile.id,group[2].npc_profile.id,"父母",date)

func _person(title: String, job: String, room: int, coat := "", height := 1.0) -> Resident:
	var person := Resident.new()
	person.setup(world,title,job,room,Color(coat if coat else PAL[roster.size()%PAL.size()]),height)
	roster.append(person)
	return person

func setup(travel: Travel, flow) -> void:
	world = travel
	name = "街坊"
	flow.add_child(self)
	var city := world.city
	var base := city.transform
	sites["星华广场"] = base*city.get_node("地标/星华广场").transform*Transform3D(Basis.IDENTITY,Vector3.UP*0.16)
	var schools := ["星河中学","星河高级中学","星河大学南校区","星河小学"]
	for index in schools.size():
		var school: String = schools[index]
		var node: Node3D = city.get_node(school)
		var gate: Node3D = node.get_node("北门" if school.ends_with("南校区") else "校门口")
		var at := base*node.transform*gate.transform
		at.origin.y -= 0.17
		_school(["星河中学","星河高级中学","星河大学北门","星河小学"][index],at,index,(base*node.transform).affine_inverse()*at)
	var home: Transform3D = base*world.house.transform*world.house.get_node("家楼下").transform
	home.origin.y -= 0.04
	sites["城市的家"] = home
	sites["附属医院"] = base*city.get_node("地铁_附属医院").transform
	var doctor := _person("白宁","医生",601,"f7f9fc")
	doctor.plan(8,18,"附属医院","出诊",Vector2(-5,4),Vector2(5,4))
	var courier := _person("赵原","快递员",602,"326dbc")
	courier.plan(8,18,"城市的家","派件",Vector2(1,5),Vector2(1,-5))
	_plaza()
	festival=preload("res://脚本/社区节日活动.gd").new()
	add_child(festival)
	var hosts:=roster.filter(func(r):return String(r.name)=="韩姨")
	if not hosts.is_empty():festival.setup(world,sites["星华广场"],hosts[0])
	_crosswalk(flow)
	# 同一户的人从同一栋楼出发。只模拟楼外可见的路程。
	for i in roster.size():
		var r := roster[i]
		for off in [false,true]:
			var first := 24.0
			var last := 0.0
			for event in r.schedule:
				if bool(event.get("holiday",false)) != off: continue
				first = minf(first,event.begin)
				last = maxf(last,event.end)
			if first >= last: continue
			var x := (i%9-4)*0.87
			r.plan(first-0.45,first,"城市的家","出门",Vector2(x,-5),Vector2(x,6),1.1,0,true)
			r.schedule.back().holiday = off
			r.plan(last,last+0.45,"城市的家","回家",Vector2(x,6),Vector2(x,-5),1.1,0,true)
			r.schedule.back().holiday = off

func _leisure(person: Resident, i: int) -> void:
	var z := -18.0+i*.91
	person.plan(9.0+(i%4)*.25,11.5,"星华广场","跑步",Vector2(-32,z),Vector2(28,z),2.25,i)
	person.schedule.back().holiday = true
	person.plan(11.5,11.85,"星华广场","自由活动",Vector2(28,z))
	person.schedule.back().holiday = true
	person.plan(15.5,17.8+i%3*.26,"星华广场","散步",Vector2(31,z),Vector2(5,z),1.13,i*2)
	person.schedule.back().holiday = true

func _school(title: String, at: Transform3D, index: int, gate: Transform3D) -> void:
	sites[title] = at
	var guard := _person(["周师傅","刘师傅","吴师傅","陈师傅"][index],"保安",701+index,"283750")
	guard.plan(6,22,title,"看门",Vector2(4,-9))
	# 教室局部 -X 是黑板。星河中学北排初一七班、星河高级中学二层、星河小学一层二班。
	var room: Vector3 = [Vector3(7,1.51,-74.3),Vector3(209.5,3.695,80.3),Vector3.ZERO,Vector3(-23,.095,-15.3)][index]
	var sign_x := -1.0 if index==1 else 1.0
	var mid: float = [-5,-6.23,0,-5.35][index]
	var end: float = [16.85,17.4,16.65,15.82][index]
	if index != 2:
		var teacher := _person(["赵老师","杨老师","","常老师"][index],"教师",751+index,"47625e")
		teacher.calendar = "上学日"
		teacher.npc_group = title
		if index==1:teacher.set_meta("高中人生班",true)
		var desk := gate.affine_inverse()*(room+Vector3((-3.45 if index==0 else -4.73)*sign_x,.16 if index==1 else 0.0,mid*sign_x))
		var towards := Vector2.RIGHT.rotated(gate.basis.get_euler().y)*sign_x
		var prep := 7.7
		for bell in Story.PERIODS:
			teacher.route(prep,bell,title,"备课" if bell!=14 else "午休",[desk],towards)
			prep = bell+Story.PERIOD_HOURS
			teacher.route(bell,prep,title,"讲课",[desk],towards)
	for i in 6:
		var student := _person(["许","孟","苏","林"][index]+["晴","朗","小宇","辰","小雨","宁"][i],["初中生","高中生","大学生","小学生"][index],101+index*100+i,["3163a3","243a68","459687","53a5c6"][index] if i%2==0 else "e4ebfb",[.88,.94,.96,.70][index]+i*.012)
		student.calendar = "上学日"
		student.npc_group = title
		if index==1:student.set_meta("高中人生班",true)
		student.hobby = ["我喜欢画校园里的树。","我想参加校队。","最近在练口琴。","周末我爱去广场跑步。","我在攒零花钱买漫画。","我最爱上数学课。"][i]
		_leisure(student,index*6+i)
		var x := (i%3-1)*.76
		var start := 7.08+i*.065
		var leave := end+i*.032
		if index==2:
			student.plan(start,8,title,"上学",Vector2(x,1.5),Vector2(x,-29),1,0,true)
			student.plan(leave,18,title,"放学",Vector2(x,-29),Vector2(x,1.5),1,0,true)
			continue
		var path: PackedVector3Array
		match index:
			0: path = [Vector3(x,.095,15),Vector3(x,.095,-30),Vector3(3.55+x*.3,.095,-35.5),Vector3(3.55+x*.3,.095,-45),Vector3(x,.095,-51),Vector3(1.46,.095,-54.44),Vector3(1.46,1.51,-57),Vector3(1.46,1.51,-72.6)]
			1: path = [Vector3(218+x,.095,-14),Vector3(218+x,.095,64),Vector3(218+x,3.695,72),Vector3(218+x,3.695,78.6)]
			3: path = [Vector3(-57,.06,3+x),Vector3(-57,.06,-6+x),Vector3(-31.5,.06,-6+x),Vector3(-31.5,.095,-13.6)]
		var high := index==1
		var row := i%3
		var seat_x := (-2.25+row*1.12 if high else (-.94 if index==0 else -1.94)+row*1.3)
		var seat_z := mid+(1.175 if high else 0.0)+(1 if i<3 else -1)*(.325 if high else .34)
		var aisle := seat_z+(1 if i<3 else -1)*.91
		var door := -2.85 if index==0 else -4.35 if high else -3.85
		var passage := -1.92 if index==0 else -3.4 if high else -2.92
		for point in [Vector2(door,1.7),Vector2(door,-.85),Vector2(passage,-.85),Vector2(passage,aisle),Vector2(seat_x,aisle),Vector2(seat_x,seat_z)]:
			path.append(room+Vector3(point.x,0,point.y)*sign_x)
		path = gate.affine_inverse()*path
		var seat := path[-1]
		var facing := Vector2.LEFT.rotated(gate.basis.get_euler().y)*sign_x
		var arrive := 7.79+i*.038
		student.route(start,arrive,title,"上学",path)
		var cursor := arrive
		for bell in Story.PERIODS:
			if cursor < bell:
				if bell==14.0:
					student.route(cursor,12.25,title,"吃午饭",[seat],facing,true)
					student.route(12.25,14,title,"午休",[seat],facing,true)
				else:
					student.route(cursor,bell,title,"自习" if bell==8.0 else "课间",[seat],facing,bell==8.0)
			cursor = bell+Story.PERIOD_HOURS
			student.route(bell,cursor,title,"上课",[seat],facing,true)
			student.schedule.back().class_id = index
		student.route(cursor,leave,title,"自习",[seat],facing,true)
		path = path.duplicate()
		path.reverse()
		student.route(leave,leave+.75,title,"放学",path)
		if i%2==0:
			student.plan(leave+1,leave+1.77,"星华广场","跑步" if i==2 else "散步",Vector2(-29,-21+index*2+i*.8),Vector2(22,-21+index*2+i*.8),2.3 if i==2 else 1.16,i)

func _plaza() -> void:
	var plaza := "星华广场"
	for i in 3:
		var x := 5.0+i*5
		var stall := Models.stall(["草原烧麦","炭火烤串","月城奶茶"][i],Color(["a03129","2d6872","905428"][i]))
		add_child(stall)
		stall.transform = sites[plaza]*Transform3D(Basis.IDENTITY,Vector3(x,0,21))
		stall.hide()
		stall.get_node("路边碰撞").collision_layer = 0
		stalls.append(stall)
		var vendor := _person(["燕姐","马叔","小夏"][i],"店员",801+i,"a4372c")
		vendor.plan(8 if i==0 else 18,22.5,plaza,"出摊",Vector2(x,20.71))
		var buyer := _person(["方平","沈月","何音"][i],"顾客",901+i)
		buyer.plan(18.25,22.5,plaza,"买夜宵",Vector2(x,22.6))
		buyer.plan(8.5,11.5,plaza,"购物",Vector2(4+i,22.6))
	var service := Shaper.new()
	for i in 6:
		var worker := _person(["郑秋","安然","李乐","曹晨","乔溪","阿木"][i],"上班族",1001+i)
		worker.calendar = "工作日"
		worker.hobby = ["我负责广场失物登记。","下班去跑两圈！","我帮游客查公交。","最近在学摄影。","我负责整理活动报名表。","我爱吃广场上的烧麦。"][i]
		_leisure(worker,24+i)
		var x := -32.0+i*1.65
		var start := Vector3(-7+i*.88,0,47)
		var desk := Vector3(x,0,25)
		var lunch := Vector3(3.8+(i%3)*1.1,0,22.65+floori(i/3.0)*1.25)
		var shift := i*.075
		worker.route(7.45+shift,8.48+shift,plaza,"上班",[start,Vector3(x,0,32),desk])
		worker.route(8.48+shift,11.2+shift,plaza,"办公",[desk],Vector2.UP)
		worker.route(11.2+shift,11.6+shift,plaza,"去吃饭",[desk,Vector3(x,0,28),Vector3(lunch.x,0,28),lunch])
		var rest := Vector3(lunch.x,0,29.5+floori(i/3.0)*1.25)
		worker.route(11.6+shift,12.5+shift,plaza,"吃午饭",[lunch],Vector2.UP)
		worker.route(12.5+shift,12.65+shift,plaza,"饭后散步",[lunch,rest])
		worker.route(12.65+shift,12.95+shift,plaza,"自由活动",[rest],Vector2.RIGHT)
		worker.route(12.95+shift,13.1+shift,plaza,"饭后散步",[rest,lunch])
		worker.route(13.1+shift,13.65+shift,plaza,"返岗",[lunch,Vector3(lunch.x,0,28),Vector3(x,0,28),desk])
		worker.route(13.65+shift,17+shift,plaza,"办公",[desk],Vector2.UP)
		worker.route(17+shift,17.9+shift,plaza,"下班",[desk,Vector3(x,0,32),start])
		if i%2==1: worker.plan(17.9+shift,19.25+shift,plaza,"跑步",Vector2(start.x,47),Vector2(-40,47),2.3)
		service.solid_box(x-.8,0,24.05,x+.8,.89,24.6,Shaper.WOOD,Color("486567"))
		service.box(x-.82,.89,24,x+.82,.94,24.65,Shaper.WOOD,Color("e6be8b"))
		service.box(x-.25,.94,24.4,x+.25,.97,24.63,Shaper.PLAIN,Models.DARK)
		service.box(x-.26,.95,24.38,x+.26,1.31,24.42,Shaper.PLAIN,Models.DARK)
		service.box(x-.23,.98,24.42,x+.23,1.28,24.43,Shaper.PLAIN,Color("83baca"))
		var dancer := _person(["韩姨","兰姨","孙姨","乌兰","张叔","杨姨"][i],"退休居民",1101+i,"",.87+i*.014)
		dancer.hobby = ["今晚上我领舞。","我每天早起压压腿。","我最喜欢和兰姨走一圈。","跳舞的歌是我选的。","晨练完再去买菜。","晚饭后还来这儿碰头。"][i]
		var spot := Vector2(-15+(i%3)*2.4,15+floori(i/3.0)*2.7)
		dancer.plan(5.9+shift,7.4+shift,plaza,"散步",Vector2(-38,spot.y+i),Vector2(-4,spot.y+i),.84,i)
		dancer.plan(7.4+shift,8.1+shift,plaza,"晨练",spot)
		dancer.plan(8.1+shift,8.55+shift,plaza,"自由活动",spot)
		var door_x := (roster.find(dancer)%9-4)*.87
		dancer.plan(8.55+shift,9+shift,"城市的家","回家",Vector2(door_x,6),Vector2(door_x,-5),1.1,0,true)
		dancer.plan(15.55+shift,16+shift,"城市的家","出门",Vector2(door_x,-5),Vector2(door_x,6),1.1,0,true)
		dancer.plan(16+shift,18.5+shift,plaza,"遛弯",Vector2(-36,spot.y+i),Vector2(-4,spot.y+i),.91,i)
		dancer.plan(18.5+shift,21.2+shift,plaza,"广场舞",spot)
	for x in [-32.8,-22.95]:
		service.box(x-.05,0,24.2,x+.05,3,24.3,Shaper.METAL,Models.DARK)
	service.box(-33,2.85,23.6,-22.8,3.04,25.8,Shaper.PLAIN,Color("286669"))
	var booth := service.build("广场便民服务台")
	add_child(booth)
	booth.transform = sites[plaza]
	Models.signboard(booth,"星华广场    ·    便民服务",Vector3(-27.9,2.51,25.77),.32)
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
	var plaza: Vector3 = sites["星华广场"].origin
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
		# 离红绿灯路口远一点，不和那边的斑马线挤在一起。
		if not flow.cross.clear_of(p,70): continue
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
	road.add_child(s.build("斑马线"))
	for side in [-1,1]: preload("res://脚本/街边造型.gd").block(road,"站杆",Transform3D(Basis.IDENTITY,Vector3((half+0.5)*side,0,2)))
	var police := _person("郝警官","交警",501,"c1df31")
	police.plan(7,19,"广场公交站","执勤",Vector2(-half-1,4))
	# 三位乘客在旁边真实的公交站台上等车
	var waiting := Vector2(half+0.8,6)
	for q in flow.buses.stops.around(Vector2(road.position.x,road.position.z),60):
		var spot: Vector3 = road.transform.affine_inverse()*flow.buses.stops.waiting_at(q[1])
		waiting = Vector2(spot.x+0.5*signf(spot.x),spot.z)
		break
	for i in 3:
		var passenger := _person(["鲁文","钱丽","高原"][i],"乘客",502+i)
		passenger.plan(6,21,"广场公交站","等公交",waiting+Vector2(0,1-i))
	for i in 2:
		var walker := _person(["徐青","谢明"][i],"街坊",505+i)
		walker.plan(6,22,"广场公交站","过马路",Vector2(-half-0.6,i-0.5),Vector2(half+0.6,i-0.5))

func tick(dt: float, player: Vector3, awake: bool) -> void:
	var date := world.day_night.date
	var hour := world.day_night.hour
	register_npcs(date)
	var nearby := {}
	if awake and world.in_city:
		seconds += dt
		for title in sites:
			if player.distance_squared_to(sites[title].origin)<180*180: nearby[title] = sites[title]
	if is_instance_valid(festival) and festival.world:festival.tick(nearby.has("星华广场"))
	_dispatch(dt,player,awake and world.in_city,date,hour)
	if not active and nearby.is_empty(): return
	active = not nearby.is_empty()
	for i in stalls.size():
		stalls[i].visible = nearby.has("星华广场") and hour >= (8 if i==0 else 18) and hour<22.5
		var layer := DriveVehicle.CROWD_MASK if stalls[i].visible else 0  # 收了摊就不挡路
		var body: StaticBody3D = stalls[i].get_node("路边碰撞")
		if body.collision_layer!=layer: body.collision_layer = layer
	$舞灯.visible = nearby.has("星华广场") and hour>=18.5 and hour<22
	road.visible = nearby.has("广场公交站")
	# 先给车流两秒清空，绿灯期间走完一程，下一轮反向走回。
	var duration := (2*half+1.2)/1.48
	var cycle := 13+duration
	var phase := fposmod(seconds,cycle)
	var green := phase>=11 and phase<11+duration
	stop_cars = road.visible and phase>=9
	for i in lights.size(): lights[i].visible = green == (i%2==1)

func _retire(actor: Actor) -> void:
	actor.retire()
	actor.routine.actor = null
	actor.routine.source = "日程推演"
	residents.erase(actor)
	remove_child(actor)
	actor.queue_free()

func _dispatch(dt: float, player: Vector3, enabled: bool, date: int, hour: float) -> void:
	var opened: bool = is_instance_valid(festival) and festival.opened
	var reload := _until < 0
	var changed := date != _day or hour < _previous or hour >= _until or opened != _festival
	var jumped := absf(hour-_previous) > .08 or date != _day
	# 来回散步以当天时钟为基准。暂停天色时继续迈步；跨日、读档及调时直接重定位。
	if jumped or reload:
		_walking_seconds = hour*world.day_night.day_minutes*2.5
	else:
		_walking_seconds += dt
	_previous = hour
	if changed:
		batches += 1
		_day = date
		_festival = opened
		_until = floorf(hour)+1.0
		var story: Dictionary = world.player.life.data.get("story",{})
		var high := not story.is_empty() and Story.stage(story,date) in ["高中","高三复读"]
		var school := Story.school_day(date)
		var weekend := posmod(date+3,7)>=5
		_outdoors.clear()
		_extent.clear()
		for r in roster:
			var off := (r.calendar=="上学日" and not school) or (r.calendar=="工作日" and weekend)
			var hosting: bool = opened and festival.host_active(r)
			_until = minf(_until,r.select_task(date,hour,off,hosting,high and r.has_meta("高中人生班")))
			if r.event.is_empty(): continue
			var site: String = r.event.site
			_outdoors.get_or_add(site,[]).append(r)
			_extent[site] = maxf(_extent.get(site,0.0),r.event.extent)
	if not enabled:
		while not residents.is_empty(): _retire(residents.back())
		_poll = 0
		return
	var duration := (2*half+1.2)/1.48
	var cycle := 13+duration
	var progress := clampf((fposmod(seconds,cycle)-11)/duration,0,1)
	var returning := int(seconds/cycle)%2 == 1
	_poll -= dt
	# 只在进入街区、换任务或短间隔筛选候选。平时只对近景演员求姿态。
	if changed or jumped or _poll<=0 or player.distance_squared_to(_center)>16:
		_poll = .22
		_center = player
		var candidates: Array[Resident] = []
		for title in _outdoors:
			var site: Transform3D = sites[title]
			if player.distance_to(site.origin)>enter_radius+exit_margin+float(_extent[title]): continue
			for r: Resident in _outdoors[title]:
				var radius := enter_radius + (exit_margin if r.actor else 0.0)
				r.sample(hour,_walking_seconds,site,progress,returning)
				r.priority = player.distance_to(r.at)
				if r.priority > radius: continue
				if r.actor: r.priority -= 2.0
				if r.action=="节日主持": r.priority -= enter_radius
				candidates.append(r)
		candidates.sort_custom(func(a,b):return a.priority<b.priority)
		candidates.resize(mini(maxi(0,actor_limit),candidates.size()))
		for actor in residents.duplicate():
			if actor.routine not in candidates: _retire(actor)
		var created := 0
		for r in candidates:
			if r.actor: continue
			if created >= spawn_budget:
				_poll = 0
				break
			var actor := Actor.new()
			actor.setup(r)
			add_child(actor)
			r.actor = actor
			r.source = "现场实体"
			residents.append(actor)
			created += 1
	for actor in residents:
		var r := actor.routine
		r.sample(hour,_walking_seconds,sites[r.event.site],progress,returning)
		actor.update(seconds)

func stop_distance(car: Node3D) -> float:
	var walker: float = world.city.tenants.ahead(car)   # 上下班过马路的人，见 楼里.gd
	if not stop_cars: return walker
	var local := road.transform.affine_inverse()*car.position
	var forward := road.basis.inverse()*(-car.basis.z)
	if absf(local.x)>half or absf(local.y)>1.8 or absf(forward.z)<0.8 or local.z*forward.z>=0: return walker
	return minf(walker,absf(local.z)-2.5) if absf(local.z)>3.8 else walker
