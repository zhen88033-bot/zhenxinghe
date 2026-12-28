extends Node3D
## 四种建筑业务的小型现场协作体验，独立于原岗位派活；仅游戏内模拟样板。
const Art := preload("res://脚本/建筑造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const TITLES := ["房建 · 放线样板","市政 · 便道导向","装修 · 软装样板","屋面 · 湿痕查验"]
const KEYS := ["e_survey_day","e_detour_day","e_layout_day","e_roof_day"]
const WAGES := [16,18,20,16]
const GOLD := Color("e6bc5e")
const GREEN := Color("64a991")
const RED := Color("bf654e")
const INK := Color("263b40")
const PALE := Color("e6e2d4")
const BLUE := Color("417b9b")
const WHITE := Color("f5f1e3")
var unit
var mode := 0
var actor: Node3D
var guide: Label3D
var brief: Label3D
var spots: Array[StaticBody3D] = []
var labels: Array[Label3D] = []
var props: Array[Node3D] = []
var points: Array[Vector3] = []
var state: Array[int] = [0,0,0]
var goal: Array[int] = [0,0,0]
var date := -1
var testing := false
var verify_index := 0
var check_timer := 0.0
var status := ""
var _slow := 0.0
var _phase := 0.0
var _yaw := 0.0
var _home := Vector3.ZERO
var _arrived := false
var _done := false
var _wet: Array[MeshInstance3D] = []
var _lit: Array[MeshInstance3D] = []
var _arrow: Array[Node3D] = []
var _test_spot: StaticBody3D

static func install(u, parent: Node3D, at: Vector3, kind: int) -> Node3D:
	var station: Node3D = load("res://脚本/建筑协作样板.gd").new()
	station.name = TITLES[kind]
	parent.add_child(station)
	station.position = at
	station.configure(u,kind)
	return station

func configure(u,kind: int) -> void:
	unit = u
	mode = kind
	var s := Shaper.quick()
	# 低矮的标记牌和工作站，不挡原本的作业通道。
	Art.block(s,Vector3(0,0.035,-0.3),Vector3(4.8,0.06,3.9),Color("6f8580"))
	for side in [-1,1]:
		Art.block(s,Vector3(side*2.36,0.073,-0.3),Vector3(0.07,0.02,3.9),GOLD)
		Art.block(s,Vector3(side*2.16,0.95,-2.10),Vector3(0.08,1.90,0.10),INK)
	Art.block(s,Vector3(0,1.31,-2.10),Vector3(4.4,0.90,0.10),INK)
	Art.block(s,Vector3(0,1.75,-2.02),Vector3(4.4,0.075,0.08),GOLD)
	Art.block(s,Vector3(0,1.93,-2.10),Vector3(4.4,.33,.10),INK)
	add_child(s.build("安全样板区"))
	brief = unit._word("",Vector3(0,1.39,-2.025),0.145,WHITE,0,self)
	guide = unit._word("",Vector3(0,1.05,-2.019),0.12,GOLD,0,self)
	unit._word(TITLES[mode],Vector3(0,1.93,-2.025),0.21,WHITE,0,self)
	match mode:
		0: _survey()
		1: _detour()
		2: _room()
		3: _roof()
	_home = Vector3(-2.00,0,1.21)
	actor = unit._person(mode in [2,3],"工程师" if mode in [0,3] else ("建筑工人" if mode==1 else "会计"),36+mode,1438+mode*17)
	actor.reparent(self,false)
	actor.position = _home
	actor.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
	_test_spot = Spot.make(actor,Vector3.ZERO,Vector3(0.72,1.75,0.72),"",begin_check)
	_test_spot.words = func() -> String: return "今日已验收" if _done else ("等师傅复核" if testing else "请师傅现场验收")
	unit.player.life.restored.connect(_reset)
	_reset()

func _plate(text: String,where_: Vector3,c: Color) -> Label3D:
	var l: Label3D = unit._word(text,where_,0.115,c,0,self)
	l.outline_size = 0
	return l

func _pad(at: Vector3,size: Vector3,c: Color) -> MeshInstance3D:
	return Art.part(self,"样板",at,size,c)

func _lever(at: Vector3,i: int,caption: String,extent: Vector3) -> StaticBody3D:
	var spot := Spot.make(self,at,extent,"",change.bind(i))
	spot.words = func() -> String: return caption if not testing else "正在现场查验"
	spots.append(spot)
	return spot

func _survey() -> void:
	# 每组两处备选点，由游戏布置图决定；立起或放下真实桩标。
	for i in 3:
		var x := -1.58+1.58*i
		points.append(Vector3(x,0,0))
		_plate(["甲","乙","丙"][i],Vector3(x,0.86,-1.49),WHITE)
		for j in 2:
			var at := Vector3(x,0,-0.88+1.62*j)
			_pad(at+Vector3.UP*0.085,Vector3(0.65,0.08,0.65),GOLD if j==0 else BLUE)
			var peg := _pad(at+Vector3.UP*0.32,Vector3(0.12,0.50,0.12),WHITE)
			props.append(peg)
			labels.append(_plate(["1","2"][j],at+Vector3(0,0.26,0.32),INK))
			var k := i*2+j
			var spot := Spot.make(self,at,Vector3(0.72,0.78,0.72),"",select_stake.bind(k))
			spot.words = func(): return "选择 "+["甲","乙","丙"][k/2]+["1","2"][k%2]
			spots.append(spot)

func _arrow_model(at: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var s := Shaper.quick()
	Art.block(s,Vector3(0,0.05,0),Vector3(.24,.10,.24),INK)
	Art.block(s,Vector3(0,.48,0),Vector3(.08,.90,.08),INK)
	Art.block(s,Vector3(0,.86,0),Vector3(.57,.37,.08),BLUE)
	Art.block(s,Vector3(-.06,.86,.055),Vector3(.28,.06,.025),WHITE)
	Art.block(s,Vector3(-.06,.86,-.055),Vector3(.28,.06,.025),WHITE)
	for r in [-1,1]:
		s.at(.105,.86+.05*r,.055,-r*PI/4)
		Art.block(s,Vector3.ZERO,Vector3(.19,.04,.035),WHITE)
		s.pop()
		s.at(.105,.86+.05*r,-.055,-r*PI/4)
		Art.block(s,Vector3.ZERO,Vector3(.19,.04,.035),WHITE)
		s.pop()
	# 平面箭头确实指向前后两块演练色区。
	Art.block(s,Vector3(0,.105,.29),Vector3(.12,.025,.48),WHITE)
	for sign_ in [-1,1]:
		s.at(sign_*.11,.105,.49,sign_*PI/4)
		Art.block(s,Vector3.ZERO,Vector3(.075,.025,.30),WHITE)
		s.pop()
	n.add_child(s.build("可转导向牌"))
	return n

func _detour() -> void:
	# 只在安全人行演练坪内，NPC走三个转角的虚构路径。
	for i in 3:
		var x := -1.57+1.56*i
		var at := Vector3(x,0,-0.48)
		_arrow.append(_arrow_model(at))
		points.append(at)
		_pad(at+Vector3(0,.08,-.75),Vector3(.85,.035,.64),BLUE)
		_pad(at+Vector3(0,.08,.75),Vector3(.85,.035,.64),GREEN)
		labels.append(_plate("",at+Vector3(0,1.23,0.13),WHITE))
		_lever(at-Vector3(0,0,.08),i,"转动导向箭头",Vector3(.75,1.30,.6))
	_plate("蓝区绕行",Vector3(-1.3,.22,-1.50),WHITE)
	_plate("绿区绕行",Vector3(-1.3,.22,1.04),WHITE)

func _room() -> void:
	# 轻量实物样板。改变软装位置与朝向，业主看房检验需求。
	points = [Vector3(-1.55,0,-.35),Vector3(0,0,-.35),Vector3(1.55,0,-.35)]
	var chair := Node3D.new()
	add_child(chair)
	var s := Shaper.quick()
	Art.block(s,Vector3(0,.45,0),Vector3(.66,.15,.65),Color("a7c1b2"))
	Art.block(s,Vector3(0,.88,-.28),Vector3(.66,.75,.12),Color("a7c1b2"))
	for x in [-.26,.26]:
		for z in [-.26,.26]: Art.block(s,Vector3(x,.2,z),Vector3(.10,.4,.10),Color("926a47"))
	chair.add_child(s.build("阅读椅"))
	props.append(chair)
	var table := Node3D.new()
	add_child(table)
	s = Shaper.quick()
	Art.block(s,Vector3(0,.60,0),Vector3(.85,.10,.52),Color("c9a376"))
	for x in [-.33,.33]: Art.block(s,Vector3(x,.3,0),Vector3(.10,.6,.40),Color("906849"))
	table.add_child(s.build("茶几"))
	props.append(table)
	var lamp := Node3D.new()
	add_child(lamp)
	s = Shaper.quick()
	s.tube(Vector3(0,.04,0),Vector3(0,.10,0),.23,.23,16,Shaper.PLAIN,INK)
	s.tube(Vector3(0,.10,0),Vector3(0,.99,0),.035,.035,12,Shaper.PLAIN,INK)
	s.tube(Vector3(0,.95,0),Vector3(0,1.24,0),.3,.17,18,Shaper.PLAIN,Color("dfc689"))
	lamp.add_child(s.build("落地灯"))
	props.append(lamp)
	var l := OmniLight3D.new()
	l.position.y = 1.08
	l.light_color = Color("ffe3b1")
	l.omni_range = 2.2
	l.light_energy = .35
	lamp.add_child(l)
	for i in 3:
		var at := points[i]
		for j in 2:
			_pad(at+Vector3(0,.09,-.64+1.28*j),Vector3(.82,.035,.82),GOLD if j==0 else BLUE)
		labels.append(_plate("",at+Vector3(0,1.44,-.10),WHITE))
		_lever(at+Vector3(0,0,.42),i,["转动阅读椅","移动茶几","移动落地灯"][i],Vector3(.84,1.32,1.60))
	_plate("邻窗",Vector3(-2.05,.26,1.10),WHITE)
	_plate("通道",Vector3(-2.05,.26,-1.42),WHITE)

func _roof() -> void:
	# 只检验虚拟样板上的水痕，并不演示真实防水施工。
	for i in 3:
		var x := -1.57+1.57*i
		var at := Vector3(x,0,-.20)
		points.append(at)
		_pad(at+Vector3.UP*.15,Vector3(1.2,.19,1.70),Color("9ea4a1"))
		var dry := _pad(at+Vector3.UP*.28,Vector3(1.06,.06,1.55),Color("596965"))
		_lit.append(dry)
		# 真实几何水痕，用不规则斑形而非文字泄题。
		var s := Shaper.quick()
		for j in 4:
			s.ell(Vector3(x+.16*sin(float(j)*2.4),.317,-.2+.22*cos(float(j)*2.8)),Vector3(.31+.04*j,.018,.24),18,6,Shaper.PLAIN,Color("478b9c"))
		var puddle := s.build("模拟湿痕")
		add_child(puddle)
		_wet.append(puddle)
		var tag := _pad(at+Vector3(0,.46,.57),Vector3(.32,.15,.20),GOLD)
		props.append(tag)
		labels.append(_plate("",at+Vector3(0,.72,.66),INK))
		_lever(at+Vector3(0,0,.1),i,"翻转干／湿查验牌",Vector3(1.15,.82,1.65))

func _earned() -> bool:
	var v: Variant = unit.post.row().get(KEYS[mode],-1)
	return v is int and v==date

func _reset() -> void:
	date = -1
	testing = false
	verify_index = 0
	check_timer = 0
	_arrived = false
	actor.position = _home
	_slow = 0

func _daily() -> void:
	var today: int = unit.post.today()
	if date==today: return
	date = today
	testing = false
	verify_index = 0
	check_timer = 0
	_arrived = false
	actor.position = _home
	_done = _earned()
	for i in 3:
		goal[i] = posmod(today+i*(2+mode)+i/2+mode,2)
		state[i] = -1 if mode in [0,3] else 1-goal[i]
	if mode==3 and goal.count(1)==0: goal[posmod(today,3)] = 1
	if _done: state.assign(goal)
	status = "今日已验收" if _done else "可随时走开，完成后找师傅现场验收"
	_show()

func ready_for_work() -> bool:
	if not unit.world.in_city or unit.player.baby or not unit.player.can_drive: return false
	if unit.player.flying or unit.player.riding or unit.player.held or unit.hands_full(): return false
	if unit.post.duty or unit.post.trying or unit.post.piece:
		unit.post.say("这是自由协作样板；先完成手头岗位活或下班")
		return false
	var h: float = unit.world.day_night.hour
	if h<7 or h>=18:
		unit.post.say("样板区收工，早七点再来")
		return false
	if mode==0 and (unit.stopped()!="" or not unit.allowed()):
		if unit.stopped()!="": unit.post.say(unit.stopped())
		return false
	if mode==3 and unit.world.day_night.weather_mode in [1,3]:
		unit.post.say("风雨天暂停屋面查验")
		return false
	if _earned() or _done:
		unit.post.say("今天已经验收结算，明天再来")
		return false
	return true

func select_stake(k: int) -> void:
	if testing or not ready_for_work(): return
	state[k/2] = k%2
	_show()

func change(i: int) -> void:
	if testing or not ready_for_work(): return
	state[i] = (state[i]+1)%2
	_show()

func _show() -> void:
	match mode:
		0:
			brief.text = "放线图  甲 %d   乙 %d   丙 %d\n看图立桩，三组各取一点"%[goal[0]+1,goal[1]+1,goal[2]+1]
			for i in 3:
				for j in 2:
					props[2*i+j].visible = state[i]==j
					labels[2*i+j].modulate = GREEN if state[i]==j else INK
		1:
			brief.text = "便道方向  %s / %s / %s\n转箭头，请师傅实际走一趟"%[["蓝","绿"][goal[0]],["蓝","绿"][goal[1]],["蓝","绿"][goal[2]]]
			for i in 3:
				_arrow[i].rotation.y = PI if state[i]==0 else 0.0
				labels[i].text = ["蓝区","绿区"][state[i]]
		2:
			brief.text = "业主要求  椅%s  几%s  灯%s\n调整真家具，留出通道"%[["朝窗","朝内"][goal[0]],["邻窗","通道"][goal[1]],["邻窗","通道"][goal[2]]]
			for i in 3:
				props[i].position = points[i]+Vector3(0,0,+.64-1.28*state[i] if i>0 else 0.0)
				if i==0: props[i].rotation.y = 0.0 if state[0]==0 else PI
				labels[i].text = [["朝窗","朝内"],["邻窗","通道"],["邻窗","通道"]][i][state[i]]
		3:
			brief.text = "三块模拟屋面雨后抽查\n看实际湿痕，翻牌判干／湿"
			for i in 3:
				_wet[i].visible = goal[i]==1
				labels[i].text = ["未判","干","湿"][state[i]+1]
				props[i].rotation.z = 0.0 if state[i]<0 else (-.25 if state[i]==0 else .25)
	guide.text = "%s   %d元"%[status,WAGES[mode]]

func begin_check() -> void:
	if testing or not ready_for_work(): return
	if state.has(-1):
		unit.post.say("还有样板没处理")
		return
	testing = true
	verify_index = 0
	check_timer = 0
	_arrived = false
	status = "师傅到各处现场复核"
	_show()

func _visit() -> Vector3:
	var v: Vector3 = points[verify_index]
	match mode:
		0: v.z = -.88+1.62*state[verify_index]+.45
		1: v.z = -.48+(-.76 if state[verify_index]==0 else .76)
		2: v = Vector3(props[verify_index].position.x,0,1.44)
		3: v.z += .90
	return v

func _finish_check() -> void:
	testing = false
	_done = true
	verify_index = 0
	check_timer = 0
	var r: Dictionary = unit.post.row(true)
	if not _earned():
		r[KEYS[mode]] = date
		unit.player.life.data.cash += WAGES[mode]
		unit.post.say("现场复核合格，搭手工钱 ¥%d"%WAGES[mode])
	status = "已交验，明天换新的样板"
	_show()

func _wrong() -> void:
	testing = false
	status = ["桩位与图不符","便道箭头指错区","这处与业主要求不符","查验牌与湿痕不符"][mode]+" · "+str(verify_index+1)+"号"
	unit.post.say(status+", 改好再请师傅来")
	_show()

func _step(to: Vector3,dt: float) -> bool:
	var d := to-actor.position
	d.y = 0.0
	if d.length()<.05: return true
	var me: Vector3 = to_local(unit.player.global_position)
	var next := actor.position.move_toward(to,dt*1.18)
	# 小道中玩家挡路就停，不挤也不强制移位。
	if absf(me.y-next.y)<1.55 and Vector2(me.x-next.x,me.z-next.z).length()<.53 and d.dot(me-actor.position)>0.0:
		actor.pose(_yaw,0,_phase,false,false,false,false,false,Vector3.ZERO)
		return false
	actor.position = next
	_yaw = lerp_angle(_yaw,atan2(-d.x,-d.z),1.0-exp(-dt*8))
	_phase += dt*6.5
	actor.pose(_yaw,0,_phase,false,false,false,false,false,Vector3(0,0,-1.18))
	return false

func _physics_process(dt: float) -> void:
	if not is_instance_valid(unit) or not is_instance_valid(actor) or not unit.world: return
	_slow -= dt
	if _slow<=0.0:
		_slow = .5
		_daily()
	var h: float = unit.world.day_night.hour
	var open: bool = unit.world.in_city and h>=7 and h<18 and (mode!=0 or unit.stopped()=="") and (mode!=3 or unit.world.day_night.weather_mode not in [1,3])
	actor.visible = open
	_test_spot.collision_layer = 2 if open else 0
	if not open:
		if testing:
			testing = false
			status = "暂停查验，开工后请师傅复核"
			_show()
		return
	if testing and (unit.post.duty or unit.post.trying or unit.post.piece or unit.player.flying or unit.player.riding):
		testing = false
		status = "你可以先处理别的事情，稍后再请师傅"
		_show()
	var distance: float = global_position.distance_to(unit.player.global_position)
	if distance>30.0:
		if testing:
			testing = false
			status = "你可自由离开，回来再请师傅复核"
			_show()
		return
	if not testing:
		if _step(_home,dt):
			actor.pose(PI,0,_phase,false,false,false,false,false,Vector3.ZERO)
		return
	if not _arrived:
		if _step(_visit(),dt):
			_arrived = true
			check_timer = .9
		return
	actor.pose(PI,0,_phase,false,false,false,false,false,Vector3.ZERO)
	actor.reach(1,Vector3(.16,1.04+sin(check_timer*5)*.08,-.43))
	check_timer -= dt
	if check_timer>0.0: return
	_arrived = false
	if state[verify_index]!=goal[verify_index]:
		_wrong()
		return
	verify_index += 1
	if verify_index>=3: _finish_check()
