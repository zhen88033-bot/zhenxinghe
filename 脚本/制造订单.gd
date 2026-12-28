extends RefCounted
## 订单协作工作岛：原生产线出合格品，订单工友和玩家做独立的包装分流，验收后才回流真实成品库存。
const Book := preload("res://脚本/制造订单账.gd")
const Shop := preload("res://脚本/制造专线.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Cell := preload("res://脚本/制造合装.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Piece := preload("res://脚本/活计.gd")
const F := Hall.F
const TINT := Color("526a70")
const WHITE := Color("f3eee3")
const DARK := Color("253137")
const DESKS := Vector3(-7.8,F,-27.04)
const NPC_HOME := Vector3(-10.0,F,-28.20)
const NPC_TAG := Vector3(-9.05,F,-28.20)
const NPC_OUT := Vector3(-8.12,F,-28.20)
const CLIENT := {
	"C1":["社区晨配","便利店补货"], "C2":["社区团购","门店礼盒"], "C3":["校服补单","商场上新"],
	"C4":["民宿补件","家具门店"], "C5":["工地补料","建材门店"], "C6":["民用设备备件","通用件门店"],
	"C7":["学校补书","书店备货"], "C8":["模拟外包装急件","模拟外包装常单"], "C9":["民用展示板补件","展示板备货"]}
var unit
var special := Shop.new()
var parent: Node3D
var actor: Node3D
var code := ""
var day := -1
var opened := false
var npc := -1
var npc_phase := "等待"
var npc_timer := 4.0
var npc_yaw := PI
var npc_walk := 0.0
var npc_wait := false
var chat := 0.0
var job: Piece
var chosen := -1
var wrapper := -1
var sealed := false
var handled := false
var mistakes := 0
var tags: Array[StaticBody3D] = []
var tickets: Array[StaticBody3D] = []
var seal_spot: StaticBody3D
var output_spot: StaticBody3D
var talk: StaticBody3D
var board: Label3D
var player_note: Label3D
var npc_note: Label3D
var product: MeshInstance3D
var held: MeshInstance3D
var npc_product: MeshInstance3D
var npc_hand: MeshInstance3D
var tray: MeshInstance3D
var colors: Array
var glyphs: Array
var slow := 0.0

func link(owner) -> void:
	unit = owner
	code = unit.info.id
	unit.player.life.restored.connect(reset)

func at(x: float,y: float,z: float) -> Vector3: return Vector3(x,F+y,z)
func row() -> Dictionary: return Book.row(unit.player.life,code,unit.world.day_night.date)
func title(i: int) -> String: return CLIENT[code][i]
func variant(i: int) -> int: return Book.variant(code,unit.world.day_night.date,i)
func label(i: int) -> String: return glyphs[variant(i)]
func pending(i: int) -> int: return Book.LIMITS[i]-int(row().done[i])-int(npc==i)-int(chosen==i)
func working() -> bool: return opened and unit.open_now() and not unit.outage and unit.running
func can_player(i: int) -> bool:
	return working() and unit.post.duty and unit.post.piece==null and not unit.hands_full() and pending(i)>0 and unit.crew.can_order()

func _mesh(where_: Vector3,mesh: Mesh,scale_: float=1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = where_
	m.scale = Vector3.ONE*scale_
	parent.add_child(m)
	return m
func _sign(words: String,where_: Vector3,size: float,ink: Color=WHITE) -> Label3D:
	return unit._word(words,where_,size,ink,PI,parent)
func _block(s: Shaper,x: float,y: float,z: float,dx: float,dy: float,dz: float,c: Color,solid:=false) -> void:
	if solid: s.solid_box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,c)
	else: s.box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,c)

func setup(parent_: Node3D,worker: Node3D) -> void:
	parent = Node3D.new()
	parent.name = "订单包装岛"
	parent_.add_child(parent)
	actor = worker
	actor.position = NPC_HOME
	colors = Cell.data(unit.info.make).colors
	glyphs = Cell.data(unit.info.make).names
	var s := Shaper.quick()
	# 紧贴原车间前墙，下方不侵入主通道；实物包装台、两色标签盒、压印器与出货轨。
	_block(s,-7.57,F+0.84,-27.04,5.31,.10,.72,Color("bec6c5"),true)
	for x in [-10.12,-8.05,-5.05]:
		for z in [-27.30,-26.78]: _block(s,x,F+.39,z,.095,.78,.095,TINT,true)
	_block(s,-7.57,F+.36,-26.78,5.12,.075,.26,TINT)
	_block(s,-7.8,F+1.51,-26.68,4.75,1.01,.055,DARK)
	for i in 2:
		var x: float = [-7.45,-6.63][i]
		_block(s,x,F+.92,-27.26,.62,.085,.27,colors[i])
		_block(s,x,F+1.045,-26.88,.65,.26,.10,Color("ded5c2"))
		_block(s,x,F+1.06,-26.938,.54,.19,.018,Color("ece3ce"))
	for x in [-9.12,-5.79]:
		_block(s,x,F+1.04,-26.94,.48,.32,.37,TINT)
		_block(s,x,F+1.23,-26.95,.34,.11,.24,Color("b5c2bf"))
		_block(s,x,F+1.105,-27.16,.34,.095,.025,Color("1a544a"))
	for x in [-8.12,-5.24]:
		_block(s,x,F+.93,-27.04,.48,.09,.54,Color("72977b"))
		for z in [-27.28,-26.8]: _block(s,x,F+1.025,z,.47,.12,.045,Color("72977b"))
	parent.add_child(s.build("实体订单贴标与验收台"))
	board = _sign("",at(-7.8,1.57,-26.72),.133)
	npc_note = _sign("",at(-9.02,1.91,-26.72),.10)
	player_note = _sign("",at(-6.42,1.91,-26.72),.10)
	for i in 2:
		var x: float = [-7.45,-6.63][i]
		_sign(glyphs[i],at(x,.99,-27.42),.105,DARK)
		_sign(["急单","常单"][i],at(x,1.06,-26.951),.11,DARK)
		tickets.append(Spot.make(parent,at(x,.92,-26.88),Vector3(.62,.32,.15),"",_request.bind(i)))
		tickets[i].words = _ticket_words.bind(i)
		tags.append(Spot.make(parent,at(x,.89,-27.25),Vector3(.60,.12,.27),"",select.bind(i)))
		tags[i].words = _tag_words.bind(i)
	seal_spot = Spot.make(parent,at(-5.79,.9,-26.99),Vector3(.51,.37,.42),"",seal)
	seal_spot.words = _seal_words
	output_spot = Spot.make(parent,at(-5.24,.9,-27.04),Vector3(.45,.26,.55),"",deliver)
	output_spot.words = _output_words
	_sign("验收",at(-5.24,.91,-27.37),.10,DARK)
	product = _mesh(at(-6.73,.91,-27.04),Hall.carton(unit.info.tint),.61)
	product.hide()
	held = _mesh(at(-5.79,.91,-27.04),Hall.carton(unit.info.tint),.72)
	held.hide()
	npc_product = _mesh(at(-9.98,.91,-27.04),Hall.carton(unit.info.tint),.72)
	npc_product.hide()
	tray = _mesh(at(-8.12,.94,-27.04),Hall.carton(unit.info.tint),.62)
	tray.hide()
	npc_hand = MeshInstance3D.new()
	npc_hand.position = Vector3(0,.91,-.42)
	npc_hand.scale = Vector3.ONE*.72
	actor.add_child(npc_hand)
	npc_hand.hide()
	talk = Spot.make(actor,Vector3.ZERO,Vector3(.65,1.8,.65),"",_talk)
	talk.words = func() -> String: return "订单工友 · "+npc_phase if opened else ""
	special.setup(self,parent_)
	opened = true
	slow = 0
	_refresh()

func _ticket_words(i: int) -> String:
	if chosen>=0: return "订单牌 · "+title(i)
	return "接%s订单 · %s · 余%d"%[title(i),label(i),maxi(0,pending(i))]
func _tag_words(i: int) -> String:
	return "取%s外包装标识"%glyphs[i] if chosen>=0 and special.done and not sealed else "%s标识盒"%glyphs[i]
func _seal_words() -> String:
	return "压印封签" if chosen>=0 and wrapper>=0 and not sealed else "订单封签机"
func _output_words() -> String:
	return "验收并转入成品库存" if chosen>=0 and sealed and handled else "订单验收架"
func _talk() -> void:
	chat = 1.8
	unit.post.say("订单工友："+("先保急单，再做常单。外包装要对款，不能拿错。" if npc<0 else ("抱着箱，你先让一下。" if npc_wait else "正在%s%s；仍给一般生产留合格品。"%[npc_phase,title(npc)])),4)
func _request(i: int) -> void:
	if not unit.post.duty:
		unit.post.say("换上工服后可以接单。订单同事优先做有交期的急单。",4)
	elif unit.post.piece:
		unit.post.say("先完成手里的工作或放下，再接订单。",4)
	elif not can_player(i): unit.post.say("订单已满，或合格品不足、成品位已满、设备停工。",4)
	else:
		var j := OrderJob.new()
		j.station = self
		j.index = i
		unit.post._start(j)

class OrderJob extends Piece:
	var station
	var index := 0
	func begin() -> void:
		title = "定制订单包装"
		minutes = 1.15
		brief = "先到旁边专线完成%s，再封签送到绿色验收架。"%Shop.VERBS[station.code]
		station.begin_player(self,index)
	func where() -> Vector3: return station.unit.to_global(DESKS)
	func step() -> String: return station.player_note.text if is_instance_valid(station.player_note) else brief
	func tick(_dt: float) -> void:
		if not station.opened or not station.unit.open_now() or station.day!=station.unit.world.day_night.date or station.chosen<0:
			if post.piece==self: post._put_down()
	func clear() -> void: station.cancel_player(self)

func begin_player(j: Piece,i: int) -> void:
	if pending(i)<=0 or not unit.crew.reserve_order(): return
	job = j
	chosen = i
	wrapper = -1
	sealed = false
	handled = false
	mistakes = 0
	product.mesh = Hall.carton(unit.info.tint)
	product.hide()
	special.begin(variant(i))
	_refresh()
func special_done() -> void:
	if chosen<0: return
	wrapper = variant(chosen)
	product.mesh = Hall.carton(colors[wrapper])
	product.show()
	_refresh()
func select(i: int) -> void:
	if chosen<0 or not special.done or sealed or not working() or job!=unit.post.piece: return
	wrapper = i
	product.mesh = Hall.carton(colors[i])
	_refresh()
func seal() -> void:
	if chosen<0 or sealed or not working() or job!=unit.post.piece or unit.hands_full(): return
	if not special.done:
		unit.post.say("先完成专线工序，再封签。",3)
		return
	if wrapper<0: return
	if wrapper!=variant(chosen):
		mistakes += 1
		unit.post.say("订单款式不符，封签机拒绝。请换正确标识。",3)
		return
	sealed = true
	handled = true
	product.hide()
	held.mesh = Hall.carton(colors[wrapper])
	held.show()
	unit.tool.hold = Vector3(0,-.60,.68)
	unit.tool.turn = 0
	unit.tool.lift = .12
	unit.tool.grip = .24
	unit.tool.take(held,func() -> String: return "放回未交验的订单箱",_drop,_drop)
	_refresh()
func _drop() -> void:
	if job and unit.post.piece==job: unit.post._put_down()
func deliver() -> void:
	if chosen<0 or not sealed or not held.visible or unit.tool.thing!=held or job!=unit.post.piece or not working() or day!=unit.world.day_night.date: return
	var i := chosen
	if row().done[i]>=Book.LIMITS[i] or not unit.crew.accept_order(): return
	var r := row()
	r.done[i] += 1
	var timely: bool = unit.world.day_night.hour<=Book.DUE[i]
	if timely: r.ontime[i] += 1
	r.player[i] += 1
	var j := job
	j.minutes = (2.0 if i==0 and timely else 1.45)*maxf(.65,1.0-.06*(mistakes+special.mistakes))
	unit.tool.free_hands()
	held.hide()
	held.position = at(-5.79,.91,-27.04)
	chosen = -1
	job = null
	sealed = false
	handled = false
	special.clear()
	j.finish()
	_refresh()
func cancel_player(j: Piece) -> void:
	if j!=job: return
	if chosen>=0: unit.crew.release_order()
	if is_instance_valid(held):
		if unit.tool.thing==held: unit.tool.free_hands()
		held.hide()
		held.position = at(-5.79,.91,-27.04)
	if is_instance_valid(product): product.hide()
	job = null
	chosen = -1
	wrapper = -1
	sealed = false
	handled = false
	if is_instance_valid(special.root): special.clear()
	if opened: _refresh()

func _choose() -> int:
	if code=="C6" and "worker_career" in unit:
		var preferred:int=unit.worker_career.preferred()
		if preferred>=0:return preferred
	# 紧急单截止前优先，之后让常单先走，晚到的急件仍可补做。
	var order := [0,1] if unit.world.day_night.hour<=Book.DUE[0] else [1,0]
	for i in order: if pending(i)>0: return i
	return -1
func _walk(to: Vector3,dt: float) -> bool:
	var d := to-actor.position
	if d.length()<.04: return true
	var next := actor.position.move_toward(to,dt*1.1)
	var me: Vector3 = unit.to_local(unit.player.global_position)
	npc_wait = absf(me.y-next.y)<1.6 and Vector2(me.x-next.x,me.z-next.z).length()<.70 and (me-actor.position).dot(d)>0
	if not npc_wait:
		actor.position = next
		npc_yaw = lerp_angle(npc_yaw,atan2(-d.x,-d.z),1-exp(-dt*8))
		npc_walk += dt*6.8
	return false
func _npc_release() -> void:
	if npc>=0:
		unit.crew.release_order()
		if code=="C6" and "worker_career" in unit:unit.worker_career.npc_cancelled(npc)
	npc = -1
	npc_phase = "等待"
	npc_timer = 3.0
	npc_wait = false
	if is_instance_valid(actor): actor.position = NPC_HOME
	if is_instance_valid(npc_product):
		npc_product.hide()
		npc_product.position = at(-9.98,.91,-27.04)
	if is_instance_valid(npc_hand): npc_hand.hide()
	if is_instance_valid(tray): tray.hide()
	if is_instance_valid(special.root): special.npc_clear()
func tick(dt: float,t: float) -> void:
	if not opened: return
	var date: int = unit.world.day_night.date
	if date!=day:
		if job and unit.post.piece==job: unit.post._put_down()
		_npc_release()
		day = date
	if not unit.open_now():
		if npc_phase!="等待": _npc_release()
		actor.hide()
		talk.collision_layer = 0
		return
	actor.show()
	talk.collision_layer = 0 if chosen>=0 else 2
	chat = maxf(0.0,chat-dt)
	if working() and chat<=0:
		match npc_phase:
			"等待":
				npc_timer -= dt
				if npc_timer<=0:
					var i := _choose()
					# 只用盈余，先保原班组装箱和常规出货。
					if i>=0 and unit.crew.passed>0 and (unit.crew.passed>=2 or unit.crew.boxes>0 or unit.stack>0) and unit.crew.reserve_order():
						npc = i
						if code=="C6" and "worker_career" in unit:unit.worker_career.npc_assigned(npc)
						npc_product.mesh = Hall.piece(unit.info.make)
						npc_product.show()
						npc_timer = 1.25
						npc_phase = "领合格品"
					else: npc_timer = 2.0
			"领合格品":
				npc_timer -= dt
				if npc_timer<=0:
					npc_product.hide()
					npc_hand.mesh = Hall.piece(unit.info.make)
					npc_hand.show()
					npc_phase = "送专线"
			"送专线":
				if _walk(Shop.STAFF,dt):
					npc_hand.hide()
					special.npc_begin(variant(npc))
					npc_timer = .7
					npc_phase = "专线工序"
			"专线工序":
				npc_timer -= dt
				if npc_timer<=0:
					if special.npc_step():
						npc_phase = "专线验收"
						npc_timer = 1.0
					else: npc_timer = .7
			"专线验收":
				npc_timer -= dt
				if npc_timer<=0:
					special.npc_clear()
					npc_hand.mesh = Hall.carton(unit.info.tint)
					npc_hand.show()
					npc_phase = "搬到封签机"
			"搬到封签机":
				if _walk(NPC_TAG,dt):
					npc_hand.hide()
					npc_product.position = at(-9.12,.91,-27.04)
					npc_product.mesh = Hall.carton(colors[variant(npc)])
					npc_product.show()
					npc_phase = "核对封签"
					npc_timer = 2.2
			"核对封签":
				npc_timer -= dt
				if npc_timer<=0:
					npc_product.hide()
					npc_hand.mesh = Hall.carton(colors[variant(npc)])
					npc_hand.show()
					npc_phase = "送验收架"
			"送验收架":
				if _walk(NPC_OUT,dt):
					if row().done[npc]<Book.LIMITS[npc] and unit.crew.accept_order():
						var r := row()
						r.done[npc] += 1
						if unit.world.day_night.hour<=Book.DUE[npc]: r.ontime[npc] += 1
						tray.mesh = Hall.carton(colors[variant(npc)])
						tray.show()
						if code=="C6" and "worker_career" in unit:unit.worker_career.npc_completed(npc,r.done[npc],variant(npc))
					else:
						unit.crew.release_order()
						if code=="C6" and "worker_career" in unit:unit.worker_career.npc_cancelled(npc)
					npc = -1
					npc_hand.hide()
					npc_product.position = at(-9.98,.91,-27.04)
					npc_phase = "返回"
			"返回":
				if _walk(NPC_HOME,dt):
					tray.hide()
					npc_phase = "等待"
					npc_timer = 2.8
	var moving: bool = npc_phase in ["送专线","搬到封签机","送验收架","返回"] and working() and chat<=0 and not npc_wait
	var yaw: float = npc_yaw if moving else PI
	# 默认朝工作台（+Z）；闲聊时转身面对玩家，暂停手里工作。
	if not moving: yaw = PI
	if chat>0:
		var d: Vector3 = unit.to_local(unit.player.global_position)-actor.position
		yaw = atan2(-d.x,-d.z)
	actor.pose(yaw,0,npc_walk,false,false,npc_hand.visible,false,false,Vector3(0,0,-1.1) if moving else Vector3.ZERO)
	if npc_hand.visible:
		actor.reach(0,Vector3(-.24,1.02,-.42))
		actor.reach(1,Vector3(.24,1.02,-.42))
	elif npc_phase in ["领合格品","专线工序","专线验收","核对封签"] and working() and chat<=0:
		actor.head.rotation.x = -.32
		actor.reach(1,Vector3(.18,1.04+.05*sin(t*3),-.43))
	slow -= dt
	if slow<=0:
		slow = .45
		_refresh()
func _refresh() -> void:
	if not opened or not is_instance_valid(board): return
	var r := row()
	board.text = "定制订单 · %s %s %d/%d 14:30\n%s %s %d/%d 21:30\n准时备货 %d · 玩家完成 %d · 合格品 %d"%[title(0),label(0),r.done[0],Book.LIMITS[0],title(1),label(1),r.done[1],Book.LIMITS[1],r.ontime[0]+r.ontime[1],r.player[0]+r.player[1],unit.crew.passed]
	for i in 2:
		tickets[i].collision_layer = 2 if chosen<0 else 0
		tags[i].collision_layer = 2 if chosen>=0 and special.done and not sealed else 0
	seal_spot.collision_layer = 2 if chosen>=0 and not sealed else 0
	output_spot.collision_layer = 2 if chosen>=0 and sealed else 0
	npc_note.text = "工友："+("等过道" if npc_wait else (Shop.VERBS[code] if npc_phase=="专线工序" else npc_phase))+(" / "+title(npc) if npc>=0 else "")
	player_note.text = "接单：先看订单牌，再到专线" if chosen<0 else ("抱到绿色验收架" if sealed else ("%s · %s · 去封签"%[title(chosen),label(chosen)] if special.done else "先到旁边专线："+Shop.VERBS[code]))
func reset() -> void:
	if job: cancel_player(job)
	_npc_release()
	day = -1
func fold() -> void:
	reset()
	opened = false
	tags.clear()
	tickets.clear()
	actor = null
	parent = null
