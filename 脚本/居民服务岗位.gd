extends Node3D
## 店铺流送状态与行业账分开：跟着真实店面加载，离店就下班/放下半成品；工资和录用保留在岗位账。
const Orders := preload("res://脚本/居民服务订单账.gd")
const Visual := preload("res://脚本/居民服务美术.gd")
const Post := preload("res://脚本/岗位.gd")
const Work := preload("res://脚本/居民服务活计.gd")
const Art := preload("res://脚本/沿街陈设.gd")
const Maker := preload("res://脚本/搬货.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const RED := Color("ad3630")
const LIGHT := Color("fff2cf")
const JOBS := {9:"美发助理",13:"洗衣工",11:"手机维修学徒",3:"汽修学徒"}
const NO_TRIAL := "这会儿没有空工位，等一等再来。"
const PITCH := "先做一单试工。换工服上班、下班，干完的工资找我当面结。"
var ASK := []
var trade := "居民服务"
var boss := "店长"
var radio := "店里"
var post = Post.new()
var world: Travel
var hud
var player: Player
var folk: Node3D
var shop: Dictionary
var street: Node3D
var kind := 0
var sign: Label3D
var locker_label: Label3D
var board: Label3D
var desk := Vector3.ZERO
var doorway := 1.3 # 供街道设施预留门口宽度，别把路灯/箱子摆到门中
var chair := -1
var washer := -1
var retiring := false
var shift := Vector2(8,20)
var client: Node3D
var out_path: Array[Vector3] = []
var phase := 0.0
var departing := false
var draw_root: Node3D
var task_light: OmniLight3D
var light_lens: MeshInstance3D
var light_due := .0
var lamp_on := false
var light_base := .55
var _pay_note: Node3D
var _pay_t := 0.0
var service_note: Label3D
var npc_work: Node
var npc_worker: Node3D
var npc_guest: Node3D
var npc_wait := 10.0
var npc_phase := 0.0
var npc_path: Array = []
var npc_depart := false

class Shift extends "res://脚本/岗位.gd":
	func reset() -> void:
		if piece and not piece.service_order.is_empty(): piece.service_order.closed = true
		unit._cancel_npc(false)
		super()
	func _refuse() -> String:
		if not unit.boss_in(): return "今天还没营业"
		for other in world.city.units:
			if other!=unit and other.post.trying: return "先完成手头的试工"
		return super()
	func locker() -> void:
		if trying: return say("先做完这单试工")
		if not duty and not unit.boss_in(): return say("等店里开门再换工服")
		super()
	func meet() -> void:
		# 只在参加试工时才开新账。流送门店很多，避免散步问话就把存档挤满。
		if not row().on and not row().owed and not trying:
			var w: Dictionary = player.life.data.get("trade",{}).get("work",{})
			if not w.has(String(unit.name)) and w.size()>=190: return say("已有太多门店的工作记录了")
		super()

static func supports(b: Dictionary) -> bool:
	return b.layout in [9,11,13] and (b.layout!=11 or "维修" in b.title) and (b.layout!=9 or not "美甲" in b.title)

func attach(owner_: Node3D,s: Dictionary) -> void:
	folk = owner_
	shop = s
	kind = s.b.layout
	# 世界坐标不随重定位改变；开间 seed/index 唯一。避免把同名店的欠薪混起来。
	name = "%s·%s-%s"%[s.b.title,str(s.b.seed_id),str(s.b.index)]
	s.root.add_child(self)
	desk = Vector3(0,1.09,-6.65)
	var ui = owner_.city.travel.get_parent().get_node_or_null("界面")
	if ui==null: ui = owner_.get_tree().current_scene.get_node("界面")
	link(owner_.city.travel,ui)
	_build()
	owner_.city.units.append(self)

func install_garage(s: Node3D) -> void:
	street = s
	kind = 3
	name = "星华里汽修班"
	boss = "修车领班"
	s.rooms["汽修店"].add_child(self)
	desk = Vector3(3.9,1.05,-3.8)
	_build()
	s.daily.world.city.units.append(self)

func link(travel: Travel,owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	post.free()
	post = Shift.new()
	add_child(post)
	post.link(self,JOBS[kind],world,hud)
	ASK = ["来试%s？以前做过吗？"%post.job,"那好。","我给你留了一单，照着工具和顾客做就行。","工资按件记，先试一单？"]
	hud.atlas.places[String(name)] = hud.atlas._city+door()
	post.changed.connect(_changed)
	if sign: _changed()

## 市区原有单位在开城时统一 build()；商业街 setup 可能先挂入汽修班。
## 两条建造路径都只能造一次。
func build() -> void:
	if not is_instance_valid(sign): _build()

func door() -> Vector2:
	var city_node: Node = get_parent()
	while city_node!=null and not city_node is City: city_node = city_node.get_parent()
	# both fixed repair shop and streamed storefronts are below the actual City node.
	var gate := Vector3(0,0,5.8) if kind==3 else Vector3(float(shop.b.door),0,1.15)
	var p := to_global(gate) if city_node==null else (city_node as City).to_local(to_global(gate))
	return Vector2(p.x,p.z)

func _build() -> void:
	if is_instance_valid(sign): return
	# 招工牌和工作卡是实体。放在店内后柜边，不堵门，不遮原来的收银互动。
	if kind==3:
		_box(self,desk+Vector3(0,-.53,-.16),Vector3(1.3,1.01,.60),Color("566673"))
		_box(self,desk+Vector3(0,-.01,-.16),Vector3(1.4,.075,.72),Color("b2b3ae"))
		var cabinet := StaticBody3D.new()
		add_child(cabinet)
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(1.3,1.0,.6)
		cs.position = desk+Vector3(0,-.53,-.16)
		cabinet.add_child(cs)
	# 一体式台牌，上半部招工，下半部显示当班工序和营业账。
	var base := desk+Vector3(-.50,0,.035)
	var ink := Color("263842")
	var trim := Color("d8b476")
	_box(self,base+Vector3.UP*.014,Vector3(.46,.036,.16),ink)
	_box(self,base+Vector3.UP*.212,Vector3(.51,.38,.038),ink)
	_box(self,base+Vector3(0,.298,.020),Vector3(.49,.19,.006),RED)
	_box(self,base+Vector3(0,.20,.021),Vector3(.49,.006,.006),trim)
	sign = _text(self,"",base+Vector3(0,.30,.025),.067,LIGHT)
	board = _text(self,"",base+Vector3(0,.153,.021),.047,LIGHT)
	service_note = _text(self,"",base+Vector3(0,.079,.021),.026,Color("a7e9d8"))
	_handle(self,base,Vector3(.52,.40,.14),func(): return "跟%s谈工作"%boss if boss_in() else "",func(): post.meet())
	var lock_p := desk+Vector3(.52,.081,.125)
	_box(self,lock_p,Vector3(.41,.17,.19),Color("677982"))
	_box(self,lock_p+Vector3(0,0,.098),Vector3(.275,.084,.009),ink)
	for k in [-1,1]: _box(self,lock_p+Vector3(k*.17,0,.107),Vector3(.014,.07,.024),trim)
	locker_label = _text(self,"",lock_p+Vector3(0,0,.105),.053,LIGHT)
	_handle(self,lock_p-Vector3.UP*.09,Vector3(.42,.19,.22),func(): return post.locker_words() if boss_in() or post.duty else "",func(): post.locker())
	_pay_note = _box(self,desk+Vector3(0,.05,.09),Vector3(.15,.014,.075),Color("bb6670"))
	_pay_note.hide()
	draw_root = Visual.fixture(self)
	task_light = draw_root.get_node("岗位局部灯")
	light_base = task_light.light_energy
	light_lens = Visual.lamp_housing(draw_root,task_light.position+Vector3(0,.24,-.08),kind)
	Visual.shelf_essentials(self).reparent(draw_root,false)
	_changed()

func _changed() -> void:
	if not sign or not world: return
	sign.text = "诚 聘\n"+post.job if post.hiring() else "员工服务\n上岗 · 结薪"
	if not post.piece: _display(board,"试工请洽店长" if post.hiring() else "凭工服卡上岗",.047)
	locker_label.text = "下班归还" if post.duty else "工服卡"

func boss_in() -> bool:
	if retiring or not world: return false
	if kind==3: return street.fronts.has("g02") and street.unavailable("修车")==""
	return shop.open and not folk.stream.alight(shop.b)
func boss_near() -> bool:
	return not retiring and boss_in() and to_global(desk).distance_to(player.global_position)<3.2
func hand_over(_sum: int) -> void:
	_pay_t = 2.4
	_pay_note.show()
func worker_paid(amount: int) -> void: Orders.wage(player.life,String(name),amount)
func geared(_on: bool) -> void: pass

func trial():
	if not boss_in() or player.shop_seated or player.riding or post.piece: return null
	return _new_piece()
func next_piece():
	if not boss_in() or player.shop_seated: return null
	return _new_piece()
func order(n: int):
	var p = Work.new()
	p.setup(kind,n)
	return p
func _new_piece():
	_cancel_npc()
	if kind==9 and (departing or not shop.seats.size() or _free_chair()<0): return null
	if kind==13 and _free_washer()<0: return null
	return order(post.row().count)

func _free_chair() -> int:
	for i in shop.seats.size():
		if shop.taken.has(i) or folk.seat and folk.seat.shop==shop and folk.seat.i==i: continue
		return i
	return -1

func _free_washer() -> int:
	for i in shop.drum:
		if shop.drum[i].t<0: return i
	return -1

func seat_client(order_n := 0) -> bool:
	chair = _free_chair()
	if chair<0: return false
	var q: Array = shop.seats[chair]
	if shop.get("seat_spots",{}).has(chair): shop.seat_spots[chair].collision_layer = 0
	var incoming := is_instance_valid(npc_guest)
	client = npc_guest if incoming else Actor.new()
	if incoming: npc_guest = null
	client.gear = false
	# 各张工单是不同顾客：订单号派生衣着和年龄，不改变理发验收规则。
	var career: String=["会计","大学老师","超市收银员","商场导购"][order_n%4]
	if not incoming:
		client.look = Looks.look(1,career,1,order_n%4,25+(order_n%5)*4,818+order_n%19)
		client.look.style = "长直发"
		add_child(client)
		folk._lit(client)
	client.position = Art.spot(shop.b,q[0],q[1],q[3]-.80,q[2])
	client.sit(folk._yaw(Art.spot(shop.b,q[0],q[1],0,q[2]),Art.spot(shop.b,q[0],q[4],0,q[5])))
	return true

func release_client(done: bool) -> void:
	var old := chair
	chair = -1
	if shop.get("seat_spots",{}).has(old): shop.seat_spots[old].collision_layer = 2
	if not is_instance_valid(client): return
	if not done or retiring:
		client.queue_free()
		client = null
		return
	var q: Array = shop.seats[old]
	client.position = Art.spot(shop.b,q[0],q[1],0,1.55)
	# 完工的新发型跟顾客一起，以人行过道的实际路线走出门。
	var z: float = client.position.z
	out_path = [Vector3(0,.11,z),Vector3(shop.b.door,.11,-.65),Vector3(shop.b.door,.11,1.45)]
	departing = true

func reserve_washer() -> bool:
	washer = _free_washer()
	if washer>=0 and shop.drum[washer].has("spot"): shop.drum[washer].spot.collision_layer = 0
	return washer>=0

func release_washer() -> void:
	if washer>=0 and shop.drum.has(washer) and shop.drum[washer].has("spot"): shop.drum[washer].spot.collision_layer = 2
	washer = -1

func _physics_process(dt: float) -> void:
	if not world or retiring: return
	if _pay_t>0:
		_pay_t -= dt
		if _pay_t<=0: _pay_note.hide()
	var open_now := boss_in()
	# 灯柜在营业/歇业时只需四分之一秒检查一次，远处没有实际补光；
	# 灯罩不隐去，光色随真实工作状态略加强，而非给每件装饰加光源。
	light_due -= dt
	if light_due<=0 and is_instance_valid(task_light):
		light_due=.25
		lamp_on=open_now and world.in_city and global_position.distance_to(player.global_position)<20
		task_light.visible=lamp_on
		task_light.light_energy=light_base*(1.18 if post.piece else 1.0)
		var lm := light_lens.material_override as StandardMaterial3D
		lm.emission_enabled=lamp_on
		lm.albedo_color=Color("fffbe5") if lamp_on else Color("c1c6c4")
	_tick_npc(dt,open_now)
	if light_due>=.249 and is_instance_valid(service_note):
		var note := Orders.note(player.life,String(name))
		_display(service_note,note,.022 if note.contains("\n") else .038)
	if not open_now or not world.in_city or (kind==3 and global_position.distance_to(player.global_position)>35.0):
		if post.duty: post.leave("走远了，交班了；工钱还在账上")
		elif post.trying: post._abandon()
	if departing and is_instance_valid(client):
		if out_path.is_empty():
			client.queue_free()
			client = null
			departing = false
		else:
			var to: Vector3 = out_path[0]
			var gap: Vector3 = to-client.position
			if gap.length()<.04: out_path.pop_front()
			else:
				client.position = client.position.move_toward(to,dt*1.4)
				phase += dt*4
				client.pose(atan2(-gap.x,-gap.z),0,phase,false,false,false,false,false,Vector3(0,0,-1.4))
	elif is_instance_valid(client): client.sit(client.rotation.y)
	if post.piece: _display(board,post.piece.step(),.047)
	# 近店时才提醒，避免成千上万处流送门店长期留在单位数组。
	if boss_near(): post.remind()

## 无玩家当班，店员接待一名顾客。真实工位和工具共用同一套工件，
## 玩家来应聘或进店作业可接管，NPC未完不可计价。
func _actor(at: Vector3, career: String, w: bool) -> Node3D:
	var a := Actor.new()
	a.gear = false
	a.look = Looks.look(int(w),career,1,0,32,abs(hash(String(name)))%1000)
	if career=="会计" and kind==9: a.look.style="长直发"
	add_child(a)
	a.position = at
	if folk: folk._lit(a)
	return a

func _npc_move(actor: Node3D,to: Vector3,dt: float) -> bool:
	var gap := to-actor.position
	gap.y = 0
	if gap.length()<.13: return true
	actor.position = actor.position.move_toward(to,dt*1.45)
	npc_phase += dt*4
	actor.pose(atan2(-gap.x,-gap.z),0,npc_phase,false,false,false,false,false,Vector3(0,0,-1.45))
	return false

func _tick_npc(dt: float,open_now: bool) -> void:
	if not player or not world.in_city or not open_now or post.piece or post.trying or post.duty or global_position.distance_to(player.global_position)>18:
		if is_instance_valid(npc_work) or is_instance_valid(npc_worker) or is_instance_valid(npc_guest): _cancel_npc()
		return
	if npc_depart:
		if is_instance_valid(npc_guest) and not npc_path.is_empty():
			if _npc_move(npc_guest,npc_path[0],dt): npc_path.pop_front()
			return
		if is_instance_valid(npc_guest): npc_guest.queue_free()
		npc_guest = null
		npc_depart = false
		npc_wait = 15.0
		return
	if is_instance_valid(npc_work):
		npc_work.npc_tick(dt)
		return
	var r := Orders.read(player.life,String(name))
	if r.npc_day==post.today() or departing or not Orders.room(player.life,String(name)): return
	npc_wait -= dt
	if npc_wait>0: return
	if kind==9 and _free_chair()<0 or kind==13 and _free_washer()<0:
		npc_wait = 3.0
		return
	# 顾客先从门口走到柜台；美发顾客接单后使用原有座椅。
	if not is_instance_valid(npc_guest):
		var entry := Vector3(0,.10,5.8) if kind==3 else Vector3(shop.b.door,.11,1.45)
		npc_guest = _actor(entry,"会计",true)
		npc_path = [Vector3(0,.11,-.5),Vector3(desk.x,.11,desk.z+1.0)] if kind!=3 else [Vector3(2,.11,4.0),Vector3(3.9,.11,-2.4)]
	if not npc_path.is_empty():
		if _npc_move(npc_guest,npc_path[0],dt): npc_path.pop_front()
		return
	var task = order(r.next)
	task.npc_mode = true
	task.post = post
	npc_worker = _actor(Vector3(desk.x,.11,desk.z+.95),JOBS[kind],kind in [9,13])
	npc_work = task
	add_child(task)
	task.begin()
	if task.fail: _cancel_npc()

func npc_completed(task: Node) -> void:
	if task!=npc_work: return
	npc_work = null
	task.queue_free()
	if is_instance_valid(npc_worker): npc_worker.queue_free()
	npc_worker = null
	if is_instance_valid(npc_guest):
		npc_depart = true
		npc_path = [Vector3(0,.11,-.5),Vector3(shop.b.door,.11,1.45)] if kind!=3 else [Vector3(3.9,.11,3),Vector3(0,.11,7.2)]
	npc_wait = 15.0

func _cancel_npc(record := true) -> void:
	if is_instance_valid(npc_work):
		var task = npc_work
		npc_work = null
		if not record and not task.service_order.is_empty(): task.service_order.closed = true
		task.drop()
		task.queue_free()
	for a in [npc_worker,npc_guest]:
		if is_instance_valid(a): a.queue_free()
	npc_worker = null
	npc_guest = null
	npc_depart = false
	npc_path.clear()
	npc_wait = 10.0

func retire() -> void:
	if retiring: return
	retiring = true
	_cancel_npc()
	# 先清除工服、任务和引用，再释放节点。别把新的同名门店工资覆写掉。
	if post.duty: post.leave("离店交班，工钱还在账上")
	elif post.trying: post._abandon()
	elif post.piece: post._put_down()
	if hud and hud.asks.visible and hud.asks.who==boss: hud.asks.close()
	if world and is_instance_valid(world.city): world.city.units.erase(self)
	if hud and is_instance_valid(hud.atlas): hud.atlas.places.erase(String(name))
	# 同一物理帧重新开门时，旧岗位的场景名和碰撞不能撞上新岗位。
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	for h in find_children("*","StaticBody3D",true,false): h.collision_layer = 0

func use_work(i: int) -> void:
	if post.piece: post.piece.use(i)

func pressing() -> bool:
	return player._key(KEY_E)>0 or player.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _handle(parent: Node3D,at: Vector3,size: Vector3,words: Callable,act: Callable) -> StaticBody3D:
	var allowed := func() -> String:
		return "" if not is_instance_valid(player) or retiring or player.baby or player.held or player.riding or player.flying or player.shop_seated else words.call()
	return Maker.handle(parent,at,size,allowed,act)

func _text(parent: Node3D,title: String,at: Vector3,h: float,tint: Color,yaw := 0.0) -> Label3D:
	var l := Maker.text(parent,title,at,h,tint,yaw,14)
	l.shaded = false
	return l

func _display(label: Label3D, words: String, height: float) -> void:
	if label.text == words: return
	# 工序和累计金额长度会变化，按实际字宽缩放，避免越过台牌边框。
	var width := label.font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_CENTER,-1,label.font_size).x
	label.pixel_size = minf(height/label.font_size,.46/maxf(width,1.0))
	label.text = words

func _box(parent: Node3D,at: Vector3,size: Vector3,tint: Color,glow := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var ob := BoxMesh.new()
	ob.size = size
	var mat := Visual.material(tint,.5,.0,1.0 if glow else .0).duplicate() as StandardMaterial3D
	m.mesh = ob
	m.visibility_range_end = 55
	m.material_override = mat
	parent.add_child(m)
	m.position = at
	return m
