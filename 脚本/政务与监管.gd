extends "res://脚本/单位.gd"
## 政务窗口和市场巡查工作站。业务全部是虚构游戏样本，不提供真实政务/执法指导。
const Carry := preload("res://脚本/搬货.gd")
const Art := preload("res://脚本/批零陈设.gd")
const Work := preload("res://脚本/政务与监管活计.gd")
const P := Shaper.PLAIN
const FORMS := ["商铺登记演练","社保登记样本","婚姻登记样本"]
const CHECKS := ["北摊样秤","南摊样秤","东摊样秤"]
const NO_TRIAL := "下个开放时段再来"
const PITCH := "在不同台面间亲手递送、核对样本，按完成件数记工钱。"
const ASK := ["想来搭手？","熟手更好。","可以从样本开始。","去取一张样本，到审核台核对，再走到交接台交回。"]
var inspect := false
var carry := Carry.new()
var points: Array[StaticBody3D] = []
var models: Array[Node3D] = []
var route_points: Array[StaticBody3D] = []
var route_names := []
var filed: Array[MeshInstance3D] = []
var weight: Node3D
var tags: Array[Label3D] = []
var board: Label3D
var visitor := Errands.Walker.new()
var packet: MeshInstance3D
var packet_spot: StaticBody3D
var _scan := 0.0
var _open := false
var _built := false
var public_flow: Node3D

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for other in world.city.units:
			if other!=unit and other.post.trying: return "先完成手头的试工"
		return super()

func _init() -> void:
	post.free()
	post = Shift.new()

static func settle(city: City) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var script = load("res://脚本/政务与监管.gd")
	var office = script.new()
	office.name = "星华政务服务大厅"
	office.boss = "陈主任"
	office.shift = Vector2(8,18)
	office.gate = Vector3(0,0,5.8)
	# 城东政府地标南侧，给独立的小型大厅留地，不改变政府主体。
	office.transform = Transform3D(Basis.IDENTITY,Vector3(8188,0.1,687))
	for p: Dictionary in city.places:
		if String(p.get("n","")).begins_with("市政府") and p.has("gx"):
			office.transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0.1,p.gz)).translated_local(Vector3(14,0,9))
			break
	result.append(office)
	var market = script.new()
	market.name = "东篱市场巡查台"
	market.inspect = true
	market.boss = "韩师傅"
	market.shift = Vector2(7,19)
	market.gate = Vector3(0,0,2.2)
	result.append(market)
	return result

func align_market() -> void:
	if not inspect: return
	var best := INF
	for p: Dictionary in get_parent().estates.markets.values():
		var d := Vector2(p.gx,p.gz).distance_to(Vector2(7613,-2910))
		if d >= best: continue
		best = d
		transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0.1,p.gz)).translated_local(Vector3(-minf(3.75,p.wide/2-1.5),0,1.1))

func build() -> void:
	if _built: return
	_built = true
	var s := Shaper.quick(43)
	var blue := Color("315d76") if not inspect else Color("396c56")
	var ivory := Color("e1e3d9")
	var slate := Color("555f63")
	if not inspect:
		get_parent().clear_site(transform,Vector2(9,7))
		s.solid_box(-8,-0.13,-6,8,0,5.5,P,ivory)
		s.solid_box(-8,0,-6,-7.75,3.4,5.5,P,ivory)
		s.solid_box(7.75,0,-6,8,3.4,5.5,P,ivory)
		s.solid_box(-8,0,-6,8,3.4,-5.75,P,slate)
		s.solid_box(-8,3.3,-6,8,3.58,5.5,P,ivory)
		for x in [-8.0,-2.7,2.7,7.75]:
			s.solid_box(x,0,5.25,x+0.25,3.3,5.5,P,blue)
		for x in [-6.3,0.0,6.3]:
			Art.box(s,x,0,3.35,1.7,0.42,0.57,slate)
			Art.box(s,x,0.42,3.35,1.8,0.075,0.64,blue)
		for i in range(-7,8):
			Art.box(s,i,0.002,0,0.008,0.005,10.2,Color("adb4b2"))
		_word("星华政务服务大厅",Vector3(0,3.05,5.55),0.32,blue)
	else:
		for x in [-2.15,2.15]:
			s.solid_box(x,0,-0.44,x+0.08,2.5,-0.36,P,slate)
		Art.box(s,0,2.42,0,4.5,0.09,1.6,blue)
		_word("市场巡查 · 样秤公示",Vector3(0,2.26,0.85),0.19)
	var coords := [Vector3(-4.8,0,-1.5),Vector3(0,0,-1.5),Vector3(4.8,0,-1.5)] if not inspect else [Vector3(-1.45,0,0),Vector3(0,0,0),Vector3(1.45,0,0)]
	var names := ["取样单","核验台","交接台"] if not inspect else ["取检样","样秤台","登记台"]
	for i in 3:
		var at: Vector3 = coords[i]
		var w := 2.2 if not inspect else 1.2
		s.solid_box(at.x-w/2,0,at.z-0.43,at.x+w/2,0.87,at.z+0.38,P,blue)
		Art.box(s,at.x,0.87,at.z,w+0.08,0.07,0.9,ivory)
		Art.box(s,at.x,0.12,at.z+0.39,w*0.86,0.52,0.025,blue.lightened(0.15))
		_word(names[i],at+Vector3(0,0.64,0.425),0.11)
		var m := Art.item(["账本","手机","收银"][i] if not inspect else ["菜筐","秤","账本"][i])
		add_child(m)
		m.position = at+Vector3(0,0.97,0)
		models.append(m)
		var t := _word("",at+Vector3(0,1.56,0.16),0.11,WHITE)
		t.outline_size = 6
		tags.append(t)
		var spot := Spot.make(self,at+Vector3(0,0.93,0),Vector3(1.08,0.52,0.73),"",func(): use_station(i))
		spot.words = prompt_station.bind(i)
		points.append(spot)
	# 交接台真实分格，选错格不会结单。核验时只亮出对应读数，不自动替玩家选。
	points[2].collision_layer = 0
	models[2].hide()
	route_names = ["通过","复核"] if inspect else ["A-蓝","B-绿","C-红"]
	var route_tints := [Color("438eac"),Color("75a068"),Color("b9635f")]
	for i in route_names.size():
		var rpos: Vector3 = coords[2]+Vector3((i-(route_names.size()-1)*0.5)*(0.48 if inspect else 0.64),0.95,0)
		var tray := Shaper.quick()
		Art.box(tray,0,0,0,0.40,0.065,0.59,route_tints[i])
		Art.box(tray,0,0.065,-0.28,0.40,0.21,0.045,route_tints[i])
		var tray_mesh := _done(tray,"业务分格")
		tray_mesh.position = rpos
		_word(route_names[i],rpos+Vector3(0,0.16,0.3),0.08)
		route_points.append(Spot.make(self,rpos,Vector3(0.40,0.38,0.55),route_names[i]+"交接",func(): route(i)))
		var paper := Shaper.quick()
		for page in 3: Art.box(paper,0.012*page,0.004*page,0,0.25,0.006,0.32,Color("e7e8de"))
		Art.box(paper,-0.055,0.019,0,0.085,0.003,0.24,route_tints[i])
		var paper_model := _done(paper,"已归档回执")
		paper_model.position = rpos+Vector3(0,0.068,0)
		paper_model.hide()
		filed.append(paper_model)
	if inspect:
		var w := Shaper.quick()
		w.tube(Vector3.ZERO,Vector3.UP*0.13,0.10,0.10,20,P,Color("b9c1c8"),true)
		w.tube(Vector3.UP*0.13,Vector3.UP*0.17,0.035,0.035,12,P,Color("7a858c"),true)
		weight = _done(w,"样秤砝码")
		weight.position = coords[1]+Vector3(-0.11,1.14,0.0)
		weight.hide()
	_done(s,"窗口与巡查陈设")
	var chief_x := -6.8 if not inspect else -2.2
	_chief(_person(true,"会计",38,981+int(inspect)),Vector3(chief_x,0,-0.75),PI)
	var locker_at := Vector3(chief_x+0.5,0,-2.9 if not inspect else -0.8)
	var ls := Shaper.quick()
	ls.solid_box(-0.32,0,-0.2,0.32,1.85,0.2,P,slate)
	Art.box(ls,0,0.08,0.204,0.57,1.69,0.03,blue)
	var lm := _done(ls,"工服柜")
	lm.position = locker_at
	var lock := Spot.make(self,locker_at,Vector3(0.64,1.85,0.48),"",post.locker)
	lock.words = post.locker_words
	_word("更衣",locker_at+Vector3(0,1.58,0.24),0.10)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.82),Vector3(chief_x,1.9,-0.85)),"招搭手","白班 · 满十八岁\n样本核对 · 按件结算")
	board = _word("等候服务",Vector3(0,2.64 if not inspect else 1.96,0.9 if inspect else -1.0),0.16)
	board.outline_size = 7
	visitor.actor = _person(false,"会计",34,1321+int(inspect))
	visitor.at = Vector3(0,0,4 if not inspect else 2.8)
	visitor.actor.position = visitor.at
	add_child(carry)
	packet = Carry.carton("样本")
	add_child(packet)
	packet.hide()
	packet_spot = Spot.make(self,Vector3.ZERO,Vector3(0.48,0.37,0.38),"捡起样本",recover)
	packet_spot.collision_layer = 0
	_lamp(Vector3(0,2.9 if not inspect else 2.3,0),10 if not inspect else 5,1.1)
	if not inspect:
		_lamp(Vector3(-5,2.9,-1),8,1.0)
		_lamp(Vector3(5,2.9,-1),8,1.0)
	clear_order()
	public_flow=preload("res://脚本/文体公服人流.gd").new()
	public_flow.setup(self,9 if inspect else 8)

func link(travel: Travel, owner_hud) -> void:
	link_post("市场巡查搭手" if inspect else "政务窗口助理",travel,owner_hud)
	carry.setup(player)
func trial(): return order(0) if boss_in() else null
func next_piece(): return order(post.row().count+post.today()) if boss_in() else null
func order(n: int):
	var a := Work.new()
	a.setup(inspect,n)
	return a
func geared(_on: bool) -> void: pass
func prompt_station(i: int) -> String:
	if post.piece: return post.piece.prompt(i)
	return ["取样","核对","交接"][i]+" · 先找管事"
func use_station(i: int) -> void:
	if post.piece: post.piece.use(i)
	else: post.say("先找"+boss+"了解岗位")
func archive(i: int) -> void:
	filed[i].show()
	if public_flow and post.piece: public_flow.player_finished()
	# 已完成的归档回执留在台面，直到下一张同类样本覆盖。
func route(i: int) -> void:
	if post.piece: post.piece.submit(i)
	else: post.say("先找"+boss+"了解岗位")
func place_packet(at: Vector3) -> void:
	packet.position = at
	packet.show()
	packet_spot.position = at
	packet_spot.collision_layer = 2
func hide_packet() -> void:
	packet.hide()
	packet_spot.collision_layer = 0
func recover() -> void:
	if post.piece and packet.visible: post.piece.take_packet()
func clear_order() -> void:
	_held = null
	if carry.held: carry.clear()
	hide_packet()
	for t in tags: t.text = ""
	if weight: weight.hide()
	if board: board.text = "找"+boss+"试工 · 自由进出"
func _physics_process(dt: float) -> void:
	if not world or not board: return
	_scan -= dt
	if _scan<=0:
		_scan = 0.4
		_awake = world.in_city and global_position.distance_to(player.global_position)<130
		visible = _awake
		if not _awake: return
		visitor.actor.visible = post.piece!=null and boss_in()
		if _open and not boss_in():
			if post.duty: post.leave()
			elif post.piece: post._abandon()
		_open = boss_in()
		post.remind()
	if public_flow: public_flow.tick(dt,_awake and boss_in(),post.piece!=null)
	if not _awake: return
	_tick_chief(dt)
	if visitor.actor.visible:
		_go(visitor,Vector3(points[0].position.x,0,1.7 if inspect else 0.2),0.8,dt)
		_pose(visitor)
	else: visitor.at = Vector3(0,0,4 if not inspect else 2.8)
