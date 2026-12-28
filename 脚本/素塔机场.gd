extends Node3D
## 素塔机场本场观光往返：实体航站楼、登机牌与廊桥、可活动客舱、实际世界中的移动、回机场。
## 仅游戏乘客体验；不提供任何现实飞行/航空安全技术操纵。
const Journey := preload("res://脚本/人生旅行账.gd")
const Book:=preload("res://脚本/机场票账.gd")
const Art:=preload("res://脚本/机场建筑.gd")
const Cabin:=preload("res://脚本/航空客舱.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Carry:=preload("res://脚本/搬货.gd")
const AIR:=Vector3(12950,.16,-3870)
const SAFE:=AIR+Vector3(0,.35,3.5)
const ENTRY:=Vector3(0,.12,-11.5)
const TICKET:=Vector3(-17.8,.98,-15.13)
const REFUND:=Vector3(-15.4,.98,-15.13)
const CHECK:=Vector3(-17,.98,-23.53)
const SCAN:=Vector3(23.8,1.0,-24.97)
const BOARD_TIME:=22.0
const TRIP_TIME:=42.0
var world: Travel
var atlas
var player: Player
var cabin:=Cabin.new()
var ticket_spot: StaticBody3D
var refund_spot: StaticBody3D
var check_spot: StaticBody3D
var gate_spot: StaticBody3D
var arrival_spot: StaticBody3D
var board: Label3D
var check_board: Label3D
var gate_board: Label3D
var gate: StaticBody3D
var gate_mesh: MeshInstance3D
var gate_passed:=false
var phase:="等待登机" # 等待登机 / 起航准备 / 观光中 / 同址到达
var aboard:=false
var timer:=0.0
var trip_elapsed:=0.0
var last_progress:=0.0
var route:=PackedVector3Array()
var route_length:=PackedFloat32Array()
var route_total:=0.0
var can_fly_before:=true
var seat_now:=-1
var seat_anchor:=Vector3.ZERO
var old_shop_seated:=false
var people: Array[Dictionary]=[]
var agents_ready:=false
var slow:=0.0
var takeoffs:=0
var arrivals:=0
var _last_yaw:=0.0
var _in_restore:=false
var _nearby:=false

func setup(travel: Travel, map, port: Node3D) -> void:
	world=travel
	atlas=map
	player=travel.player
	name="素塔机场旅客系统"
	port.add_child(self)
	add_to_group("passenger_transit")
	process_physics_priority=-100
	add_child(cabin)
	cabin.position=Art.DOCK
	cabin.build(self)
	_make_stations()
	_make_route()
	player.life.restored.connect(reset_after_read)
	_refresh()

func row(keep:=true)->Dictionary: return Book.row(player.life,keep)
static func valid_ticket(value: Variant)->bool: return Book.valid(value)
func safe_saved_position()->Variant:
	if not is_instance_valid(player) or not world.in_city: return null
	if aboard or cabin.contains(player.global_position,.15): return SAFE
	return null
func guide()->void:
	atlas.navigate(Vector2(world._city_at.x+AIR.x,world._city_at.z+AIR.z),"素塔机场旅客入口")
	world.notice.emit("请从中央大门步行到售票柜台；本航班只在素塔机场观光往返。")
func say(t:String)->void: world.notice.emit(t)
func _local()->Vector3: return to_local(player.global_position)
func _free()->bool:
	return world.in_city and not player.locked and not player.flying and not player.riding and not player.baby and not player.held
func _near(sp:Node3D)->bool: return _free() and player.global_position.distance_to(sp.global_position)<4.5
func service_id()->int: return maxi(0,world.day_night.date)*8+clampi(floori(world.day_night.hour/3.0),0,7)
func _make_stations()->void:
	ticket_spot=Spot.make(self,TICKET,Vector3(1.0,.45,.38),"",buy)
	ticket_spot.words=func()->String: return "购买素塔观光往返票 ¥%d"%Book.FARE if row(false).state in [Book.NONE,Book.ARRIVED] else "查看已购往返票"
	refund_spot=Spot.make(self,REFUND,Vector3(.85,.45,.38),"退票（未乘机）",refund)
	check_spot=Spot.make(self,CHECK,Vector3(1.65,.54,.50),"",check_in)
	check_spot.words=func()->String: return "核对票据、领取登机牌" if row(false).state in [Book.BOUGHT,Book.CHECKED] else "观光航班值机柜台"
	gate_spot=Spot.make(self,SCAN,Vector3(.70,.50,.65),"",scan_ticket)
	gate_spot.words=func()->String: return "核验登机牌，开放廊桥" if not gate_passed else "A01 观光往返登机口已开放"
	arrival_spot=Spot.make(self,Vector3(29,1.02,-25.27),Vector3(1.05,.37,.30),"领取到达回执",arrival_receipt)
	# 机场状态牌全部是实际场景里的 Label3D，不暂停游戏。
	board=Art.label(self,"",Vector3(-17,3.15,-15.2),.22,0,Art.INK)
	check_board=Art.label(self,"",Vector3(-17,3.14,-23.6),.21,0,Art.INK)
	gate_board=Art.label(self,"",Vector3(21.8,2.92,-24.8),.19,0,Art.INK)
	Art.label(self,"票务 / 退改",Vector3(-15.5,1.40,-15.12),.13,0,Art.INK)
	Art.label(self,"A01  到达回执",Vector3(29,.92,-25.4),.16,0,Art.INK)
	# 真实门禁，不是菜单切换；登机牌核验后打开通道。
	gate=StaticBody3D.new()
	gate.position=Vector3(Art.GATE_X,1.33,Art.WALK_Z)
	add_child(gate)
	var cs:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.18,2.42,2.91);cs.shape=shape;gate.add_child(cs)
	gate_mesh=MeshInstance3D.new()
	var slab:=BoxMesh.new();slab.size=shape.size
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("48788b");slab.material=mat;gate_mesh.mesh=slab;gate.add_child(gate_mesh)
	# 到达回执架与候机指示实体。
	var s:=Shaper.quick()
	Art.block(s,Vector3(29,.58,-25.75),Vector3(1.25,.96,.75),Art.TEAL,true)
	Art.block(s,Vector3(29,1.11,-25.75),Vector3(1.35,.09,.84),Art.PALE,true)
	Art.block(s,Vector3(29,1.2,-25.66),Vector3(.75,.05,.28),Color("d9d5c9"))
	add_child(s.build("到达回执柜"))
	_refresh_gate()

func buy()->void:
	if not _near(ticket_spot): return
	var r:=row()
	if r.state in [Book.BOUGHT,Book.CHECKED,Book.BOARDED]:
		say("已购观光往返票，请去值机柜台，不必重复付款。")
		return
	if aboard or phase=="观光中": say("本机正在旅途，等安全到达后购买下一程。"); return
	if player.life.data.cash<Book.FARE: say("游戏旅客余额不足 ¥%d。"%Book.FARE); return
	Book.clear_ticket(r)
	player.life.data.cash-=Book.FARE
	r.state=Book.BOUGHT
	r.service=service_id()
	r.paid=Book.FARE
	if phase=="同址到达": phase="等待登机"
	gate_passed=false
	say("已购同址观光往返票 ¥%d；前往值机柜台领取登机牌。"%Book.FARE)
	_refresh()
func refund()->void:
	if not _near(refund_spot): return
	var r:=row()
	if r.state not in [Book.BOUGHT,Book.CHECKED] or aboard: say("没有可退的未乘机票。"); return
	player.life.data.cash+=r.paid
	Book.clear_ticket(r)
	gate_passed=false
	say("已退回未乘机游戏票款。可自由离开。")
	_refresh()
func check_in()->void:
	if not _near(check_spot): return
	var r:=row()
	if r.state not in [Book.BOUGHT,Book.CHECKED]: say("请先在售票处购买素塔观光往返票。"); return
	if phase=="观光中": say("本机当前在观光中；票据保留，下次开放时继续。"); return
	r.state=Book.CHECKED
	r.service=service_id()
	r.seat=posmod(r.completed+5,Book.SEATS)
	# NPC 优先用各自独立座位；玩家座号已写入票据。
	gate_passed=false
	say("已领 A01 登机牌，座号 %s。候机后可在 A01 核验。"%cabin.seat_name(r.seat))
	_refresh()
func scan_ticket()->void:
	if not _near(gate_spot): return
	var r:=row(false)
	if phase=="观光中": say("航班尚未返回，请在候机区等候。"); return
	if r.state==Book.ARRIVED:
		gate_passed=true
		_refresh_gate()
		return
	if r.state!=Book.CHECKED: say("未领取登机牌，请先值机。"); return
	if r.service!=service_id():
		say("班次已换，请回值机台免费更新登机牌。")
		return
	gate_passed=true
	say("登机牌有效。沿 A01 廊桥步行进入实体客舱，离机前不强制出发。")
	_refresh()
func arrival_receipt()->void:
	if not _near(arrival_spot): return
	if row(false).state!=Book.ARRIVED: say("观光往返完成后这里可查看到达回执。"); return
	say("本场观光往返已经结束。累计完成 %d 次；可步行返回大厅或购买下一次。"%row(false).completed)

func _refresh_gate()->void:
	if not is_instance_valid(gate): return
	var opened: bool=gate_passed or row(false).state==Book.ARRIVED
	gate.collision_layer=0 if opened else 1
	gate_mesh.visible=not opened
func _refresh()->void:
	if not is_instance_valid(board): return
	var r:=row(false)
	var title: String=["未购票","已购票","已值机","已进入客舱","本场已到达"][clampi(r.state,0,4)]
	var waiting:=0;var boarded_count:=0
	for n in people:
		if n.phase in ["候机","登机"]: waiting+=1
		if n.phase=="坐下": boarded_count+=1
	board.text="素塔场区观光往返 · 票价 ¥%d\n%s / 已完成 %d 次"%[Book.FARE,title,r.completed]
	check_board.text="A01  值机登记 · 不设其他目的地\n座号 %s"%(cabin.seat_name(r.seat) if r.seat>=0 else "待领取")
	gate_board.text="A01 · %s\n候机 %d  |  登机 %d\n%s"%[phase,waiting,boarded_count,"登机已验" if gate_passed else "先核验登机牌"]
	if phase=="起航准备": cabin.status.text="素塔本场观光往返\n准备中 %.0f 秒 · 可离开"%maxf(0,timer)
	elif phase=="观光中": cabin.status.text="观光往返中 · %d%%\n可在封闭客舱内自由走动"%roundi(last_progress*100)
	elif phase=="同址到达": cabin.status.text="已返回素塔机场 · 廊桥开放"
	else: cabin.status.text="素塔机场观光往返 · A01"
	_refresher()
func _refresher()->void: _refresh_gate()

func seat_words(i:int)->String:
	if not aboard: return "客舱座位 "+cabin.seat_name(i)
	if i==seat_now: return "站起（也可直接走开）"
	for n in people:
		if n.seat==i: return "该座有旅客"
	return "前往座位 %s  ·  可自由起身"%cabin.seat_name(i)
func choose_seat(i:int)->void:
	if not aboard or not _free() or not cabin.contains(player.global_position): return
	if i==seat_now: _rise(); return
	for n in people:
		if n.seat==i: say("这里已有旅客，请选择空位。"); return
	# 坐在座椅前的自由空间，镜头降低；移动一步即可站起，绝不冻结玩家。
	var at:Vector3=cabin.seats[i]
	seat_now=i
	row().seat=i
	seat_anchor=Vector3(at.x,0,at.z-.36)
	player.velocity=Vector3.ZERO
	player.global_position=cabin.to_global(seat_anchor)
	player.shop_seated=true
	player.look_to(cabin.global_rotation.y,0.0)
func _rise()->void:
	if seat_now<0: return
	seat_now=-1
	player.shop_seated=old_shop_seated

func _board_player()->void:
	var r:=row()
	if r.state!=Book.CHECKED or not gate_passed: return
	aboard=true
	can_fly_before=player.can_fly
	old_shop_seated=player.shop_seated
	player.can_fly=false
	r.state=Book.BOARDED
	if phase=="等待登机" or phase=="同址到达":
		phase="起航准备"
		timer=BOARD_TIME
		trip_elapsed=0
		last_progress=0
	say("登机成功。可在机舱内走动、选座，出发前可沿廊桥退出。")
	_refresh()
func _leave_player(rebook:=true)->void:
	if not aboard: return
	_rise()
	player.can_fly=can_fly_before
	aboard=false
	if rebook and row(false).state==Book.BOARDED: row().state=Book.CHECKED
	if phase=="起航准备":
		phase="等待登机";timer=0
	_refresh()
func _make_route()->void:
	# 世界坐标中的可见、虚构观光环线；不描述现实航空控制/跑道程序。
	# 航班实际从同一机坪离开并沿地景上空移动，再回到原廊桥。
	route=PackedVector3Array([Art.DOCK,Vector3(113,.26,-23),Vector3(170,.26,-67),Vector3(210,.26,-130),Vector3(580,100,-250)])
	var center:=Vector3(-1900,0,-1200)
	var radius:=2500.0
	for i in 41:
		var angle:=i*TAU/40.0
		var at:=center+Vector3(radius*cos(angle),420+350*sin(angle/2.0),radius*sin(angle))
		route.append(at)
	route.append(Vector3(580,110,-250));route.append(Vector3(210,.26,-130));route.append(Vector3(170,.26,-67));route.append(Vector3(113,.26,-23));route.append(Art.DOCK)
	route_length=PackedFloat32Array([0.0]);route_total=0.0
	for i in range(1,route.size()):
		route_total+=route[i-1].distance_to(route[i]);route_length.append(route_total)
func _sample_route(progress:float)->Array:
	var d:=clampf(progress,0,1)*route_total
	for i in range(1,route.size()):
		if d<=route_length[i]:
			return [route[i-1].lerp(route[i],clampf((d-route_length[i-1])/maxf(.001,route_length[i]-route_length[i-1]),0,1)),route[i]-route[i-1]]
	return [Art.DOCK,Vector3.FORWARD]
func _move_cabin(new_at:Vector3,new_yaw:float,move_player:bool)->void:
	var p_local:=cabin.to_local(player.global_position) if move_player else Vector3.ZERO
	var before:=cabin.global_rotation.y
	cabin.position=new_at
	cabin.rotation.y=new_yaw
	# 手动携带同一角色的相对坐标，不改锁定、输入或切换镜头；碰撞仍走 Player.step_move。
	cabin.force_update_transform()
	if move_player:
		var delta:=wrapf(cabin.global_rotation.y-before,-PI,PI)
		player.global_position=cabin.to_global(p_local)
		player.velocity=Basis(Vector3.UP,delta)*player.velocity
		if absf(delta)>.0001: player.look_to(player.cam.rotation.y+delta,player.cam.rotation.x)
func _launch()->void:
	if not aboard or row(false).state!=Book.BOARDED: return
	phase="观光中"
	trip_elapsed=0.0
	last_progress=0.0
	takeoffs+=1
	cabin.set_open(false)
	# 门关上时外侧仍有完整的防落区域，机舱并未冻结任何人的活动。
	say("观光航班已出发；请在实际机舱内自由活动。")
	_refresh()
func _land()->void:
	_move_cabin(Art.DOCK,0.0,aboard)
	cabin.set_open(true)
	phase="同址到达"
	gate_passed=true
	arrivals+=1
	for n in people:
		if n.actor.get_parent()==cabin: n.arrived=true
	if aboard and row(false).state==Book.BOARDED:
		var r:=row();r.state=Book.ARRIVED;r.completed=mini(1000000,r.completed+1)
		Journey.arrived(player.life,world.day_night.date,"航空观光","素塔机场（往返）")
	say("本场观光往返结束，已回素塔机场；请沿廊桥步行离机。")
	_refresh()

func _make_people()->void:
	if agents_ready: return
	agents_ready=true
	# 工作人员与自主旅客是实际 3D 模型，独立走路排队，不替玩家领取票钱。
	for spec in [["售票员",Vector3(-18.7,.12,-16.75)],["值机员",Vector3(-17.7,.12,-25.35)],["登机员",Vector3(24,.12,-27.2)]]:
		var staff:=Actor.new();staff.grown("服务员",spec[0]!="登机员",940+people.size()+int(absf(spec[1].z)),31,false);add_child(staff);staff.position=spec[1];staff.pose(PI,0,0,false,false)
	for i in 3:
		var a:=Actor.new();a.grown("退休" if i==2 else "职员",i==1,963+i,62 if i==2 else 33+i*3,false);add_child(a)
		a.position=Vector3(-2.5+i*.95,.12,-10.9)
		var box:=Carry.carton("行李",Art.INK);a.add_child(box);box.position=Vector3(.22,.66,-.38);box.scale=Vector3.ONE*.68
		var n:Dictionary={"actor":a,"phase":"购票","points":[Vector3(-8,.12,-12.4),Vector3(-19.5+i*.8,.12,-13.4)],"idx":0,"wait":1.3+i*.55,"yaw":0.0,"walk":0.0,"carry":box,"seat":-1,"speed":1.15+i*.13}
		people.append(n)
func _route_npc(n:Dictionary,stage:String,points:Array)->void:
	n.phase=stage;n.points=points;n.idx=0;n.wait=1.05
func _npc_seat(reserved:int)->int:
	for i in Book.SEATS:
		if i==reserved or i==seat_now: continue
		if not people.any(func(q):return q.seat==i): return i
	return -1
func _tick_people(dt:float)->void:
	if not agents_ready: return
	for n in people:
		var a:Node3D=n.actor
		if n.phase=="坐下":
			a.sit(0)
			if phase=="同址到达" or n.get("arrived",false):
				n.arrived=false
				_route_npc(n,"离舱",[Vector3(0,0,a.position.z),Vector3(0,0,0),Vector3(-2.05,0,0)])
			continue
		if n.phase=="候机":
			a.pose(n.yaw,0,0,false,false,true)
			if gate_passed and phase in ["等待登机","起航准备"]:
				_route_npc(n,"登机",[Vector3(22,.12,Art.WALK_Z),Vector3(27,.12,Art.WALK_Z),Vector3(48,.26,Art.WALK_Z),Vector3(71.85,.26,Art.WALK_Z)])
			continue
		if n.phase=="登机" and (phase=="观光中" or not gate_passed):
			a.pose(n.yaw,0,0,false,false,true)
			continue
		if n.phase=="离开":
			# 已回大厅的旅客会重新走到入口，下一班次自行办理；不产生玩家计件。
			a.pose(n.yaw,0,0,false,false,true)
			if phase=="等待登机": _route_npc(n,"购票",[Vector3(-8,.12,-12.4),Vector3(-19.5,.12,-13.4)])
			continue
		if n.idx>=n.points.size(): continue
		var goal:Vector3=n.points[n.idx]
		var delta:=goal-a.position
		if delta.length()>.07:
			var speed: float=float(n.speed)*(1.32 if n.phase in ["登机","找座位"] else 1.0)
			var next:=a.position.move_toward(goal,dt*speed)
			var local_p:Vector3=a.get_parent().to_local(player.global_position)
			var blocked:=absf(local_p.y-next.y)<1.6 and Vector2(local_p.x-next.x,local_p.z-next.z).length()<.65 and (local_p-a.position).dot(delta)>0
			if not blocked:
				a.position=next
				n.yaw=lerp_angle(n.yaw,atan2(-delta.x,-delta.z),1-exp(-dt*8))
				n.walk+=dt*6.7
				a.pose(n.yaw,0,n.walk,false,false,true,false,false,Vector3(0,0,-speed))
			else: a.pose(n.yaw,0,n.walk,false,false,true)
		else:
			n.wait-=dt
			a.pose(n.yaw,0,0,false,false,true)
			if n.wait>0: continue
			n.wait=.8;n.idx+=1
			if n.idx<n.points.size(): continue
			match n.phase:
				"购票": _route_npc(n,"值机",[Vector3(-10,.12,-15.0),Vector3(-10,.12,-21.3),Vector3(-18.4,.12,-21.85)])
				"值机": _route_npc(n,"去候机",[Vector3(-8,.12,-21.6),Vector3(11,.12,-23),Vector3(20-.7*people.find(n),.12,-23)])
				"去候机": n.phase="候机"
				"登机":
					if phase=="观光中": continue
					var index:=_npc_seat(row(false).seat)
					if index<0: n.phase="候机";continue
					n.seat=index
					a.reparent(cabin,true)
					a.position=Vector3(-2.06,0,0)
					var at:Vector3=cabin.seats[index]
					_route_npc(n,"找座位",[Vector3(0,0,0),Vector3(0,0,at.z),at])
				"找座位": n.phase="坐下";n.carry.hide();a.sit(0)
				"离舱":
					a.reparent(self,true);a.position=Vector3(71.85,.26,Art.WALK_Z);n.seat=-1;n.carry.show()
					_route_npc(n,"回大厅",[Vector3(47,.26,Art.WALK_Z),Vector3(25,.12,Art.WALK_Z),Vector3(6,.12,-13),Vector3(-2,.12,-11.2)])
				"回大厅": n.phase="离开"

func reset_after_read()->void:
	# 读档钩子由真正安全存档位置配合：未飞完的票重新值机状态，不退款、不重复记乘机。
	_in_restore=true
	if aboard:
		_leave_player(false)
		player.can_fly=not player.life.data.has("story")
	# 读入没有机场票据的旧存档时不凭空增加机场账页。仅未完成乘机需要写回。
	if row(false).state==Book.BOARDED: row().state=Book.CHECKED
	gate_passed=false
	phase="等待登机";timer=0;trip_elapsed=0;last_progress=0
	cabin.position=Art.DOCK;cabin.rotation=Vector3.ZERO;cabin.set_open(true)
	for n in people:
		var a:Node3D=n.actor
		if a.get_parent()!=self: a.reparent(self,true)
		a.position=Vector3(-2.5+people.find(n)*.95,.12,-10.9);n.seat=-1;n.arrived=false;n.carry.show()
		_route_npc(n,"购票",[Vector3(-8,.12,-12.4),Vector3(-19.5,.12,-13.4)])
	_in_restore=false
	_refresh()

func _physics_process(dt:float)->void:
	if not is_instance_valid(player) or _in_restore: return
	var near:bool=world.in_city and global_position.distance_to(player.global_position)<160.0
	if near and not agents_ready: _make_people()
	if aboard and not world.in_city:
		_leave_player(true)
	if phase=="观光中":
		if aboard and not cabin.contains(player.global_position,.65): _leave_player(true)
		trip_elapsed=minf(TRIP_TIME,trip_elapsed+dt)
		last_progress=trip_elapsed/TRIP_TIME
		var q:=_sample_route(last_progress)
		var d:Vector3=q[1]
		var yaw:=atan2(-d.x,-d.z)
		if last_progress>.985: yaw=lerp_angle(yaw,0.0,smoothstep(.985,1.0,last_progress))
		_move_cabin(q[0],lerp_angle(cabin.rotation.y,yaw,1-exp(-dt*2.8)),aboard)
		if aboard:
			# 不允许由于其它自由飞行输入穿出移动实体；保留正常走路、选座、转视角。
			var lp:=cabin.to_local(player.global_position)
			if absf(lp.x)>2.12 or absf(lp.z)>11.25 or lp.y<-.18 or lp.y>2.5:
				lp.x=clampf(lp.x,-2.02,2.02);lp.z=clampf(lp.z,-11.1,11.1);lp.y=clampf(lp.y,0.0,1.65)
				player.global_position=cabin.to_global(lp)
		if last_progress>=1: _land()
	elif near:
		var inside:=cabin.contains(player.global_position)
		if inside and not aboard and _free():
			if row(false).state==Book.CHECKED and gate_passed: _board_player()
			elif row(false).state!=Book.ARRIVED:
				# 无有效票的角色即使由自由飞行误入，也可以返回廊桥正常办理。
				say("请经 A01 用实体登机牌核验后进入客舱。")
				player.global_position=to_global(Vector3(71.0,.29,Art.WALK_Z));player.velocity=Vector3.ZERO
		if aboard and not cabin.contains(player.global_position,.20):
			_leave_player(phase!="同址到达")
		if aboard and phase=="起航准备":
			timer=maxf(0,timer-dt)
			# 玩家可从真实廊桥离开；只有仍在舱内才推进航班。
			if timer<=0: _launch()
	if seat_now>=0 and (not aboard or cabin.to_local(player.global_position).distance_to(seat_anchor)>.50): _rise()
	if near or phase=="观光中": _tick_people(dt)
	slow-=dt
	if slow<=0 and (near or aboard or phase=="观光中"):
		slow=.25;_refresh()
