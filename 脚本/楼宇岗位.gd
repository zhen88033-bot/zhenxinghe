extends "res://脚本/单位.gd"
## 写字楼空出的工位变成可参与的办公室工作台。楼层流式卸载时清理未完成工单，已赚工资留在行业账。
const Order := preload("res://脚本/楼宇工作单.gd")
const NO_TRIAL := "工作台这会儿没人，等开工再来。"
const PITCH := "读工单、操作设备、验证、交付；你随时可以离开。"
var ASK := ["来试一份工作单？", "做过就更好。", "没做过也没事，照工单核对。", "每件验收后算钱，底薪另计。试一件？"]
var role := ""
var entry := Vector2.ZERO
var note: Label3D
var board: Label3D
var result: Label3D
var labels: Array[Label3D] = []
var lights: Array[MeshInstance3D] = []
var buttons: Array[StaticBody3D] = []
var serial := 0
var drawers: Array[MeshInstance3D] = []
var spare_part: MeshInstance3D
var patch_line: MeshInstance3D
var _registered := false
var _leaving := false
var _desk_color := Color("d7c4ab")
const IN_ACTIVE := Color("d3a34f")
const IN_IDLE := Color("596671")
const IN_OK := Color("39ad76")
const IN_BAD := Color("c85149")

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先把手上的试工交了或离开。"
		return super()
	func locker() -> void:
		if trying: return say("先干完试工这一件")
		super()

func set_up(job: String, tower: Node3D, at: Vector3) -> void:
	role = job
	name = "%s·%d层·%s·%d_%d" % [tower.title,tower.storey+2,job,roundi(tower.info.at.x),roundi(tower.info.at.y)]
	position = at
	var lobby: Vector3 = tower.transform * Vector3(0,0,-tower.hz-1)
	entry = Vector2(lobby.x,lobby.z)
	boss = role+"师傅"
	trade = "楼宇岗位"
	post.free()
	post = Shift.new()
	shift = Vector2(8,19)
	chief_yaw = PI
	build()
	link_post(role,tower.city.travel,tower.city.travel.get_node("../界面"))
	world.city.units.append(self)
	_registered = true

func door() -> Vector2: return entry

func _block(s: Shaper, center: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var a := center-size*0.5
	var b := center+size*0.5
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,Shaper.PLAIN,color)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,Shaper.PLAIN,color)

func _table() -> void:
	var s := Shaper.quick()
	# 工作台居中，背后桌脚，面向前一整条走道，左边主管、右边窄柜。
	_block(s,Vector3(.12,.77,-.22),Vector3(2.82,.075,.70),_desk_color,true)
	for x: float in [-1.15,1.39]:
		for z: float in [-.49,.06]: _block(s,Vector3(x,.38,z),Vector3(.065,.76,.065),STEEL,true)
	_block(s,Vector3(-1.68,.73,-.43),Vector3(.58,.08,.56),_desk_color,true)
	_block(s,Vector3(-1.68,.35,-.43),Vector3(.48,.67,.5),Color("747d82"),true)
	# 工服储物柜置于工作区后右角，不挡前面通道。
	_block(s,Vector3(1.82,.91,-.62),Vector3(.47,1.82,.44),Color("a6adb0"),true)
	_block(s,Vector3(1.82,1.1,-.39),Vector3(.035,.26,.04),DARK)
	# 工单夹、读数终端和提交控制，沿工作台前沿排列。
	_block(s,Vector3(-1.03,.83,-.03),Vector3(.32,.035,.38),Color("f6ecd0"))
	_block(s,Vector3(-1.03,.853,-.15),Vector3(.16,.018,.05),STEEL)
	for i in 3:
		_block(s,Vector3(-1.03,.852,-.09+i*.075),Vector3(.23,.008,.012),Color("7a8184"))
	# 独立检测屏和交付按钮（状态由工单决定）。
	_block(s,Vector3(1.15,1.02,-.29),Vector3(.49,.38,.075),DARK)
	_block(s,Vector3(1.15,1.02,-.246),Vector3(.44,.33,.007),Color("162a35"))
	_block(s,Vector3(1.15,.84,-.28),Vector3(.12,.11,.12),STEEL)
	_block(s,Vector3(1.17,.83,.05),Vector3(.22,.065,.17),Color("3c6576"))
	_block(s,Vector3(1.42,.83,.05),Vector3(.21,.065,.17),Color("3c6576"))
	var tint := Color(Order.ROLES[role][4])
	# 不同工种的三个备选实物造型，各自可对准按 E。
	for i in 3:
		var x := -.58+i*.43
		match role:
			"程序员":
				_block(s,Vector3(x,.97,-.28),Vector3(.37,.31,.07),DARK)
				_block(s,Vector3(x,.97,-.236),Vector3(.32,.26,.013),Color("203a43"))
				_block(s,Vector3(x,.83,-.03),Vector3(.36,.04,.22),Color("727b81"))
			"通信维护员":
				_block(s,Vector3(x,.93,-.22),Vector3(.35,.27,.29),tint.darkened(.3))
				_block(s,Vector3(x,.92,-.065),Vector3(.15,.14,.015),DARK)
				for j in 4: _block(s,Vector3(x-.056+j*.036,.966,-.052),Vector3(.014,.05,.014),Color("e4b568"))
			"机房技术员":
				_block(s,Vector3(x,.96,-.20),Vector3(.36,.33,.29),DARK)
				_block(s,Vector3(x,.95,-.046),Vector3(.28,.19,.02),STEEL)
				_block(s,Vector3(x,.98,-.03),Vector3(.22,.025,.04),Color("435258"))
			"测绘助理":
				_block(s,Vector3(x,.84,-.12),Vector3(.37,.045,.33),Color("e7f2ee"))
				_block(s,Vector3(x,.872,-.11),Vector3(.31,.004,.02),Color("45778d"))
				for j in 5: _block(s,Vector3(x-.14+j*.065,.876,-.08),Vector3(.006,.006,.06),Color("45778d"))
			"会展设计助理":
				_block(s,Vector3(x,.98,-.23),Vector3(.35,.31,.045),[Color("bc704e"),Color("4f9c9d"),Color("beab59")][i])
				_block(s,Vector3(x,1.02,-.2),Vector3(.28,.085,.014),WHITE)
			_:
				_block(s,Vector3(x,.854,-.12),Vector3(.36,.09,.34),tint.lightened(i*.12))
				_block(s,Vector3(x,.907,-.04),Vector3(.26,.012,.17),Color("e9e4cc"))
				for j in 3: _block(s,Vector3(x,.918,-.09+j*.046),Vector3(.18,.006,.009),DARK)
	_done(s,"工作台与设备",65)
	# 维护工位的可拔盘匣、独立备用件和模拟连线。工单改变部件本身的位置与状态，而非只换文字。
	if role in ["通信维护员","机房技术员"]:
		for i in 3:
			var item := Shaper.quick()
			if role == "机房技术员":
				_block(item,Vector3(0,0,0),Vector3(.25,.12,.19),Color("a5abae"))
				_block(item,Vector3(0,.05,.105),Vector3(.24,.025,.05),DARK)
			else:
				_block(item,Vector3(0,0,0),Vector3(.105,.10,.14),Color("d0bf98"))
				for j in 4: _block(item,Vector3(-.039+j*.026,.055,0),Vector3(.015,.012,.12),Color("c09246"))
			var mi := item.build("%d号可换部件"%(i+1))
			add_child(mi)
			mi.position=Vector3(-.58+i*.43,.96,-.016)
			drawers.append(mi)
		var spare := Shaper.quick()
		if role=="机房技术员":
			_block(spare,Vector3(0,0,0),Vector3(.27,.07,.23),Color("aebcc4"))
			_block(spare,Vector3(0,.037,.04),Vector3(.21,.01,.12),Color("d8e3de"))
		else:
			for i in 12:
				var a:=float(i)*TAU/12
				var b:=float(i+1)*TAU/12
				spare.tube(Vector3(cos(a)*.095,.01,sin(a)*.09),Vector3(cos(b)*.095,.01,sin(b)*.09),.016,.016,6,Shaper.PLAIN,Color("db9250"))
			_block(spare,Vector3(.10,.012,.09),Vector3(.07,.05,.09),Color("d3cebb"))
		spare_part=spare.build("备用件")
		add_child(spare_part)
		spare_part.position=Vector3(.72,.84,-.1)
		patch_line=MeshInstance3D.new()
		patch_line.name="已接线"
		add_child(patch_line)
		patch_line.hide()

func build() -> void:
	_table()
	_word(role+"　·　工作单",Vector3(.12,1.94,-.5),.16,Color("d6e5ed"))
	_word("工服",Vector3(1.82,1.47,-.38),.12,Color("263b45"))
	var locker := Spot.make(self,Vector3(1.82,0,-.36),Vector3(.45,1.8,.13),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.56),Vector3(-1.53,1.55,-.08)),"招 "+role,"8:00—19:00\n满18　按件结薪\n找当班师傅")
	_chief(_person(false,Order.ROLES[role][3],39,567),Vector3(-1.68,0,-.79),PI)
	note = _word("",Vector3(.05,1.55,-.46),.105,Color("e2efed"))
	note.outline_size = 8
	board = _word("",Vector3(.04,1.17,-.09),.085,Color("f7e6aa"))
	board.outline_size = 8
	result = _word("",Vector3(1.15,1.04,-.230),.064,Color("bbf2c0"))
	result.outline_size = 4
	var xs := [-1.03,-.58,-.15,.28,1.12,1.43]
	for i in 6:
		var sx: float = xs[i]
		var extent := Vector3(.28,.24,.28) if i in [0,4,5] else Vector3(.37,.4,.34)
		var spot := Spot.make(self,Vector3(sx,.80,-.02 if i in [0,4,5] else -.13),extent,"",_use.bind(i))
		spot.words = _prompt.bind(i)
		buttons.append(spot)
		labels.append(_word(["读单","A","B","C","检测","交付"][i],Vector3(sx,.83,.16),.074,WHITE))
		var mark := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(.075,.035,.045)
		mark.mesh = cube
		mark.position = Vector3(sx,.91,.11)
		add_child(mark)
		lights.append(mark)
		_light(i,IN_IDLE)
	if spare_part:
		var snap := Spot.make(self,Vector3(.72,.8,-.07),Vector3(.28,.22,.30),"",_use.bind(6))
		snap.words = _prompt.bind(6)
		buttons.append(snap)
		labels.append(_word("备用件",Vector3(.72,.83,.16),.074,WHITE))
		var mark := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size=Vector3(.075,.035,.045)
		mark.mesh=cube
		mark.position=Vector3(.72,.94,.11)
		add_child(mark)
		lights.append(mark)
	_lamp(Vector3(.1,2.5,.15),4.8,1.3)
	clear_order(false)

func _light(i: int,color: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.1
	lights[i].material_override = m

func _prompt(i: int) -> String:
	if not post.piece: return "工作台 · 先找值班师傅"
	var order = post.piece
	if i==6: return "更换备用线" if role=="通信维护员" else "更换备用硬盘"
	return ["读取工单",order.alternatives[0],order.alternatives[1],order.alternatives[2],"运行检测","交付验收"][i]

func _use(i: int) -> void:
	if not post.piece: return post.say("先找值班师傅试工。")
	post.piece.use(i)

func refresh_order() -> void:
	var order = post.piece
	if not order: return
	board.text = order.step()
	note.text = order.ticket if order.stage>0 else "工单已到 · 读左侧纸夹"
	result.text = ("通过" if order.tested else "失败") if order.proof.begins_with("检测") or order.proof.begins_with("核验") or order.proof.begins_with("单元") else "待检测"
	if order.proof != "": board.text = order.proof + "\n" + board.text
	for i in 3: labels[i+1].text = order.alternatives[i] if order.stage>0 else "ABC"[i]
	for i in lights.size():
		var c := IN_IDLE
		if order.stage == 0 and i == 0 or order.stage == 1 and i in [1,2,3] or order.stage == 2 and i == 4 and (not order.needs_part() or order.replaced): c = IN_ACTIVE
		if order.stage == 3 and i == 5: c = IN_OK
		if i == 6: c = IN_OK if order.replaced else IN_ACTIVE if order.stage==2 else IN_IDLE
		if i == order.option+1 and order.option>=0: c = IN_OK if order.tested else (IN_BAD if order.stage == 1 else IN_ACTIVE)
		if i in [1,2,3] and role in ["机房技术员","通信维护员"] and order.stage > 0 and order.option < 0: c = IN_BAD if i == order.correct+1 else IN_OK
		_light(i,c)
	_refresh_parts(order)

func _refresh_parts(order) -> void:
	if not spare_part: return
	for i in drawers.size():
		drawers[i].position.z = .13 if order and order.option==i and order.stage==2 and not order.replaced else -.016
	spare_part.visible = not order or not order.replaced
	patch_line.hide()
	if role=="通信维护员" and order and order.replaced and order.option>=0:
		var x: float = -.58 + float(order.option)*.43
		var s := Shaper.quick()
		s.path([Vector3(x,.96,.035),Vector3(x,.87,.12),Vector3(.70,.85,.12),Vector3(.72,.84,-.1)],.017,7,Shaper.PLAIN,Color("db9250"))
		patch_line.mesh=s.mesh()
		patch_line.show()

func clear_order(done: bool) -> void:
	if not board: return
	note.text = "工作单已交付" if done else "找当班师傅领工单"
	board.text = "下一件待派发" if done else "先试一件 · 柜子换工服"
	result.text = "验收通过" if done else "待机"
	for i in 3: labels[i+1].text = "ABC"[i]
	for i in lights.size(): _light(i, IN_OK if done and i == 5 else IN_IDLE)
	_refresh_parts(null)

func trial() -> Node: return next_piece() if boss_in() else null
func next_piece() -> Node:
	if not boss_in(): return null
	var p := Order.new()
	p.setup(role,serial+post.row().count,post.today())
	serial += 1
	return p
func geared(_on: bool) -> void: pass

func depart() -> void:
	if _leaving: return
	_leaving = true
	if _registered:
		if post.duty: post.leave("已离开楼层，工服还给同事，工资仍记在账上")
		elif post.piece: post._abandon()
		if hud.asks.visible and hud.asks.who == boss: hud.asks.close()
		world.city.units.erase(self)
		_registered = false

func _exit_tree() -> void:
	if _registered and is_instance_valid(world) and is_instance_valid(world.city): world.city.units.erase(self)

func _physics_process(dt: float) -> void:
	if not _registered or _leaving: return
	_tick_chief(dt)
	if (post.duty or post.trying) and not boss_in():
		if post.duty: post.leave()
		elif post.piece: post._abandon()
