extends RefCounted
## 三类真实场所的非玩家工单：只在原实体场所和开放时段操作；不借用玩家手持、工资或试工。
const Ledger := preload("res://脚本/ILM服务账.gd")
const Office := preload("res://脚本/楼宇工作单.gd")
const Walker := preload("res://脚本/派出所差事.gd").Walker
const Lab := preload("res://脚本/科教公益数据.gd")
var u
var mode := ""
var w
var q
var receipt: MeshInstance3D
var order
var ticket := -1
var phase := 0
var wait := 0.0
var cooldown := 1.8
var redo := false
var carrying := false
var variant := 0
var weather := ""
var field_index := 0
var finished := false
func setup(unit,kind: String) -> void:
	u=unit
	mode=kind
func active() -> bool: return ticket>0
func role() -> String: return u.role if mode=="office" else u.SITES[u.kind][1] if mode=="field" else u.spec[2]
func row() -> Dictionary: return Ledger.peek(u.player.life,String(u.name))
func _person(at: Vector3,second: bool) -> Variant:
	var a = Walker.new()
	a.at=at
	a.yaw=PI
	a.actor=u._person(second,"会计" if mode=="office" else "大学老师" if mode=="lab" else "物流员",34 if second else 28,2711+int(second)*29)
	a.actor.position=at
	a.actor.pose(PI,0,0,false,false)
	return a
func _home(second: bool) -> Vector3:
	match mode:
		"office": return Vector3(1.43 if second else .02,0,1.25)
		"lab": return Vector3(3.4 if second else -2.9,0,.10)
		_: return Vector3(.8 if second else -.8,0,2.0)
func _actors() -> void:
	if w==null: w=_person(_home(false),false)
	if q==null: q=_person(_home(true),true)
	for a in [w,q]:
		a.actor.show()
		a.at=_home(a==q)
		a.actor.position=a.at
func _go(a,goal: Vector3,dt: float,pace:=1.35) -> bool:
	var me: Vector3 = u.to_local(u.player.global_position)
	var next: Vector3 = a.at.move_toward(goal,pace*dt)
	if absf(me.y-next.y)<1.25 and Vector2(me.x-next.x,me.z-next.z).length()<.50:
		a.speed=0
		u._pose(a)
		return false
	var arrived: bool=u._go(a,goal,pace,dt)
	u._pose(a)
	return arrived
func _hand(a,t: float) -> void:
	a.actor.reach(0,Vector3(-.16,1.0,-.40))
	a.actor.reach(1,Vector3(.15,1.0+.03*sin(t*5),-.40))
func _advance() -> void:
	phase+=1
	wait=0
func _at(a,goal: Vector3,dt: float,delay:=.8) -> bool:
	if not _go(a,goal,dt):
		wait=0
		return false
	_hand(a,wait)
	wait+=dt
	return wait>=delay
func _start() -> void:
	ticket=Ledger.begin(u.player.life,String(u.name),role())
	if ticket<=0: return
	phase=0
	wait=0
	redo=false
	carrying=false
	finished=false
	_actors()
	match mode:
		"office":
			order=Office.new()
			order.setup(u.role,ticket,u.post.today())
			u.refresh_order(order)
		"field":
			u.clear_work(false)
			for i in u.guests.size():
				var a = u.guests[i]
				if not a.actor:
					var spec: Array=u.guest_specs[i]
					a.actor=u._person(spec[0],spec[1],spec[2],spec[3])
				a.at=Vector3(-.8+i*.82,0,2.8) if u.kind==3 else Vector3(-4,0,6.9)
				a.actor.position=a.at
				a.actor.show()
			u.board.text="同事领单 · "+u.ORDERS[u.kind][0]
		"lab":
			variant=posmod(ticket+u.post.today()+u.id,3)
			u.prepare(variant)
			u.board.text="同事领取"+u.spec[7]
func cancel() -> void:
	if not active(): return
	_end(false)
func _end(ok: bool) -> void:
	var credited:=Ledger.close(u.player.life,String(u.name),ticket,u.post.today(),ok)
	ticket=-1
	carrying=false
	finished=credited and ok
	cooldown=3.6
	for a in [w,q]:
		if a and is_instance_valid(a.actor): a.actor.hide()
	if is_instance_valid(receipt): receipt.hide()
	match mode:
		"office":
			if is_instance_valid(order): order.free()
			order=null
			u.clear_order(finished)
			if finished: u.board.text="同事已验收 · 累计%d单"%row().get("done",0)
		"field":
			u.clear_work(finished)
			if finished: u.board.text="同事完成 · 累计%d单"%row().get("done",0)
		"lab":
			u.reset_props()
			if finished: u.board.text="双人复核已登记 · 累计%d单"%row().get("done",0)
func tick(dt: float,near: bool) -> void:
	if not near or not u.boss_in() or u.post.piece or u.post.duty or u.post.trying:
		cancel()
		return
	if not active():
		cooldown-=dt
		if cooldown<=0: _start()
		return
	match mode:
		"office": _office(dt)
		"field": _field(dt)
		"lab": _lab(dt)
func _desk(x: float) -> Vector3: return Vector3(x,0,.68)
func _office(dt: float) -> void:
	match phase:
		0:
			if not _at(w,_desk(-1.03),dt): return
			order.stage=1
		1:
			if not _at(w,_desk(-1.84),dt): return
			order.source_seen=true
		2:
			var chosen: int=(order.correct+1)%3 if not redo and ticket%4==1 else order.correct
			if not _at(w,_desk(-.58+chosen*.43),dt): return
			order.option=chosen
			order.stage=2
			order.proof="同事操作 · "+order.alternatives[chosen]
		3:
			if order.needs_part():
				if not _at(w,_desk(.72),dt,1.0): return
				order.replaced=true
		4:
			if not _at(q,_desk(1.12),dt,1.25): return
			order.check_selection()
			if not order.tested:
				Ledger.reject(u.player.life,String(u.name),ticket)
				redo=true
				order.replaced=false
				phase=1
				wait=0
				u.refresh_order(order)
				return
		5:
			if not _at(q,_desk(1.43),dt): return
			if not receipt:
				receipt=MeshInstance3D.new()
				receipt.mesh=u._receipt.mesh
				receipt.name="同事手持检测回执"
				u.add_child(receipt)
			u._receipt.hide()
			u.receipt_spot.collision_layer=0
			receipt.show()
			receipt.position=q.at+Vector3(.18,1.0,-.20)
			_advance()
			return
		6:
			receipt.position=q.at+Vector3(.18,1.0,-.20)
			if not _at(q,_desk(-1.53),dt): return
			order.recorded=true
			receipt.hide()
		7:
			if not _at(w,_desk(1.43),dt): return
			_end(order.tested and order.recorded)
			return
	_advance()
	u.refresh_order(order)
	u.receipt_spot.collision_layer=0
	u.board.text="同事执行 · "+order.step()
func _follow(target: Vector3,dt: float) -> bool:
	var ready:=true
	for i in u.guests.size():
		var a=u.guests[i]
		var dest:=target+Vector3(-.70+i*.70,0,1.15)
		u._go(a,dest,1.65,dt)
		u._pose(a)
		if a.at.distance_to(dest)>1.1: ready=false
	return ready
func _field(dt: float) -> void:
	if u.kind==3:
		var target: Vector3=Vector3(.26,0,1.5) if phase==0 else u.points[mini(phase-1,3)]
		if phase>0:
			u.flag_item.position=w.at+Vector3(.30,.05,-.26)
			if not _follow(w.at,dt):
				# Tour guide slows for the trailing guests.
				if w.at.distance_to(target)<.12: return
		if not _at(w,target,dt,1.3): return
		if phase==4:
			_end(true)
			return
		u.board.text="同事导览 · "+u.ORDERS[3][mini(phase+2,5)]
	elif u.kind==4:
		var target: Vector3=Vector3(.26,0,1.5) if phase in [0,4] else u.points[phase-1]
		if phase>=2 and phase<=3:
			var g = u.guests[0]
			u._go(g,u.points[2],1.35,dt)
			u._pose(g)
		if not _at(w if phase<4 else q,target,dt): return
		if phase==3 and u.guests[0].at.distance_to(u.points[2])>1.0: return
		if phase==4:
			_end(true)
			return
		u.board.text="同事公共服务 · "+u.ORDERS[4][mini(phase+2,5)]
	else:
		var points: Array[Vector3]=[Vector3(.26,0,1.5),u.bike_home,Vector3(2.8,0,2.28),u.bike_home,Vector3(-3.2,0,5.0),Vector3(-3.2,0,5.0)]
		if phase==3: u.battery.position=w.at+Vector3(.22,1.0,-.25)
		if phase==4:
			u.bike_mesh.position=w.at+Vector3(.35,0,.10)
			u.bike_mesh.rotation=Vector3.ZERO
		var a=q if phase==5 else w
		if not _at(a,points[phase],dt,1.0): return
		match phase:
			1: u.bike_mesh.rotation=Vector3.ZERO; u.bike_mesh.position.y=0
			3: u.battery.hide()
			4: u.bike_mesh.position=Vector3(-3.2,0,5.0)
			5:
				_end(u.bike_mesh.position.distance_to(Vector3(-3.2,0,5.0))<.2 and not u.battery.visible)
				return
		u.board.text="同事骑行整备 · "+u.ORDERS[5][mini(phase+2,6)]
	_advance()
func _lab(dt: float) -> void:
	var points: Array[Vector3]=[Vector3(-2.65,0,-.48),Vector3(2.65,0,-.48),Vector3(3.35,0,-.48),Vector3(0,0,-3.0)]
	points[3].x=Lab.STEPS[variant+2].x
	if carrying: u.sample.position=w.at+Vector3(.18,.97,-.30)
	var a=q if phase==2 else w
	if not _at(a,points[phase],dt,1.5 if phase==1 else .8): return
	match phase:
		0:
			carrying=true
			u.board.text="同事送实物到"+u.spec[8]
		1:
			if u.id==1:
				var d: DayNight=u.world.day_night
				variant=2 if d.climate.w>.12 else 1 if d.weather_mode in [3,4,6] else 0
				weather="%s · 日高 %.1f°"%[d.weather,d.sun_height]
				u.prepare(variant)
			u.status.text=("模拟色样 " if u.id==0 else weather+" · ")+u.spec[9][variant]
			u.indicator.emission=Color("91d4bf")
			u.indicator.emission_energy_multiplier=1.0
			u.board.text="检测完成 · 等同事复核记录"
		2:
			var matches:=false
			for child in u.sample.get_children():
				if child is Label3D and child.text==u.spec[9][variant]: matches=true
			if not matches:
				Ledger.reject(u.player.life,String(u.name),ticket)
				u.board.text="复核不一致 · 返回检测"
				u.prepare(variant)
				phase=1
				wait=0
				return
			u.board.text="复核一致 · 送入"+u.spec[9][variant]+"记录格"
		3:
			u.sample.position=Lab.STEPS[variant+2]+Vector3.UP*1.28
			u.labels[variant+2].modulate=Color("39844c")
			u.delivered=2.8
			_end(true)
			return
	_advance()
