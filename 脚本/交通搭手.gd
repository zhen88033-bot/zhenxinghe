extends Node3D
## 枢纽临时帮工。物件和乘客在原站前广场，离开现场把没交的行李退回。
const Carry := preload("res://脚本/搬货.gd")
const Vehicle := preload("res://脚本/街车驾驶.gd")
const Hub := preload("res://脚本/出行.gd")
var f
var site := ""
var state := 0
var cooldown := 0.0
var bag: Node3D
var guest: Node3D
var ticket: Node3D
var plane: Node3D
var signals := []
var truck
var sedan: Node3D
var wheel: MeshInstance3D
var link_bar: Node3D
var broken: Node3D
var meters := 0.0
var idle := 0.0

static func install(city,ui) -> void:
	for title in Hub.HUBS:
		var a = new()
		a.f = ui.freight
		a.site = title
		a.name = title+"搭手"
		a.position = Hub.HUBS[title]
		city.world.city.add_child(a)
		match title:
			"枕川站","枕川东站":
				var east: bool = title=="枕川东站"
				a.transform = Transform3D(Basis(Vector3.UP,.26 if east else -.055),Vector3(8237,.13,-3178) if east else Vector3(-168,.13,-1041)).translated_local(Vector3(7,0,46 if east else 30))
				a.station()
			"素塔机场":
				a.position += Vector3(-66,0,-8)
				a.airport(ui.transport.models.find_child("待引导客机",true,false))
			"星华停车楼":
				a.position = Hub.GARAGE
				a.garage()
		ui.atlas.places[a.name] = ui.atlas._city+Vector2(a.position.x,a.position.z)
		city.world.player.life.restored.connect(a.reset)

func box(at: Vector3, size: Vector3, color: String) -> Node3D:
	return f.hud.transport.models.box(self,at,size,color)

func sign_at(at: Vector3, words: String) -> void:
	box(at,Vector3(2.8,.48,.07),"155263")
	Carry.text(self,words,at+Vector3(0,0,.045),.19,Color.WHITE)
	Carry.text(self,words,at-Vector3(0,0,.045),.19,Color.WHITE,PI)

func handle(at: Vector3, words: String, n: int, action: Callable) -> void:
	Carry.handle(self,at,Vector3(.87,1.55,.85),func(): return words if state==n and cooldown<=0 else "",func():
		if state!=n or cooldown>0: return
		var why: String = f.may_work()
		if why: f.say(why)
		else: action.call())

func station() -> void:
	for x in [-1.3,1.3]: box(Vector3(x,1,0),Vector3(.08,2.2,.08),"82959d")
	sign_at(Vector3(0,2.3,0),"志愿岗 · 检票托运")
	box(Vector3(-1,.5,0),Vector3(.58,1,.6),"216274")
	box(Vector3(-1,1.02,0),Vector3(.36,.04,.4),"51d9bc")
	guest = preload("res://脚本/旅人.gd").new()
	guest.grown("会计",true,33,51,false)
	add_child(guest)
	guest.position = Vector3(.1,0,.5)
	guest.pose(PI,0,0,false,false)
	guest.reach(1,Vector3(.35,1.05,-.38))
	Carry.text(guest,site+" 出发",Vector3.UP*1.95,.12,Color.WHITE)
	ticket = box(Vector3(-.34,1.06,.9),Vector3(.23,.12,.01),"f7e8cb")
	Carry.text(ticket,site,Vector3(0,0,.008),.044,Color("235371"))
	handle(guest.position,"接过旅客车票",0,check_ticket)
	handle(Vector3(-1,0,0),"刷票核对始发站",1,scan_ticket)
	bag = Carry.carton("行李")
	add_child(bag)
	bag.position = Vector3(.94,0,.7)
	handle(bag.position,"提起行李",2,pick)
	box(Vector3(-5,.36,-3),Vector3(2,.72,.86),"24618b")
	sign_at(Vector3(-5,1.04,-3.3),"行李托运")
	handle(Vector3(-5,0,-3),"交给托运员",3,handoff)

func check_ticket() -> void:
	ticket.position = Vector3(-1,1.08,.12)
	ticket.rotation.x = -PI/2
	advance("在左边绿灯验票机上刷票")

func scan_ticket() -> void:
	ticket.hide()
	advance("验票通过，帮她把行李送到蓝色托运台")

func advance(words: String) -> void:
	state += 1
	f.say(words)

func pick() -> void:
	var why: String = f.carry.take({kind=site,title="行李",tag="行李",down_words="退还行李",down=reset})
	if why: return f.say(why)
	bag.hide()
	advance("托运台在左前方")

func handoff() -> void:
	if f.carry.held.get("kind")!=site: return
	f.carry.clear()
	bag.position = Vector3(-5,.74,-2.9)
	bag.show()
	guest.hide()
	pay(15)

func airport(model: Node3D) -> void:
	plane = model
	for i in 3:
		var at := Vector3(4,0,-20-i*6)
		box(at+Vector3.UP*.6,Vector3(.08,1.2,.08),"314053")
		sign_at(at+Vector3.UP*1.55,["① 引导入位","② 减速","③ 停机"][i])
		signals.append(box(at+Vector3(.48,.72,.24),Vector3(.09,1.18,.09),"ff762e"))
		box(Vector3(0,.08,at.z),Vector3(5,.04,.12),"ffe589")
		handle(at,"举棒"+["直行","减速","停止"][i],i,signal_plane.bind(i))

func signal_plane(i: int) -> void:
	if meters<6*i-.1: return f.say("等机头到线")
	signals[i].rotation.z = PI/2
	if i==2: pay(28)
	else: advance("沿黄线往前走，到下一根灯棒")

func garage() -> void:
	sign_at(Vector3(8,3.2,9),"道路救援 · 倒车入位")
	for x in [6.7,9.3]: box(Vector3(x,1.5,9),Vector3(.09,3,.09),"e49a32")
	sedan = Vehicle.dressed("轿车",Color("ce6039"))
	add_child(sedan)
	sedan.position = Vector3(8,0,3)
	sedan.rotation.y = PI
	handle(Vector3(6.38,0,9),"指挥轿车倒入检修位",0,advance.bind("去左后方黄线旁喊停，车尾进线就按 E"))
	box(Vector3(8,.02,-3.2),Vector3(3,.03,.18),"ffca48")
	box(Vector3(6,.6,-3.2),Vector3(.12,1.2,.12),"ff942c")
	handle(Vector3(6,0,-3.2),"喊停",1,stop_car)
	wheel = MeshInstance3D.new()
	var tire := TorusMesh.new()
	tire.inner_radius = .31
	tire.outer_radius = .68
	tire.material = f.hud.transport.models.finish("252a2a")
	wheel.mesh = tire
	add_child(wheel)
	wheel.position = Vector3(4,.16,-3)
	handle(wheel.position,"拿备胎",2,spare)
	handle(Vector3(6.95,0,-2.5),"装上备胎并紧固",3,fit_wheel)
	truck = Vehicle.of("货车",Color("de9423"),Color("de9423"),62)
	truck.name = "星华救援车"
	truck.transform = Transform3D(Basis(Vector3.UP,-PI/2),position+Vector3(8,0,9))
	f.world.city.add_child(truck)
	truck.set_terrain(f.world.get_node("../村子/地面/碰撞"),f.world.wild.get_node("碰撞"),f.world.wild.get_node("公路碰撞"))
	Carry.text(truck.get_node("车架"),"道路救援",Vector3(-1,1.9,1.08),.43,Color.WHITE)
	handle(Vector3(6.65,0,1.9),"挂牵引杆",4,hook)
	box(Vector3(-7,.02,20),Vector3(6,.04,.18),"ffcf56")
	sign_at(Vector3(-10,1.3,20),"救援交接区")
	handle(Vector3(-10,0,20),"摘钩交车",5,release_car)

func stop_car() -> void:
	if absf(sedan.position.z+1)>.65:
		sedan.position.z = 3
		state = 0
		f.say("没停准，再从入口指挥一次")
		return
	sedan.position.z = -1
	advance("拿黄线旁的备胎，换左后轮")

func spare() -> void:
	var why: String = f.carry.take({kind=site,title="备胎",down_words="放回备胎",down=return_wheel})
	if why: return f.say(why)
	f.carry._node.mesh = wheel.mesh
	wheel.hide()
	advance("到车左后轮装上备胎")

func return_wheel() -> void:
	if f.carry.held.get("kind")==site: f.carry.clear()
	if wheel.get_parent()!=self: wheel.reparent(self,false)
	wheel.position = Vector3(4,.16,-3)
	wheel.show()
	state = 2

func fit_wheel() -> void:
	if f.carry.held.get("kind")!=site: return
	f.carry.clear()
	wheel.reparent(sedan,false)
	wheel.position = Vector3(.93,.35,1.45)
	wheel.rotation.z = PI/2
	wheel.show()
	advance("再把黄车倒到车头，挂杆拖去楼外")

## 交警还没接管、且救援车已开到现场时，推到路边的抛锚车可以接着拖回停车楼。
func roadside(a) -> bool:
	if state or f.may_work() or truck.global_position.distance_to(a.global_position)>65: return false
	broken = Vehicle.dressed(a.style,a.coat,a.trim,a.plate)
	add_child(broken)
	broken.global_transform = a.global_transform
	state = 6
	Carry.handle(broken,Vector3(0,.12,-a.half-.22),Vector3(2,1,.65),
		func(): return "接上救援车牵引杆" if state==6 else "",hitch_road)
	f.say("司机：能拖我去星华停车楼吗？把黄车车尾倒到我车头，下来挂杆",7)
	return true

func hitch_road() -> void:
	if state!=6 or not is_instance_valid(broken): return
	var tail: Vector3 = truck.to_global(Vector3(-3,0,0))
	if absf(truck.speed)>.25 or truck.global_basis.x.dot(-broken.global_basis.z)<.88 or tail.distance_to(broken.to_global(Vector3(0,0,-2.7)))>1.5:
		f.say("顺着故障车朝向，把救援车尾倒到车头旁")
		return
	attach(broken)
	state = 5
	f.hud.atlas.navigate(f.hud.atlas._city+Vector2(position.x-7,position.z+20),"救援交接区")
	f.say("拖到星华停车楼外的黄线，停稳后到交接牌摘钩")

func hook() -> void:
	if absf(truck.speed)>.25 or truck.basis.x.z<.92 or (truck.transform*Vector3(-3,0,0)).distance_to(position+Vector3(8,0,1.8))>1.2: return f.say("黄车车尾靠近轿车车头")
	attach(sedan)
	advance("开黄车把轿车拖到楼外左侧黄线，停车下车摘钩")

func attach(vehicle: Node3D) -> void:
	link_bar = f.hud.transport.models.box(truck.get_node("车架"),Vector3(-3.35,.4,0),Vector3(1.6,.12,.18),"e69a2b")
	vehicle.reparent(truck.get_node("车架"),false)
	vehicle.transform = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-5.9,.06,0))

func release_car() -> void:
	if state!=5: return
	var towed := broken if is_instance_valid(broken) else sedan
	if absf(truck.speed)>.3 or to_local(towed.global_position).distance_to(Vector3(-7,0,20))>7: return f.say("要把后面的轿车停在交接线附近")
	if is_instance_valid(link_bar): link_bar.queue_free()
	towed.reparent(self)
	if f.hud.atlas.destination=="救援交接区": f.hud.atlas.clear()
	pay(58 if is_instance_valid(broken) else 38)

func pay(amount: int) -> void:
	f.player.life.data.cash += amount
	f.say("%s搭手费 +¥%d"%[site,amount])
	cooldown = 60
	state = 99

func reset() -> void:
	if f.carry.held.get("kind")==site: f.carry.clear()
	state = 0
	idle = 0
	cooldown = 0
	meters = 0
	if bag:
		guest.show()
		ticket.position = Vector3(-.34,1.06,.9)
		ticket.rotation = Vector3.ZERO
		ticket.show()
		bag.position = Vector3(.94,0,.7)
		bag.show()
	if plane:
		plane.position.z = -8
		for s in signals: s.rotation.z = 0
	if sedan:
		if is_instance_valid(broken): broken.queue_free()
		broken = null
		if f.hud.atlas.destination=="救援交接区": f.hud.atlas.clear()
		if is_instance_valid(link_bar): link_bar.queue_free()
		if sedan.get_parent()!=self: sedan.reparent(self,false)
		sedan.transform = Transform3D(Basis(Vector3.UP,PI),Vector3(8,0,3))
		if wheel.get_parent()!=self: wheel.reparent(self,false)
		wheel.position = Vector3(4,.16,-3)
		wheel.rotation = Vector3.ZERO
		wheel.show()
		if not truck.rider: truck.park(truck.initial_transform)

func _physics_process(dt: float) -> void:
	if not state: return
	if cooldown>0:
		cooldown -= dt
		if cooldown<=0: reset()
		return
	var center := broken.global_position if is_instance_valid(broken) else global_position
	if center.distance_to(f.player.global_position)>85:
		idle += dt
		if idle>20: reset()
		return
	idle = 0
	if plane:
		meters = move_toward(meters,6*state,dt*(1.8 if state==1 else .85))
		plane.position.z = -8-meters
	if sedan and state==1:
		sedan.position.z -= dt*.42
		if sedan.position.z< -1.7:
			sedan.position.z = 3
			state = 0
			f.say("倒过头了，回入口再来")
