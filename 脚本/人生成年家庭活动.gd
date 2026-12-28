extends Node3D
## 成年家庭的实物照料、家庭储备、代际活动和广场同行，不锁玩家。
const Book:=preload("res://脚本/人生家庭账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const NpcBook:=preload("res://脚本/NPC人生账.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const Handles:=preload("res://脚本/搬货.gd")
const Spot:=preload("res://脚本/人生互动.gd")
var family
var life
var home:Node3D
var station:Node3D
var tray:=Carry.new()
var held:MeshInstance3D
var held_kind:=""
var reading_key:=""
var reading_time:=0.0
var supplies:Dictionary={}
var receivers:Dictionary={}
var fund_label:Label3D
var care_label:Label3D
var plaza_node:Node3D
var plaza_handle:StaticBody3D
var walk_key:=""
var walk_route:=PackedVector3Array()
var walk_i:=0
var walk_count:=0.0
var walk_prev:=Vector3.INF
var walk_away:=0.0
var walk_day:=-1
var slow:=0.0
func setup(owner)->void:
	family=owner;life=owner.life
	add_child(tray);tray.build();tray.player=life.player
func reset()->void:
	cancel_walk();drop_item(false)
	for q in receivers.values():
		if is_instance_valid(q.spot):q.spot.queue_free()
	receivers.clear()
	if is_instance_valid(station):station.queue_free()
	station=null;home=null;supplies.clear();fund_label=null;care_label=null
	if is_instance_valid(plaza_node):plaza_node.queue_free()
	plaza_node=null;plaza_handle=null
func at_home()->bool:
	return life and life.active() and life.s.alive and is_instance_valid(home) and life.world.in_city and life.player.global_position.distance_to(home.to_global(home.rug.position))<12
func near(at:Vector3,r:=2.9)->bool:
	return life and life.active() and life.s.alive and life.world.in_city and not life.player.locked and not life.player.riding and not life.player.flying and life.player.eye().distance_to(at)<r
static func model(kind:String)->MeshInstance3D:
	var s:=Shaper.quick()
	match kind:
		"food":
			s.lathe(Vector3.ZERO,[[.04,0],[.17,.018],[.19,.036],[.18,.043],[0,.033]],24,Shaper.GLOSS,Color("e6edf1"))
			s.ell(Vector3(-.055,.062,0),Vector3(.09,.038,.075),16,8,Shaper.PLAIN,Color("efe2bc"))
			for i in 4:s.ell(Vector3(.04+i*.024,.057,.04*sin(i)),Vector3(.035,.025,.04),10,5,Shaper.PLAIN,Color("6c9146"))
		"water":
			s.lathe(Vector3.ZERO,[[.063,0],[.072,.01],[.072,.18],[.035,.23],[.033,.27],[0,.27]],20,Shaper.GLOSS,Color("a9d3df"))
			s.lathe(Vector3.ZERO,[[.036,.247],[.037,.28],[0,.28]],16,Shaper.PAINT,Color("366e8c"))
		"book":
			s.box(-.12,0,-.16,.12,.025,.16,Shaper.PAINT,Color("79a389"))
			s.box(-.117,.026,-.155,.117,.04,.155,Shaper.PLAIN,Color("efdfb8"))
			s.box(-.121,.041,-.16,.12,.052,.16,Shaper.PAINT,Color("52806d"))
			for i in 3:s.box(-.09,.054,-.08+i*.05,.085,.055,-.068+i*.05,Shaper.PLAIN,Color("f4e7cc"))
		_:
			s.box(-.12,0,-.085,.12,.028,.085,Shaper.WOOD,Color("b28c5f"))
			s.box(-.11,.029,-.076,.11,.035,.077,Shaper.PLAIN,Color("f2e4bb"))
	return s.build(kind)
func build_home()->void:
	reset_home()
	home=life.world.birth_home
	if not is_instance_valid(home):return
	station=Node3D.new();station.name="家庭照料与备用金台";home.add_child(station)
	# 靠客厅侧边摆一只小边几，不占主通道。不改原住宅几何。
	station.position=home.floor_near(home.rug.position+Vector3(-1.30,0,-.85))
	var s:=Shaper.quick()
	s.box(-.48,.67,-.28,.48,.72,.28,Shaper.WOOD,Color("a47a51"))
	for x in [-.43,.43]:
		for z in [-.23,.23]:s.box(x-.025,0,z-.025,x+.025,.67,z+.025,Shaper.WOOD,Color("6e523b"))
	var m:=s.build("家庭小边几");station.add_child(m)
	care_label=Handles.text(station,"亲手照料家人",Vector3(0,1.22,.05),.12,Color("f6e7bf"));care_label.outline_size=6;care_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;care_label.shaded=false
	for i in 3:
		var kind:String=["food","water","book"][i]
		var at:=Vector3((i-1)*.27,.73,.06)
		add_supply(kind,at)
	for i in 2:
		var n:=model("envelope");station.add_child(n);n.position=Vector3((i*2-1)*.33,.73,-.15)
		var label:=Handles.text(n,"存50" if i==0 else "取50",Vector3(0,.08,.05),.085,Color("fff2cf"));label.outline_size=4;label.shaded=false;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		var amount:=50 if i==0 else -50
		var h:=Spot.make(station,n.position,Vector3(.20,.16,.15),"",fund.bind(amount))
		h.words=func()->String:return ("把50元现金放进家庭备用金" if amount>0 else "从备用金拿出50元") if near(h.global_position) else ""
	fund_label=Handles.text(station,"家庭备用金",Vector3(0,.98,-.08),.11,Color("fff0c9"));fund_label.outline_size=5;fund_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;fund_label.shaded=false
func reset_home()->void:
	drop_item(false)
	for q in receivers.values():
		if is_instance_valid(q.spot):q.spot.queue_free()
	receivers.clear();supplies.clear()
	if is_instance_valid(station):station.queue_free()
	station=null;fund_label=null;care_label=null
func add_supply(kind:String,at:Vector3)->void:
	var m:=model(kind);station.add_child(m);m.position=at
	var h:=Spot.make(station,at,Vector3(.22,.25,.28),"",pickup.bind(kind))
	h.words=func()->String:
		if not can_pick(kind):return ""
		return {"food":"拿一份食物给父母","water":"拿一瓶水给父母","book":"拿绘本陪孩子/孙辈"}[kind]
	supplies[kind]={node=m,spot=h,at=at}
func can_pick(kind:String)->bool:
	if not at_home() or not is_instance_valid(station) or not near(station.global_position) or is_instance_valid(held) or is_instance_valid(life.player.spare):return false
	return kind=="book" or life.player.life.data.get(kind,0)>0
func pickup(kind:String)->void:
	if not can_pick(kind) or not supplies.has(kind):return
	var q:Dictionary=supplies[kind]
	if not is_instance_valid(q.node):return
	held=q.node;held_kind=kind;q.node=null;q.spot.collision_layer=0
	held.reparent(self,true)
	tray.take(held,func():return "把手里的家庭物品归回",func():drop_item(),func():drop_item(),.88)
func drop_item(replace_:=true)->void:
	reading_key="";reading_time=0
	if not is_instance_valid(held):
		if life and life.player.spare==tray:tray.free_hands()
		held=null;held_kind="";return
	var key:=held_kind
	if tray.thing==held:tray.free_hands()
	if replace_ and is_instance_valid(station) and supplies.has(key):
		var q:Dictionary=supplies[key];held.reparent(station,false);held.position=q.at;held.rotation=Vector3.ZERO
		q.node=held
	else:held.queue_free()
	held=null;held_kind=""
func fund(amount:int)->void:
	if not at_home() or not near(station.global_position) or life.years()<18:return
	if Book.transfer(life.s,life.player.life.data,life.day.date,amount):
		life.hud.say("家庭备用金 %s ¥%d，实际余额 ¥%d"%["存入" if amount>0 else "取出",absi(amount),Book.estate(life.s)],4)
	else:life.hud.say("备用金或现金余额不足，没发生转账",4)
func actor_for(key:String)->Node3D:
	if key in ["p0","p1"]:
		var i:=int(key.substr(1))
		if life.family.size()<=i:return null
		return life.family[i]
	return family.members[key].actor if family.members.has(key) else null
func available(key:String)->bool:
	if not is_instance_valid(held) or not at_home() or not reading_key.is_empty():return false
	var actor:=actor_for(key)
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not near(actor.global_position):return false
	var day:int=life.day.date
	var s:Dictionary=life.s
	var f:=Book.ensure(s,day);var a:=Book.adult(s,day)
	if key in ["p0","p1"]:
		var i:=int(key.substr(1))
		return held_kind in ["food","water"] and s.kin_alive[i] and a.care_day[i]<day and life.player.life.data.get(held_kind,0)>0 and is_instance_valid(life.household) and life.household.doing(i)!="睡觉"
	if held_kind!="book":return false
	var i:=int(key.substr(1))
	if key.begins_with("c"):return i<f.children.size() and day-f.children[i].born<18*365 and a.child_day[i]<day
	if key.begins_with("g"):return i<a.grandchildren.size() and a.grandchildren[i].last<day
	return false
func receiver(key:String)->void:
	var actor:=actor_for(key)
	if not is_instance_valid(actor):return
	if receivers.has(key) and receivers[key].actor==actor and is_instance_valid(receivers[key].spot):return
	if receivers.has(key) and is_instance_valid(receivers[key].spot):receivers[key].spot.queue_free()
	var h:=Spot.make(actor,Vector3(.47,.18,0),Vector3(.3,1.0,.42),"",deliver.bind(key))
	h.words=func()->String:return ("把食水递给家人" if key.begins_with("p") else "一起读绘本") if available(key) else ""
	h.collision_layer=0;receivers[key]={actor=actor,spot=h}
func deliver(key:String)->void:
	if not available(key):return
	if key.begins_with("c") or key.begins_with("g"):
		var person:=actor_for(key)
		if tray.thing==held:tray.free_hands()
		held.reparent(person,false);held.position=Vector3(0,.82,-.40);held.rotation=Vector3(-.45,0,0)
		reading_key=key;reading_time=0
		life.hud.say("一起读一会儿绘本。可以随时走开，离开不会计陪伴。",5)
		return
	var day:int=life.day.date;var s:Dictionary=life.s;var i:=int(key.substr(1))
	var ok:=false;var profile:Dictionary={}
	if key.begins_with("p"):
		ok=Book.provide_parent(s,life.player.life.data,i,day,held_kind)
		if ok:
			var people:=Npc.family(life.player.life,s,day,[0,1]);profile=people.get(i,{})
			life.household.attend(i,3.0)
	if not ok:return
	if not profile.is_empty():
		Npc.encounter(life.player.life,profile,day,"家里","亲手送食水","子女","帮助")
		profile.mood=mini(100,int(profile.mood)+3)
	life.player.life.change(5,4)
	life.hud.say("亲手照料完成，今天这一份已记录；可继续自由活动。",5)
	drop_item()
func read_tick(dt:float)->void:
	if reading_key.is_empty():return
	var person:=actor_for(reading_key)
	if not is_instance_valid(held) or not is_instance_valid(person) or not person.is_visible_in_tree() or not at_home() or not near(person.global_position,3.2):
		drop_item();life.hud.say("这次绘本先收起来了，下次再读。",3);return
	var aim_:Vector3=life.player.global_position-person.global_position
	person.pose(atan2(-aim_.x,-aim_.z),-.20,0,false,false)
	for k in 2:person.reach(k,Vector3((k*2-1)*.17,.88,-.43))
	reading_time+=dt
	if reading_time<5.0:return
	var day:int=life.day.date
	var i:=int(reading_key.substr(1));var key:=reading_key
	var grand:=key.begins_with("g")
	var ok:=Book.grand_activity(life.s,i,day) if grand else Book.child_activity(life.s,i,day)
	if ok:
		var profile:Dictionary=family.grand_profile(i,day) if grand else Npc.family_member(life.player.life,life.s,day,key)
		if not profile.is_empty():Npc.encounter(life.player.life,profile,day,"家里","一起读绘本","祖父母" if grand else "父母","帮助");profile.mood=mini(100,int(profile.mood)+3)
		life.player.life.change(5,4);life.hud.say("读完这一小段绘本，今天的实际陪伴已经记录。",4)
	drop_item()
func build_plaza()->void:
	if is_instance_valid(plaza_node):return
	plaza_node=Node3D.new();plaza_node.name="星华广场家人同行起点";add_child(plaza_node)
	plaza_node.position=family.plaza()+Vector3(4,.12,-3.4)
	var s:=Shaper.quick()
	s.box(-.16,0,-.12,.16,.04,.12,Shaper.WOOD,Color("655e48"))
	s.box(-.035,.04,-.035,.035,.85,.035,Shaper.METAL,Color("717d75"))
	s.box(-.24,.72,-.055,.24,1.06,.055,Shaper.PAINT,Color("496b59"))
	plaza_node.add_child(s.build("家庭同行牌"))
	var l:=Handles.text(plaza_node,"家人同行",Vector3(0,.93,.061),.10,Color("f8edbe"));l.outline_size=4;l.shaded=false;l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	plaza_handle=Spot.make(plaza_node,Vector3(0,.55,0),Vector3(.48,.52,.2),"",begin_walk)
	plaza_handle.words=func()->String:return "跟家人一起走广场路线（可随时离开）" if near(plaza_handle.global_position) and walk_key.is_empty() and not walker().is_empty() else ""
func walker()->String:
	for key in family.members:
		if key!="partner" and (not key.begins_with("g") or life.years()<55):continue
		var r:Dictionary=family.members[key]
		if r.zone=="plaza" and is_instance_valid(r.actor) and r.actor.visible and r.actor.global_position.distance_to(life.player.global_position)<10:return key
	return ""
func begin_walk()->void:
	# 同一真实伴侣不能同时被家庭庆祝和同行两条路线控制。
	if is_instance_valid(family.get("ceremony")) and family.ceremony.owns_partner():return
	var key:=walker()
	if key.is_empty() or not near(plaza_handle.global_position) or not walk_key.is_empty():return
	if Book.adult(life.s,life.day.date).outing_day>=life.day.date:
		life.hud.say("今天已经和家人亲自走过路线了",4);return
	walk_key=key;walk_i=0;walk_count=0;walk_away=0;walk_prev=Vector3.INF;walk_day=life.day.date
	var c:Vector3=family.plaza()
	# 与原退休实测沿广场北侧开敞铺装走，避开南侧中央陈设和下沉入口。
	walk_route=PackedVector3Array([c+Vector3(4,.1,-4.7),c+Vector3(4,.1,-9),c+Vector3(18,.1,-9),c+Vector3(18,.1,-15),c+Vector3(-4,.1,-15),c+Vector3(-4,.1,-9)])
	set_waypoint()
	life.hud.say("跟着家人一起走一圈。如果想去别处，直接走开即可。",5)
func set_waypoint()->void:
	if not family.members.has(walk_key) or walk_i>=walk_route.size():return
	var r:Dictionary=family.members[walk_key]
	r.goal=walk_route[walk_i];r.route=PackedVector3Array([r.goal])
func cancel_walk()->void:
	walk_key="";walk_route=PackedVector3Array();walk_i=0;walk_count=0;walk_prev=Vector3.INF;walk_away=0
func walk_tick(dt:float)->void:
	if walk_key.is_empty():return
	if walk_day!=life.day.date or not family.members.has(walk_key) or not life.world.in_city or life.player.flying or life.player.riding:
		cancel_walk();return
	var r:Dictionary=family.members[walk_key]
	var at:Vector3=family.to_local(life.player.global_position)
	var distance:float=r.actor.global_position.distance_to(life.player.global_position)
	if distance>12:walk_away+=dt
	else:walk_away=0
	if walk_away>5:cancel_walk();return
	if walk_prev.is_finite() and distance<6:
		var d:=Vector2(at.x-walk_prev.x,at.z-walk_prev.z).length()
		if d<maxf(1.2,dt*8):walk_count+=d
	walk_prev=at
	if r.route.is_empty():
		walk_i+=1
		if walk_i<walk_route.size():set_waypoint()
		else:
			if walk_count>=32 and distance<6 and Book.outing(life.s,life.day.date,walk_key=="partner"):
				life.player.life.change(5,5);life.hud.say("和家人亲自走完广场路线，同行日已记录。",5)
			else:life.hud.say("今天没一起走完整圈，下回再来。",4)
			cancel_walk()
func tick(dt:float)->void:
	if not life or not life.active() or not life.s.alive or life.years()<18:return
	if life.world.birth_home!=home:build_home()
	if not is_instance_valid(plaza_node):build_plaza()
	walk_tick(dt)
	read_tick(dt)
	slow-=dt
	if slow>0:return
	slow=.25
	if is_instance_valid(held) and (not at_home() or life.player.riding or life.player.flying):drop_item()
	var f:=Book.ensure(life.s,life.day.date);var a:=Book.adult(life.s,life.day.date)
	if is_instance_valid(station):
		var show_:bool=at_home()
		station.visible=show_
		for key in supplies:
			var q:Dictionary=supplies[key]
			var yes:bool=key=="book" or int(life.player.life.data.get(key,0))>0
			if is_instance_valid(q.node):q.node.visible=yes
			q.spot.collision_layer=2 if show_ and yes and not is_instance_valid(held) else 0
		fund_label.text=("养老与遗产备用金" if life.years()>=60 else "家庭备用金")+" ¥%d"%a.reserve
		care_label.text="亲手照料 · 父母%d次"%[a.care_count[0]+a.care_count[1]]
	for i in 2:receiver("p"+str(i))
	for i in f.children.size():receiver("c"+str(i))
	for i in a.grandchildren.size():receiver("g"+str(i))
	for key in receivers:
		var q:Dictionary=receivers[key]
		if is_instance_valid(q.spot):q.spot.collision_layer=2 if available(key) else 0
	if is_instance_valid(plaza_node):
		plaza_node.visible=life.world.in_city and family.to_local(life.player.global_position).distance_to(family.plaza())<90
		plaza_handle.collision_layer=2 if plaza_node.visible else 0
