extends "res://脚本/单位.gd"
## 东篱水泥制品厂前院的石子料场：苍岚山来的自卸车从大门开进来，倒到料仓跟前翻斗卸下，厂里再一斗斗用掉。
## 堆多高、几点来车都在 大宗货.gd 的账上；你在石料场过磅放行的那几车，过两个钟头真的开到这儿。
## 坐标是厂子自己的（见 厂房内景.gd）：大门在原点，+Z 朝马路。料仓在前院西头，口朝东，北边是职工车棚。
const Tipper := preload("res://脚本/自卸车.gd")
const Bulk := preload("res://脚本/大宗货.gd")
const Supply := preload("res://脚本/供货链账.gd")
const Rock := preload("res://脚本/矿坑地形.gd")
const PLANT := "东篱水泥制品厂"
const F := 0.06
const BAY := Rect2(-25.7,-11.7,7.6,9.6)
const HEAP := Vector3(-22.0,F,-6.9)
const TONES := [Color("a9a398"),Color("8f897e"),Color("bdb6a8")]
const COME := [Vector3(-75,F,9),Vector3(-30,F,9),Vector3(-12,F,8.6),Vector3(-4.6,F,6.4),Vector3(-0.6,F,1.0),Vector3(1.2,F,-4.6),Vector3(6,F,-7.6),Vector3(13,F,-7.6)]
const BACK := [Vector3(13,F,-7.6),Vector3(4,F,-7.1),Vector3(-6,F,-6.9),Vector3(-14.4,F,-6.9)]
const LEAVE := [Vector3(-14.4,F,-6.9),Vector3(-7,F,-6.4),Vector3(-1.8,F,-3.2),Vector3(-0.2,F,2.0),Vector3(-4,F,7.0),Vector3(-12,F,9),Vector3(-75,F,9)]
const CHAT := ["石子得过筛，大一点小一点，打出来的砖就不匀","苍岚山的石子硬，掺水泥里咬得住","车倒进来的时候别站后头，司机看不见你","下完雨石子带水，和料得少加两瓢","看真实过磅单排来车，卸空才入仓；开机用料，石堆才会矮"]

var truck                  # 自卸车.gd，来了才有
var stage := ""            # 进、倒、卸、走
var mine := false          # 这一车是你过的磅
var _left := 0.0           # 实际车上尚未卸空吨数
var _shipment := -1       # 统一供货单，未卸空不计入仓库
var _pending: Array = []   # ETA 已到或到站未签收的唯一供货单
var _heap := MeshInstance3D.new()
var _steps: Array[CollisionShape3D] = []
var _pour: CPUParticles3D
var _dust: CPUParticles3D
var _board: Label3D
var _man := Errands.Walker.new()
var _said := 0
var _wait := 0.0
var plant: Node3D          # 厂子.gd
var _seen := -1            # 当前车的物理模型种子（供货单号）
var _slow := 0.0
var book := {}

func _init() -> void:
	name = "东篱石子料场"
	post.free()      # 不单独招工，应聘进厂里

func settle(units: Array[Node3D]) -> void:
	for u in units:
		if u.name!=PLANT: continue
		plant = u
		transform = u.transform

func build() -> void:
	if plant==null: return   # 城里没有这家厂
	var s := Shaper.quick()
	var a := BAY.position
	var b := BAY.end
	var grey := Color("a8a59b")
	for q in [[a.x,a.y,b.x,a.y+0.3],[a.x,b.y-0.3,b.x,b.y],[a.x,a.y,a.x+0.3,b.y]]:
		s.solid_box(q[0],0,q[1],q[2],1.9,q[3],Shaper.CONCRETE,grey)
		s.box(q[0]-0.02,1.62,q[1]-0.02,q[2]+0.02,1.8,q[3]+0.02,Shaper.PAINT,Color("e9b93a"))
	s.box(a.x,F,a.y,b.x,F+0.012,b.y,Shaper.CONCRETE,Color("99958a"))
	for z: float in [-8.8,-5.0]: s.box(b.x,F,z,-9,F+0.008,z+0.1,Shaper.PLAIN,Color("e9b93a"))   # 倒车的两道线
	# 车尾顶到这儿为止
	s.solid_box(-18.0,F,-8.2,-17.8,F+0.22,-5.6,Shaper.PAINT,Color("e9b93a"))
	# 牌子立在仓口南边
	for z: float in [-1.9,-0.3+0.2]: s.box(b.x+0.5,0,z-1.6,b.x+0.6,2.5,z-1.5,Shaper.METAL,DARK)
	_done(s,"石子仓")
	var tall := Shaper.quick()
	tall.solid_box(-18.0,F,-1.98,-15.2,2.7,-1.9,Shaper.PAINT,Color("355a48"))
	_done(tall,"牌子")
	_word("石 子 仓",Vector3(-16.6,2.35,-1.99),0.34,WHITE,PI)
	_board = _word("",Vector3(-16.6,1.5,-1.99),0.17,WHITE,PI)
	_word("石 子 仓",Vector3(-16.6,2.35,-1.89),0.34)
	_heap.mesh = Tipper.mound(Vector2(3.6,4.3),1.0,TONES,61,22)
	_heap.position = HEAP
	_heap.visibility_range_end = 400
	add_child(_heap)
	var body := StaticBody3D.new()
	body.position = HEAP
	add_child(body)
	for k in 3:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		body.add_child(cs)
		_steps.append(cs)
	_pour = CPUParticles3D.new()
	var lump := BoxMesh.new()
	lump.size = Vector3(0.12,0.1,0.13)
	lump.material = StandardMaterial3D.new()
	lump.material.albedo_color = TONES[0]
	lump.material.roughness = 1
	_pour.mesh = lump
	_pour.amount = 160
	_pour.lifetime = 0.8
	_pour.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_pour.emission_box_extents = Vector3(0.25,0.12,1.0)
	_pour.direction = Vector3(-1,-0.4,0)
	_pour.spread = 12
	_pour.initial_velocity_min = 1.2
	_pour.initial_velocity_max = 2.6
	_pour.angle_max = 360
	_pour.emitting = false
	add_child(_pour)
	_dust = preload("res://脚本/火场.gd").puff(Color(0.76,0.71,0.62,0.4),24,2.0,1.6,0.6)
	_dust.mesh.material.billboard_keep_scale = true
	_dust.position = HEAP+Vector3(2.6,0.6,0)
	_dust.emitting = false
	add_child(_dust)
	_lamp(Vector3(-16.6,3.3,-3.2),11,1.8)

func link(travel: Travel, owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	if plant==null: return
	hud.atlas.places[String(name)] = hud.atlas._city+hud.atlas.flat(transform*Vector3(-15.9,F,-3.0))
	_man.actor = _person(false,"工厂工人",43,97)
	_man.at = Vector3(-15.9,F,-3.0)
	_man.yaw = PI
	_man.actor.hide()
	Spot.make(_man.actor,Vector3(0,0.2,0),Vector3(0.9,1.6,0.9),"跟收料的小梁搭句话",func() -> void:
		hud.say("小梁："+line(_said),5)
		_said += 1).name = "搭话"
	player.life.restored.connect(_reset)

func _reset() -> void:
	_drop()
	_pending.clear()
	_seen = -1
	_said = 0

## 头两句说眼下的事，后头是闲话
func line(n: int) -> String:
	var b := Bulk.now(player.life,world.day_night)
	if n==0:
		if stage!="":
			if mine: return "苍岚山来的，单子上过磅那一栏签的是你，你往边上站站"
			if _pending: return "下一车在门外等着呢，这车走了就进来"
			return "你往边上站站，"+_eta(b)
		if b.last and b.last[2] and b.hour-b.last[0]<20: return "%d 点那车 %.1f 吨，过磅单上签的是你吧？分量一两不差"%[posmod(b.last[0],24),b.last[1]]
		if b.stone<40: return "石子快见底了，下一车再不到，机器就得停"
		return "仓里还有 %d 吨，%s"%[roundi(Supply.available(player.life,"c5","stone")/1000.0),_eta(b)]
	if n==1 and b.caught>0: return "听说石料场放出来过超载的车，半道上叫交警拦了，那车料到现在没见着"
	return CHAT[(n-1)%CHAT.size()]

# ───────── 来车 ─────────
func _eta(b: Dictionary) -> String:
	var t := Bulk.next_truck(b)
	return "等待矿场真实发车" if t<0 else "下一车 %d 点到"%t

func _arrive(id: int,tons: float,yours: bool) -> void:
	_drop()
	_shipment = id
	_seen = id
	mine = yours
	truck = Tipper.make(posmod(_seen,4),30.0 if tons>25 else 25.0,"")
	add_child(truck)
	truck.load_t = tons
	truck.route(COME)
	_left = tons
	stage = "进"

func _drop() -> void:
	_wait = 0.0
	if truck: truck.queue_free()
	truck = null
	_shipment = -1
	stage = ""
	_left = 0.0
	if _pour:
		_pour.emitting = false
		_dust.emitting = false

## 要走的那头有人、有车就停：你、下了厂车往里走的爸妈、停在路边的厂车
func _blocked(dt: float) -> bool:
	var side := 1.0 if truck.back else -1.0
	var reach: float = 1.6+truck.speed*1.4
	for at: Vector3 in [to_local(player.global_position),plant.kin_at]:
		if not at.is_finite(): continue
		var q: Vector3 = truck.transform.affine_inverse()*at
		var gap := q.z*side-Tipper.HALF.y
		if absf(q.x)<1.7 and absf(q.y)<3 and gap>-0.6 and gap<reach: return true
	var from: Vector3 = truck.to_global(Vector3(0,1.0,side*(Tipper.HALF.y+0.1)))
	var ray := PhysicsRayQueryParameters3D.create(from,truck.to_global(Vector3(0,1.0,side*(Tipper.HALF.y+reach))),DriveVehicle.CROWD_MASK,[truck.get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_wait = maxf(0,_wait-dt*0.5)
		return false
	_wait += dt
	return _wait<10   # 路边一直停着辆车，等够了就慢慢绕过去

func _tick_truck(dt: float) -> void:
	if truck==null: return
	truck.held = _blocked(dt)
	truck.roll(dt,2.2 if truck.back else 3.4 if absf(truck.position.x)<16 else 7.5)
	truck.hum(true)
	var still: bool = truck.there() and truck.speed==0
	match stage:
		"进":
			if still:
				truck.back = true
				truck.route(BACK)
				stage = "倒"
		"倒":
			if still:
				var r := Supply.get_shipment(player.life,_shipment)
				if r.get("stage")=="transit": Supply.arrive(player.life,_shipment,"c5",Bulk.clock(world.day_night),true)
				if Supply.get_shipment(player.life,_shipment).get("stage")!="arrived":
					_drop()
					return
				truck.back = false
				stage = "卸"
		"卸":
			if _left>0: truck.tilt += dt*0.22
			var run: bool = truck.tilt>0.45 and _left>0
			if run:
				_left = maxf(0,_left-dt*(2.0+4.0*truck.tilt))
				truck.load_t = _left
				_show()
			_pour.emitting = run
			_dust.emitting = run
			if run: _pour.global_position = truck.tail()
			if _left<=0:
				# 实车已经卸空，唯一签收成功才把整批纳入真实可用仓；重复进入不再记货。
				if Supply.get_shipment(player.life,_shipment).get("stage")!="accepted":
					if not Bulk.acknowledge_stone(player.life,world.day_night,_shipment,true): return
					book = Bulk.now(player.life,world.day_night)
					_show()
				truck.tilt -= dt*0.35
				if truck.tilt<=0:
					truck.route(LEAVE)
					stage = "走"
		"走":
			if still: _drop()

func _show() -> void:
	var tons := Supply.available(player.life,"c5","stone")/1000.0
	var fill := sqrt(clampf(tons/Bulk.PIT,0,1))
	var h := lerpf(0.35,3.1,fill)
	var wide := lerpf(0.55,1.0,fill)
	_heap.scale = Vector3(wide,h,wide)
	for k in 3:
		var u := (0.78-k*0.24)*wide
		_steps[k].shape.size = Vector3(7.2*u,h/3,8.6*u)
		_steps[k].position.y = h/3*(k+0.5)
	var eta := "场外等候　%d 车"%_pending.size() if _pending else _eta(book)
	if _shipment>=0 and stage in ["进","倒","卸"]: eta = "批次 #%d · %s"%[_shipment,stage]+(" · 等%d车"%_pending.size() if _pending else "")
	_board.text = "苍岚山石料场供\n已验收 %d 吨\n%s"%[roundi(tons),eta]

func _physics_process(dt: float) -> void:
	if not world or plant==null: return
	var near := world.in_city and to_local(player.global_position).length()<AWAKE
	if near!=_awake:
		_awake = near
		if not near:
			_drop()
			_pending.clear()
			_man.actor.hide()
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		book = Bulk.now(player.life,world.day_night)
		var shipments: Array = Supply.shipments(player.life).filter(func(r): return r.leg=="stone_raw" and r.stage in ["transit","arrived"])
		if not near:
			# 只有实际已发车且验证过的路线才有离屏卸货 ETA。未出发的预留货不能到仓。
			for r in shipments:
				if book.hour>=r.due+1: Bulk.acknowledge_stone(player.life,world.day_night,r.id,false)
			return
		_pending = shipments.filter(func(r): return r.id!=_shipment and book.hour>=r.due)
		_pending.sort_custom(func(a,b): return a.due<b.due or (a.due==b.due and a.id<b.id))
		if stage=="" and _pending:
			var next: Dictionary = _pending.pop_front()
			_arrive(next.id,next.qty/1000.0,String(next.ref).ends_with(":p"))
		var h: float = world.day_night.hour
		_man.actor.visible = h>=7 and h<23
		_man.actor.get_node("搭话").collision_layer = 2 if _man.actor.visible else 0
		for l in _lamps: l.visible = h<6.8 or h>18.5
		_show()
	if not near: return
	_tick_truck(dt)
	if not _man.actor.visible: return
	var to := to_local(player.global_position)-_man.at
	var yaw := atan2(-to.x,-to.z) if to.length()<3.2 else PI*0.5 if truck==null else atan2(_man.at.x-truck.position.x,_man.at.z-truck.position.z)
	_man.yaw = lerp_angle(_man.yaw,yaw,1-exp(-dt*4))
	_pose(_man)
	if stage=="倒" and to.length()>3.2:   # 指挥倒车
		for i in 2: _man.actor.reach(i,Vector3((i*2-1)*0.25,1.45+0.14*sin(Time.get_ticks_msec()*0.006),-0.35))
