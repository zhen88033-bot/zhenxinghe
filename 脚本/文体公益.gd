extends "res://脚本/单位.gd"
## R5/S8：真在星河乐园操作海盗船；星华广场带迷路的游客到真实地标。
## 可随时转身离开。试工或当班中断，复原设备、收回任务游客，工钱仍由岗位.gd记。
const NO_TRIAL := "现在不在开工时间，明天再来"
const PITCH := "跟着实体告示做，随时可以走。按件算补贴，当面领。"
var ASK := []
const Art := preload("res://脚本/文体公益陈设.gd")
const GOLD := Color("ebc765")
const TINTS := [Color("327d83"),Color("ac4741")]
const TITLES := ["星河乐园场务站","星华广场志愿服务站"]
const JOBS := ["游乐场务员","志愿服务员"]
const DESTS := [Vector3(-12,0,10),Vector3(-10,0,-47)]   # 圆顶半径15米，落点离边沿至少2米
const DEST_NAMES := ["玻璃圆顶","国旗台"]
var kind := 0
var board: Label3D
var visitor: Node3D
var post_spots: Array[StaticBody3D] = []
var marker: Node3D
var marker_spot: StaticBody3D
var marker_text: Label3D
var restraint: Node3D
var litter: Node3D
var litter_spot: StaticBody3D
var signal_light: MeshInstance3D
var ship: Node3D
var _slow := 0.0
var _visitor_yaw := 0.0
var _visitor_phase := 0.0
var visitor_goal := Vector3.INF
var visitor_exit := 0
var restraint_goal := -PI/2
var gauge_bar: Node3D
var gauge_goal := 1.8
var measure_text: Label3D
var control_text: Label3D
var signal_material: StandardMaterial3D
var signal_lamp: OmniLight3D
var status_color := Color("b84139")
var marker_back_text: Label3D
var marker_arrow: Node3D
var map_routes: Array[MeshInstance3D] = []
var _near_clock := 0.0

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手头的试工"
		return super()
	func locker() -> void:
		if trying: return say("先完成这件试工")
		if not duty and not unit.boss_in(): return say("还没到开工时间")
		super()

class Work extends "res://脚本/活计.gd":
	var kind := 0
	var stage := 0
	var variant := 0
	var height := 0.0
	var waypoint := 0
	var at := Vector3.ZERO
	var route: Array[Vector3] = []
	var launched := false
	func setup(k: int,n: int) -> void:
		kind = k
		variant = posmod(n,2)
		title = "海盗船检票试运行" if k==0 else "带游客到"+DEST_NAMES[variant]
		minutes = 1.15 if k==0 else (1.2 if variant==0 else 1.8)
		brief = title+" · "+step()
	func begin() -> void:
		var u = post.unit
		u.visitor.show()
		u.visitor.position = Vector3(3.4,0,1.5)
		u._visitor_yaw = PI
		u.visitor.pose(PI,0,0,false,false)
		u.visitor_goal = Vector3.INF
		u.visitor_exit = 0
		if kind==0:
			height = 1.55 if variant==0 else 1.05
			u.visitor.scale = Vector3.ONE*(height/1.72)
			u._light(Color("b84139"),"待量身高")
			u.gauge_goal = 1.8
			u.measure_text.text = "待测"
			u.restraint_goal = -PI/2
			u.ship.staff_hold = true
		else:
			u.visitor.scale = Vector3.ONE
			route = [Vector3(-7,0,4),DESTS[variant]]
			# 长路线沿广场中轴东侧的通道走，避开圆顶/采光带。
			if variant==1: route.insert(1,Vector3(-10,0,-20))
		refresh()
	func step() -> String:
		if kind==0:
			return ["请游客站上身高尺","看身高尺，选择放行或劝退","压紧教学座椅安全杠","海盗船停稳后按启动确认","到站外捡走废纸"][mini(stage,4)]
		return ["拿导览图","和游客说话，带他走","陪他走到路标", "到达地标，和游客道别"][mini(stage,3)]
	func refresh() -> void:
		post.unit.board.text = step()
	func use(i: int) -> void:
		var u = post.unit
		if kind==0:
			match stage:
				0:
					if i!=0: return post.say(step())
					var line: float = u.ship.least
					u.visitor_goal = Vector3(3.4,0,0.35)
					u.gauge_goal = height
					u.measure_text.text = "测量中"
					u._light(Color("daaa42"),"等待读尺")
					post.say("请等游客站稳、读尺落定；最少 %.2f 米。"%line)
					stage = 1
				1:
					if i not in [1,2]: return post.say(step())
					if u.measure_text.text=="测量中": return post.say("请等游客站稳和读尺落定")
					if (i==1)!=(height>=u.ship.least): return post.say("判错了，再看看身高尺")
					u.visitor_goal = Vector3(3.4,0,1.65)
					u.visitor_exit = 1
					u.measure_text.text = "合格" if i==1 else "请稍候"
					u._light(Color("daaa42"),"待检查压杠")
					stage = 2
				2:
					if i!=3: return post.say(step())
					u.restraint_goal = 0
					u._light(Color("daaa42"),"待启动")
					stage = 3
				3:
					if i!=4: return post.say(step())
					if absf(u.restraint.rotation.x)>.02: return post.say("等教学安全杠完全闭合")
					if u.ship.running or u.ship.rider>=0: return post.say("等船停稳，乘客离开，再启动")
					if not u.world.city.park.runs(u.ship): return post.say("设施停业，不能启动")
					if launched: return
					# 只在真的停稳且在营业时，交给原有设施的启动逻辑。
					u.ship.staff_hold = false
					u.ship.wait = 0
					launched = true
					u._light(Color("e4b75a"),"启动确认中")
					post.say("等待设备启动")
				4:
					if i!=5: return post.say(step())
					u.litter.hide()
					u.litter_spot.collision_layer = 0
					finish()
					return
		else:
			match stage:
				0:
					if i!=0: return post.say(step())
					stage = 1
					u.map_routes[variant].show()
					post.say("游客想去："+DEST_NAMES[variant])
				1:
					if i!=1: return post.say(step())
					stage = 2
					u.place_marker(route[0],"请沿途引导")
				2:
					if i!=2: return post.say(step())
					if u.visitor.position.distance_to(route[waypoint])>.5: return post.say("慢一点，等游客跟上")
					waypoint += 1
					if waypoint==route.size():
						stage = 3
						u.place_marker(route[-1],DEST_NAMES[variant]+" · 到达")
					else: u.place_marker(route[waypoint],"沿途引导")
				3:
					if i!=2: return post.say(step())
					if u.visitor.position.distance_to(route[-1])>.5: return post.say("等游客过来")
					finish()
					return
		refresh()
	func tick(dt: float) -> void:
		var u = post.unit
		if kind==0:
			if stage==3 and launched and u.ship.running:
				stage = 4
				u._light(Color("60c776"),"运行中")
				u.litter.show()
				u.litter_spot.collision_layer = 2
				refresh()
		elif stage==2:
			# 沿原铺地路线跟随；玩家离开时站定等候，不拉住玩家也不把游客瞬移。
			if u.to_local(post.player.global_position).distance_to(u.visitor.position)>9.0:
				u._visitor_idle(dt)
				return
			if not u._visitor_walk(route[waypoint],1.65,dt): u._visitor_idle(dt)
		elif stage==3: u._visitor_idle(dt)
	func clear() -> void:
		var u = post.unit
		u.visitor.hide()
		u.visitor_goal = Vector3.INF
		u.visitor_exit = 0
		if kind==0:
			u.ship.staff_hold = false
			u._light(Color("b84139"),"待量身高")
			u.gauge_goal = 1.8
			u.measure_text.text = "待测"
			u.restraint_goal = -PI/2
			u.litter.hide()
			u.litter_spot.collision_layer = 0
		else:
			u.marker.hide()
			u.marker_spot.collision_layer = 0
			for r in u.map_routes: r.hide()
		u.board.text = "找"+u.boss+"试工 · 左边更衣"

static func create(park_transform: Transform3D, plaza_transform: Transform3D) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for i in 2:
		var u = load("res://脚本/文体公益.gd").new()
		u.kind = i
		u.name = TITLES[i]
		u.trade = "文体公益"
		u.boss = ["许师傅","谢姐"][i]
		u.shift = Vector2(9,22) if i==0 else Vector2(8,19)
		u.transform = park_transform.translated_local(Vector3(27,0.16,-1.5)) if i==0 else plaza_transform.translated_local(Vector3(25,0.16,-48))
		u.gate = Vector3(0,0,2.2)
		u.ASK = ["来做"+JOBS[i]+"？以前做过吗？","好的。","我带你做第一件。","按件给补贴，先试一件？"]
		u.post.free()
		u.post = Shift.new()
		result.append(u)
	return result

func _spot(at: Vector3,extent: Vector3,words: String,i: int) -> StaticBody3D:
	var spot := Spot.make(self,at,extent,words,_use.bind(i))
	post_spots.append(spot)
	return spot

func _use(i: int) -> void:
	if post.piece: post.piece.use(i)
	else: post.say("请先找"+boss+"试工，或换工服上岗")

func build() -> void:
	var tint: Color = TINTS[kind]
	_done(Art.station(kind,tint),"服务站精细模型",145)
	var title := _word(TITLES[kind],Vector3(-.25,2.583,1.078),.18)
	title.outline_size = 3
	_word("入园咨询 · 安全检查" if kind==0 else "路线咨询 · 公益服务",Vector3(-2.36,2.10,-1.285),.085)
	_word("工服",Vector3(-2.4,1.42,.024),.15)
	_word("失物招领  /  招聘与咨询" if kind==0 else "游客服务 · 公共导览",Vector3(1.43,2.25,-1.294),.09,DARK)
	var locker := Spot.make(self,Vector3(-2.4,.1,.024),Vector3(.95,1.6,.2),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.8),Vector3(1.37,1.79,-1.281)),"招 "+JOBS[kind],"满十八 · 先试工\n底薪另计件 · 当面结")
	_chief(_person(kind==1,"事业单位职员",42,391+kind),Vector3(-.67,0,-.7),PI)
	visitor = _person(false,"工厂工人",25,445+kind)
	visitor.position = Vector3(3.4,0,1.5)
	visitor.pose(PI,0,0,false,false)
	visitor.hide()
	board = _word("找"+boss+"试工 · 左边更衣",Vector3(1.34,1.126,.551),.085)
	board.outline_size = 2
	# 两枚檐下灯，仅近距离夜间有照明；无阴影，白天不冲淡材质。
	for x: float in [-1.46,1.1]:
		var lamp := _lamp(Vector3(x,2.46,-.025),5.3,.8)
		lamp.light_color = Color("fff0dc")
		lamp.shadow_enabled = false
		lamp.hide()
	if kind==0:
		ship = get_parent().park.rides[2]
		_park_build()
	else: _volunteer_build()
	if world: _changed()

func _park_build() -> void:
	# 原交互坐标不变；新模型增加实体刻度、分件支撑和软包座椅。
	var s := Shaper.quick()
	Art.park(s,TINTS[kind])
	_done(s,"身高尺、等候线及教学座",100)
	for h: float in [.4,.8,1.6]:
		_word("%.1f"%h,Vector3(3.43,h,-.204),.072,DARK)
	_word("1.20 米线",Vector3(3.45,1.29,-.203),.073,Color("a73531"))
	measure_text = _word("待测",Vector3(3.49,1.84,-.202),.085,DARK)
	gauge_bar = Node3D.new()
	add_child(gauge_bar)
	gauge_bar.position = Vector3(3.48,gauge_goal,-.205)
	s = Shaper.quick()
	s.box(-.23,-.018,-.012,.30,.018,.038,Shaper.SATIN_STEEL,Color("c8cdd0"))
	s.box(-.06,-.022,.038,.20,.022,.061,Shaper.PAINT,Color("bd4a3d"))
	gauge_bar.add_child(s.build("滑动读尺"))
	_spot(Vector3(3.4,.1,.4),Vector3(.8,.8,.85),"测量身高",0)
	for i in 2:
		var x := .96+i*.73
		_word(["放行","劝退"][i],Vector3(x,1.02,.247),.09)
		_spot(Vector3(x,.9,0),Vector3(.42,.18,.42),["放行","劝退"][i],i+1)
	_word("教学压杠练习座",Vector3(5.1,1.46,-.618),.088,DARK)
	_word("等候区",Vector3(2.71,1.08,2.08),.08,DARK,PI/2)
	restraint = Node3D.new()
	add_child(restraint)
	restraint.position = Vector3(5.1,1.0,-.43)
	restraint.add_child(Art.restraint())
	restraint.rotation.x = restraint_goal
	_spot(Vector3(5.1,.65,.3),Vector3(.95,.65,.6),"压紧安全杠",3)
	_done(Art.control(),"海盗船控制台",90)
	_word("海盗船",Vector3(-3.8,1.255,-.409),.10)
	control_text = _word("待检",Vector3(-3.8,1.10,-.407),.075,Color("ffd9b2"))
	signal_light = MeshInstance3D.new()
	var light_mesh := SphereMesh.new()
	light_mesh.radius = .083
	light_mesh.height = .13
	light_mesh.radial_segments = 16
	light_mesh.rings = 8
	signal_light.mesh = light_mesh
	add_child(signal_light)
	signal_light.position = Vector3(-3.8,1.59,-.565)
	signal_material = StandardMaterial3D.new()
	signal_material.emission_enabled = true
	signal_material.roughness = .2
	signal_light.material_override = signal_material
	signal_lamp = _lamp(signal_light.position,1.8,.25)
	signal_lamp.hide()
	_light(Color("b84139"),"待检")
	_spot(Vector3(-3.8,.96,-.06),Vector3(.85,.2,.5),"启动海盗船",4)
	litter = Node3D.new()
	add_child(litter)
	litter.position = Vector3(6.0,0,3.8)
	litter.add_child(Art.litter())
	_word("废纸",Vector3(0,.35,0),.085,Color.WHITE,0,litter).outline_size = 7
	litter_spot = Spot.make(litter,Vector3(0,0,0),Vector3(.58,.45,.58),"捡走落地废纸",_use.bind(5))
	litter_spot.collision_layer = 0
	litter.hide()

func _volunteer_build() -> void:
	_done(Art.map_sheet(),"广场实体导览地图",60)
	for i in 2:
		var route := Art.map_route(i)
		add_child(route)
		map_routes.append(route)
		route.hide()
	_word("北",Vector3(.941,.96,-.24),.059,DARK,-0.0)
	_spot(Vector3(.95,.86,.02),Vector3(.7,.22,.6),"领取广场导览图",0)
	_spot(Vector3(3.4,0,1.5),Vector3(.8,1.65,.85),"询问游客目的地",1)
	# 业务站右侧的服务点位标记不会占用游客离开的实际路线。
	var s := Shaper.quick()
	s.box(2.7,.007,.76,4.1,.01,2.1,Shaper.PAVE,Color("b8aaa1"))
	for k in 2:
		var x := 2.72+k*1.28
		s.box(x,.013,.78,x+.075,.016,2.08,Shaper.PAINT,TINTS[kind])
	_done(s,"游客咨询停靠线",60)
	marker = Node3D.new()
	add_child(marker)
	marker.add_child(Art.marker())
	marker_text = _word("",Vector3(0,1.34,.108),.09,Color.WHITE,0,marker)
	marker_back_text = _word("",Vector3(0,1.34,-.108),.09,Color.WHITE,PI,marker)
	marker_text.outline_size = 3
	marker_back_text.outline_size = 3
	marker_arrow = Node3D.new()
	marker.add_child(marker_arrow)
	marker_arrow.position.y = 1.7
	s = Shaper.quick()
	s.quad(Vector3(-.18,.19,.01),Vector3(.18,.19,.01),Vector3(0,0,.01),Vector3(0,0,.01),Vector3.BACK,Shaper.PAINT,GOLD)
	s.quad(Vector3(.18,.19,-.01),Vector3(-.18,.19,-.01),Vector3(0,0,-.01),Vector3(0,0,-.01),Vector3.FORWARD,Shaper.PAINT,GOLD)
	marker_arrow.add_child(s.build("引导牌活动箭头"))
	marker_spot = Spot.make(marker,Vector3(0,.6,0),Vector3(1.2,.9,.6),"引导游客到这里",_use.bind(2))
	marker_spot.collision_layer = 0
	marker.hide()

func place_marker(at: Vector3,words: String) -> void:
	marker.position = at
	marker_text.text = words
	marker_back_text.text = words
	marker.show()
	marker_spot.collision_layer = 2

func _light(c: Color,words := "") -> void:
	status_color = c
	signal_material.albedo_color = c
	signal_material.emission = c
	signal_lamp.light_color = c
	if control_text and words!="": control_text.text = words

# 近处动作全使用同一个骨架，步行逐帧转向，停止时过渡到站姿。
func _visitor_walk(target: Vector3,pace: float,dt: float) -> bool:
	var delta := target-visitor.position
	if delta.length()<.04:
		visitor.position = target
		return false
	visitor.position += delta.limit_length(dt*pace)
	_visitor_yaw = lerp_angle(_visitor_yaw,atan2(-delta.x,-delta.z),1-exp(-dt*9))
	_visitor_phase += dt*pace*3.2
	visitor.pose(_visitor_yaw,0,_visitor_phase,false,false,false,false,false,Vector3(0,0,-pace))
	return true

func _visitor_idle(dt: float) -> void:
	if not visitor.visible: return
	var to := to_local(player.global_position)-visitor.position
	if to.length()<5.5 and to.length()>.15: _visitor_yaw = lerp_angle(_visitor_yaw,atan2(-to.x,-to.z),1-exp(-dt*4))
	visitor.pose(_visitor_yaw,0,_visitor_phase,false,false)

func _visual_tick(dt: float) -> void:
	_near_clock += dt
	if kind==0:
		restraint.rotation.x = move_toward(restraint.rotation.x,restraint_goal,dt*6.5)
		gauge_bar.position.y = move_toward(gauge_bar.position.y,gauge_goal,dt*1.45)
		if visitor.visible:
			if visitor_goal.is_finite():
				if not _visitor_walk(visitor_goal,1.5,dt):
					if visitor_exit==1:
						visitor_exit = 2
						visitor_goal = Vector3(6.4,0,1.65)
					elif visitor_exit==2:
						visitor.hide()
						visitor_goal = Vector3.INF
					else:
						visitor_goal = Vector3.INF
			else: _visitor_idle(dt)
		if post.piece and post.piece.stage==1 and measure_text.text=="测量中":
			if visitor.position.distance_to(Vector3(3.4,0,.35))<.04 and absf(gauge_bar.position.y-gauge_goal)<.015:
				measure_text.text = "%.2f 米"%post.piece.height
				_light(Color("daaa42"),"待核验")
		# 状态灯在待检/检验时保持常亮；设备运行后轻微呼吸，不高频闪烁。
		signal_material.emission_energy_multiplier = 1.25+(.20*sin(_near_clock*3) if post.piece and post.piece.stage==4 else 0.0)
	elif marker.visible:
		marker_arrow.position.y = 1.70+.045*sin(_near_clock*3)
	elif visitor.visible: _visitor_idle(dt)

func link(travel: Travel,owner_hud) -> void:
	link_post(JOBS[kind],travel,owner_hud)

func trial() -> Work:
	return _order(post.row().count) if boss_in() else null

func next_piece() -> Work:
	return _order(post.row().done+post.today()) if boss_in() else null

func _order(n: int) -> Work:
	var p := Work.new()
	p.setup(kind,n)
	return p

func geared(_on: bool) -> void: pass

func _changed() -> void:
	super()
	if not post.piece and board: board.text = "找"+boss+"试工 · 左边更衣" if post.hiring() else "换工服上岗 · 找"+boss+"领钱"

func _physics_process(dt: float) -> void:
	if not world or not board: return
	_slow -= dt
	if _slow<=0:
		_slow = .4
		_awake = world.in_city and global_position.distance_to(player.global_position)<120
		visible = _awake
		if not boss_in():
			if post.duty: post.leave()
			elif post.piece: post._abandon()
		if not _awake and post.duty and not post.piece: post.leave()
		if kind==1 and post_spots.size()>1:
			post_spots[1].collision_layer = 2 if post.piece and post.piece.stage==1 else 0
		var dark := world.day_night.hour<7.0 or world.day_night.hour>=17.8
		for lamp in _lamps:
			lamp.visible = _awake and dark and boss_in()
		if _awake: post.remind()
	if _awake:
		_visual_tick(dt)
		_tick_chief(dt)
