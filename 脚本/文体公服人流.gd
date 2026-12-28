extends Node3D
## 公共场所真正的来客与工作人员：按工作地点、公开服务和营业时间分流。
## 同一份样本/物件只在一个人手中，实际交接才同时更新业务结果；不写玩家工资。
const Carry := preload("res://脚本/搬货.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Walker := preload("res://脚本/派出所差事.gd")
const CONFIG := {
	0:["采访来宾","镜头登记","采访登记","采访片段送审登记","登记卡"],
	1:["借阅来客","图书归还","分类归架","图书已归架","归还图书"],
	2:["训练学员","场地检查","终点开放","实训场地确认","训练旗"],
	3:["上机顾客","机务需求","备件复检","机务测试完毕","备用键盘"],
	4:["广场观众","表演准备","彩环展示","观众致谢","彩环"],
	6:["社区居民","服务受理","核对申请","社区回执交接","申请表"],
	8:["大厅来客","窗口取样","样本核对","公开样本回执","样本袋"],
	9:["摊位来客","巡查抽样","样秤核对","样本复核记录","检样"]
}
var unit
var kind := -1
var setting: Array
var staff := Walker.Walker.new()
var guests: Array = []
var visitor_boxes: Array[Node3D] = []
var hand: Node3D
var sign: Label3D
var result: Label3D
var rack: Array[Node3D] = []
var entrance := Vector3.ZERO
var queue_at := Vector3.ZERO
var reception := Vector3.ZERO
var work_at := Vector3.ZERO
var result_at := Vector3.ZERO
var staff_home := Vector3.ZERO
var mode := "候客"
var timer := 2.0
var serial := 0
var handled := 0
var player_handled := 0
var active_index := 0
var opened := false
var slow := 0.0
var day := -1
var race_leg := 0
var checked_samples := 0

func setup(host,code:int) -> void:
	unit=host
	kind=code
	setting=CONFIG[kind]
	name="公开服务自主来客"
	unit.add_child(self)
	if kind==8:
		entrance=Vector3(-4.8,0,4.5);queue_at=Vector3(-4.8,0,2.3);reception=Vector3(-4.8,0,.1)
		work_at=Vector3(0,0,.1);result_at=Vector3(4.8,0,.1);staff_home=Vector3(-6.7,0,.25)
	elif kind==9:
		entrance=Vector3(1.65,0,2.65);queue_at=Vector3(-1.45,0,2.15);reception=Vector3(-1.45,0,.95)
		work_at=Vector3(0,0,.95);result_at=Vector3(1.45,0,.95);staff_home=Vector3(-2.35,0,1.45)
	elif kind==3:
		# 小型真实机务房走廊，留出原岗位桌前的射线空间。
		entrance=Vector3(-1.8,0,2.3);queue_at=Vector3(-1.8,0,1.6);reception=Vector3(-1.18,0,.78)
		work_at=Vector3(0,0,.78);result_at=Vector3(1.18,0,.78);staff_home=Vector3(1.8,0,1.3)
	else:
		entrance=Vector3(-3.0,0,3.45);queue_at=Vector3(-2.7,0,2.6);reception=Vector3(-3.1,0,.15)
		work_at=Vector3(0,0,-1.15);result_at=Vector3(3.1,0,.15);staff_home=Vector3(2.4,0,2.4)
		if kind==2:entrance=Vector3(-3.0,0,3.45);queue_at=Vector3(-2.4,0,2.7)
		if kind==4:reception=Vector3(-3.1,0,.1);work_at=Vector3(0,0,1.55);result_at=Vector3(3.0,0,1.75)
	# 使用既有实体工作台区域，独立业务状态牌不遮挡原工作提示。
	var stand:=Vector3(0,2.95,-2.94) if kind not in [3,8,9,4] else Vector3(0,2.15,-.45) if kind==3 else Vector3(0,2.95,-1.52) if kind==8 else Vector3(0,2.3,-.31) if kind==9 else Vector3(0,2.1,-.35)
	sign=unit._word("",stand,.125,Color("e7f3ed"),0,self);sign.outline_size=5
	result=unit._word("",stand+Vector3(0,-.19,0),.10,Color("c1e8bf"),0,self);result.outline_size=5
	staff.actor=unit._person(kind in [0,1,6,8], "教师" if kind==1 else "会计",35,1800+kind)
	staff.actor.reparent(self,false);staff.at=staff_home;staff.actor.position=staff_home
	hand=_object();staff.actor.add_child(hand);hand.position=Vector3(0,.93,-.40);hand.hide()
	for i in (1 if kind in [3,9] else 2):
		var w:=Walker.Walker.new()
		w.actor=unit._person(i==1,"店员",23+i*15,1830+kind*5+i)
		w.actor.reparent(self,false);w.at=entrance+Vector3(.52*i,0,0);w.actor.position=w.at
		guests.append(w)
		var packet:=_object();w.actor.add_child(packet);packet.position=Vector3(0,.90,-.38);packet.hide()
		visitor_boxes.append(packet)
		var h:=Spot.make(w.actor,Vector3.ZERO,Vector3(.53,1.60,.48),"",func():unit.hud.say(setting[0]+"：目前在"+mode+"，可以随时去旁边看现场业务。",3))
		h.words=func()->String:return setting[0]+" · "+mode
		h.collision_layer=0
	# 实际可看到的逐件回执/归架结果，保留本场累计业务（不冒充玩家工资）。
	for i in 3:
		var m:=_object()
		add_child(m)
		m.position=result_at+Vector3(-.22+.22*i,.92,-.95 if kind not in [3,8,9] else -.85)
		m.scale=Vector3.ONE*.65;m.hide();rack.append(m)
	_close()
func _object() -> Node3D:
	if kind in [8,9]:return Carry.carton(setting[4],Color("426b70"))
	var s:=Shaper.quick()
	var tint:=Color(["486c87","a6724d","69a58d","656790","d59c55","a89e8d","55846b"][mini(kind,6)])
	match kind:
		0:
			s.box(-.07,0,-.055,.07,.018,.055,Shaper.METAL,Color("27353d"))
			s.box(-.05,.018,-.04,.05,.021,.04,Shaper.PAINT,tint)
		1:
			s.box(-.13,0,-.18,.13,.036,.18,Shaper.PLAIN,Color("e9e4d5"))
			for y in [0.0,.037]:s.box(-.135,y,-.184,.135,y+.008,.184,Shaper.WOOD,tint)
		2:
			s.tube(Vector3(-.14,0,0),Vector3(.22,0,0),.012,.012,8,Shaper.METAL,Color("859792"))
			s.box(-.13,0,0,.07,.16,.012,Shaper.PLAIN,tint)
		3:
			s.box(-.24,0,-.10,.24,.035,.10,Shaper.METAL,Color("263b40"))
			for i in 10:s.box(-.21+i*.045,.035,-.075,-.176+i*.045,.045,.075,Shaper.PLAIN,Color("c6ccc9"))
		4:
			for i in 18:
				var a:=Vector3(cos(i*TAU/18)*.13,0,sin(i*TAU/18)*.13)
				var b:=Vector3(cos((i+1)*TAU/18)*.13,0,sin((i+1)*TAU/18)*.13)
				s.tube(a,b,.021,.021,7,Shaper.PAINT,tint)
		6:
			s.box(-.12,0,-.17,.12,.012,.17,Shaper.PLAIN,Color("f4f0e4"))
			for j in 4:s.box(-.085,.012,-.12+j*.055,.085,.014,-.11+j*.055,Shaper.PLAIN,tint)
	return s.build("服务实体·"+setting[4])

func _refresh() -> void:
	sign.text=setting[1]+" · "+mode+"  | 候客 "+str(guests.size())
	if kind==8:sign.text += " · 样本 "+"ABC"[serial%3]
	if kind==9:sign.text += " · 样秤 "+["500g","460g","530g"][serial%3]
	result.text=setting[3]+" "+str(handled+player_handled)+" 次"
	for i in rack.size():rack[i].visible=i<mini(3,handled+player_handled)
func _close() -> void:
	opened=false
	mode="候客";timer=2.0
	race_leg=0
	if kind==2 and unit.marked_line:unit.marked_line.hide()
	staff.actor.hide();hand.hide()
	for i in guests.size():
		guests[i].actor.hide()
		visitor_boxes[i].hide()
		for c in guests[i].actor.get_children():
			if c is StaticBody3D:c.collision_layer=0
	_refresh()
func _start() -> void:
	opened=true;mode="候客";timer=2.0
	staff.at=staff_home;staff.actor.position=staff.at;staff.actor.show()
	for i in guests.size():
		var w=guests[i]
		w.at=entrance+Vector3(.52*i,0,0);w.actor.position=w.at;w.actor.show()
		for c in w.actor.get_children():
			if c is StaticBody3D:c.collision_layer=2
	_refresh()
func player_finished() -> void:
	player_handled+=1
	_refresh()
func _move(w,to:Vector3,pace:float,dt:float,held:bool) -> bool:
	var p:Vector3=unit.to_local(unit.player.global_position)
	var delta:Vector3=to-w.at
	var next:Vector3=w.at.move_toward(to,pace*dt)
	var blocked:bool=Vector2(p.x-next.x,p.z-next.z).length()<.60 and absf(p.y-next.y)<1.5 and (p-w.at).dot(delta)>0
	var done_:bool=false
	if not blocked:done_=unit._go(w,to,pace,dt)
	else:w.speed=0
	unit._pose(w)
	if held:
		w.actor.reach(0,Vector3(-.21,1.05,-.41))
		w.actor.reach(1,Vector3(.21,1.05,-.41))
	return done_
func _face(w,to:Vector3,held:bool) -> void:
	var d:Vector3=to-w.at
	if d.length()>.1:w.yaw=atan2(-d.x,-d.z)
	w.speed=0;unit._pose(w)
	if held:w.actor.reach(0,Vector3(-.18,1.08,-.40));w.actor.reach(1,Vector3(.18,1.08,-.40))
func tick(dt:float,can_open:bool,busy:bool) -> void:
	if not can_open:
		if opened:_close()
		return
	if day!=unit.world.day_night.date:
		day=unit.world.day_night.date;handled=0;player_handled=0;_refresh()
	if not opened:_start()
	# 玩家正在原岗位作业时不抢现有台面或强制改进度；当前公共业务只暂停。
	if busy:
		for w in guests:
			for c in w.actor.get_children():
				if c is StaticBody3D:c.collision_layer=0
		return
	for w in guests:
		for c in w.actor.get_children():
			if c is StaticBody3D:c.collision_layer=2
	var visitor=guests[active_index]
	var other=guests[(active_index+1)%guests.size()] if guests.size()>1 else null
	if other:
		_move(other,queue_at+Vector3(.63,0,.70),.95,dt,false)
	timer-=dt
	match mode:
		"候客":
			if timer<=0:
				visitor_boxes[active_index].show();mode="排队"
		"排队":
			if _move(visitor,queue_at,1.05,dt,true):mode="受理"
		"受理":
			var reached:bool=_move(visitor,reception+Vector3(0,0,.75),1.05,dt,true)
			var staff_reached:bool=_move(staff,reception,1.2,dt,false)
			if reached and staff_reached:
				_face(visitor,reception,true);_face(staff,visitor.at,false)
				visitor_boxes[active_index].hide();hand.show()
				mode="办理";timer=1.15
				if kind==0:visitor.actor.reach(1,Vector3(.25,1.30,-.40))
		"办理":
			if timer>0:return
			# 先经过前方走廊，避开原台面和座椅。
			if _move(staff,work_at,1.2,dt,true):
				mode="核对";timer=1.7
		"核对":
			_face(staff,work_at+Vector3(0,0,-1),true)
			if kind==4:
				_face(visitor,staff.at,false)
				hand.rotation.z=sin(timer*8)*.85
				visitor.actor.reach(0,Vector3(-.25,1.38,-.40));visitor.actor.reach(1,Vector3(.25,1.38,-.40))
			if kind==3:hand.rotation.x=sin(timer*6)*.16
			if timer<=0:hand.rotation=Vector3.ZERO;mode="交接"
		"交接":
			if _move(staff,result_at,1.15,dt,true):
				# 归架、发布登记、场地确认、机务复检、表演致谢、社区/政务归档各不混为工资。
				hand.hide()
				if kind==2:
					# 工作人员确认终点线，学员走到起线，实际跑过公共标线才计一次训练。
					if unit.marked_line:unit.marked_line.show()
					mode="到起点";race_leg=0
				else:
					if kind==8:unit.archive(serial%3)
					if kind==9:unit.archive(0 if serial%3==0 else 1)
					if kind in [8,9]:checked_samples+=1
					handled+=1;serial+=1;mode="离场"
				_refresh()
		"到起点":
			if _move(visitor,Vector3(-2.6,0,2.92),1.2,dt,false):mode="训练"
		"训练":
			if _move(visitor,Vector3(2.65,0,2.92),2.2,dt,false):
				race_leg=1;handled+=1;serial+=1;mode="离场"
				_refresh()
		"离场":
			var exit_done:bool=_move(visitor,entrance,1.22 if kind!=2 else 1.8,dt,false)
			var home_done:bool=_move(staff,staff_home,1.2,dt,false)
			if exit_done and home_done:
				if kind==2 and unit.marked_line:unit.marked_line.hide()
				active_index=(active_index+1)%guests.size();mode="候客";timer=2.0
	slow-=dt
	if slow<=0:slow=.4;_refresh()
