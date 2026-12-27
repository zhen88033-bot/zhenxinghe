extends "res://脚本/活计.gd"
## 只有现场互动有效：各工序有自己的可碰实体，按住 E、离开/松开会停。工序做完改变实物，末件才记一份工资。
const Art := preload("res://脚本/沿街陈设.gd")
const Tool := preload("res://脚本/搬货.gd")
const BODY := preload("res://资源/网格/物件_皮卡_车身.res")
const TIRE := preload("res://资源/网格/物件_皮卡_轮.res")
const SKY := Color("4f8fa9")
const STEEL := Color("b0b5bd")
const CLOTH := Color("c6a9a0")
const INK := Color("29323b")
const STAGE := {
	9:["拿喷壶","给顾客润洗","拿理发剪","按要求修剪","拿吹风机","吹干头发"],
	13:["检查污渍并取衣服","装进洗衣机","启动滚筒","取出洗好的衣服","在工作台熨平"],
	11:["接收坏屏手机","用工具拆下坏屏","取正确的替换屏","装好新的屏幕","按电源试机"],
	3:["摇起千斤顶","松开螺栓卸旧轮","取备胎","装上备胎并紧固","放下千斤顶"]
}
var kind := 0
var seed_n := 0
var index := 0
var held := -1
var elapsed := 0.0
var completed := false
var fail := false
var stage_spots := []
var props := []
var labels := []
var scene: Node3D
var payload: Node3D
var carried_from := -1
var wet_hair: Node3D
var washing := 0.0
var wash_ran := false
var wash_node: Node3D
var wash_prev := 0.0
var spots_extra := []
var phone_body: Node3D
var old_screen: Node3D
var new_screen: Node3D
var correct_screen := 0
var screen_lamp: MeshInstance3D
var crack: Node3D
var car: Node3D
var jack: Node3D
var wheel: Node3D
var spare_wheel: Node3D
var car_body: StaticBody3D
var dirt: Node3D
var fresh: Node3D

class Held extends Node3D:
	var task
	func prompt() -> String: return "放回手里的工具 / 工件"
	func use() -> void:
		if is_instance_valid(task): task.put_back()

func setup(id: int,n: int) -> void:
	kind = id
	seed_n = n
	title = {9:"顾客美发",13:"干洗熨烫",11:"维修破屏",3:"换轮胎"}[kind]
	minutes = {9:1.2,13:1.0,11:1.4,3:1.5}[kind]
	brief = title+" · "+STAGE[kind][0]
	correct_screen = n%3

func begin() -> void:
	var u = post.unit
	scene = Node3D.new()
	scene.name = "居民服务工件"
	u.add_child(scene)
	match kind:
		9: _salon()
		13: _laundry()
		11: _phone()
		3: _garage()
	if fail:
		# 没空位，不给免费工资，也不占客户的座和机器。
		var p = post
		p.call_deferred("_abandon")
		return
	_refresh()

func _box(at: Vector3,size: Vector3,tint: Color,glow := false,parent: Node3D = null) -> MeshInstance3D:
	return post.unit._box(scene if parent==null else parent,at,size,tint,glow)

func _model(parent: Node3D,at: Vector3) -> Node3D:
	var m := Node3D.new()
	parent.add_child(m)
	m.position = at
	return m

func _label(text: String,at: Vector3,parent: Node3D = null) -> Label3D:
	var l: Label3D = post.unit._text(scene if parent==null else parent,text,at,.075,Color("fff2cf"))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l

func _stage(i: int,at: Vector3,size: Vector3,prop: Node3D = null) -> void:
	while stage_spots.size()<=i:
		stage_spots.append(null)
		props.append(null)
		labels.append(null)
	var spot: StaticBody3D = post.unit._handle(scene,at-size.y/2*Vector3.UP,size,func(): return step() if i==index else "",use.bind(i))
	stage_spots[i] = spot
	props[i] = prop
	spot.name = "工序%d"%i
	spot.set_meta("mid",Vector3.UP*size.y/2)
	labels[i] = _label(STAGE[kind][i],at+Vector3.UP*(size.y/2+.12))
	labels[i].hide()

func step() -> String:
	if fail: return "暂时没有工位"
	if completed: return "已交付"
	if kind==13 and index==3 and washing>0: return "滚筒清洗中 · 还剩 %.0f 秒"%ceilf(washing)
	if kind==11 and index==2: return "读取工单，拿 %s 口替换屏"%["A","B","C"][correct_screen]
	return STAGE[kind][mini(index,STAGE[kind].size()-1)]+(" · %d%%"%int(elapsed/_duration(index)*100) if elapsed>0 else "")

func _refresh() -> void:
	for i in stage_spots.size():
		if is_instance_valid(stage_spots[i]):
			stage_spots[i].collision_layer = 2 if i==index and not (kind==13 and i==3 and washing>0) and not (kind==11 and i==2) else 0
		if is_instance_valid(labels[i]): labels[i].visible = i==index
	for i in spots_extra.size():
		spots_extra[i].collision_layer = 2 if kind==11 and index==2 else 0
	if kind==11 and index==2 and is_instance_valid(labels[2]): labels[2].text = "取 %s 口替换屏"%["A","B","C"][correct_screen]

func _duration(i: int) -> float:
	match kind:
		9: return [.25,1.0,.25,2.6,.25,1.1][i]
		13: return [.7,.6,.5,.5,2.0][i]
		11: return [.6,1.5,.25,1.4,.8][i]
		3: return [1.5,1.7,.4,1.5,1.2][i]
	return 1.0

func _reachable(at: Node3D) -> bool:
	return not post.player.riding and not post.player.flying and not post.player.shop_seated and post.player.eye().distance_to(at.global_position+at.get_meta("mid",Vector3.ZERO))<3.1

func use(i: int) -> void:
	if over or fail or i!=index or i>=stage_spots.size(): return
	if kind==13 and i==3 and washing>0: return
	if not is_instance_valid(stage_spots[i]) or not _reachable(stage_spots[i]): return
	held = i
	if kind==13 and i==4: fresh.show()

func choose_screen(i: int) -> void:
	if index!=2 or over or not _reachable(spots_extra[i]): return
	if i!=correct_screen:
		post.say("接口形状对不上，看看工单上的字母")
		return
	new_screen = props[2].get_child(i)
	if _take(new_screen,2): _advance()

func tick(dt: float) -> void:
	if over or fail: return
	if kind==13 and washing>0:
		washing = maxf(0,washing-dt)
		if wash_node: wash_node.rotation.z += dt*11
		if washing<=0: _refresh()
	if held!=index or not is_instance_valid(stage_spots[index]) or post.player.target!=stage_spots[index] or not post.unit.pressing() or not _reachable(stage_spots[index]):
		held = -1
		elapsed = 0
		return
	elapsed += dt
	var ratio := clampf(elapsed/_duration(index),0,1)
	if kind==9 and index==5 and is_instance_valid(wet_hair): wet_hair.scale = Vector3.ONE*lerpf(1,.2,ratio)
	if kind==9 and index==3: post.unit.client.suit.cut(lerpf(.25,1.0,ratio))
	if kind==3 and index==0: car.position.y = ratio*.26
	if kind==3 and index==4: car.position.y = .26*(1-ratio)
	if kind==13 and index==4 and is_instance_valid(fresh): fresh.scale.y = lerpf(1,.30,ratio)
	if elapsed>=_duration(index): _done()

func _advance() -> void:
	held = -1
	elapsed = 0
	index += 1
	if index>=STAGE[kind].size():
		completed = true
		finish()
	else: _refresh()

func _take(ob: Node3D,from: int) -> bool:
	if is_instance_valid(payload): return false
	if is_instance_valid(post.player.spare):
		post.say("先把手里的东西放下")
		return false
	# 同一份工件藏掉台面上的模型，手中拿的是它的复制件；放回/结单时恢复或消耗原件。
	ob.hide()
	payload = Held.new()
	payload.task = self
	post.player.cam.add_child(payload)
	payload.position = Vector3(.24,-.4,-.58)
	var m := ob.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
	payload.add_child(m)
	m.transform = Transform3D.IDENTITY
	if kind==3: m.scale = Vector3.ONE*.44
	m.show()
	post.player.spare = payload
	carried_from = from
	return true

func _put(consumed := true) -> void:
	if not is_instance_valid(payload): return
	if post.player.spare==payload: post.player.spare = null
	payload.queue_free()
	payload = null
	if carried_from>=0 and not consumed:
		var ob: Node3D = new_screen if kind==11 and carried_from==2 else props[carried_from]
		if is_instance_valid(ob): ob.show()
	carried_from = -1

func put_back() -> void:
	if not is_instance_valid(payload): return
	index = carried_from
	_put(false)
	elapsed = 0
	held = -1
	_refresh()
	post.say("放回了，随时再拿")

func _done() -> void:
	if over: return
	match kind:
		9:
			if index%2==0:
				if not _take(props[index],index): elapsed = 0; return
			else:
				if not is_instance_valid(payload): return put_back()
				_put(false)
				if index==3:
					post.unit.client.suit.cut(1.0)
					post.unit.client.look.style = "短发"
				if index==1:
					post.unit.client.suit.mood({"Fcl_EYE_Close":.22})
					if is_instance_valid(wet_hair): wet_hair.show()
				if index==5:
					post.unit.client.suit.mood({})
					if is_instance_valid(wet_hair): wet_hair.hide()
		13:
			if index==0:
				if not _take(props[0],0): elapsed=0; return
			elif index==1:
				_put()
				wash_node.show()
			elif index==2:
				washing = 6.0
			elif index==3:
				if not _take(props[3],3): elapsed=0; return
				wash_node.hide()
			elif index==4:
				_put()
				fresh.show()
		11:
			if index==1:
				old_screen.hide()
				crack.hide()
			elif index==2: return # 三块实体替换屏由各自的互动调用 choose_screen
			elif index==3:
				if not is_instance_valid(payload): return put_back()
				_put()
				screen_lamp.show()
			elif index==4:
				screen_lamp.material_override.emission_enabled = true
				screen_lamp.material_override.emission = SKY
				screen_lamp.material_override.albedo_color = SKY
		3:
			if index==1: wheel.hide()
			elif index==2:
				if not _take(spare_wheel,2): elapsed=0; return
			elif index==3:
				if not is_instance_valid(payload): return put_back()
				_put()
				wheel.show()
			elif index==4: car.position.y = 0
	_advance()

# ───────── O1 美发：真人坐上店里空椅子，喷壶、剪子、吹风机分别用在顾客头上 ─────────
func _salon() -> void:
	var u = post.unit
	if not u.seat_client():
		fail = true
		return
	var q: Array = u.shop.seats[u.chair]
	var head: Vector3 = u.client.position+Vector3.UP*1.50
	wet_hair = _model(scene,head)
	for i in 9:
		var a_ := i*TAU/9
		_box(Vector3(cos(a_)*.115,(i%3-1)*.08,sin(a_)*.115),Vector3(.018,.039,.018),Color("8cc9db"),true,wet_hair)
	wet_hair.hide()
	var x: float = q[1]
	var base := Art.spot(u.shop.b,false,x,.92,.43)
	var a := _model(scene,base+Vector3(0,.02,-.36))
	_box(Vector3(0,.07,0),Vector3(.10,.14,.09),SKY,false,a)
	_box(Vector3(0,.155,.02),Vector3(.09,.04,.13),INK,false,a)
	var b := _model(scene,base+Vector3(0,.025,0))
	for k in [-1,1]:
		var blade := _box(Vector3(0,.02,k*.035),Vector3(.19,.015,.025),STEEL,false,b)
		blade.rotation.y = k*.18
		_box(Vector3(-.105,.02,k*.049),Vector3(.065,.024,.056),INK,false,b)
	var c := _model(scene,base+Vector3(0,.02,.36))
	_box(Vector3(0,.08,0),Vector3(.18,.08,.08),Color("923936"),false,c)
	_box(Vector3(.05,.025,0),Vector3(.055,.10,.055),Color("923936"),false,c)
	_box(Vector3(-.105,.08,0),Vector3(.045,.055,.055),INK,false,c)
	_stage(0,a.position+Vector3.UP*.1,Vector3(.30,.28,.27),a)
	_stage(1,head,Vector3(.42,.43,.4))
	_stage(2,b.position+Vector3.UP*.05,Vector3(.30,.22,.27),b)
	_stage(3,head,Vector3(.42,.43,.4))
	_stage(4,c.position+Vector3.UP*.1,Vector3(.30,.28,.27),c)
	_stage(5,head,Vector3(.42,.43,.4))

# ───────── O2 衣物工序：真衣服在员工台、滚筒、熨烫台间搬运 ─────────
func _garment(at: Vector3,dirty: bool) -> Node3D:
	var node := _model(scene,at)
	_box(Vector3(0,.033,0),Vector3(.37,.066,.30),CLOTH,false,node)
	_box(Vector3(-.15,.045,.10),Vector3(.13,.055,.18),CLOTH.lightened(.08),false,node)
	_box(Vector3(.15,.045,.10),Vector3(.13,.055,.18),CLOTH.lightened(.08),false,node)
	if dirty:
		for i in 4: _box(Vector3((i%2-.5)*.07,.071,(i/2-.5)*.09),Vector3(.047,.005,.045),Color("8b6551"),false,node)
	return node

func _laundry() -> void:
	var u = post.unit
	if not u.reserve_washer():
		fail = true
		return
	var i: int = u.washer
	var a := Art.spot(u.shop.b,true,-1.3,.91,.46)
	var b := Art.spot(u.shop.b,false,(i-1.5)*1.0,.48,.82)
	var c := Art.spot(u.shop.b,true,1.3,.91,.46)
	dirt = _garment(a,true)
	fresh = _garment(c,false)
	fresh.hide()
	# 滚筒节点是原店里的可见衣物，保留普通玩家自助洗衣功能。
	wash_node = u.shop.drum[i].node
	wash_prev = wash_node.rotation.z
	var out := _garment(b,false)
	out.hide()
	# 出衣工序拿起滚筒里的衣物，复制干净成品模型；不在门外凭空完成。
	var iron := _model(scene,c+Vector3(0,.08,.34))
	_box(Vector3.ZERO,Vector3(.12,.08,.21),SKY,false,iron)
	_box(Vector3(0,.09,.01),Vector3(.065,.12,.11),INK,false,iron)
	_stage(0,a+Vector3.UP*.1,Vector3(.45,.28,.45),dirt)
	_stage(1,b,Vector3(.6,.6,.21))
	_stage(2,b+Vector3.UP*.42,Vector3(.54,.24,.21))
	_stage(3,b,Vector3(.6,.6,.21),out)
	_stage(4,c+Vector3.UP*.11,Vector3(.48,.26,.52),fresh)
	# 已装进去的一筒衣服由自己的任务控制，不与顾客自助投币串单。

# ───────── O4 维修：看坏屏、露出电路板、按接口装件、通电 ─────────
func _phone() -> void:
	var u = post.unit
	var pos: Vector3 = u.desk+Vector3(0,.02,.06)
	# 手机柜台是通用的真实后柜；维修台贴着台面，不占入店通道。
	phone_body = _model(scene,pos)
	_box(Vector3(0,-.035,0),Vector3(.32,.04,.58),Color("35414a"),false,phone_body)
	_box(Vector3(0,0,0),Vector3(.24,.012,.52),Color("385e49"),false,phone_body)
	for i in 4:
		_box(Vector3((i%2-.5)*.10,.015,(i/2-.5)*.22),Vector3(.065,.014,.08),INK,false,phone_body)
	for i in 7:
		_box(Vector3((i-3)*.026,.019,.19),Vector3(.008,.003,.09),Color("bc9a46"),false,phone_body)
	old_screen = _box(Vector3(0,.032,0),Vector3(.30,.020,.55),Color("434853"),false,phone_body)
	crack = _model(phone_body,Vector3(0,.046,0))
	for i in 5:
		var strip := _box(Vector3((i%2-.5)*.065,0,(i-2)*.045),Vector3(.18,.004,.008),Color("d8d9e0"),false,crack)
		strip.rotation.y = i*.9-.5
	screen_lamp = _box(Vector3(0,.032,0),Vector3(.30,.020,.55),Color("252f3b"),false,phone_body)
	screen_lamp.hide()
	var table := Art.spot(u.shop.b,true,.9,.89,.54)
	var trays := _model(scene,table)
	for i in 3:
		var m := _model(trays,Vector3(0,0,(i-1)*.53))
		_box(Vector3.ZERO,Vector3(.27,.04,.43),STEEL,false,m)
		_box(Vector3(0,.03,0),Vector3(.25,.018,.4),Color(["334c70","663f46","39614c"][i]),false,m)
		_box(Vector3((i-1)*.07,.03,-.19),Vector3(.04,.03,.09),Color("d8ba6a"),false,m)
		_label(["A口","B口","C口"][i],Vector3(0,.13,0),m)
		var at: Vector3 = table+m.position
		var s: StaticBody3D = u._handle(scene,at,Vector3(.36,.23,.37),func(): return "拿取 %s 口屏幕"%["A","B","C"][i],choose_screen.bind(i))
		s.set_meta("mid",Vector3.UP*.1)
		spots_extra.append(s)
	_label("工单：%s 口"%["A","B","C"][correct_screen],pos+Vector3.UP*.36)
	_stage(0,pos+Vector3.UP*.06,Vector3(.38,.24,.55),phone_body)
	_stage(1,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	_stage(2,table+Vector3.UP*.15,Vector3(.20,.1,.20),trays)
	stage_spots[2].collision_layer = 0
	_stage(3,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	_stage(4,pos+Vector3.UP*.06,Vector3(.38,.24,.55))

# ───────── O3 车间：复用游戏皮卡真实车身与独立轮子，换轮可见 ─────────
func _mesh(parent: Node3D,m: Mesh,at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	mi.position = at
	return mi

func _garage() -> void:
	car = _model(scene,Vector3(0,0,1.25))
	var frame := _model(car,Vector3.ZERO)
	frame.rotation.y = -PI/2
	_mesh(frame,BODY,Vector3.ZERO)
	for x in [-1.34,1.34]:
		for z in [-.81,.81]:
			var m := _mesh(frame,TIRE,Vector3(x,.35,z))
			if x>0 and z>0: wheel=m
	car_body = StaticBody3D.new()
	car.add_child(car_body)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(1.76,1.35,4.48)
	c.position.y = .8
	car_body.add_child(c)
	jack = _model(scene,Vector3(-1.04,0,2.15))
	_box(Vector3(0,.055,0),Vector3(.6,.11,.45),Color("b43f32"),false,jack)
	_box(Vector3(0,.18,0),Vector3(.28,.20,.30),Color("b43f32"),false,jack)
	var arm := _box(Vector3(-.32,.30,0),Vector3(.78,.045,.055),INK,false,jack)
	arm.rotation.z = -.36
	spare_wheel = _model(scene,Vector3(2.8,.36,2.0))
	_mesh(spare_wheel,TIRE,Vector3.ZERO).rotation.y = -PI/2
	_stage(0,jack.position+Vector3(-.32,.34,0),Vector3(.6,.48,.48),jack)
	_stage(1,Vector3(-.86,.48,2.59),Vector3(.26,.65,.66),wheel)
	_stage(2,spare_wheel.position,Vector3(.48,.72,.72),spare_wheel)
	_stage(3,Vector3(-.86,.48,2.59),Vector3(.26,.65,.66))
	_stage(4,jack.position+Vector3(-.32,.34,0),Vector3(.6,.48,.48),jack)

func clear() -> void:
	_put(false)
	var u = post.unit
	if kind==9: u.release_client(completed)
	if kind==13:
		if is_instance_valid(wash_node):
			wash_node.hide()
			wash_node.rotation.z = wash_prev
		u.release_washer()
	if is_instance_valid(scene):
		# 确保当帧卸载/下班就收干净。车的交付动画在玩家实际完成换轮才开始。
		if completed and kind==3 and is_instance_valid(car):
			car_body.collision_layer = 0
			car.reparent(u,true)
			var tween: Tween = u.create_tween()
			tween.tween_property(car,"position:z",9.8,6.0)
			tween.tween_callback(car.queue_free)
		for h in scene.find_children("*","StaticBody3D",true,false): h.collision_layer = 0
		scene.hide()
		scene.queue_free()
	if u.board: u.board.text = "交付完成 · 下班找店长结薪" if completed else "本单已放下"
