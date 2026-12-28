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
var _chief_clock := 0.0
var _detail_near := false
var caps: Dictionary = {}
var cap_home: Dictionary = {}
var cap_down: Dictionary = {}
var control_indicators: Array[MeshInstance3D] = []
var control_indicator_colors := [Color("e3af4b"),Color("64bd7b")]
var bin_lid: Node3D
var bin_lid_goal := 0.0
var bin_spot: StaticBody3D
var held_litter: MeshInstance3D
var falling_litter: MeshInstance3D
var drop_point: DropLitter
var trash_held := false
const LITTER_HOME := Vector3(6,0,3.8)
var guide_board: Node3D
var guide_text: Label3D
var guide_routes: Array[MeshInstance3D] = []
var guide_lenses: Array[MeshInstance3D] = []
var tray_leaflet: MeshInstance3D
var visitor_leaflet: MeshInstance3D

class DropLitter extends Node3D:
	var host
	func prompt() -> String: return "暂放废纸"
	func use() -> void: host._drop_litter()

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
	var mapped := false
	var deposited := 0.0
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
			route = u.route_points(variant)
			u.guide_text.text = "请领取导览资料"
			u.tray_leaflet.show()
			u.visitor_leaflet.hide()
		refresh()
	func step() -> String:
		if kind==0:
			return ["请游客站上身高尺","看身高尺，选择放行或劝退","压紧教学座椅安全杠","海盗船停稳后按启动确认","到站外捡走废纸","把废纸投进分类桶","废纸投放中"][mini(stage,6)]
		return ["拿导览图","把路线图交给游客" if mapped else "到导览板确认："+DEST_NAMES[variant],"陪他走到路标","到达地标，和游客道别"][mini(stage,3)]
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
					u._press_cap(i)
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
					u._press_cap(4)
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
					if not u._pick_litter(): return
					stage = 5
				5:
					if i!=6: return post.say(step())
					if not u.trash_held: return post.say("还没捡起废纸")
					u._deposit_litter()
					deposited = 0.0
					stage = 6
				6:
					return post.say(step())
		else:
			match stage:
				0:
					if i!=0: return post.say(step())
					stage = 1
					u.guide_text.text = "游客想去："+DEST_NAMES[variant]
					Foley.play(u,Foley.PAPER,-17,.95,Vector3(.95,.88,.02))
					post.say("游客想去："+DEST_NAMES[variant])
				1:
					if i in [3,4]:
						u._press_cap(i)
						if i-3!=variant:
							mapped = false
							u._map_reset()
							for r in u.map_routes+u.guide_routes: r.hide()
							u.guide_text.text = "路线不符："+DEST_NAMES[variant]
							refresh()
							return post.say("游客要去的是"+DEST_NAMES[variant]+"，请重新核对")
						mapped = true
						u._map_route(variant)
						refresh()
						post.say("已确认路线，去把导览图交给游客。")
						return
					if i!=1: return post.say(step())
					if not mapped: return post.say("请先在实体导览板上确认目的地")
					u.tray_leaflet.hide()
					u.visitor_leaflet.show()
					Foley.play(u,Foley.PAPER,-17,1.0,Vector3(3.4,1.0,1.5))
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
			elif stage==5 and u.trash_held and post.player.spare!=u.drop_point:
				u._drop_litter()
			elif stage==6:
				deposited += dt
				u.falling_litter.position.y = lerpf(1.12,.78,clampf((deposited-.20)/.30,0,1))
				if deposited>=.50: u.falling_litter.hide()
				if deposited>=.62:
					finish()
					return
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
			u._clear_bin()
			u.litter.hide()
			u.litter.position = LITTER_HOME
			u.litter_spot.collision_layer = 0
		else:
			u.marker.hide()
			u.marker_spot.collision_layer = 0
			for r in u.map_routes+u.guide_routes: r.hide()
			u._map_reset()
			u.tray_leaflet.show()
			u.visitor_leaflet.hide()
		u.board.text = "找"+u.boss+"试工 · 左边更衣"

static func route_points(variant: int) -> Array[Vector3]:
	var points: Array[Vector3] = [Vector3(-7,0,4),DESTS[variant]]
	if variant==1: points.insert(1,Vector3(-10,0,-20))
	return points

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
	_word("09:00—22:00" if kind==0 else "08:00—19:00",Vector3(-2.25,2.40,1.08),.075,Color("f3dbaa"))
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
	_done(Art.direction(),"园路入口导向",110)
	_word("海盗船入口",Vector3(-4.995,1.63,-.434),.10,DARK)
	_word("沿黄箭头走向站台",Vector3(-4.995,1.39,-.434),.067,DARK)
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
		_add_cap(i+1,Art.pad([Color("367f58"),Color("b24a43")][i],false),Vector3(x,.927,0))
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
	_add_cap(4,Art.pad(Color("378d65"),true),Vector3(-3.81,1.008,-.06))
	_word("检验",Vector3(-4.09,1.09,.08),.055)
	_word("运行",Vector3(-3.53,1.09,.08),.055)
	for i in 2:
		var mi := _lens(Vector3([-4.09,-3.53][i],1.026,-.06),control_indicator_colors[i],false)
		control_indicators.append(mi)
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
	var task_lamp := _lamp(Vector3(-3.81,1.72,-.42),2.6,.38)
	task_lamp.light_color = Color("f5f0d8")
	task_lamp.shadow_enabled = false
	task_lamp.hide()
	_light(Color("b84139"),"待检")
	_spot(Vector3(-3.8,.96,-.06),Vector3(.85,.2,.5),"启动海盗船",4)
	litter = Node3D.new()
	add_child(litter)
	litter.position = LITTER_HOME
	litter.add_child(Art.litter())
	_word("废纸",Vector3(0,.35,0),.085,Color.WHITE,0,litter).outline_size = 7
	litter_spot = Spot.make(litter,Vector3(0,0,0),Vector3(.58,.45,.58),"捡走落地废纸",_use.bind(5))
	litter_spot.collision_layer = 0
	litter.hide()
	bin_lid = Node3D.new()
	add_child(bin_lid)
	bin_lid.position = Vector3(6.3,.915,-.93)
	bin_lid.add_child(Art.bin_lid())
	_word("废纸回收",Vector3(6.30,.64,-.320),.064,DARK)
	bin_spot = Spot.make(self,Vector3(6.30,.90,-.54),Vector3(.60,.40,.56),"投入废纸",_use.bind(6))
	bin_spot.collision_layer = 0
	held_litter = Art.litter()
	held_litter.scale = Vector3.ONE*.63
	add_child(held_litter)
	held_litter.hide()
	falling_litter = Art.litter()
	falling_litter.scale = Vector3.ONE*.63
	add_child(falling_litter)
	falling_litter.position = Vector3(6.3,1.12,-.65)
	falling_litter.hide()
	drop_point = DropLitter.new()
	drop_point.host = self
	add_child(drop_point)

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
	guide_board = Node3D.new()
	add_child(guide_board)
	guide_board.position = Vector3(-4.25,0,-.56)
	guide_board.add_child(Art.big_map().build("星华广场北段公告板"))
	var map_lamp := SpotLight3D.new()
	map_lamp.position = guide_board.position+Vector3(0,2.52,.22)
	map_lamp.rotation.x = -PI/2
	map_lamp.spot_range = 2.25
	map_lamp.spot_angle = 33
	map_lamp.light_energy = .52
	map_lamp.light_color = Color("fff0dc")
	map_lamp.shadow_enabled = false
	map_lamp.distance_fade_enabled = true
	map_lamp.distance_fade_begin = 22
	map_lamp.distance_fade_length = 12
	add_child(map_lamp)
	map_lamp.hide()
	_lamps.append(map_lamp)
	_word("星华广场 · 北段导览",Vector3(0,2.42,.085),.135,Color.WHITE,0,guide_board)
	_word("北 ↑",Vector3(-.64,2.12,.10),.098,DARK,0,guide_board)
	_word("国旗台",Vector3(-.23,2.045,.128),.085,DARK,0,guide_board)
	_word("玻璃圆顶",Vector3(-.24,1.25,.12),.085,DARK,0,guide_board)
	_word("本站",Vector3(.38,1.25,.125),.072,DARK,0,guide_board)
	_word("橙：圆顶 / 红：旗台",Vector3(0,.84,.10),.079,DARK,0,guide_board)
	guide_text = _word("请领取导览资料",Vector3(0,.64,.083),.083,Color.WHITE,0,guide_board)
	for i in 2:
		var y: float = [1.25,1.63][i]
		var c: Color = [Color("d88d36"),Color("bb493c")][i]
		_word(["圆顶","旗台"][i],Vector3(.57,y,.112),.084,DARK,0,guide_board)
		var button := Art.pad(c,true)
		button.rotation.x = PI/2
		_add_cap(i+3,button,Vector3(-4.25+.80,y,-.56+.095))
		# 按钮是地图右缘实际标着目的地的实体，从牌正面E交互。
		_spot(Vector3(-4.25+.80,y-.08,-.56+.095),Vector3(.24,.16,.12),"确认"+DEST_NAMES[i],i+3)
		var mi := _lens(Vector3(-4.25+.52,y+.10,-.56+.13),c,false)
		guide_lenses.append(mi)
		var route := Art.route_line(route_points(i),i)
		guide_board.add_child(route)
		guide_routes.append(route)
		route.hide()
	tray_leaflet = Art.leaflet()
	add_child(tray_leaflet)
	tray_leaflet.position = Vector3(.86,.922,.15)
	visitor_leaflet = Art.leaflet()
	visitor.add_child(visitor_leaflet)
	visitor_leaflet.position = Vector3(.18,1.10,-.32)
	visitor_leaflet.rotation.x = -.28
	visitor_leaflet.hide()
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

func _add_cap(id: int,mi: MeshInstance3D,at: Vector3) -> void:
	add_child(mi)
	mi.position = at
	caps[id] = mi
	cap_home[id] = at
	cap_down[id] = 0.0

func _press_cap(i: int) -> void:
	if not caps.has(i): return
	cap_down[i] = .19
	var shift_ := Vector3(0,0,-.022) if kind==1 else Vector3.DOWN*.025
	caps[i].position = cap_home[i]+shift_

func _lens(at: Vector3,c: Color,on: bool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Art.lens_mesh()
	m.position = at
	m.material_override = Art.lens(c,on)
	add_child(m)
	return m

func _map_route(i: int) -> void:
	for j in 2:
		map_routes[j].visible = j==i
		guide_routes[j].visible = j==i
		guide_lenses[j].material_override = Art.lens([Color("d88d36"),Color("bb493c")][j],j==i)
	var old := Vector3(3.4,0,1.5)
	var distance := 0.0
	for p in route_points(i):
		distance += old.distance_to(p)
		old = p
	guide_text.text = "%s · 约 %d 米"%[DEST_NAMES[i],roundi(distance)]

func _map_reset() -> void:
	guide_text.text = "请领取导览资料"
	for i in 2: guide_lenses[i].material_override = Art.lens([Color("d88d36"),Color("bb493c")][i],false)

func _pick_litter() -> bool:
	if player.riding or player.held or player.flying or player.locked:
		post.say("先站稳，腾出手再捡")
		return false
	if is_instance_valid(player.spare):
		post.say("先把手里的东西放下")
		return false
	trash_held = true
	player.spare = drop_point
	litter.hide()
	litter_spot.collision_layer = 0
	bin_spot.collision_layer = 2
	held_litter.show()
	_pose_litter()
	Foley.play(self,Foley.PAPER,-17,.80,litter.position)
	return true

func _drop_litter() -> void:
	if not trash_held or not post.piece or post.piece.stage!=5: return
	trash_held = false
	if player.spare==drop_point: player.spare = null
	held_litter.hide()
	bin_spot.collision_layer = 0
	var at := to_local(player.global_position+Basis(Vector3.UP,player.facing())*Vector3(0,.01,-.55))
	litter.position = at if absf(at.y)<.35 and at.distance_to(LITTER_HOME)<12 and not player.flying else LITTER_HOME
	litter.show()
	litter_spot.collision_layer = 2
	post.piece.stage = 4
	post.piece.refresh()
	post.say("废纸放下了，随时可以再捡")

func _deposit_litter() -> void:
	trash_held = false
	if player.spare==drop_point: player.spare = null
	held_litter.hide()
	bin_spot.collision_layer = 0
	bin_lid_goal = -1.15
	falling_litter.position = Vector3(6.3,1.12,-.65)
	falling_litter.show()
	Foley.play(self,Foley.PAPER,-17,.73,Vector3(6.3,1.1,-.65))

func _clear_bin() -> void:
	trash_held = false
	if player.spare==drop_point: player.spare = null
	held_litter.hide()
	falling_litter.hide()
	bin_lid_goal = 0.0
	bin_spot.collision_layer = 0

func _pose_litter() -> void:
	held_litter.visible = not player.riding and not player.locked
	var at := player.cam.global_transform*Vector3(.30,-.52,-.57)
	if player.third_person:
		at = player.global_position+Basis(Vector3.UP,player.facing())*Vector3(.26,.92,-.23)
	held_litter.global_transform = Transform3D(Basis(Vector3.UP,player.facing()).scaled(Vector3.ONE*.63),at)
	if player.third_person and player._avatar.visible:
		player._avatar.reach(1,player._avatar.to_local(at+Vector3.UP*.04))

func _light(c: Color,words := "") -> void:
	status_color = c
	signal_material.albedo_color = c
	signal_material.emission = c
	signal_lamp.light_color = c
	for i in control_indicators.size():
		control_indicators[i].material_override = Art.lens(control_indicator_colors[i],i==(1 if c.g>.66 and c.r<c.g else 0) and c!=Color("b84139"))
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
	if visitor.global_position.distance_squared_to(player.global_position)<625.0:
		visitor.pose(_visitor_yaw,0,_visitor_phase,false,false,false,false,false,Vector3(0,0,-pace))
		_leaflet_pose()
	return true

func _visitor_idle(dt: float) -> void:
	if not visitor.visible or visitor.global_position.distance_squared_to(player.global_position)>625.0: return
	var to := to_local(player.global_position)-visitor.position
	if to.length()<5.5 and to.length()>.15: _visitor_yaw = lerp_angle(_visitor_yaw,atan2(-to.x,-to.z),1-exp(-dt*4))
	visitor.pose(_visitor_yaw,0,_visitor_phase,false,false)
	_leaflet_pose()

func _leaflet_pose() -> void:
	if kind==1 and visitor_leaflet.visible:
		visitor.reach(1,visitor_leaflet.position+Vector3(.01,0,.03))

func _needs_visual() -> bool:
	if _detail_near: return true
	if kind==1:
		if marker.visible and marker.global_position.distance_squared_to(player.global_position)<625.0: return true
		if visitor.visible and visitor.global_position.distance_squared_to(player.global_position)<625.0: return true
	else:
		if trash_held or visitor.visible and visitor_goal.is_finite(): return true
		if not is_equal_approx(restraint.rotation.x,restraint_goal) or not is_equal_approx(gauge_bar.position.y,gauge_goal) or not is_equal_approx(bin_lid.rotation.x,bin_lid_goal): return true
		if post.piece and post.piece.stage==1 and measure_text.text=="测量中": return true
	for t in cap_down.values():
		if t>0.0: return true
	return false

func _visual_tick(dt: float) -> void:
	# 无意义的远距离呼吸/箭头/UI 明灭不逐帧跑；工作中的碰撞件过渡仍持续。
	var local_detail := _detail_near or kind==1 and marker.visible and marker.global_position.distance_squared_to(player.global_position)<625.0
	if local_detail: _near_clock = fposmod(_near_clock+dt,TAU*4)
	for id in caps:
		if cap_down[id]>0.0:
			cap_down[id] = maxf(0.0,cap_down[id]-dt)
			var offset := Vector3(0,0,-.022) if kind==1 else Vector3.DOWN*.025
			caps[id].position = cap_home[id]+offset*minf(1.0,cap_down[id]/.13)
	if kind==0:
		restraint.rotation.x = move_toward(restraint.rotation.x,restraint_goal,dt*6.5)
		gauge_bar.position.y = move_toward(gauge_bar.position.y,gauge_goal,dt*1.45)
		bin_lid.rotation.x = move_toward(bin_lid.rotation.x,bin_lid_goal,dt*6.0)
		if trash_held: _pose_litter()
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
		if local_detail: signal_material.emission_energy_multiplier = 1.25+(.20*sin(_near_clock*3) if post.piece and post.piece.stage>=4 else 0.0)
	elif marker.visible and local_detail:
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
		var was_awake := _awake
		_awake = world.in_city and global_position.distance_squared_to(player.global_position)<14400.0
		visible = _awake
		_detail_near = _awake and global_position.distance_squared_to(player.global_position)<625.0
		if not boss_in():
			if post.duty: post.leave()
			elif post.piece: post._abandon()
		if not _awake and post.duty and not post.piece: post.leave()
		if kind==1 and post_spots.size()>1:
			post_spots[1].collision_layer = 2 if post.piece and post.piece.stage==1 else 0
		var dark := world.day_night.hour<7.0 or world.day_night.hour>=17.8
		for lamp in _lamps:
			lamp.visible = _detail_near and dark and boss_in()
		if _awake:
			post.remind()
			if not was_awake:
				_tick_chief(0.0)
			elif not _detail_near and global_position.distance_squared_to(player.global_position)>2025.0:
				chief.actor.visible = boss_in()
				chief.actor.get_meta("spot").collision_layer = 2 if chief.actor.visible else 0
	if _awake:
		if _needs_visual(): _visual_tick(dt)
		# 近处每帧骨骼；25–45米低频；更远不重复空闲坐姿计算。进行中的面谈/领钱照常收尾。
		var chief_close := global_position.distance_squared_to(player.global_position)<2025.0 or _look>=0 or _paying>0
		if chief_close:
			_chief_clock += dt
			if _detail_near or _chief_clock>=.35:
				var tick := _chief_clock
				_chief_clock = 0.0
				_tick_chief(tick)
		else: _chief_clock = 0.0
