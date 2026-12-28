extends "res://脚本/单位.gd"
## 制造业的一家厂。哪家做什么在 厂子表.gd，房子和机器怎么画在 厂房内景.gd，活在 厂子活计.gd，应聘到领钱在 岗位.gd。
## 外壳开场就在；里头的线、人和灯走近了才搭（先在别的线程画好、裁好衣服），走远了收掉。
## 办公室、参观廊谁都能进；车间要换了工服（或者正在试工）才过得了风淋门。
const Table := preload("res://脚本/厂子表.gd")
const Space := preload("res://脚本/制造业空间.gd")
const Entity := preload("res://脚本/制造业实体.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Art := preload("res://脚本/制造业美术.gd")
const Cell := preload("res://脚本/制造合装.gd")
const SceneArt := preload("res://脚本/制造业场景.gd")
const Work := preload("res://脚本/厂子活计.gd")
const Crew := preload("res://脚本/制造班组.gd")
const SupplyState := preload("res://脚本/制造供货状态.gd")
const Orders := preload("res://脚本/制造订单.gd")
const WorkerCareer:=preload("res://脚本/机械厂职业.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const Machine := preload("res://脚本/手上动作/机台.gd")
const Lift := preload("res://脚本/叉车.gd")
const Freight := preload("res://脚本/货运车.gd")
const Shops := preload("res://脚本/店铺经营.gd")
const Farm := preload("res://脚本/农场账.gd")
var _farm_api: Variant = Farm
var _farm_supply := false
# 老奶车实物造型与接奶点复用；可见时工友必须走完接、灌、拔、挂才能验收。
const MILK_WALL := Vector3(23.45,Hall.F,-34.1)
const MILK_REAR := Vector3(24.4,Hall.F,-32.55)
var _milk_receiver: Node3D
var _milk_tanker: MeshInstance3D
var _milk_panel: Node3D
var _milk_hose: MeshInstance3D
var _milk_run: Array = []
var _milk_phase := 0
var _milk_wait := 0.0
var _milk_walk := 0.0
var _milk_probe := 0.0
var _milk_work_notice := ""
var _milk_market:Script
const F := Hall.F
const OPEN := Vector2(7,23)
const NO_TRIAL := "这会儿没有合适的活给你试，过会儿再来"
const ASK := Table.ASK
const DOOR := Vector3(-2,F,-26)
const PARK := Transform3D(Basis.IDENTITY,Vector3(-3.4,F,-42.5))
const TRUCK := Transform3D(Basis(Vector3.UP,-PI/2),Vector3(25.8,F,-42))
const WAY_OUT := [Vector3(26.5,F,-42),Vector3(32,F,-40),Vector3(34,F,-34),Vector3(34,F,-14),Vector3(28,F,-9),Vector3(3,F,-9),Vector3(-0.8,F,-6),Vector3(-0.8,F,2)]
const POSTS := [[Vector3(-16.4,F,-29.7),0.0],[Vector3(3.1,F,-29.7),0.0],[Vector3(-17,F,-45.9),0.0],[Vector3(5.8,F,-29.7),0.0]]
const STREET := [Vector3(-3,F,7.5),Vector3(-10,F,9),Vector3(-75,F,9)]   # 门前的小街
const FULL := 8            # 一板几箱
var PITCH := ""
var info := {}
var kin := -1              # 线上哪个位子今天是玩家的爸妈在顶，见 厂车.gd
var kin_at := Vector3.INF  # 他正往里走，走到风淋门跟前要开
var guest := false         # 爸妈在这儿上班，能跟着进车间看看
var tool := Carry.new()
var machine: Machine       # 玩家用的那台，在当中
var fork: CharacterBody3D
var truck                  # 货运车.gd：装满了真开上路
var ready_ := false        # 里头搭好了
var running := true        # 流水线转不转
var outage := false
var level := 0.5           # 主机表针，0 到 1
var stuck := -1            # 哪个嘴堵了
var stack := 0             # 正在码的那板有几箱
var bays := [false,false,false]
var _bay_real := [0,0,0]
var _npc_bay := -1
var _npc_stage := 0 # 对位、叉运、退回
var _npc_wait := 0.0
var _background_bay := -1
var _background_wait := 0.0
var _supply_trade: Variant
var cell_done := 0
var cell_mistakes := 0
var cell_variant := -1
var _cell_panel: Label3D
var _cell_product: MeshInstance3D
var qc_passed := 0
var qc_rejected := 0
var qc_errors := 0
var _rotors: Array[Node3D] = []
var _drive_rotors: Array[Node3D] = []
var _line_rollers: Array[Node3D] = []
var _ceiling_spots: Array[SpotLight3D] = []
var _ceiling_fixture: MultiMeshInstance3D
var _ceiling_mat: StandardMaterial3D
var _status_lamps: Array[MeshInstance3D] = []
var shipped := 0           # 今天拉走几车
var pallet: Node3D
var workers := []          # [人, 岗位位置, 朝向, 搬运实体]
var crew := Crew.new()
var orders := Orders.new()
var worker_career:=WorkerCareer.new()
var _crew_panel: Label3D
var _crew_stock: Array[MeshInstance3D] = []
var _crew_order: StaticBody3D
var nozzle_spots: Array[StaticBody3D] = []
var _inner: Node3D
var _job := -1
var _drawn := {}
var _parked: Node3D
var _on_road := 0.0
var _leaving := -1.0
var _trip: Array = []       # 自己开走时还剩哪几个点
var _slow := 0.0
var _said := 0
var _last := ""
var _belt := 0.0
var _belt_surface: ShaderMaterial
var _tube_lights: Node3D
var _goods: MultiMeshInstance3D
var _gate_body: StaticBody3D
var _leaves: Array[Node3D] = []
var _bay_boards := []
var _needle: Node3D
var _bulb: MeshInstance3D
var _drip: MeshInstance3D
var _board: Label3D
var _inside: Array[Light3D] = []
var _daylights: Array[Light3D] = []
var _shutter: Node3D
var _hum := AudioStreamPlayer3D.new()

func _init(title: String) -> void:
	name = title
	trade = "工厂"
	info = Table.PLANTS[title]
	boss = info.boss[0]
	radio = "喇叭里"
	shift = OPEN
	PITCH = info.pitch
	gate = Vector3(0,0,2)

## 占哪块地：赶在地图、小区记下这些地方之前，把地块的名字换成厂名，大门和门卫照旧由 小区.gd 搭
static func settle(places: Array) -> Array[Node3D]:
	var r: Array[Node3D] = []
	for title in Table.PLANTS:
		var p := Table.at(places,title)
		if p.is_empty():
			push_warning("找不到%s的地块"%title)
			continue
		p.n = title
		var u: Node3D = load("res://脚本/厂子.gd").new(title)
		u.transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0,p.gz))
		r.append(u)
	return r

func lot() -> Transform3D: return transform*Transform3D(Basis.IDENTITY,Vector3(7,0,-29))

# ───────── 开场就有的 ─────────
func build() -> void:
	process_physics_priority = 5
	get_parent().clear_site(lot(),Vector2(34,28.5))
	var s := Shaper.quick()
	Hall.shell(s,info.tint,info.make)
	Art.outer(s,info)
	Cell.yard(s,info)
	SceneArt.facade(s,info)
	SceneArt.freight_lane(s,WAY_OUT,info.tint)
	_done(s,"厂房")
	var words := Parts.letters(info.sign,1.5,Color("fff6df"),700)
	words.position = Vector3(8,Hall.H+0.42,-19.46)
	add_child(words)
	_word("招工   办公室",Vector3(12.65,2.95,-18.31),0.29,WHITE)
	_word("车 间 入 口",Vector3(-2,3.22,-17.28),0.43,WHITE)
	_word("01   装车月台",Vector3(22.43,5.52,-42),0.88,WHITE,PI/2)
	_lamp(Vector3(24.4,3.49,-42),8,1.85).light_color = Color("deedff")
	_word(Cell.data(info.make).yard,Vector3(27.8,2.68,-19.39),0.24,WHITE)
	_word("车间入口　参观请走左手边",Vector3(-2,2.8,-19.86),0.24,DARK)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(10.9,1.6,-19.86)),"招 "+info.job,"早七点到晚十一点\n底薪 45　一件 20 来块\n满十八　管教　当天结\n进办公室找"+boss)
	Spot.make(self,Vector3(10.9,1.1,-19.85),Vector3(1.2,1.1,0.16),"",func() -> void: post.say("红纸上写着：招%s。%s"%[info.job,PITCH],6)).words = func() -> String: return "看看招工的红纸" if post.hiring() else "墙上留着红纸的浆糊印"
	var l := _lamp(Vector3(-2,2.8,-18.6),9,1.6)
	l.distance_fade_begin = 90
	_lamp(Vector3(11.5,3.6,-18.4),9,1.6)
	var shed_light := _lamp(Vector3(27.8,2.47,-22.05),6,0.85)
	shed_light.light_color = Color("e2edf0")
	_parked = StaticBody3D.new()
	var m := MeshInstance3D.new()
	Freight.paint(m)
	m.set_instance_shader_parameter("crew",0.0)
	_parked.add_child(m)
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(2.1,2.4,5.9)
	cs.position.y = 1.35
	_parked.add_child(cs)
	add_child(_parked)
	_parked.transform = TRUCK
	# 没车的时候装车口放下帘子
	s = Shaper.quick()
	for k in 11: s.box(21.9,F+k*0.3,Hall.DOCK.x,21.96,F+k*0.3+0.28,Hall.DOCK.y,Shaper.METAL,Color("a9adb0"))
	_shutter = s.build("卷帘")
	add_child(_shutter)
	_shutter.position.y = 3.3
	_shutter.hide()
	var block := StaticBody3D.new()   # 车尾顶着门，人钻不过去
	cs = CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(0.2,3.3,4)
	cs.position = Vector3(22,1.7,-42)
	block.add_child(cs)
	add_child(block)
	add_child(tool)
	tool.build()
	_place_name(Vector2(33,28))
	get_node(String(name)).position = Vector3(7,4.5,-29)
	if world: _changed()

func link(travel: Travel, owner_hud) -> void:
	player = travel.player
	tool.player = player
	link_post(info.job,travel,owner_hud)
	orders.link(self)
	worker_career.link(self)
	crew.link(self)
	_load_supply()
	if info.id=="C1":
		if ResourceLoader.exists("res://脚本/奶链市场.gd"):_milk_market=load("res://脚本/奶链市场.gd")
		for method in _farm_api.get_script_method_list():
			if method.name=="milk_arrivals": _farm_supply = true

# ───────── 走近了才搭 ─────────
func _begin() -> void:
	if _drawn.is_empty():
		_drawn = {rooms=Shaper.quick(),lamps=Shaper.quick(),line=Shaper.quick(),folk=[]}
		var uni: String = post.info().uniform
		_drawn.folk.append(Looks.look(int(info.boss[1]),uni,1,0,info.boss[2],info.boss[3]))
		for i in POSTS.size(): _drawn.folk.append(Looks.look(i%2,uni,1,i,24+(i*11+info.boss[3])%31,info.boss[3]+i+1))
		_drawn.folk.append(Looks.look(1,uni,1,2,33,info.boss[3]+17))
		if _farm_supply: _drawn.folk.append(Looks.look(0,uni,1,1,38,info.boss[3]+20))
	var d := _drawn
	_job = WorkerThreadPool.add_task(func() -> void:
		Hall.rooms(d.rooms,d.lamps,info.tint,info.make)
		Hall.line(d.line,d.lamps,info)
		Art.hall(d.line,d.lamps,info)
		Cell.room(d.line,info)
		SceneArt.interior(d.line,info)
		d.cut = d.folk.map(func(look): return Actor.tailor_data(look)),false,"搭"+String(name))

func _arrive() -> void:
	_background_bay = -1
	_background_wait = 0.0
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_inner = Node3D.new()
	_inner.name = "里头"
	add_child(_inner)
	_inner.add_child(_drawn.rooms.build("隔间"))
	_inner.add_child(_drawn.line.build("流水线"))
	_tube_lights = _drawn.lamps.build("照明灯管")
	_inner.add_child(_tube_lights)
	_belt_surface = SceneArt.surfaces(_inner,info.make,Hall.LINE,F+Hall.TOP)
	_belt_surface.set_shader_parameter("offset",_belt)
	_people()
	if _farm_supply: _setup_milk_receiver()
	crew.setup()
	orders.setup(_inner,_dress(5))
	_marks()
	_moving()
	_industrial_motion()
	_cell_setup()
	worker_career.setup()
	_window_fill()
	_drawn = {}
	ready_ = true
	_refresh()

## 马上搭好，测试、截图用
func finish_now() -> void:
	if ready_: return
	if _job<0: _begin()
	_arrive()

func _fold() -> void:
	_cancel_milk_receiver()
	_save_supply()
	_cancel_npc_store()
	worker_career.fold()
	orders.fold()
	ready_ = false
	if _cash.get_parent(): _cash.get_parent().remove_child(_cash)
	tool.free_hands()
	if fork and fork.rider: fork.release()
	workers.clear()
	_crew_stock.clear()
	_crew_panel = null
	_crew_order = null
	nozzle_spots.clear()
	_leaves.clear()
	_bay_boards.clear()
	_inside.clear()
	_daylights.clear()
	_tube_lights = null
	_belt_surface = null
	_rotors.clear()
	_drive_rotors.clear()
	_line_rollers.clear()
	_ceiling_spots.clear()
	_ceiling_fixture = null
	_ceiling_mat = null
	_status_lamps.clear()
	_cell_panel = null
	_cell_product = null
	chief.actor = null
	_inner.remove_child(_hum)
	_inner.queue_free()
	_inner = null
	machine = null
	fork = null
	_milk_receiver = null
	_milk_tanker = null
	_milk_panel = null
	_milk_hose = null

func _exit_tree() -> void:
	if _job>=0: WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	if not _hum.is_inside_tree(): _hum.queue_free()

func _dress(i: int) -> Node3D:
	var a := Actor.new()
	a.gear = false
	a.look = _drawn.folk[i]
	a.long_hair = a.look.woman
	a.prepared = _drawn.cut[i]
	_inner.add_child(a)
	a.scale = Vector3.ONE*a.look.height
	return a

func _people() -> void:
	_chief(_dress(0),Vector3(17,F,-24.45),PI)
	if info.id=="C1" and _milk_market and _milk_market.active(player.life):
		load("res://脚本/乳品工友工资.gd").roster(self)
	for i in POSTS.size():
		var a := _dress(i+1)
		var q: Array = POSTS[i]
		a.position = q[0]
		var held := MeshInstance3D.new()
		held.name = "班组搬运件"
		held.position = Vector3(0,0.92,-0.43)
		held.hide()
		a.add_child(held)
		workers.append([a,q[0],q[1],held])
		var talk := Spot.make(a,Vector3.ZERO,Vector3(0.7,1.8,0.7),"",func() -> void:
			_said += 1
			crew.crew[i].chat = 2.0
			var words: String = crew.words(i,self)
			var person:Dictionary=load("res://脚本/乳品工友工资.gd").profile(self,i) if info.id=="C1" and _milk_market and _milk_market.active(player.life) else {}
			var label:String=person.get("name","工友（%s）"%Crew.ROLES[i])
			if not person.is_empty():
				var lives=load("res://脚本/NPC人生接入.gd")
				lives.encounter(player.life,person,world.day_night.date,String(name),"一起聊生产", "同事" if post.row().on else "")
			post.say("%s：%s。%s"%[label,words,info.chat[(_said+i)%info.chat.size()]],5.5))
		talk.words = func() -> String:
			var person:Dictionary=load("res://脚本/乳品工友工资.gd").profile(self,i) if info.id=="C1" and _milk_market and _milk_market.active(player.life) else {}
			return "跟%s说话 · %s"%[person.get("name",Crew.ROLES[i]+"工友"),crew.words(i,self)]

func _setup_milk_receiver() -> void:
	_milk_receiver = _dress(6)
	_milk_receiver.name = "接奶工友"
	_milk_receiver.position = MILK_WALL
	_milk_receiver.hide()
	_milk_tanker = Hall.tanker()
	_milk_tanker.position = Vector3(25.4,F,-27.1)
	_inner.add_child(_milk_tanker)
	_milk_tanker.hide()
	# 与玩家接罐活相同的墙边接奶装置和柔性软管，在工友真正连接后显示。
	var s := Shaper.quick()
	s.box(0,0,-0.9,0.12,1.5,0.9,Shaper.PAINT,Color("e4e6e3"))
	s.tube(Vector3(0.1,0.7,0),Vector3(0.22,0.7,0),0.14,0.14,18,Shaper.PAINT,Color("d2261c"),true)
	_milk_panel = s.build("工友接奶口")
	_milk_panel.position = Vector3(22.13,F+0.5,-33.4)
	_inner.add_child(_milk_panel)
	_milk_panel.hide()
	s = Shaper.quick()
	var pts := []
	for k in 9:
		var t := k/8.0
		pts.append(Vector3(22.3,F+0.8,-33.9).lerp(Work.Tank.PORT,t)-Vector3.UP*sin(t*PI)*0.55)
	s.path(pts,0.05,8,Shaper.GLOSS,Color("e9ecea"))
	_milk_hose = MeshInstance3D.new()
	_milk_hose.mesh = s.mesh()
	_inner.add_child(_milk_hose)
	_milk_hose.hide()

func _cancel_milk_receiver() -> void:
	_milk_run = []
	_milk_phase = 0
	_milk_wait = 0
	_milk_probe = 0
	for n in [_milk_receiver,_milk_tanker,_milk_panel,_milk_hose]:
		if is_instance_valid(n): n.hide()

func _tick_milk_receiver(dt: float) -> void:
	if not _farm_supply or not is_instance_valid(_milk_receiver): return
	if post.piece is Work.Tank or not open_now() or not running or outage:
		_cancel_milk_receiver()
		return
	var now: float = world.day_night.date*24.0+world.day_night.hour
	if _milk_run.is_empty():
		_milk_probe -= dt
		if _milk_probe>0: return
		_milk_probe = 0.5
		var run: Array = _farm_api.milk_at_gate(player.life,now)
		# 老档三元记录仍由玩家处理；只处理真正已到站的统一账货车。
		if run.size()!=4 or now<run[0]+0.2: return
		_milk_run = run
		_milk_phase = 0
		_milk_wait = 0
		_milk_receiver.position = MILK_WALL
		for n in [_milk_receiver,_milk_tanker,_milk_panel]: n.show()
	var goal := MILK_REAR if _milk_phase in [0,2] else MILK_WALL
	var pos: Vector3 = _milk_receiver.position
	var d := goal-pos
	if d.length()>0.04:
		var next := pos.move_toward(goal,dt*1.25)
		var me := to_local(player.global_position)
		if absf(me.y-F)<1.5 and next.distance_to(me)<0.80: return
		_milk_receiver.position = next
		_milk_walk += dt*7.6
		_milk_receiver.pose(atan2(-d.x,-d.z),0,_milk_walk,false,false,false,false,false,Vector3(0,0,-1.25))
		return
	var action: Vector3 = Work.Tank.PORT if _milk_phase in [0,2] else Work.Tank.HOOK
	d = action-pos
	_milk_receiver.pose(atan2(-d.x,-d.z),0,_milk_walk,false,false,true)
	var wiggle := sin(Time.get_ticks_msec()*0.005)*0.07
	_milk_receiver.reach(0,Vector3(-0.22,1.02+wiggle,-0.44))
	_milk_receiver.reach(1,Vector3(0.22,1.02-wiggle,-0.44))
	_milk_wait += dt
	# 工友必须在墙边停留完整模拟灌装时间，未完成走开/停机/玩家领活则无入账。
	if _milk_wait < (12.0 if _milk_phase==1 else 1.1): return
	_milk_wait = 0
	match _milk_phase:
		0: _milk_hose.show()
		2: _milk_hose.hide()
		3:
			_farm_api.milk_taken(player.life,_milk_run,now)
			_cancel_milk_receiver()
			return
	_milk_phase += 1

func _marks() -> void:
	var tint: Color = info.tint
	_word(info.slogan,Vector3(-7,3.25,-49.54),0.57,WHITE,0,_inner).visibility_range_end = 60
	var zone_names := Space.titles(info.make)
	for i in 3:
		var x: float = SceneArt.ZONES[i]
		_word("%02d   %s"%[i+1,zone_names[i]],Vector3(x,4.12,-33.71),0.34,Color("f2f0df"),0,_inner)
		_word("%02d   %s"%[i+1,zone_names[i]],Vector3(x,4.12,-33.93),0.34,Color("f2f0df"),PI,_inner)
	for i in 3:
		_word(["生产区参观","安全操作","原料至成品"][i],Vector3(-19.0+i*5.0,3.01,-25.797),0.15,Color("e9eee7"),0,_inner)
	_word("库　房",Vector3(8.13,4.7,-42.5),0.5,tint,PI/2,_inner)
	_word("库房往里",Vector3(7.87,4.7,-42.5),0.5,tint,-PI/2,_inner)
	_word("更衣室",Vector3(0.9,2.7,-23.4),0.22,DARK,-PI/2,_inner)
	_word("参观廊",Vector3(-4.9,2.7,-23.5),0.22,DARK,PI/2,_inner)
	_word("换好工服　洗手　再进车间",Vector3(-2,2.75,-25.88),0.2,DARK,0,_inner)
	_word("次品",Vector3(-3,F+0.35,Hall.LINE+1.21),0.2,WHITE,0,_inner)
	for i in 4:
		var x := 10.25+i*2.82
		_word("A - 0%d"%(i+1),Vector3(x,3.88,-49.04),0.27,WHITE,0,_inner)
		_word("B - 0%d"%(i+1),Vector3(x,3.88,-27.53),0.27,WHITE,PI,_inner)
	_word("装 车 口",Vector3(21.51,4.14,-42),0.46,WHITE,-PI/2,_inner)
	_word(Art.palette(info.make)[7],Vector3(-12.4,2.71,Hall.LINE+1.16),0.17,WHITE,0,_inner)
	_word("抽 样 检 验",Vector3(-3.35,2.35,-47.66),0.24,info.tint,0,_inner)
	for q in [[Art.SAMPLE,"待测"],[Art.CHECK,"读数"],[Art.PASS,"合格"],[Art.REJECT,"待复核"]]:
		_word(q[1],q[0]+Vector3(0,-0.185,0.51),0.105,Color("e8e9e4"),0,_inner)
	_word("操作区　请勿堆料",Vector3(-17,3.2,-26.14),0.30,info.tint,PI,_inner)
	if info.make=="药板":
		_word("洁净区域　隔窗观察",Vector3(3.75,3.28,-46.58),0.21,info.tint,0,_inner)
	_board = _word("",Vector3(12.9,1.98,-25.85),0.17,DARK,0,_inner)
	var board := Shaper.quick()
	board.box(14.73,1.16,-25.89,17.47,2.30,-25.855,Shaper.INDUSTRIAL_STEEL,Color("87969b"))
	board.box(14.78,1.21,-25.854,17.42,2.25,-25.85,Shaper.INDUSTRIAL_POLYMER,Color("f2f4ed"))
	_inner.add_child(board.build("班组交接看板"))
	_crew_panel = _word("",Vector3(16.1,1.70,-25.83),0.108 if crew.managed() else 0.135,DARK,0,_inner)
	_crew_order = Spot.make(_inner,Vector3(16.1,F+0.8,-25.62),Vector3(2.4,1.2,0.16),"",_request_handoff)
	_crew_order.words = func() -> String:
		if post.duty and post.piece==null and crew.can_handoff(self): return "接班组的成品交接活（两箱）"
		return "查看班组生产进度"
	for i in 4:
		var m := MeshInstance3D.new()
		m.mesh = Hall.carton(info.tint)
		m.position = Hall.OUTLET+Vector3(-0.32+0.64*(i%2),0.04+0.42*(i/2),0)
		m.scale = Vector3.ONE*0.86
		m.hide()
		_inner.add_child(m)
		_crew_stock.append(m)
	var locker := Spot.make(_inner,Vector3(4.4,F,-25.6),Vector3(6,1.9,0.6),"",post.locker)
	locker.words = post.locker_words
	var box := Spot.make(_inner,Vector3(7.75,F+1.05,-36.05),Vector3(0.4,0.9,0.8),"",func() -> void:
		if outage:
			power(true)
			post.say("闸推上去了，灯一排排亮起来"))
	box.words = func() -> String: return "把跳了的闸推上去" if outage else "电闸箱"

func _moving() -> void:
	# 风淋门
	_gate_body = Spot.make(_inner,DOOR+Vector3(0,0,0),Vector3(2.4,2.35,0.16),"",func() -> void: post.say(_door_words()))
	_gate_body.words = _door_words
	for side: float in [-1,1]:
		var s := Shaper.quick()
		s.glass(Vector3(-0.6,0,0),Vector3(0.6,0,0),Vector3(0.6,2.34,0),Vector3(-0.6,2.34,0),Vector3.BACK)
		for q in [[-0.6,0,0.6,0.06],[-0.6,2.28,0.6,2.34],[-0.6,0,-0.55,2.34],[0.55,0,0.6,2.34],[-0.6,1.0,0.6,1.05]]: s.box(q[0],q[1],-0.03,q[2],q[3],0.03,Shaper.CHROME,STEEL)
		var leaf := s.build("风淋门")
		_inner.add_child(leaf)
		leaf.position = DOOR+Vector3(side*0.6,0,0)
		_leaves.append(leaf)
	# 皮带上一直在走的货
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Hall.piece(info.make)
	mm.instance_count = 16
	_goods = MultiMeshInstance3D.new()
	_goods.multimesh = mm
	_goods.visibility_range_end = 70
	_inner.add_child(_goods)
	# 主机的表、灯、四个嘴
	var p: Vector3 = Hall.PANEL
	var dial := Shaper.quick()
	dial.tube(Vector3(0,0,-0.018),Vector3(0,0,0.018),0.265,0.265,32,Shaper.INDUSTRIAL_STEEL,STEEL,true)
	dial.tube(Vector3(0,0,0),Vector3(0,0,0.02),0.24,0.24,32,Shaper.INDUSTRIAL_POLYMER,Color("ebece5"),true)
	for j in 33:
		var a := lerpf(-2.0,2.0,j/32.0)
		dial.push(Transform3D(Basis(Vector3.BACK,-a),Vector3.ZERO))
		dial.box(-0.003,0.21,0.021,0.003,0.23 if j%4==0 else 0.223,0.025,Shaper.PLAIN,DARK)
		dial.pop()
	for k in 9:
		var a := lerpf(-2.0,2.0,k/8.0)
		var c := Color("2e9a55") if k in [3,4,5] else Color("d23a2c") if k in [0,1,7,8] else Color("d9a52e")
		dial.push(Transform3D(Basis(Vector3.BACK,-a),Vector3.ZERO))
		dial.box(-0.03,0.16,0.02,0.03,0.215,0.024,Shaper.PLAIN,c)
		dial.pop()
	var face := dial.build("表盘")
	_inner.add_child(face)
	face.position = p+Vector3(0,1.55,-0.1)
	_needle = Node3D.new()
	var hand := MeshInstance3D.new()
	var s2 := Shaper.quick()
	s2.box(-0.01,-0.03,0.026,0.01,0.17,0.03,Shaper.PLAIN,Color("1c1d1f"))
	hand.mesh = s2.mesh()
	_needle.add_child(hand)
	face.add_child(_needle)
	_bulb = _ball(p+Vector3(0,2.0,-0.15),0.09)
	if info.has("gauge"): _word(info.gauge[0],p+Vector3(0,1.17,-0.09),0.11,DARK,0,_inner)
	var stop_ := Spot.make(_inner,p+Vector3(0,0.75,0),Vector3(0.7,0.5,0.4),"",func() -> void:
		if post.piece is Work.Gauge: post.piece.button())
	stop_.words = func() -> String:
		if post.piece is Work.Gauge: return post.piece.button_words()
		return "主机的控制台"
	s2 = Shaper.quick()
	s2.tube(Vector3(-0.12,0.95,0),Vector3(-0.12,1.0,0),0.07,0.07,16,Shaper.GLOSS,Color("d2261c"),true)
	s2.tube(Vector3(0.12,0.95,0),Vector3(0.12,0.99,0),0.05,0.05,16,Shaper.GLOSS,Color("2e9a55"),true)
	var knobs := s2.build("按钮")
	knobs.position = p
	_inner.add_child(knobs)
	for i in 4:
		s2 = Shaper.quick()
		s2.lathe(Vector3.ZERO,[[0.02,0],[0.047,0.06],[0.06,0.10],[0.06,0.29],[0.078,0.31],[0.09,0.33],[0.09,0.42],[0,0.42]],24,Shaper.INDUSTRIAL_STEEL,Color("aebbc1"))
		for yy: float in [0.105,0.28]:
			s2.lathe(Vector3(0,yy,0),[[0.063,0],[0.068,0.009],[0.063,0.021]],20,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.21))
		if info.make in ["奶","药板"]:
			s2.lathe(Vector3(0,0.0,0),[[0.025,0],[0.025,0.045],[0.020,0.045],[0.020,0]],20,Shaper.INDUSTRIAL_STEEL,STEEL)
		elif info.make in ["月饼","砌块"]:
			Entity.bevel(s2,Vector3(0,0.05,0),Vector3(0.16,0.08,0.15),0.009,Shaper.INDUSTRIAL_STEEL,STEEL)
		elif info.make=="毛衣":
			s2.tube(Vector3(0,0.04,0),Vector3(0,-0.05,0),0.006,0.003,8,Shaper.INDUSTRIAL_STEEL,STEEL,true)
		var n := s2.build("嘴")
		_inner.add_child(n)
		n.position = Vector3(Hall.NOZZLES[i],F+1.5,Hall.LINE)
		var sp := Spot.make(_inner,Vector3(Hall.NOZZLES[i],F+1.3,Hall.LINE+0.1),Vector3(0.5,0.75,0.6),"",Callable())
		sp.action = func() -> void:
			if post.piece is Work.Gauge: post.piece.nozzle(i)
		sp.words = func() -> String: return post.piece.nozzle_words(i) if post.piece is Work.Gauge else "主机的%s"%(info.gauge[1] if info.has("gauge") else "机头")
		nozzle_spots.append(sp)
	_drip = _ball(Vector3.ZERO,0.05)
	_drip.hide()
	# 当中那台机台归玩家，两边的工友在用
	for i in 3:
		var x: float = Hall.BENCHES[i]
		var b := MeshInstance3D.new()
		b.mesh = Hall.blank(info.make)
		b.position = Vector3(x,F+0.95,Hall.BENCH_Z+0.05)
		b.name = "料%d"%i
		_inner.add_child(b)
		if i==1:
			machine = Machine.new()
			machine.position = Vector3(x,F,Hall.BENCH_Z+0.05)
			_inner.add_child(machine)
			machine.setup(self,info.get("bench",["机台","料","到线","过了"]),Hall.tool(info.make))
		else:
			var t := MeshInstance3D.new()
			t.mesh = Hall.tool(info.make)
			t.position = Vector3(x,F+0.93,Hall.BENCH_Z+0.05)
			t.name = "刀%d"%i
			_inner.add_child(t)
	# 栈板、库位、叉车
	pallet = _new_pallet()
	for i in 3:
		var full := _new_pallet()
		full.position = Hall.BAYS[i]
		_fill(full,_bay_real[i] if crew.milk_line() and _bay_real[i]>0 else FULL)
		full.visible = bays[i]
		_bay_boards.append(full)
		_word("%d 号位"%(i+1),Hall.BAYS[i]+Vector3(1.4,0.02,0),0.4,Color("e9b93a"),-PI/2,_inner).rotation.x = -PI/2
	_fill(pallet,stack)
	fork = Lift.make(info.tint.lightened(0.1))
	fork.transform = PARK
	_inner.add_child(fork)
	fork.initial_transform = PARK
	fork.allowed = func() -> String:
		if not post.duty: return "叉车是厂里的，上着班才能开"
		return "" if post.piece is Work.Drive else "%s：派到你再开叉车"%boss
	for q in [Vector3(-16,5.6,-31),Vector3(-4,5.6,-31),Vector3(-16,5.6,-44),Vector3(-3,5.6,-44),Vector3(15,5.6,-39)]: _light(q,15,0.64)
	for q in [Vector3(-13,2.9,-23),Vector3(-2,2.9,-23),Vector3(5.5,2.9,-23),Vector3(16,2.9,-22.4)]: _light(q,7,1.1)
	_hum.stream = load("res://资源/声音/engine.wav")
	_hum.volume_db = -26
	_hum.pitch_scale = 0.6
	_hum.max_distance = 45
	_hum.position = Vector3(-12,2,Hall.LINE)
	_inner.add_child(_hum)

func _cell_setup() -> void:
	var spec := Cell.data(info.make)
	_word(spec.cell,Vector3(-18.46,3.15,-43.344),0.24,WHITE,0,_inner)
	_cell_panel = _word("",Vector3(-19.85,2.23,-43.55),0.14,Color("e0f6eb"),0,_inner)
	for q in [[Cell.LEFT,spec.names[0]],[Cell.RIGHT,spec.names[1]],[Cell.JIG,"合装台"],[Cell.OUT,"出件格"]]:
		_word(q[1],Vector3(q[0].x,F+0.81,-42.479),0.13,WHITE,0,_inner)
	_word("成品交接",Vector3(-16.08,1.88,-43.60),0.18,WHITE,0,_inner)
	_cell_product = MeshInstance3D.new()
	_cell_product.position = Cell.OUT+Vector3(0,0.05,0)
	_inner.add_child(_cell_product)
	if cell_variant>=0: _cell_product.mesh = Cell.mesh(info.make,-1,cell_variant)
	else: _cell_product.hide()
	_task_light(Vector3(-18.2,2.70,-43.0),4.0,0.80,49.0,true)
	_cell_idle()

func _cell_idle() -> void:
	if is_instance_valid(_cell_panel):
		_cell_panel.text = "%s\n累计出件 %d  退料 %d"%[Cell.data(info.make).cell,cell_done,cell_mistakes]

func _cell_finished(variant: int) -> void:
	cell_done += 1
	cell_variant = variant
	if is_instance_valid(_cell_product):
		_cell_product.mesh = Cell.mesh(info.make,-1,variant)
		_cell_product.show()
	_cell_idle()

func _industrial_motion() -> void:
	_inner.add_child(Entity.contact_layer())
	_ceiling_lighting()
	_moving_rollers()
	for q in [Vector3(-18,6.35,-39),Vector3(-4,6.35,-39),Vector3(15,6.35,-35)]:
		var s := Shaper.quick()
		s.lathe(Vector3.ZERO,[[0.18,-0.1],[0.18,0.15],[0,0.15]],18,Shaper.METAL,DARK)
		for i in 4:
			s.push(Transform3D(Basis(Vector3.UP,i*PI/2.0),Vector3.ZERO))
			s.box(0.13,-0.04,-0.11,0.86,0.018,0.13,Shaper.SATIN_STEEL,STEEL)
			s.pop()
		var fan := s.build("运转风扇")
		_inner.add_child(fan)
		fan.position = q
		_rotors.append(fan)
	# 可见的皮带侧驱动轮，沿已有设备外缘转动，不提供新的交互。
	for x: float in [-17.6,-8.1,3.55]:
		var s := Shaper.quick()
		s.lathe(Vector3.ZERO,[[0.09,0],[0.19,0],[0.19,0.045],[0.09,0.045]],24,Shaper.INDUSTRIAL_STEEL,Color("7d8a90"))
		s.lathe(Vector3.ZERO,[[0.075,-0.015],[0.075,0.065],[0.060,0.078],[0,0.078]],24,Shaper.INDUSTRIAL_PAINT,DARK)
		for i in 6:
			s.push(Transform3D(Basis(Vector3.UP,i*TAU/6.0),Vector3.ZERO))
			Entity.bevel(s,Vector3(0.127,0.049,0),Vector3(0.090,0.034,0.027),0.005,Shaper.INDUSTRIAL_STEEL,STEEL)
			s.pop()
		var wheel := s.build("皮带驱动轮")
		_inner.add_child(wheel)
		wheel.position = Vector3(x,0.68,Hall.LINE+0.53)
		wheel.rotation.x = PI/2.0
		_drive_rotors.append(wheel)
	for q in [Vector3(-14.5,3.0,Hall.LINE+0.84),Vector3(-3.9,2.24,-47.67)]:
		_status_lamps.append(_ball(q,0.075))
	_task_light(Vector3(-12.4,3.24,Hall.LINE+1.42),5.0,1.65,55.0,true)
	_task_light(Vector3(-3.35,2.6,-47.1),4.3,0.78,54.0,false)
	_task_light(Vector3(-12,2.65,-46.65),4.3,0.85,46.0,false)

## 发光灯具和投光分开；灯罩网格一次合批，电闸/下班时实际熄灭。
## 顶灯只给原车间，少量近距离真实阴影，不打开全地图阴影。
func _ceiling_lighting() -> void:
	_ceiling_mat = StandardMaterial3D.new()
	_ceiling_mat.albedo_color = Color("d8dfdd")
	_ceiling_mat.roughness = 0.60
	_ceiling_mat.emission_enabled = true
	_ceiling_mat.emission = Art.palette(info.make)[6]
	_ceiling_mat.emission_energy_multiplier = 1.35
	var lens := BoxMesh.new()
	lens.size = Vector3(2.34,0.052,0.38)
	lens.material = _ceiling_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lens
	mm.instance_count = 15
	var n := 0
	for z: float in [-47.8,-40.0,-31.4]:
		for x: float in [-17,-9,-1,12,18]:
			mm.set_instance_transform(n,Transform3D(Basis.IDENTITY,Vector3(x,6.535,z)))
			n += 1
	_ceiling_fixture = MultiMeshInstance3D.new()
	_ceiling_fixture.name = "车间联动灯带"
	_ceiling_fixture.multimesh = mm
	_ceiling_fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ceiling_fixture.visibility_range_end = 75.0
	_inner.add_child(_ceiling_fixture)
	for z: float in [-47.8,-40.0,-31.4]:
		for x: float in [-17,-1]:
			_ceiling_spot(Vector3(x,6.48,z),x==-17 and z==-40.0 or x==-1 and z==-31.4)
	_ceiling_spot(Vector3(12,6.48,-47.8),true)
	_ceiling_spot(Vector3(18,6.48,-31.4),false)

func _ceiling_spot(at: Vector3,shadows: bool) -> void:
	var l := SpotLight3D.new()
	l.name = "车间垂直配光"
	l.position = at
	l.rotation.x = -PI/2.0
	l.spot_range = 12.2
	l.spot_angle = 56.0
	l.spot_attenuation = 0.90
	l.spot_angle_attenuation = 1.25
	l.light_color = Art.palette(info.make)[6]
	l.light_energy = 1.9
	l.shadow_enabled = shadows
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	l.distance_fade_length = 25.0
	l.distance_fade_shadow = 20.0
	_inner.add_child(l)
	_ceiling_spots.append(l)

func _set_ceiling(on: bool,sun: float) -> void:
	if not is_instance_valid(_ceiling_mat): return
	_ceiling_mat.albedo_color = Color("e0e5e2") if on else Color("838d8e")
	_ceiling_mat.emission_enabled = on
	_ceiling_mat.emission_energy_multiplier = 1.55 if on else 0.0
	for l in _ceiling_spots:
		l.visible = on
		l.light_energy = lerpf(3.4,1.65,sun)

## 局部真实滚筒，与原来的输送方向/停电状态相同；静态美术中不重复这七个位置。
func _moving_rollers() -> void:
	var s := Shaper.quick()
	s.tube(Vector3(0,-0.32,0),Vector3(0,0.32,0),0.027,0.027,24,Shaper.INDUSTRIAL_STEEL,Color("747f83"),true)
	for i in 6:
		var a := i*TAU/6.0
		s.tube(Vector3(0.027*cos(a),-0.30,0.027*sin(a)),Vector3(0.027*cos(a),0.30,0.027*sin(a)),0.0018,0.0018,6,Shaper.INDUSTRIAL_POLYMER,Color("30383b"))
	var mesh := s.mesh()
	for i in range(20,27):
		var m := MeshInstance3D.new()
		m.name = "生产线实际转辊"
		m.mesh = mesh
		m.position = Vector3(-18.8+i*0.485,F+Hall.TOP-0.025,Hall.LINE)
		m.rotation.x = PI/2.0
		_inner.add_child(m)
		_line_rollers.append(m)

## 高窗日光是独立美术补光，不参加电闸、岗位或任务状态。
func _window_fill() -> void:
	var theme := SceneArt.profile(info.make)
	for q in [Vector3(-20.2,5.35,-43.6),Vector3(-8.0,5.25,-48.2),Vector3(15.5,5.35,-47.5)]:
		var l := OmniLight3D.new()
		l.position = q
		l.omni_range = 10.0
		l.omni_attenuation = 1.3
		l.light_color = theme.day
		l.light_energy = 0.48
		l.distance_fade_enabled = true
		l.distance_fade_begin = 65
		l.distance_fade_length = 15
		_inner.add_child(l)
		_daylights.append(l)

## 定向工作灯，电闸同原车间灯；只在近处保留合装台与主机两组真实阴影，避免全厂大量阴影灯。
func _task_light(at: Vector3, reach: float, power_: float, angle: float, shadows: bool) -> void:
	var l := SpotLight3D.new()
	l.position = at
	l.rotation.x = -PI/2.0
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_attenuation = 1.10
	l.spot_angle_attenuation = 1.4
	l.light_color = Art.palette(info.make)[6]
	l.light_energy = power_
	l.shadow_enabled = shadows
	l.distance_fade_enabled = true
	l.distance_fade_begin = 35.0
	l.distance_fade_length = 15.0
	l.distance_fade_shadow = 12.0
	_inner.add_child(l)
	_inside.append(l)

func _light(at: Vector3, reach: float, power_: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = power_
	l.omni_attenuation = 0.62 if reach>=10 else 1.12
	l.light_color = Art.palette(info.make)[6]
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70
	l.distance_fade_length = 20
	_inner.add_child(l)
	_inside.append(l)

func _ball(at: Vector3, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = r
	b.height = r*2
	b.radial_segments = 16
	b.rings = 8
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	b.material = m
	mi.mesh = b
	mi.position = at
	_inner.add_child(mi)
	return mi

static func _tone(mi: MeshInstance3D, c: Color, glow: float) -> void:
	var m: StandardMaterial3D = mi.mesh.material
	m.albedo_color = c
	m.emission = c
	m.emission_energy_multiplier = glow

func _new_pallet() -> Node3D:
	var n := Node3D.new()
	var base := MeshInstance3D.new()
	base.mesh = Hall.pallet()
	n.add_child(base)
	for i in FULL:
		var c := MeshInstance3D.new()
		c.mesh = Hall.carton(info.tint)
		c.position = Vector3(-0.27+(i%2)*0.54,0.14+(i/4)*0.3,-0.2+(i/2%2)*0.4)
		c.hide()
		n.add_child(c)
	_inner.add_child(n)
	n.position = Hall.PALLET
	return n

func _fill(p: Node3D, n: int) -> void:
	for i in FULL: p.get_child(i+1).visible = i<n

# ───────── 门、电 ─────────
func open_now() -> bool: return world.day_night.hour>=OPEN.x and world.day_night.hour<OPEN.y
func inside(p: Vector3) -> bool: return absf(p.x)<22 and p.z<-26 and p.z>-50 and p.y<Hall.H
func may_enter() -> bool: return guest or post.duty or post.trying or inside(to_local(player.global_position))

func _door_words() -> String:
	if not open_now(): return "车间下班了，早上七点开"
	return "没换工服进不了车间。想看看就走左手边参观廊"

func power(on: bool) -> void:
	outage = not on
	running = on
	for l in _inside: l.visible = on and open_now()
	if _tube_lights: _tube_lights.visible = on and open_now()
	if world: _set_ceiling(on and open_now(),maxf(0.0,sin((world.day_night.hour-6.0)*PI/12.0)))

# ───────── 派活 ─────────
func geared(on: bool) -> void:
	if on or not ready_: return
	tool.free_hands()
	if fork.rider: fork.release()

func _request_handoff() -> void:
	if not post.duty:
		post.say("班组生产记录："+crew.status(),6)
	elif post.piece:
		post.say("手上的活忙完再交接。"+crew.status(),6)
	elif not crew.can_handoff(self):
		post.say("等两箱成品齐、栈板有空位再来。"+crew.status(),6)
	elif hands_full():
		post.say("先把手上的东西放下。")
	else:
		_last = "交接"
		post._start(_make("交接"))

func _make(kind: String) -> Work.Task:
	_cancel_npc_store()
	if kind=="接罐": _cancel_milk_receiver()
	var p: Work.Task = {"上料":Work.Feed,"盯机":Work.Gauge,"挑":Work.Sort,"机台":Work.Bench,"刷":Work.Coat,"码":Work.Pack,"叉车":Work.Drive,"接罐":Work.Tank,"抽检":Work.Inspect,"合装":Work.Assembly,"交接":Work.Handoff}[kind].new()
	p.unit = self
	p.kind = kind
	return p

func trial() -> Work.Task:
	return _make(info.work[0]) if ready_ else null

func next_piece() -> Work.Task:
	if not ready_ or worker_career.hold_assignment(): return null
	if not is_instance_valid(player.spare) or player.spare==tool:
		if crew.milk_line():
			var trained_milk:bool=post.row().count>=Table.LEARN
			if stageable() and trained_milk and next_bay()>=0:return _make("叉车")
			if crew.can_handoff(self):return _make("交接")
			if crew.commercial.boxes>0 and stack<FULL:return _make("码")
			var now:float=world.day_night.date*24.+world.day_night.hour
			if trained_milk and _farm_supply and not _milk_run.size() and not _farm_api.milk_at_gate(player.life,now).is_empty():return _make("接罐")
			if not crew.milk_process_allowed():
				var reason:=crew.milk_reason()
				if reason!=_milk_work_notice:post.say(reason+"；在岗底薪照旧，等真货和来奶。",5)
				_milk_work_notice=reason
				return null
			if _milk_work_notice!="":post.say("签收来奶或库位已恢复，重新派实际生产活。",5)
			_milk_work_notice=""
		var trained: bool = post.row().count>=Table.LEARN
		var pool: Array = info.work.filter(func(k):
			return k!=_last and k!="叉车" and (k!="接罐" or trained) and (k!="码" or stack<FULL) and (not crew.milk_line() or k not in ["接罐","码"]))
		if stack>=FULL and trained and next_bay()>=0: _last = "叉车"   # 各厂都能为满板派库房活
		elif _last!="交接" and post.row().count>0 and int(post.row().count)%4==3 and crew.can_handoff(self): _last = "交接"
		else: _last = pool[post.row().count%pool.size()]
		return _make(_last)
	return null

# 原 岗位._settle 实际领到的工资才记企业支出；原结薪仍唯一给玩家入账。
func worker_paid(sum:int)->void:
	if sum>0 and crew.milk_line() and _milk_market and _milk_market.active(player.life):
		_milk_market.external_pay(player.life,"factory",sum,"wage")

func boss_near() -> bool: return ready_ and is_instance_valid(chief.actor) and super()

func _idle(a: Node3D, t: float) -> void:   # 翻生产单
	a.head.rotation.x = -0.35
	a.reach(0,Vector3(-0.14,0.98,-0.4))
	a.reach(1,Vector3(0.12+0.05*sin(t*1.7),1.0,-0.42))

# ───────── 库位和装车 ─────────
func _save_supply() -> void:
	if not crew.managed(): return
	var r := {"raw":crew.raw,"wip":crew.wip,"passed":crew.passed+crew.order_reserved,"boxes":crew.boxes+crew.reserved+crew.npc_box,"stack":stack,
		"real":{"wip":crew.commercial.wip,"passed":crew.commercial.passed+crew.commercial.order,"boxes":crew.commercial.boxes+crew.commercial.reserved+crew.commercial.npc,"stack":crew.commercial.stack},
		"bays":bays.duplicate(),"bay_real":_bay_real.duplicate()}
	if SupplyState.valid({crew.site:r}): player.life.data.get_or_add("trade",{}).get_or_add("factory_supply",{})[crew.site] = r
func _load_supply() -> void:
	if not crew.managed(): return
	var trade_data: Dictionary = player.life.data.get_or_add("trade",{})
	if is_same(_supply_trade,trade_data): return
	var previous := _supply_trade!=null
	_supply_trade = trade_data
	var saved: Variant = trade_data.get("factory_supply",{})
	if not SupplyState.valid(saved): return
	var r: Dictionary = saved.get(crew.site,{})
	if r.is_empty() and not previous: return
	_cancel_npc_store()
	_background_bay = -1
	_background_wait = 0
	if ready_:
		if post.piece: post._put_down()
		orders.reset()
	crew.raw = r.get("raw",3)
	crew.wip = r.get("wip",0)
	crew.passed = r.get("passed",0)
	crew.boxes = r.get("boxes",0)
	crew.reserved = 0
	crew.npc_box = 0
	crew.order_reserved = 0
	for k in crew.commercial: crew.commercial[k] = int(r.get("real",{}).get(k,0))
	if crew.milk_line():
		crew.wip=crew.commercial.wip;crew.passed=crew.commercial.passed;crew.boxes=crew.commercial.boxes
	stack = r.get("stack",0)
	bays = r.get("bays",[false,false,false]).duplicate()
	_bay_real = r.get("bay_real",[0,0,0]).duplicate()
	crew.setup()
	if ready_:
		for i in 3:
			_bay_boards[i].visible = bays[i]
			if crew.milk_line() and _bay_real[i]>0:_fill(_bay_boards[i],_bay_real[i])
		_fill(pallet,stack)

func next_bay() -> int:
	if crew.managed() and not crew.can_store(): return -1
	for i in 3: if not bays[i]: return i
	return -1

# 短缺后的尾批可以实际叉运小栈板；不会为了凑满八箱补假货。
func stageable()->bool:
	return stack>=FULL or (crew.milk_line() and stack>0 and crew.commercial.stack>0 and ((crew._pending()==crew.commercial.stack and not crew.milk_process_allowed()) or _npc_bay>=0 or _background_bay>=0 or post.piece is Work.Drive))

func store(i: int) -> bool:
	if i<0 or i>=3 or bays[i] or not stageable(): return false
	var n: int = crew.commercial.stack
	if not crew.publish(world.day_night.date*24+floori(world.day_night.hour)): return false
	_bay_real[i] = n
	bays[i] = true
	if ready_:
		_fill(_bay_boards[i],stack)
		_bay_boards[i].show()
	stack = 0
	if ready_:
		pallet.transform = Transform3D(Basis.IDENTITY,Hall.PALLET)
		_fill(pallet,0)
	if ready_ and bays.count(true)==3 and (not crew.managed() or _bay_real==[0,0,0]): _leaving = 6.0
	if crew.managed(): _save_supply()
	return true

# 商业成品由供货车按已装运数量领取；原有任意目的地演示货车不发送同一批。
func _release_supply_bays() -> void:
	if not crew.managed(): return
	var waiting: int = crew.waiting()
	var staged := 0
	for count in _bay_real: staged += int(count)
	for i in 3:
		if not bays[i]: continue
		if _bay_real[i]>0 and waiting<=staged-int(_bay_real[i]):
			staged -= int(_bay_real[i])
			_bay_real[i] = 0
			bays[i] = false
			if ready_: _bay_boards[i].hide()
		elif not ready_ and _bay_real[i]==0:
			# 演练货在离屏收搭时撤下，不承诺商业仓库存。
			bays[i] = false
# 满板由工友沿原叉车通道运入仓。玩家当班、挡路或停线时等待/让行。
func _cancel_npc_store() -> void:
	if _npc_bay<0: return
	_npc_bay = -1
	_npc_stage = 0
	_npc_wait = 0
	if is_instance_valid(fork) and not fork.rider: fork.park(PARK)
	if is_instance_valid(pallet): pallet.transform = Transform3D(Basis.IDENTITY,Hall.PALLET)
func _background_store(dt: float) -> void:
	if not world.day_night.running: return
	if not open_now() or not running or outage or not stageable() or not crew.can_store() or post.duty or post.piece:
		_background_bay = -1
		_background_wait = 0
		return
	if _background_bay<0:
		_background_bay = next_bay()
		if _background_bay<0: return
		var dest: Vector3 = Hall.BAYS[_background_bay]
		# 原叉车通道实际距离、装卸时间；工序未完成时没有成品账。
		_background_wait = 1.0+(PARK.origin.distance_to(Hall.PALLET)+absf(dest.x-Hall.PALLET.x)+absf(dest.z-Hall.PALLET.z))/2.0
		return
	_background_wait -= dt
	if _background_wait<=0:
		store(_background_bay)
		_background_bay = -1

func _npc_clear(next: Vector3) -> bool:
	var me := to_local(player.global_position)
	return absf(me.y-F)>=2.0 or (Vector2(me.x,me.z)-Vector2(next.x,next.z)).length()>=2.0
func _npc_store(dt: float) -> void:
	if not crew.managed(): return
	if post.duty or post.trying or post.piece or fork.rider or outage or not running or not open_now():
		_cancel_npc_store()
		return
	if _npc_stage==3:
		var turn := Vector3(fork.position.x,F,PARK.origin.z)
		var goal := turn if absf(fork.position.z-PARK.origin.z)>0.06 else PARK.origin
		var next: Vector3 = fork.position.move_toward(goal,dt*2.0)
		if not _npc_clear(next): return
		fork.position = next
		if fork.position.distance_to(PARK.origin)<0.07: _cancel_npc_store()
		return
	if not stageable() or next_bay()<0 or (crew.commercial.stack==0 and not crew.raw_ready()):
		_cancel_npc_store()
		return
	if _npc_bay<0:
		_npc_bay = next_bay()
		_npc_stage = 1
	if _npc_stage==1:
		var at := Hall.PALLET-Vector3(Lift.FORK,0,0)
		var next: Vector3 = fork.position.move_toward(at,dt*2.0)
		if not _npc_clear(next): return
		fork.position = next
		if fork.position.distance_to(at)<0.07:
			_npc_stage = 2
			_npc_wait = 0.5
		return
	_npc_wait -= dt
	if _npc_wait>0: return
	var target: Vector3 = Hall.BAYS[_npc_bay]
	# 先沿纵深为 -42.5 的主通道走至库区，再横向移到黄框。
	var turn := Vector3(target.x,F,Hall.PALLET.z)
	var goal := turn if pallet.position.x<target.x-0.06 else target
	var next := pallet.position.move_toward(goal,dt*2.0)
	if not _npc_clear(next) or not _npc_clear(next-Vector3(Lift.FORK,0,0)): return
	pallet.position = next
	pallet.position.y = F+0.02
	fork.position = next-Vector3(Lift.FORK,0,0)
	if pallet.position.distance_to(target)<0.07 and store(_npc_bay):
		_npc_stage = 3

## 三板齐了：装车，真的开上马路
func _depart() -> void:
	if crew.managed() and _bay_real!=[0,0,0]: return
	if _on_road>0:
		_leaving = 6.0
		return
	if not is_instance_valid(truck):
		truck = Freight.new()
		world.add_child(truck)
		truck.prepare(world,hud)
	var at := func(v: Vector3) -> Vector3: return transform*v+world._city_at
	var from: Vector3 = at.call(gate)
	for k in 6:
		var to := Vector2(from.x,from.z)+Vector2.from_angle(k*TAU/6+0.3)*650
		if not truck.dispatch("货车",Vector2(from.x,from.z),to,WAY_OUT.map(at)): continue
		# 有的厂门口那条小街不在车流的路网里，路线会一步跳到老远的大路上，那样不能要
		if truck._routes["去"].pts[WAY_OUT.size()].distance_to(from)<45:
			_parked.hide()
			_parked.get_child(1).disabled = true
			_on_road = 0.01
		else: truck._drop()
		break
	if _on_road<=0:   # 自己沿门前的小街开走
		_trip = WAY_OUT+STREET
		_on_road = 0.01
	bays = [false,false,false]
	for b in _bay_boards: b.hide()
	shipped += 1
	var to_shop: Array = Table.SHOPS.get(name,[])
	if to_shop and not crew.managed():
		player.life.sync_shops(world.day_night)
		Shops.ship(player.life.data.shops,to_shop[0],to_shop[1],3*FULL,world.day_night.date*24+floori(world.day_night.hour))
		post.say("装车口：三板齐了，发车！　这车%s先到物流园，便利店下回补货就跟着送去"%to_shop[2],6)
	else: post.say("装车口：三板齐了，发车！　%s的%s货车开出了大门"%[name,"练习" if crew.managed() else ""])

func _tick_truck(dt: float) -> void:
	if _leaving>0:
		_leaving -= dt
		if _leaving<=0: _depart()
	if _on_road>0:
		_on_road += dt
		if _trip: _drive_off(dt)
		elif truck.arrived or _on_road>240:
			truck._drop()
			_trip = []
			_on_road = 0
			_parked.transform = TRUCK
			_parked.show()
			_parked.get_child(1).disabled = false

func _drive_off(dt: float) -> void:
	var me := to_local(player.global_position)
	var ahead: Vector3 = _parked.transform.basis*Vector3.FORWARD
	var gap := me-_parked.position
	var side := gap.dot(ahead)
	if side>0 and side<8 and (gap-ahead*side).length()<2 and absf(gap.y)<3: return   # 前头站着人，等他让开
	var to: Vector3 = _trip[0]
	var d := to-_parked.position
	_parked.position = _parked.position.move_toward(to,5.0*dt)
	if d.length()>0.3: _parked.rotation.y = lerp_angle(_parked.rotation.y,atan2(-d.x,-d.z),1-exp(-dt*3))
	if d.length()<0.4: _trip.pop_front()
	if _trip.is_empty():   # 拐过街角看不见了，过一会儿再回来
		_parked.hide()
		_parked.get_child(1).disabled = true
		_on_road = 180.0

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var far := Vector2(here.x,here.z+35).length() if world.in_city else INF
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		post.remind()
		_load_supply()
		if _farm_supply:
			var now: float = world.day_night.date*24.0+world.day_night.hour
			_farm_api.milk_arrivals(player.life,now,far>=AWAKE and not post.piece is Work.Tank)
		if crew.managed():
			_release_supply_bays()
			if not ready_ and far>=AWAKE and _job<0 and world.day_night.running:
				crew.background_tick(self,0.5)
				_background_store(0.5)
			if world.day_night.running: _save_supply()
		if ready_: _refresh()
	if not ready_:
		if _job>=0:
			if WorkerThreadPool.is_task_completed(_job): _arrive()
		elif far<AWAKE: _begin()
		return
	if far>AWAKE*1.35 and not post.duty and not post.piece and _leaving<=0:
		_fold()
		return
	_tick_truck(dt)
	# 沿原墙体收卷，保持门口碰撞和货车调度不变。
	var height := 0.0 if _on_road>0 else 3.3
	if not is_equal_approx(_shutter.position.y,height):
		_shutter.position.y = move_toward(_shutter.position.y,height,dt*2.1)
		_shutter.visible = not is_equal_approx(_shutter.position.y,3.3)
	if far>60 and post.piece is Work.Coat: post.piece.put_back()   # 一下子去了别处，岗位.gd 这时不叫 tick 了
	if far>AWAKE: return
	_tick_chief(dt)
	_tick_milk_receiver(dt)
	var ok := may_enter() and (open_now() or inside(here))
	_gate_body.collision_layer = 0 if ok else 3
	var gap := 0.62 if ok and here.distance_to(DOOR)<3.2 or kin_at.distance_to(DOOR)<2.6 else 0.0
	for i in 2: _leaves[i].position.x = move_toward(_leaves[i].position.x,DOOR.x+(i*2-1)*(0.6+gap*1.75),dt*2.6)
	if running and open_now() and (not crew.milk_line() or crew.milk_process_allowed() or crew.commercial.wip>0):
		_belt = fposmod(_belt+dt*0.55,0.9)
		_belt_surface.set_shader_parameter("offset",_belt)
		for i in 16:
			var x := -10.3+i*0.9+_belt
			_goods.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*1.35),Vector3(x,F+Hall.TOP,Hall.LINE)))
	_goods.visible = not post.piece is Work.Sort and (not crew.milk_line() or crew.milk_process_allowed() or crew.commercial.wip>0)
	_needle.rotation.z = -lerpf(-2.0,2.0,clampf(level+0.012*sin(Time.get_ticks_msec()*0.006),0,1))
	_drip.visible = stuck>=0
	if stuck>=0: _drip.position = Vector3(Hall.NOZZLES[stuck],F+1.48-0.5*fposmod(Time.get_ticks_msec()*0.0014,1.0),Hall.LINE)
	machine.run(dt)
	if running and open_now() and not outage:
		for i in _rotors.size(): _rotors[i].rotate_y(dt*(2.2+i*0.3))
		for i in _drive_rotors.size(): _drive_rotors[i].rotate_object_local(Vector3.UP,dt*(2.8+i*0.4))
		for m in _line_rollers: m.rotate_object_local(Vector3.UP,dt*(0.55/0.027))
	var t := Time.get_ticks_msec()*0.001
	for i in [0,2]: _inner.get_node("刀%d"%i).position.x = Hall.BENCHES[i]-0.6+(0.6+0.6*sin(t*0.9+i)) if running and open_now() else Hall.BENCHES[i]
	crew.tick(self,dt,t)
	_npc_store(dt)
	orders.tick(dt,t)
	worker_career.tick(dt)

func _refresh() -> void:
	var on := open_now()
	for i in workers.size():
		var w: Array = workers[i]
		w[0].visible = on and i!=kin
		w[0].get_child(-1).collision_layer = 2 if w[0].visible else 0
	for l in _inside: l.visible = on and not outage
	_tube_lights.visible = on and not outage
	var sun := maxf(0.0,sin((world.day_night.hour-6.0)*PI/12.0))
	_set_ceiling(on and not outage,sun)
	for l in _daylights:
		l.visible = sun>0.02
		l.light_energy = 0.12+0.34*sun
	for mi in _status_lamps: _tone(mi,Color("49c785") if running and not outage else Color("dd6347"),1.7 if on and not outage else 0.0)
	_tone(_bulb,Color("e02a20") if stuck>=0 or level>0.8 else Color("35c46a"),2.2 if on and not outage else 0.0)
	_board.text = "今天\n入库　%d 板　发车 %d 趟\n抽检　合格 %d　待复核 %d\n错分 %d　%s"%[bays.count(true),shipped,qc_passed,qc_rejected,qc_errors,info.slogan]
	_crew_panel.text = crew.status() if not crew.milk_line() else crew.milk_report()
	if crew.milk_line() and _milk_market and _milk_market.active(player.life):
		_crew_panel.text+="\n"+_milk_market.finance_summary(player.life,"factory")
	for i in _crew_stock.size():
		_crew_stock[i].visible = i<crew.available() and not post.piece is Work.Pack and not post.piece is Work.Handoff
	if on and running and not outage and not _hum.playing: _hum.play()
	elif _hum.playing and not (on and running and not outage): _hum.stop()
