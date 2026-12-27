extends "res://脚本/单位.gd"
## R5/S8：真在星河乐园操作海盗船；星华广场带迷路的游客到真实地标。
## 可随时转身离开。试工或当班中断，复原设备、收回任务游客，工钱仍由岗位.gd记。
const NO_TRIAL := "现在不在开工时间，明天再来"
const PITCH := "跟着实体告示做，随时可以走。按件算补贴，当面领。"
var ASK := []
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
		if kind==0:
			height = 1.55 if variant==0 else 1.05
			u.visitor.scale = Vector3.ONE*(height/1.72)
			u._light(Color("b84139"))
			u.restraint.rotation.x = -PI/2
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
					u.visitor.position = Vector3(3.4,0,0.35)
					post.say("量出 %.2f 米；海盗船最低 %.2f 米。"%[height,line])
					stage = 1
				1:
					if i not in [1,2]: return post.say(step())
					if (i==1)!=(height>=u.ship.least): return post.say("判错了，再看看身高尺")
					u.visitor.hide()
					stage = 2
				2:
					if i!=3: return post.say(step())
					u.restraint.rotation.x = 0
					u._light(Color("daaa42"))
					stage = 3
				3:
					if i!=4: return post.say(step())
					if u.ship.running or u.ship.rider>=0: return post.say("等船停稳，乘客离开，再启动")
					if not u.world.city.park.runs(u.ship): return post.say("设施停业，不能启动")
					if launched: return
					# 只在真的停稳且在营业时，交给原有设施的启动逻辑。
					u.ship.staff_hold = false
					u.ship.wait = 0
					launched = true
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
				u._light(Color("60c776"))
				u.litter.show()
				u.litter_spot.collision_layer = 2
				refresh()
		elif stage==2:
			# 路线固定在可走的铺地上，不把游客瞬移到玩家身边，也不把玩家锁住。
			var you: Vector3 = u.to_local(post.player.global_position)
			if you.distance_to(u.visitor.position)>9.0: return
			var delta: Vector3 = route[waypoint]-u.visitor.position
			if delta.length()<.05: return
			u.visitor.position += delta.limit_length(dt*1.65)
			u._visitor_yaw = atan2(-delta.x,-delta.z)
			u.visitor.pose(u._visitor_yaw,0,spent*5.0,false,false,false,false,false,Vector3(0,0,-1.65))
	func clear() -> void:
		var u = post.unit
		u.visitor.hide()
		if kind==0:
			u.ship.staff_hold = false
			u._light(Color("b84139"))
			u.restraint.rotation.x = -PI/2
			u.litter.hide()
			u.litter_spot.collision_layer = 0
		else:
			u.marker.hide()
			u.marker_spot.collision_layer = 0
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
	var s := Shaper.quick()
	var tint: Color = TINTS[kind]
	# 敞开柜台，两端留出行走空间；背后是储物柜、招工牌和副台。
	s.solid_box(-2.9,0,-.8,-1.9,1.75,-.05,Shaper.PAINT,TINTS[kind].darkened(.28))
	s.box(-2.88,.25,-.04,-1.92,1.69,.01,Shaper.PAINT,tint)
	s.box(-2.1,.9,.01,-2.05,1.13,.06,Shaper.METAL,STEEL)
	s.solid_box(-1.45,0,-.35,.1,.72,.38,Shaper.PAINT,Color("e3ddd3"))
	s.box(-1.55,.72,-.42,.2,.77,.45,Shaper.VENEER,Color("916c51"))
	s.box(-1.35,.1,.4,0,.66,.44,Shaper.PAINT,tint)
	s.box(.6,0,-.35,2.1,.82,.4,Shaper.PAINT,tint)
	s.solid_box(.5,.82,-.45,2.2,.88,.52,Shaper.VENEER,Color("b09372"))
	for x: float in [-2.9,2.35]:
		s.solid_box(x,0,-.9,x+.09,2.65,-.81,Shaper.METAL,STEEL)
	s.box(-3.0,2.65,-1.15,2.55,2.75,.8,Shaper.PAINT,tint)
	s.box(-3.0,2.45,.68,2.55,2.7,.8,Shaper.PAINT,tint)
	s.box(-3.0,2.44,.79,2.55,2.48,.83,Shaper.PAINT,GOLD)
	_done(s,"服务站")
	_word(TITLES[kind],Vector3(-.22,2.57,.83),.18)
	_word("工服",Vector3(-2.4,1.42,.04),.15)
	var locker := Spot.make(self,Vector3(-2.4,.1,.02),Vector3(.95,1.6,.2),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.8),Vector3(1.37,1.8,-.65)),"招 "+JOBS[kind],"满十八 · 先试工\n底薪另计件 · 当面结")
	_chief(_person(kind==1,"事业单位职员",42,391+kind),Vector3(-.67,0,-.7),PI)
	visitor = _person(false,"工厂工人",25,445+kind)
	visitor.position = Vector3(3.4,0,1.5)
	visitor.pose(PI,0,0,false,false)
	visitor.hide()
	board = _word("找"+boss+"试工 · 左边更衣",Vector3(1.27,1.12,.55),.09)
	board.outline_size = 8
	if kind==0:
		ship = get_parent().park.rides[2]
		_park_build()
	else: _volunteer_build()
	if world: _changed()

func _park_build() -> void:
	# 独立的练习座椅/操作台，标示不是载客安全联锁；真正启停仍由原海盗船控制。
	var s := Shaper.quick()
	s.solid_box(2.95,0,-.3,3.85,.04,.85,Shaper.PAINT,Color("d9dcd9"))
	s.solid_box(3.78,0,-.3,3.84,1.85,-.24,Shaper.METAL,STEEL)
	for i in 17:
		var y := .2+i*.1
		s.box(3.48,y,-.30,3.78,y+.012,-.265,Shaper.PAINT,Color("c53f39") if i==10 else DARK)
	s.box(3.3,1.2,-.29,3.82,1.23,-.1,Shaper.PAINT,Color("d94b43"))
	_word("海盗船 1.20 米线",Vector3(3.65,1.34,-.06),.085)
	_spot(Vector3(3.4,.1,.4),Vector3(.8,.8,.85),"测量身高",0)
	for i in 2:
		var x := .96+i*.73
		s.box(x-.22,.88,-.22,x+.22,.95,.22,Shaper.PAINT,[Color("368959"),Color("ba463d")][i])
		_word(["放行","劝退"][i],Vector3(x,1.02,.23),.09)
		_spot(Vector3(x,.9,0),Vector3(.42,.18,.42),["放行","劝退"][i],i+1)
	s.solid_box(4.65,.2,-.6,5.55,.6,.3,Shaper.PAINT,Color("aa734d"))
	s.solid_box(4.65,.6,-.6,5.55,1.22,-.46,Shaper.PAINT,Color("aa734d"))
	for x: float in [4.72,5.48]: s.tube(Vector3(x,1.0,-.43),Vector3(x,1.0,.24),.037,.037,10,Shaper.METAL,STEEL)
	_word("压杠练习座",Vector3(5.1,1.46,-.35),.13)
	_done(s,"身高尺及训练座")
	restraint = Node3D.new()
	add_child(restraint)
	restraint.position = Vector3(5.1,1.0,-.43)
	s = Shaper.quick()
	for x: float in [-.38,.38]: s.tube(Vector3(x,0,0),Vector3(x,0,.69),.045,.04,12,Shaper.METAL,STEEL)
	s.tube(Vector3(-.38,0,.69),Vector3(.38,0,.69),.075,.075,12,Shaper.CLOTH,GOLD)
	restraint.add_child(s.build("教学安全杠"))
	restraint.rotation.x = -PI/2
	_spot(Vector3(5.1,.65,.3),Vector3(.95,.65,.6),"压紧安全杠",3)
	s = Shaper.quick()
	s.solid_box(-4.25,0,-.65,-3.35,.9,.12,Shaper.PAINT,Color("48545a"))
	s.box(-4.22,.9,-.65,-3.38,.98,.12,Shaper.METAL,STEEL)
	s.ell(Vector3(-3.81,1.025,-.06),Vector3(.1,.05,.1),12,8,Shaper.PAINT,Color("3f9d67"))
	_done(s,"海盗船控制台")
	_word("海盗船启动确认",Vector3(-3.8,1.38,-.4),.1)
	signal_light = MeshInstance3D.new()
	var light_mesh := SphereMesh.new()
	light_mesh.radius = .06
	light_mesh.height = .12
	signal_light.mesh = light_mesh
	add_child(signal_light)
	signal_light.position = Vector3(-3.8,1.03,-.46)
	_light(Color("b84139"))
	_spot(Vector3(-3.8,.96,-.06),Vector3(.85,.2,.5),"启动海盗船",4)
	litter = Node3D.new()
	add_child(litter)
	litter.position = Vector3(6.0,0,3.8)
	s = Shaper.quick()
	s.box(-.19,.01,-.08,.16,.045,.11,Shaper.CLOTH,Color("f1e2bc"))
	s.box(-.16,.045,-.05,.12,.055,.068,Shaper.PAINT,Color("c53f39"))
	litter.add_child(s.build("落地废纸"))
	_word("废纸",Vector3(0,.35,0),.085,Color.WHITE,0,litter).outline_size = 7
	litter_spot = Spot.make(litter,Vector3(0,0,0),Vector3(.58,.45,.58),"捡走落地废纸",_use.bind(5))
	litter_spot.collision_layer = 0
	litter.hide()

func _volunteer_build() -> void:
	var s := Shaper.quick()
	s.box(.62,.885,-.25,1.28,.905,.3,Shaper.PLAIN,Color("e9e9d6"))
	for i in 5: s.box(.67+i*.105,.905,-.2,.69+i*.105,.911,.25,Shaper.PAINT,Color("9dbaa3"))
	for i in 3: s.box(.67,.907,-.19+i*.16,1.25,.914,-.17+i*.16,Shaper.PAINT,Color("c09b64"))
	_done(s,"导览地图")
	_spot(Vector3(.95,.86,.02),Vector3(.7,.22,.6),"领取广场导览图",0)
	_spot(Vector3(3.4,0,1.5),Vector3(.8,1.65,.85),"询问游客目的地",1)
	marker = Node3D.new()
	add_child(marker)
	s = Shaper.quick()
	s.box(-.22,0,-.22,.22,.07,.22,Shaper.PAINT,TINTS[kind])
	s.tube(Vector3(0,.07,0),Vector3(0,1.36,0),.03,.03,8,Shaper.PAINT,TINTS[kind])
	s.box(-.54,1.12,-.08,.54,1.48,.08,Shaper.PAINT,TINTS[kind])
	marker.add_child(s.build("志愿者引导牌"))
	marker_text = _word("",Vector3(0,1.29,.087),.1,Color.WHITE,0,marker)
	marker_spot = Spot.make(marker,Vector3(0,.6,0),Vector3(1.2,.9,.6),"引导游客到这里",_use.bind(2))
	marker_spot.collision_layer = 0
	marker.hide()

func place_marker(at: Vector3,words: String) -> void:
	marker.position = at
	marker_text.text = words
	marker.show()
	marker_spot.collision_layer = 2

func _light(c: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	signal_light.material_override = m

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
		if _awake: post.remind()
	if _awake: _tick_chief(dt)
