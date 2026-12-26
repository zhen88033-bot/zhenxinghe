extends Node3D
## 星华消防救援站：星华广场东北、丁香国际楼前的空场上，车库正对南边的小路。
## 坐标是站里自己的：x 往东，z 往南（朝马路），原点在车库门线正中偏西。
## 换上战斗服就算上班，警情来了自己开车去、自己接水带灭；随时能走开、能脱衣服下班，没扑的火过一阵由邻近的队处置。
## 训练塔、跑道和成绩板在 消防训练.gd，救猫、救人在 救援.gd，跟车的驾驶员在 消防队友.gd。
const Spot := preload("res://脚本/人生互动.gd")
const Truck := preload("res://脚本/消防车.gd")
const Fire := preload("res://脚本/火场.gd")
const Actor := preload("res://脚本/旅人.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Sound := preload("res://脚本/东院生气.gd")
const NAME := "星华消防救援站"
const SITE := Transform3D(Basis(Vector3(0.887953,0,-0.459934),Vector3.UP,Vector3(0.459934,0,0.887953)),Vector3(263.9,0,63.8))
const TOP := 0.14
const FLOOR2 := 3.6
const ROOF := 6.6
const NEAR := 260.0
const BAYS := [-13.0,-7.0,-1.0]
const BAY := 2.4          # 车库门半宽
const DOOR := 4.5
const HOME := Vector3(-7,TOP,-6.6)    # 水罐车停的车位
const POLE := Vector3(4.2,TOP,-10.5)
const PAN := Vector3(8,TOP,-31)
const HYDRANT := Vector3(-1,TOP,-24)
const QUIT := 480.0       # 没人管的火多久由别的队扑掉
const RED := Color("98221b")
const WHITE := Color("cfcac0")
const DARK := Color("33393d")
const YELLOW := Color("f0c02e")
const GREY := Color("a9adad")
## 会着火的地方：[叫什么, 市区坐标（含地面多高）, 朝向, 烧什么, 在哪种楼里]。最后一项没有就是在外头烧。
## 在楼里的，火摆哪儿跟着楼走：店铺写门面正中的坐标和朝向，门要开在正中；居民楼写楼的正中，朝向那格写第几个单元口；写字楼写楼的正中
const SITES := [
	["丁香国际楼前车场",Vector3(239,0.08,25),0.478,"轿车"],
	["烟酒茶行",Vector3(30.739,0,26.142),-2.7714,"货堆","店铺"],
	["星河乐园大门外",Vector3(-36.2,0.08,-5.2),0.28,"小吃摊"],
	["光明国际",Vector3(26.726,0,-39.12),0,"沙发","写字楼"],
	["星华广场东边小区",Vector3(89.251,0,103.283),1,"电动车","居民楼"]]

class Handle extends StaticBody3D:
	var words := Callable()
	var call_ := Callable()
	func prompt() -> String: return words.call()
	func use() -> void: call_.call()
	func can_use() -> bool: return words.call()!=""

var travel: Travel
var player: Player
var atlas: Control
var truck: CharacterBody3D
var gun := preload("res://脚本/水枪.gd").new()
var drill := Fire.new()
var others := []          # 街头急事.gd 点着的火，水枪和灭火器一样浇得灭
var climb := preload("res://脚本/爬梯.gd").new()
var rescue := preload("res://脚本/救援.gd").new()
var course := preload("res://脚本/消防训练.gd").new()
var mate := preload("res://脚本/消防队友.gd").new()
var fire: Node3D          # 眼下的警情，没有就是空
var place := {}           # 在楼里烧的：{fire, top 门头, door 门外, stands 站哪浇}，站里的坐标；在外头烧的是空的
var label := ""
var goal := "火情"        # 地图上叫什么：火情、求助
var duty := false
var since := 0.0          # 这场火报了多久
var next := 0.0           # 再过几秒来警情
var saved := 0            # 这一班出了几趟警
var _last := -1
var _handles: Array[Handle] = []
var _shutters := []       # [节点, 碰撞, 开了几成, 车位 x]
var _lights: Array[OmniLight3D] = []
var _beacons: Array[OmniLight3D] = []
var _crew := []           # [人, 朝向, 坐着]
var _bell: AudioStreamPlayer3D
var _ringing := 0.0
var _told := ""
var _slide := -1.0        # 正顺着滑杆往下，手离地多高
var _down := Vector2.ZERO # 滑的时候人在哪
var _was_e := false
var _clock := 0.0
var _pose := 0.0
var _hot := 0.0
var _drilling := -1.0
var _awake := true

func _init() -> void:
	name = NAME
	process_physics_priority = 5   # 等玩家走完这一步，再摆手里的水枪和提示

func build() -> void:
	_ground()
	_house()
	_inside()
	_upstairs()
	_yard()
	_shut()
	_zone()   # 要赶在门头字前头：字的节点也叫站名，晚了会被改成乱名字，走进来弹的地名就不对
	_signs()
	truck = Truck.make()
	add_child(truck)
	truck.transform = Transform3D(Basis(Vector3.UP,-PI/2),HOME)
	truck.initial_transform = truck.transform
	var other := Truck.ladder_truck()
	Truck.label_ladder(other)
	add_child(other)
	other.transform = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(BAYS[0],TOP,-6.6))
	gun.station = self
	add_child(gun)
	gun.build()
	_handle(truck.get_node("车架"),Truck.PORT+Vector3(-0.1,-0.5,0),Vector3(0.6,1.0,0.9),_hose_words.bind(truck),_hose.bind(truck))
	for z: float in [-1.0,1.0]: _handle(truck.get_node("车架"),Vector3(0.15,1.2,z*1.22),Vector3(1.1,1.1,0.3),_bottle_words,_bottle)
	add_child(drill)
	drill.position = PAN
	drill.build("油盆")
	drill.quench()
	_people()
	climb.station = self
	add_child(climb)
	add_child(rescue)
	rescue.setup(self)
	add_child(course)
	course.setup(self)
	add_child(mate)
	mate.setup(self)
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = _bell_sound()
	_bell.unit_size = 10
	_bell.max_distance = 140
	_bell.volume_db = -8
	_bell.position = Vector3(-1,5,-2)
	add_child(_bell)

func link(world: Travel, map: Control) -> void:
	travel = world
	player = world.player
	atlas = map
	player.life.restored.connect(_reset)

func _handle(parent: Node3D, at: Vector3, extent: Vector3, words: Callable, act: Callable) -> Handle:
	var h := Handle.new()
	h.words = words
	h.call_ = act
	h.collision_layer = 2
	h.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	cs.shape = box
	cs.position.y = extent.y/2
	h.add_child(cs)
	h.set_meta("mid",Vector3.UP*extent.y/2)
	parent.add_child(h)
	h.position = at
	_handles.append(h)
	return h

# ───────── 地面和楼 ─────────
func _ground() -> void:
	var s := Shaper.new(21)
	s.solid_box(-25,-0.3,-39,27,TOP,19.2,Shaper.CONCRETE,Color("7a7974"))
	# 出车的坡口、车道线
	for i in 3:
		var x: float = BAYS[i]
		for d: float in [-BAY,BAY]: s.box(x+d-0.07,TOP,0.3,x+d+0.07,TOP+0.006,18.6,Shaper.PLAIN,YELLOW)
	for k in 14:   # 门前的禁停斜线
		var x := -15.6+k*1.25
		s.quad(Vector3(x,TOP+0.006,14.0),Vector3(x+0.35,TOP+0.006,14.0),Vector3(x+1.35,TOP+0.006,17.6),Vector3(x+1.0,TOP+0.006,17.6),Vector3.UP,Shaper.PLAIN,YELLOW)
	s.box(-16,TOP,13.8,2,TOP+0.006,13.95,Shaper.PLAIN,YELLOW)
	s.box(-16,TOP,17.65,2,TOP+0.006,17.8,Shaper.PLAIN,YELLOW)
	# 训练场的塑胶跑道
	s.box(-24,TOP,-38,-21.0,TOP+0.012,18,Shaper.TRACK,Color("a8432f"))
	for x: float in [-22.5]: s.box(x-0.04,TOP+0.012,-38,x+0.04,TOP+0.016,18,Shaper.PLAIN,WHITE)
	add_child(s.build("场地"))

func _house() -> void:
	var s := Shaper.new(22)
	s.at(0,TOP,0)
	# 车库地坪
	s.box(-15.9,0,-14.9,1.9,0.01,0,Shaper.FLOOR_TILE,Color("6f7779"))
	for x: float in BAYS: for d: float in [-1.55,1.55]: s.box(x+d-0.06,0.01,-13,x+d+0.06,0.016,-0.4,Shaper.PLAIN,YELLOW)
	s.box(2.1,0,-14.9,13.9,0.01,0,Shaper.FLOOR_TILE,Color("cfcac0"))
	# 外墙
	var gaps := []
	for x: float in BAYS: gaps.append([x-BAY,x+BAY,0.0,DOOR])
	s.wall_x(-16,2,-0.15,0.3,0,ROOF,gaps,Shaper.PAINT,RED)
	s.wall_x(2,14,-0.15,0.3,0,3.4,[[3.0,9.4,0.9,2.8],[10.4,12.0,0,2.6]],Shaper.WALL_TILE,WHITE)
	s.wall_x(2,14,-0.15,0.3,3.4,ROOF,[[3.0,5.8,4.4,6.0],[6.6,9.4,4.4,6.0],[10.2,13.0,4.4,6.0]],Shaper.WALL_TILE,WHITE)
	s.wall_x(-16,2,-14.88,0.24,0,ROOF,[[-14.6,-11.4,4.6,5.8],[-8.6,-5.4,4.6,5.8],[-2.6,-0.9,0,2.5]],Shaper.WALL_TILE,WHITE)
	s.wall_x(2,14,-14.88,0.24,0,ROOF,[[5.0,8.0,4.4,5.8],[9.0,11.4,4.4,5.8]],Shaper.WALL_TILE,WHITE)
	s.wall_z(-14.76,-0.3,-15.88,0.24,0,ROOF,[[-11.0,-8.0,4.6,5.8],[-6.0,-3.0,4.6,5.8]],Shaper.WALL_TILE,WHITE)
	s.wall_z(-14.76,-0.3,13.88,0.24,0,ROOF,[[-5.6,-2.4,4.4,6.0]],Shaper.WALL_TILE,WHITE)
	s.wall_z(-14.76,-0.3,2.0,0.2,0,ROOF,[[-14.0,-8.0,0,3.1]],Shaper.PAINT,WHITE)
	# 窗玻璃、窗框
	for q in [[3.0,9.4,0.9,2.8,-0.15],[3.0,5.8,4.4,6.0,-0.15],[6.6,9.4,4.4,6.0,-0.15],[10.2,13.0,4.4,6.0,-0.15],[-14.6,-11.4,4.6,5.8,-14.88],[-8.6,-5.4,4.6,5.8,-14.88],[5.0,8.0,4.4,5.8,-14.88],[9.0,11.4,4.4,5.8,-14.88]]:
		s.glass(Vector3(q[0],q[2],q[4]),Vector3(q[1],q[2],q[4]),Vector3(q[1],q[3],q[4]),Vector3(q[0],q[3],q[4]),Vector3.BACK)
		s.col(q[0],q[2],q[4]-0.03,q[1],q[3],q[4]+0.03)
		for y: float in [q[2],q[3]-0.06]: s.box(q[0],y,q[4]-0.05,q[1],y+0.06,q[4]+0.05,Shaper.PAINT,DARK)
		var n := maxi(1,roundi((q[1]-q[0])/1.5))
		for k in n+1: s.box(lerpf(q[0],q[1]-0.06,float(k)/n),q[2],q[4]-0.05,lerpf(q[0],q[1]-0.06,float(k)/n)+0.06,q[3],q[4]+0.05,Shaper.PAINT,DARK)
	for q in [[-11.0,-8.0,4.6,5.8,-15.88],[-6.0,-3.0,4.6,5.8,-15.88],[-5.6,-2.4,4.4,6.0,13.88]]:
		s.glass(Vector3(q[4],q[2],q[0]),Vector3(q[4],q[2],q[1]),Vector3(q[4],q[3],q[1]),Vector3(q[4],q[3],q[0]),Vector3.RIGHT)
		s.col(q[4]-0.03,q[2],q[0],q[4]+0.03,q[3],q[1])
		for k in 3: s.box(q[4]-0.05,q[2],lerpf(q[0],q[1]-0.06,k/2.0),q[4]+0.05,q[3],lerpf(q[0],q[1]-0.06,k/2.0)+0.06,Shaper.PAINT,DARK)
	# 二楼楼板，给楼梯和滑杆留洞
	for q in [[2.1,-14.76,12,-11.3],[2.1,-11.3,3.4,-9.7],[5.0,-11.3,12,-9.7],[2.1,-9.7,12,-0.3],[12,-14.76,13.76,-14.0],[12,-8.3,13.76,-0.3]]:
		s.solid_box(q[0],3.4,q[1],q[2],FLOOR2,q[3],Shaper.PAINT,Color("dedad0"),{py=[Shaper.BOARD,Color("a9794c")]})
	# 屋顶、女儿墙、雨篷
	s.solid_box(-16.3,ROOF,-15.3,14.3,ROOF+0.25,0.3,Shaper.CONCRETE,Color("c5c2ba"))
	for q in [[-16.3,0.0,14.3,0.3],[-16.3,-15.3,14.3,-15.0]]: s.solid_box(q[0],ROOF+0.25,q[1],q[2],ROOF+1.3,q[3],Shaper.PAINT,WHITE)
	for x: float in [-16.3,14.0]: s.solid_box(x,ROOF+0.25,-15.0,x+0.3,ROOF+1.3,0,Shaper.PAINT,WHITE)
	s.box(-16.35,ROOF+0.9,0.28,14.35,ROOF+1.32,0.36,Shaper.GLOSS,RED)
	s.solid_box(9.6,2.75,-0.1,12.8,2.9,1.6,Shaper.PAINT,RED)
	for x: float in [-15.4,-10.0,-4.0,1.4]:   # 门柱上的白条
		s.box(x-0.12,0,0,x+0.12,DOOR,0.05,Shaper.PAINT,WHITE)
	s.box(-16,DOOR+0.05,0,2,DOOR+0.2,0.06,Shaper.PAINT,WHITE)
	# 屋顶的设备
	for x: float in [-9.0,-5.5]: s.box(x,ROOF+0.25,-10,x+1.8,ROOF+1.2,-8.6,Shaper.METAL,GREY)
	s.tube(Vector3(11,ROOF+0.2,-12),Vector3(11,ROOF+7.0,-12),0.09,0.04,8,Shaper.METAL,GREY)
	s.pop()
	add_child(s.build("站房"))

func _inside() -> void:
	var s := Shaper.new(23)
	s.at(0,TOP,0)
	# 值班室和器材间的隔墙
	s.wall_x(2.1,13.76,-7.0,0.16,0,3.4,[[8.0,9.4,0,2.4]],Shaper.PAINT,WHITE)
	# 接警台
	s.solid_box(4.2,0,-3.3,8.2,0.76,-2.7,Shaper.WOOD,Color("7d5a3c"))
	s.box(4.1,0.76,-3.6,8.3,0.81,-2.6,Shaper.PAINT,DARK)
	for x: float in [5.0,6.3,7.5]:
		s.box(x-0.3,0.9,-3.0,x+0.3,1.28,-2.96,Shaper.PLAIN,Color("16181b"))
		s.box(x-0.28,0.92,-3.015,x+0.28,1.26,-3.0,Shaper.SCREEN,Color("7fc4d8"))
		s.box(x-0.04,0.81,-2.98,x+0.04,0.95,-2.94,Shaper.PLAIN,DARK)
	s.box(4.5,0.81,-3.4,4.72,0.88,-3.15,Shaper.GLOSS,RED)
	# 墙上的辖区图
	s.box(3.0,1.1,-6.91,7.4,2.8,-6.88,Shaper.PAINT,DARK)
	s.box(3.08,1.18,-6.885,7.32,2.72,-6.87,Shaper.PAINT,Color("dfe4d8"))
	for q in [[3.1,2.0,7.3,2.12],[5.0,1.2,5.14,2.7],[3.1,1.5,7.3,1.56],[6.4,1.2,6.48,2.7],[4.0,1.2,4.06,2.7]]: s.box(q[0],q[1],-6.87,q[2],q[3],-6.865,Shaper.PLAIN,Color("8b9399"))
	s.box(5.2,1.62,-6.87,6.3,1.95,-6.864,Shaper.PLAIN,Color("7fae6a"))
	s.ell(Vector3(6.6,2.25,-6.86),Vector3(0.05,0.05,0.02),10,6,Shaper.GLOW,Color("ff3b28"))
	# 器材间：一排挂着的战斗服
	for i in 6:
		var x := 5.9+i*0.92
		s.solid_box(x-0.42,0,-14.74,x+0.42,0.4,-14.2,Shaper.WOOD,Color("a8794d"))
		for e: float in [-0.44,0.42]: s.box(x+e,0,-14.74,x+e+0.02,2.3,-14.2,Shaper.METAL,GREY)
		s.box(x-0.42,1.95,-14.74,x+0.42,1.99,-14.2,Shaper.METAL,GREY)
		s.lathe(Vector3(x,1.99,-14.45),[[0.17,0],[0.165,0.1],[0.1,0.2],[0.01,0.23]],16,Shaper.GLOSS,RED if i%3 else YELLOW)
		s.lathe(Vector3(x,1.99,-14.45),[[0.17,0.0],[0.22,0.01],[0.17,0.03]],16,Shaper.GLOSS,DARK)
		s.box(x-0.27,1.0,-14.6,x+0.27,1.78,-14.36,Shaper.CLOTH,Color("d2591f"))
		for e: float in [-1,1]: s.tube(Vector3(x+e*0.27,1.72,-14.48),Vector3(x+e*0.36,1.12,-14.42),0.085,0.07,8,Shaper.CLOTH,Color("d2591f"))
		for y: float in [1.12,1.38]: s.box(x-0.275,y,-14.605,x+0.275,y+0.06,-14.354,Shaper.GLOSS,Color("e8e6a0"))
		for e: float in [-0.12,0.12]: s.box(x+e-0.07,0.4,-14.6,x+e+0.07,0.72,-14.3,Shaper.PLAIN,Color("22201e"))
	# 灭火器架
	s.solid_box(2.5,0,-7.5,6.0,0.1,-7.1,Shaper.METAL,GREY)
	s.box(2.5,0.5,-7.14,6.0,0.56,-7.1,Shaper.METAL,GREY)
	for i in 6: _extinguisher(s,Vector3(2.85+i*0.56,0.1,-7.3))
	s.col(2.5,0,-7.5,6.0,0.7,-7.1)
	# 楼梯：画一级一级的，脚下走斜面
	s.push(Transform3D(Basis(Vector3.RIGHT,atan2(3.6,5.4)),Vector3(12.875,0,-8.45)))
	s.col(-0.825,-0.3,-6.52,0.825,0,0)
	s.pop()
	for k in 18:
		if k<17: s.col(12.05,0,-14.0,12.1,0.2*(k+1)-0.05,-8.9-k*0.3)   # 侧面挡住，别从边上钻进去
		s.box(12.05,0,-8.9-k*0.3,13.7,0.2*(k+1),-8.6-k*0.3,Shaper.CONCRETE,Color("b9b4aa"))
		s.box(12.05,0.2*(k+1),-8.66-k*0.3,13.7,0.2*(k+1)+0.006,-8.6-k*0.3,Shaper.PLAIN,YELLOW)
	# 滑杆和垫子
	s.tube(Vector3(POLE.x,0,POLE.z),Vector3(POLE.x,ROOF,POLE.z),0.045,0.045,14,Shaper.CHROME,Color("d8c06a"))
	s.lathe(Vector3(POLE.x,0,POLE.z),[[0.85,0.01],[0.85,0.05],[0,0.07]],24,Shaper.CLOTH,Color("2c4a78"))
	# 车库里：靠墙的工具柜、挂着的水带、对讲充电架
	for i in 3: s.solid_box(-15.7+i*1.3,0,-14.7,-14.5+i*1.3,1.9,-14.1,Shaper.PAINT,[Color("2f5573"),RED,Color("2f5573")][i])
	for i in 5:
		var z := -12.6+i*0.7
		s.tube(Vector3(1.86,1.7,z),Vector3(1.7,1.7,z),0.3,0.3,18,Shaper.CLOTH,[RED,Color("d8d2c2")][i%2],true) if z< -14.2 or z> -7.8 else null
	s.box(-15.72,2.2,-9,-15.7,3.6,-3,Shaper.PAINT,RED)
	s.pop()
	add_child(s.build("屋里"))
	_text("赴汤蹈火　竭诚为民",Vector3(-15.68,TOP+2.9,-6),0.52,PI/2,WHITE)
	_text("辖区图",Vector3(5.2,TOP+2.95,-6.86),0.22,0,DARK)
	_text("战斗服",Vector3(8.2,TOP+2.65,-14.7),0.26,0,RED)
	_text("灭火器",Vector3(4.2,TOP+1.0,-7.1),0.2,PI,RED)
	_handle(self,Vector3(8.2,TOP+0.4,-14.3),Vector3(5.5,1.7,0.5),func() -> String: return "脱下战斗服，下班" if duty else "换上战斗服，值班",_change)
	_handle(self,Vector3(4.25,TOP,-7.42),Vector3(3.5,0.95,0.5),_bottle_words,_bottle)
	_handle(self,Vector3(POLE.x,TOP+FLOOR2,POLE.z),Vector3(0.4,2.1,0.4),func() -> String: return "抱住滑杆滑下去",_grab.bind(Vector2(POLE.x,POLE.z+0.42)))
	_handle(self,Vector3(4.6,TOP+0.78,-3.28),Vector3(0.4,0.35,0.4),func() -> String: return "拉响警铃",func() -> void: ring(8))
	_handle(self,Vector3(HOME.x,TOP,-3.0),Vector3(2.6,1.2,0.5),func() -> String: return "请队友把消防车开回来" if _astray() else "",func() -> void:
		truck.park(truck.initial_transform)
		travel.notice.emit("消防车开回车位了，水和油都加满"))
	for q in [Vector3(-13,5.6,-7),Vector3(-4,5.6,-7),Vector3(6,3.0,-3.6),Vector3(8,3.0,-11),Vector3(8,6.0,-7)]: _lamp(TOP*Vector3.UP+q,9.0 if q.x<0 else 7.5,1.5)
	for x: float in [-13.0,-1.0]:
		var l := OmniLight3D.new()
		l.light_color = Color("ff3020")
		l.omni_range = 11
		l.position = Vector3(x,5.4,-2)
		add_child(l)
		l.hide()
		_beacons.append(l)

func _lamp(at: Vector3, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = energy
	l.light_color = Color("fff1dc")
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70
	l.distance_fade_length = 20
	add_child(l)
	_lights.append(l)

static func _extinguisher(s: Shaper, o: Vector3) -> void:
	s.lathe(o,[[0,0],[0.078,0.01],[0.08,0.36],[0.055,0.42],[0.022,0.44],[0.022,0.48]],14,Shaper.GLOSS,Color("c4231c"))
	s.lathe(o,[[0.081,0.14],[0.081,0.27]],14,Shaper.PAINT,WHITE)
	s.box(o.x-0.012,o.y+0.48,o.z-0.1,o.x+0.012,o.y+0.52,o.z+0.05,Shaper.METAL,DARK)
	s.path([o+Vector3(0,0.46,0),o+Vector3(0.09,0.42,0),o+Vector3(0.095,0.12,0)],0.013,6,Shaper.PLAIN,Color("1a1a1c"))

func _upstairs() -> void:
	var s := Shaper.new(24)
	s.at(0,TOP+FLOOR2,0)
	# 洞口护栏；滑杆南边敞着
	for q in [[12.0,-13.9,12.0,-8.3],[12.0,-8.3,13.7,-8.3],[3.4,-11.3,5.0,-11.3],[3.4,-11.3,3.4,-9.7],[5.0,-11.3,5.0,-9.7]]:
		var a := Vector3(q[0],0,q[1])
		var b := Vector3(q[2],0,q[3])
		for y: float in [0.5,1.0]: s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.025,0.025,6,Shaper.PAINT,YELLOW)
		var n := maxi(1,roundi(a.distance_to(b)/1.2))
		for k in n+1: s.tube(a.lerp(b,float(k)/n),a.lerp(b,float(k)/n)+Vector3.UP,0.025,0.025,6,Shaper.PAINT,YELLOW)
		s.col(minf(a.x,b.x)-0.03,0,minf(a.z,b.z)-0.03,maxf(a.x,b.x)+0.03,1.05,maxf(a.z,b.z)+0.03)
	s.box(3.4,0,-9.72,5.0,0.008,-9.5,Shaper.PLAIN,YELLOW)
	# 四张床，被子叠成豆腐块
	for i in 4:
		var x := 3.4+i*2.3
		for e: float in [-0.46,0.42]: for z: float in [-3.1,-1.1]: s.box(x+e,0,z,x+e+0.04,0.8,z+0.04,Shaper.PAINT,Color("4a5a68"))
		s.solid_box(x-0.46,0.34,-3.1,x+0.46,0.44,-1.06,Shaper.PAINT,Color("4a5a68"))
		s.box(x-0.44,0.44,-3.06,x+0.44,0.54,-1.1,Shaper.CLOTH,Color("e6e8e6"))
		s.box(x-0.25,0.54,-1.55,x+0.25,0.76,-1.14,Shaper.CLOTH,Color("4f6b4a"))
		s.solid_box(x+0.62,0,-1.6,x+1.1,0.55,-1.1,Shaper.WOOD,Color("b08a5c"))
	# 休息区：桌子、椅子、电视
	s.solid_box(7.4,0.66,-12.2,9.6,0.72,-11.2,Shaper.WOOD,Color("9a6a42"))
	for x: float in [7.5,9.42]: for z: float in [-12.1,-11.38]: s.box(x,0,z,x+0.08,0.66,z+0.08,Shaper.WOOD,Color("7d5a3c"))
	s.lathe(Vector3(8.1,0.72,-11.6),[[0.07,0],[0.09,0.1],[0.05,0.2],[0.03,0.22]],14,Shaper.CERAMIC,WHITE)
	for x: float in [8.6,9.0]: s.lathe(Vector3(x,0.72,-11.7),[[0.03,0],[0.04,0.08]],10,Shaper.CERAMIC,WHITE)
	for q in [[8.0,-10.7],[9.0,-10.7],[8.0,-12.7],[9.0,-12.7]]:
		s.solid_box(q[0]-0.21,0.4,q[1]-0.21,q[0]+0.21,0.45,q[1]+0.21,Shaper.WOOD,Color("b08a5c"))
		for e: float in [-0.19,0.15]: for f: float in [-0.19,0.15]: s.box(q[0]+e,0,q[1]+f,q[0]+e+0.04,0.4,q[1]+f+0.04,Shaper.WOOD,Color("8a6440"))
		var back: float = q[1]+(0.19 if q[1]>-11 else -0.21)
		s.box(q[0]-0.2,0.45,back,q[0]+0.2,0.9,back+0.03,Shaper.WOOD,Color("b08a5c"))
	s.box(2.12,1.1,-6.9,2.17,1.9,-5.5,Shaper.PLAIN,Color("16181b"))
	s.box(2.17,1.13,-6.87,2.175,1.87,-5.53,Shaper.SCREEN,Color("5d86a0"))
	s.pop()
	add_child(s.build("楼上"))
	for q in [[8.0,-10.7,0.0],[9.0,-10.7,0.0],[8.0,-12.7,PI],[9.0,-12.7,PI]]:
		Spot.make(self,Vector3(q[0],TOP+FLOOR2+0.35,q[1]),Vector3(0.45,0.6,0.45),"坐下歇会儿",_rest.bind(Vector3(q[0],TOP+FLOOR2+0.45,q[1]),q[2]))

func _rest(at: Vector3, yaw: float) -> void:
	var plaza: Node3D = get_parent().get_node("星华广场实景")
	plaza.sit(plaza.transform.affine_inverse()*(transform*at),rotation.y-plaza.rotation.y+yaw)

func _yard() -> void:
	var s := Shaper.new(25)
	# 训练塔：四层，每层两个窗洞
	s.at(-15,TOP,-32)
	for f in 4:
		var y := f*3.0
		for z: float in [-2.4,2.4]: s.wall_x(-2.5,2.5,z,0.25,y,y+3.0,[[-1.6,-0.5,y+0.9,y+2.3],[0.5,1.6,y+0.9,y+2.3]],Shaper.PAINT,RED if f%2 else WHITE)
		for x: float in [-2.38,2.38]: s.solid_box(x-0.12,y,-2.28,x+0.12,y+3.0,2.28,Shaper.PAINT,RED if f%2 else WHITE)
		s.box(-2.7,y+2.85,-2.7,2.7,y+3.0,2.7,Shaper.CONCRETE,GREY)
	s.col(-2.3,0,-2.3,2.3,12,2.3)
	s.box(-2.3,0,-2.3,2.3,11.8,2.3,Shaper.PLAIN,Color("26282a"))
	s.pop()
	# 消火栓
	s.lathe(HYDRANT,[[0.2,0],[0.2,0.06],[0.12,0.08],[0.12,0.62],[0.16,0.64],[0.15,0.74],[0.06,0.84],[0.04,0.9]],16,Shaper.PAINT,RED)
	s.tube(HYDRANT+Vector3(-0.22,0.45,0),HYDRANT+Vector3(0.22,0.45,0),0.06,0.06,12,Shaper.METAL,GREY,true)
	s.tube(HYDRANT+Vector3(0,0.45,0),HYDRANT+Vector3(0,0.45,-0.2),0.075,0.075,12,Shaper.METAL,YELLOW,true)
	s.col(HYDRANT.x-0.18,0,HYDRANT.z-0.18,HYDRANT.x+0.18,1.0,HYDRANT.z+0.18)
	# 点火阀门
	var o := PAN+Vector3(-5.2,0,3.4)
	s.solid_box(o.x-0.25,TOP,o.z-0.15,o.x+0.25,TOP+1.05,o.z+0.15,Shaper.PAINT,YELLOW)
	s.tube(o+Vector3(0,0.85,0.15),o+Vector3(0,0.85,0.2),0.13,0.13,18,Shaper.PAINT,RED,true)
	# 灭火器架
	s.solid_box(3.0,TOP,-15.6,5.0,TOP+0.12,-15.1,Shaper.METAL,GREY)
	for i in 3: _extinguisher(s,Vector3(3.4+i*0.6,TOP+0.12,-15.35))
	# 站位线
	s.box(PAN.x-3.5,TOP,PAN.z+5.4,PAN.x+3.5,TOP+0.008,PAN.z+5.55,Shaper.PLAIN,YELLOW)
	# 围栏
	for q in [[-25,-39,-25,-16],[27,-39,27,-16],[-25,-39,27,-39]]:
		var a := Vector2(q[0],q[1])
		var b := Vector2(q[2],q[3])
		var long := a.distance_to(b)
		s.at((a.x+b.x)/2,TOP,(a.y+b.y)/2,-(b-a).angle())
		s.solid_box(-long/2,-TOP,-0.1,long/2,0.4,0.1,Shaper.CONCRETE,GREY)
		for y: float in [0.6,1.7]: s.box(-long/2,y,-0.02,long/2,y+0.05,0.02,Shaper.PAINT,DARK)
		for k in int(long/0.25): s.box(-long/2+k*0.25-0.01,0.4,-0.01,-long/2+k*0.25+0.01,1.85,0.01,Shaper.PAINT,DARK)
		s.col(-long/2,0.4,-0.05,long/2,1.9,0.05)
		s.pop()
	# 旗杆
	s.tube(Vector3(18,TOP,8),Vector3(18,TOP+11,8),0.07,0.045,10,Shaper.CHROME,GREY)
	s.box(17.4,0,7.4,18.6,TOP+0.3,8.6,Shaper.CONCRETE,WHITE)
	s.col(17.4,0,7.4,18.6,TOP+0.3,8.6)
	s.quad(Vector3(18.07,TOP+9.4,8),Vector3(20.2,TOP+9.4,8),Vector3(20.2,TOP+10.8,8),Vector3(18.07,TOP+10.8,8),Vector3.BACK,Shaper.CLOTH,Color("d8231c"))
	add_child(s.build("训练场"))
	_text("训练点火",o+Vector3(0,1.22,0.16),0.16,0,DARK)
	_text("训练塔",Vector3(-13.75,TOP+8.58,-29.46),0.44,0,RED)
	_handle(self,o+Vector3(0,0.1,0.1),Vector3(0.8,1.1,0.6),func() -> String: return "点着油盆练灭火" if drill.out else "关阀，把油盆盖灭",_light_pan)
	_handle(self,HYDRANT,Vector3(0.6,1.0,0.6),_hose_words.bind(null),_hose.bind(null))
	_handle(self,Vector3(4,TOP,-15.45),Vector3(2.0,0.8,0.5),_bottle_words,_bottle)
	_lamp(Vector3(0,5.5,-17.5),18,2.2)
	_lamp(Vector3(10,5.0,-26),16,1.8)
	_lamp(Vector3(-7,6.0,5.5),17,2.4)
	_lamp(Vector3(9,4.6,4.5),13,1.8)

# 三扇卷帘门：人或车走近、警铃响就卷上去
func _shut() -> void:
	var s := Shaper.quick()
	s.box(-BAY,-DOOR,-0.04,BAY,0,0.04,Shaper.PAINT,Color("d6d3ca"))
	for k in 18: s.box(-BAY,-DOOR+k*0.25,0.04,BAY,-DOOR+k*0.25+0.03,0.055,Shaper.PAINT,Color("9a9c9b"))
	s.box(-BAY,-DOOR,-0.06,BAY,-DOOR+0.12,0.06,Shaper.PAINT,YELLOW)
	var mesh := s.mesh()
	for x: float in BAYS:
		var body := StaticBody3D.new()
		body.name = "卷帘门"
		body.position = Vector3(x,TOP+DOOR,-0.2)
		add_child(body)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(BAY*2,DOOR,0.12)
		cs.shape = box
		cs.position.y = -DOOR/2
		body.add_child(cs)
		_shutters.append([mi,cs,0.0,x])

func _signs() -> void:
	for q in [["星华消防救援站",Vector3(-7,TOP+5.65,0.12),1.3,0.0],["119",Vector3(4.6,TOP+7.35,0.42),0.6,0.0],["星华消防救援站",Vector3(-7,TOP+6.15,-15.1),0.6,PI]]:
		var words := Parts.letters(q[0],q[2],Color("fff2cf"),700)
		add_child(words)
		words.position = q[1]
		words.rotation.y = q[3]
	_text("值班室",Vector3(11.2,TOP+3.55,0.03),0.46,0,RED)

func _text(words: String, at: Vector3, h: float, yaw: float, tint: Color) -> void:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 72
	l.pixel_size = h/72
	l.outline_size = 0
	l.modulate = tint
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = clampf(h*200,25,300)
	add_child(l)

func _zone() -> void:
	var a := Area3D.new()
	a.name = NAME
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(52,30,58)
	cs.shape = box
	a.add_child(cs)
	add_child(a)
	a.position = Vector3(1,13,-10)

static func _bell_sound() -> AudioStreamWAV:
	var rate := 16000
	var out := PackedFloat32Array()
	for i in rate:   # 打铃：一秒二十来下
		var t := float(i)/rate
		var k := exp(-fposmod(t,1.0/22)*26)
		out.append((sin(TAU*1180*t)+0.6*sin(TAU*2710*t)+0.3*sin(TAU*4300*t))*k)
	return Sound._pack(out,rate,true)

# ───────── 站里的人 ─────────
func _people() -> void:
	for q in [[Vector3(6.2,TOP,-4.15),PI,true,true,"问值班员有没有警情",_ask,3],
			[Vector3(-9.6,TOP,-3.2),-0.9,false,false,"和驾驶员聊聊",_say.bind("驾驶员：水罐车随时能走，换好衣服就能开，我坐副驾跟你去。车尾是水带和拉梯，两边厢里有灭火器。"),11],
			[Vector3(9.8,TOP,-10.2),2.2,false,false,"和班长聊聊",_say.bind("班长：先站上风口，对着火根打。火头灭了再多冲几秒，不然还会着起来。"),20],
			[Vector3(2.6,TOP,-26.4),-2.4,true,false,"和训练员聊聊",_say.bind("训练员：拧开黄箱子上的阀门就点着油盆，接上消火栓的水带，站在黄线后头练。"),28]]:
		var a := Actor.new()
		a.gear = false
		a.grown("消防员",q[2],q[6],26+q[6]%9,false)
		add_child(a)
		a.position = q[0]
		_crew.append([a,q[1],q[3]])
		if q[3]:
			var s := Shaper.quick()
			s.box(-0.24,0.42,-0.24,0.24,0.5,0.24,Shaper.CLOTH,DARK)
			s.box(-0.22,0.5,-0.28,0.22,1.0,-0.24,Shaper.CLOTH,DARK)
			s.tube(Vector3(0,0.05,0),Vector3(0,0.42,0),0.03,0.03,8,Shaper.METAL,GREY)
			s.lathe(Vector3.ZERO,[[0.26,0],[0.24,0.05],[0,0.07]],10,Shaper.PLAIN,DARK)
			var chair := s.build("椅子")
			add_child(chair)
			chair.position = q[0]
		for g: Node in a.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 70
		_handle(self,q[0],Vector3(0.7,1.85,0.7),func() -> String: return "" if a==_crew[1][0] and mate.out() else q[4],q[5])

func _say(words: String) -> void: travel.notice.emit(words)

func _ask() -> void:
	if rescue.scene(): _say("值班员：%s上困着只小猫，老人家还等着呢。按 N 看地图。"%rescue.label)
	elif fire and not fire.out: _say("值班员：%s着火了，就等你了。按 N 看地图。"%label)
	elif not duty: _say("值班员：眼下没有警情。想出警，先到里屋换上战斗服。")
	else:
		_say("值班员：刚接到电话，我来派警！")
		next = 1.5

# ───────── 上班、警情 ─────────
func _change() -> void:
	if duty:
		_off("战斗服挂好了，今天出了 %d 趟警"%saved if saved else "战斗服挂好了，下班")
		return
	if player.baby or not player.can_drive:
		_say("没有合身的战斗服，等满十八岁再来。训练场的水枪可以试试")
		return
	if travel.city.station.cases.duty:
		_say("身上还穿着警服，先回派出所换下来")
		return
	var other: Node3D = travel.city.at_work()
	if other:
		_say("身上还穿着%s的工服，先回去换下来"%other.name)
		return
	duty = true
	saved = 0
	next = 25.0
	player._avatar.uniform("消防员")
	_say("战斗服穿好了，值班中。警铃一响就去开消防车")

func _off(words: String) -> void:
	duty = false
	player._avatar.uniform("")
	if words: _say(words)

func ring(seconds: float) -> void:
	_ringing = seconds
	if not _bell.playing: _bell.play()

## 楼里着火的地方。读不到楼（无界面模式）是空的
func _building(q: Array) -> Dictionary:
	var city = travel.city
	var at := Vector2(q[1].x,q[1].z)
	var shops = city._details.interiors
	var folk = city.tenants.Folk
	var r := {}
	match q[4]:
		"店铺":
			r = shops.blaze(Transform3D(Basis(Vector3.UP,q[2]),q[1]),0.0,shops.layout(q[0]))
			shops.ignite("值班",q[1])
		"居民楼":
			for b in folk.around(city,at,1.0,"homes"):
				r = city.tenants.stairwell(b,q[2])
				city.tenants.ignite("值班",{what="楼道",at=b.at,col=q[2]})
		"写字楼":
			for t in folk.around(city,at,1.0,"towers"):
				r = city.tenants.foyer(t)
				city.tenants.ignite("值班",{what="大堂",at=t.at,col=-1})
	if r.is_empty(): return r
	var home := transform.affine_inverse()
	return {fire=home*r.fire,top=home*r.top,door=home*r.door,stands=r.stands.map(func(p: Vector3) -> Vector3: return home*p)}

## 派一回警。pick 不给就轮着来，前头几个是着火，SITES 后头接着 救援.gd 的 TREES
func alarm(pick := -1) -> void:
	_clear_fire()
	if pick<0:
		var n: int = SITES.size()+rescue.TREES.size()
		pick = randi()%n
		if pick==_last: pick = (pick+1)%n
	_last = pick
	if pick>=SITES.size():
		rescue.start_cat(pick-SITES.size())
		label = rescue.label
		goal = "求助"
		var at: Vector3 = rescue.TREES[pick-SITES.size()][1]
		ring(4)
		atlas.navigate(atlas._city+Vector2(at.x,at.z),label+goal)
		_say("求助：%s上困着一只小猫。%s"%[label,"消防车还在外头，先去车位叫回来" if _astray() else "车尾有拉梯，上车出发"])
		return
	if SITES[pick].size()>4:
		place = _building(SITES[pick])
		if place.is_empty(): pick = 0
	var q: Array = SITES[pick]
	label = q[0]
	goal = "火情"
	since = 0.0
	fire = Fire.new()
	add_child(fire)
	fire.transform = place.fire if place else transform.affine_inverse()*Transform3D(Basis(Vector3.UP,q[2]),q[1])
	fire.build(q[3])
	if place:
		var way: Vector3 = place.door-place.top
		way.y = 0
		fire.enclose(place.fire.affine_inverse()*place.top,place.fire.basis.inverse()*way.normalized())
	fire.ignite()
	if q[3] in ["轿车","小吃摊"]: rescue.add_victim(fire)
	ring(7)
	var gate: Vector3 = transform*place.door if place else q[1]
	atlas.navigate(atlas._city+Vector2(gate.x,gate.z),label+goal)
	_say("警情：%s，%s着火%s。%s"%[label,{"轿车":"一辆小汽车","小吃摊":"一个小吃摊","货堆":"店里堆的货","电动车":"楼道里充电的电动车","沙发":"大堂的沙发"}[q[3]],"，边上还有人" if rescue.victim else "","消防车还在外头，先去车位叫回来" if _astray() else "上车出发"])

func _clear_fire() -> void:
	rescue.clear()
	rescue.clear_victim()
	if atlas.destination==label+goal: atlas.clear()
	if place:
		travel.city._details.interiors.ignite("值班",Vector3.INF)
		travel.city.tenants.ignite("值班",{})
		place = {}
	if not fire: return
	fire.queue_free()
	fire = null
	label = ""

## 这回警情完了：导航收掉，过一阵再来下一回
func _stand_down() -> void:
	next = randf_range(60,120)
	truck.siren = false
	if atlas.destination==label+goal: atlas.clear()

## 半道上单给的补助
func _bonus(pay: int, words: String) -> void:
	course.count("rescues")
	if player.life.data.enabled:
		player.life.data.cash += pay
		player.life.change(5,8)
		words += "　救人补助 ¥%d"%pay
	_say(words)

func _done(title := "火灭了", base := 60, time := -1.0) -> void:
	if time<0: time = since
	saved += 1
	course.count("fires" if title=="火灭了" else "rescues")
	_stand_down()
	var words := "%s，用时 %d 分 %02d 秒"%[title,int(time)/60,int(time)%60]
	var d := player.life.data
	if d.enabled:
		var pay := base+maxi(0,40-int(time/6))
		d.cash += pay
		player.life.change(5,14)
		words += "　出警补助 ¥%d"%pay
	_say(words+("　把水带收回车上" if gun.kind=="水带" else ""))

## 读档：手里的东西放下，警情作罢
func _reset() -> void:
	climb.let_go()
	gun.drop()
	if duty: _off("")
	_clear_fire()
	truck.siren = false
	truck.water = Truck.TANK
	if not drill.out: drill.quench()
	_drilling = -1.0
	next = 0.0
	_slide = -1.0
	rescue.reset()
	course.reset()
	mate.home()

func _astray() -> bool: return player.riding!=truck and truck.position.distance_to(HOME)>14

# ───────── 水带、灭火器、油盆 ─────────
func _hose_words(car: Node3D) -> String:
	if gun.kind=="水带" and gun.truck==car: return "把水带收回去"
	if gun.kind!="": return "手里拿着%s，先放回去"%gun.kind
	return "接上水带，拿水枪"

func _hose(car: Node3D) -> void:
	if gun.kind=="水带" and gun.truck==car:
		_put_away("水带收好了")
		return
	if gun.kind!="": return
	if player.baby: return
	gun.take("水带",car.port if car else func() -> Vector3: return global_transform*(HYDRANT+Vector3(0,0.45,-0.2)),car)
	_help()

func _bottle_words() -> String:
	if gun.kind=="灭火器": return "把灭火器放回去"
	return "手里拿着水枪，先收水带" if gun.kind!="" else "拿一瓶灭火器"

func _bottle() -> void:
	if gun.kind=="灭火器": _put_away("灭火器放回去了")
	elif gun.kind=="" and not player.baby:
		gun.take("灭火器")
		_help()

func _put_away(words := "") -> void:
	gun.drop()
	_told = ""
	if words: _say(words)
	_help()

func _help() -> void:
	var ui := travel.get_parent().get_node_or_null("界面")
	if ui: ui._help(8)

func _light_pan() -> void:
	if drill.out:
		drill.ignite(5)
		_drilling = 0.0
		_say("油盆点着了，接水带或拿灭火器来扑")
	else:
		drill.quench()
		_drilling = -1.0

## 一颗水珠从 a 到 b（世界坐标）浇没浇到火。水枪.gd 每颗水珠每步都问
func wet(a: Vector3, b: Vector3, power: float) -> bool:
	for f in [fire,drill]+others:
		if f and not f.out and f.global_position.distance_squared_to(b)<25 and f.splash(a,b,power): return true
	return false

# 正对着能放回水带、灭火器的地方：这时把 E 让给它
func _facing() -> bool:
	var look := -player.cam.global_basis.z
	for h in _handles:
		if not (h.words==_bottle_words or h.words.get_method()=="_hose_words"): continue
		var d: Vector3 = h.global_transform*(h.get_meta("mid") as Vector3)-player.eye()
		if d.length()<2.7 and look.dot(d.normalized())>0.8: return true
	return false

func _tools(dt: float) -> void:
	if gun.kind!="":
		var why := ""
		if player.locked or player.flying or player.held or not travel.in_city: why = "手里的东西放回去了"
		elif player.riding: why = "%s收回车上了"%gun.kind if player.riding==truck else "%s放下了"%gun.kind
		elif gun.kind=="水带" and gun.port.call().distance_to(player.global_position)>gun.LENGTH: why = "水带拉到头了，脱了手，自己卷回去了"
		if why!="": _put_away(why)
	var free := gun.kind!="" and _facing()
	gun.tick(dt,not free)
	if gun.kind!="" and not free:
		_told = gun.words()
		player.full = _told
	elif _told!="":
		if player.full==_told: player.full = ""
		_told = ""

# ───────── 滑杆 ─────────
func _grab(at_: Vector2) -> void:
	if player.locked or player.held or player.riding or player.flying: return
	_down = at_
	_slide = to_local(player.global_position).y
	_was_e = true
	player.held = true
	player.velocity = Vector3.ZERO
	var eye := player.eye()
	var at := global_transform*Vector3(_down.x,_slide,_down.y)+Vector3.UP*player._cam_y
	player.glide = eye-at

func _sliding(dt: float) -> void:
	if player.locked or player.riding or player.flying or not travel.in_city:
		_slide = -1.0
		player.held = false
		player.glide = Vector3.ZERO
		return
	_slide = maxf(TOP+0.08,_slide-dt*3.4)
	var at := global_transform*Vector3(_down.x,_slide,_down.y)
	player.carried(at+Vector3.UP*player._cam_y,0,dt)
	player.hint.emit("松手")
	if player.third_person and player._avatar.visible:
		player._avatar.global_position = player.global_position
	var e := player._key(KEY_E)>0
	var let := e and not _was_e
	_was_e = e
	if let or _slide<=TOP+0.09:
		_slide = -1.0
		player.held = false
		player.glide = Vector3.ZERO
		player.global_position = at
		player.velocity = Vector3.DOWN
		player.hint.emit("")
		if not let:
			Foley.play(player, Foley.LAND, -8.0)

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not travel: return
	var here := to_local(player.global_position)
	var far := Vector2(here.x,here.z).length()
	var near := travel.in_city and far<NEAR
	if near!=_awake:
		_awake = near
		for q in _crew: q[0].visible = near
		if not near:
			_ringing = 0
			_bell.stop()
	if _slide>=0: _sliding(dt)
	climb.tick(dt)
	_tools(dt)
	rescue.tick(dt)
	course.tick(dt,here)
	_duty(dt,far)
	mate.tick(dt)
	_crew[1][0].visible = near and not mate.out()
	if not drill.out or drill._hiss>0: drill.tick(dt)
	if _drilling>=0:
		_drilling += dt
		if drill.out:
			course.record("pan",_drilling)
			_drilling = -1.0
	_heat(dt)
	if not near: return
	_ringing = maxf(0,_ringing-dt)
	if _ringing<=0 and _bell.playing: _bell.stop()
	var flash := _ringing>0 and fposmod(_ringing,0.8)<0.4
	for l in _beacons:
		l.visible = flash
		l.light_energy = 5
	_doors(dt,here)
	if absf(truck.speed)<0.5 and truck.position.distance_to(HOME)<14 and truck.water<Truck.TANK or truck.fuel<99 and truck.position.distance_to(HOME)<14:
		truck.water = minf(Truck.TANK,truck.water+dt*12)
		truck.fuel = minf(100,truck.fuel+dt*12)
		truck.condition = 100
	_pose -= dt
	if _pose<=0 and far<70:
		_pose = 0.05
		for q in _crew:
			if q[2]: q[0].sit(q[1])
			else: q[0].pose(q[1],0,0,false,false)

func _doors(dt: float, here: Vector3) -> void:
	var t := truck.position
	for q in _shutters:
		var want := _ringing>0 or Vector2(here.x-q[3],here.z).length()<9
		if absf(t.x-q[3])<4 and t.z>-5.5 and t.z<11: want = true   # 车在门口就不落
		var was: float = q[2]
		q[2] = move_toward(was,1.0 if want else 0.0,dt*0.7)
		if q[2]==was: continue
		q[0].scale.y = maxf(0.04,1-q[2])
		q[1].disabled = q[2]>0.02

func _duty(dt: float, far: float) -> void:
	if duty and (not travel.in_city or far>4000):
		_off("离站太远了，这一班先算下班")
	if fire:
		fire.tick(dt)
		if since>=0:
			since += dt
			if fire.out:
				_done()
				since = -1.0
			elif since>QUIT and fire.global_position.distance_to(player.global_position)>90:
				fire.quench()
				since = -1.0
				next = 60.0
				_say("%s的火由邻近的队扑灭了"%label)
				_clear_fire()
				return
		elif fire.global_position.distance_to(player.global_position)>150: _clear_fire()
		if not truck.by_hand: truck.siren = fire!=null and since>=0 and player.riding==truck and fire.global_position.distance_to(truck.global_position)>22
	elif not truck.by_hand: truck.siren = rescue.scene()!=null and player.riding==truck and rescue.scene().global_position.distance_to(truck.global_position)>30
	if duty and (fire==null or since<0) and next>0:
		next -= dt
		if next<=0: alarm()

# 离火太近会烫着，穿了战斗服能靠得近些
func _heat(dt: float) -> void:
	_hot = maxf(0,_hot-dt)
	if player.riding or player.locked: return
	var least := 0.8 if duty else 1.7
	for f in [fire,drill]+others:
		if not f or f.out or f.nearest(player.global_position)>least or absf(f.global_position.y-player.global_position.y)>3: continue
		if player.life.data.enabled: player.life.change(0,-6*dt)
		if _hot<=0:
			_hot = 4
			_say("太烫了，往后退几步")
