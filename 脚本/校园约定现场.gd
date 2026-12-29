extends Node3D
## 高中真实教室的同学、既有南教学楼通用技术教室里的手册、同一人面对面归还。
## 所有动作只在现有开放世界可达处执行；对话不锁人，离开不算接受。
const L:=preload("res://脚本/校园约定账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Career:=preload("res://脚本/人生职业账.gd")
const FONT:=preload("res://资源/字体.tres")
var life
var classroom
var lab:Node3D
var lab_label:Label3D
var pickup_point:StaticBody3D
var handbook:Node3D
var sign:Label3D
var carry:=Carry.new()
var identity:=""
var old_state:=""
var retry_at:=0
const SHELF:=Vector3(-1.65,.82,-2.65)
func setup(owner_life)->void:
	life=owner_life
	classroom=life.classrooms.filter(func(c):return c.high)[0]
	var campus:Node3D=classroom.get_parent()
	name="高中校园约定"
	campus.add_child(self)
	add_child(carry);carry.player=life.player;carry.build();carry.hold=Vector3(0,-.56,.58);carry.grip=.145;carry.lift=.04
	_bind_lab()
func _bind_lab()->void:
	if is_instance_valid(handbook):return
	var campus:Node3D=classroom.get_parent()
	var block:=campus.get_node_or_null("南教学楼")
	if block:
		# 校舍复制的房间 Node.name 可能自动编号；原门牌106与房间变换才是可靠定位。
		for n in block.get_children():
			if n is Label3D and n.text.contains("106") and n.text.contains("通用技术教室"):
				lab_label=n;break
		if is_instance_valid(lab_label):
			var at:=lab_label.position-Vector3(0,2.12,.15)
			for n in block.get_children():
				if n is MeshInstance3D and n.position.distance_to(at)<.08:lab=n;break
		if not is_instance_valid(lab):lab=block.find_child("通用技术教室",true,false) as Node3D
	if not is_instance_valid(lab):return
	handbook=Node3D.new();handbook.name="实际实训手册";lab.add_child(handbook)
	var s:=Shaper.quick()
	s.box(-.16,0,-.115,.16,.014,.115,Shaper.WOOD,Color("2f5c71"))
	s.box(-.15,.014,-.11,.15,.062,.11,Shaper.PLAIN,Color("f2e5ca"))
	s.box(-.16,.062,-.115,.16,.076,.115,Shaper.PAINT,Color("326a7d"))
	s.box(-.16,.005,-.117,-.145,.07,.117,Shaper.PAINT,Color("254c60"))
	s.box(-.115,.077,-.075,.115,.079,.065,Shaper.PLAIN,Color("e6e1bd"))
	handbook.add_child(s.build("蓝皮实训手册"))
	var caption:=Label3D.new();caption.font=FONT;caption.text="实训手册";caption.font_size=40;caption.pixel_size=.00135;caption.outline_size=0;caption.position=Vector3(0,.081,0);caption.rotation.x=-PI/2;caption.modulate=Color("203f48");handbook.add_child(caption)
	handbook.position=SHELF
	sign=Label3D.new();sign.font=FONT;sign.font_size=42;sign.pixel_size=.004;sign.position=SHELF+Vector3(0,.27,0);sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED;sign.text="南楼106 · 实训手册";sign.visibility_range_end=14;lab.add_child(sign)
	pickup_point=Spot.make(lab,SHELF-Vector3.UP*.07,Vector3(.48,.35,.40),"拿起同学的实训手册",_pickup)
	_refresh_view()
func current()->Dictionary:return L.data(life.s) if life.active() else {}
func now()->int:return L.at(life.day.date,life.day.hour)
func _high()->bool:
	return life.active() and life.s.alive and life.stage() in ["高中","高三复读"]
func _player_free()->bool:
	return life.world.in_city and not life.player.locked and not life.player.riding and not life.player.flying and not life.player.held
func _at_book()->bool:
	return is_instance_valid(pickup_point) and _high() and _player_free() and pickup_point.global_position.distance_to(life.player.global_position)<2.6
func _at_mate(m:Array)->bool:
	return _high() and _player_free() and classroom.enabled and classroom.period<0 and classroom.exam=="" and classroom.school_time() and m.size()>=4 and is_instance_valid(m[0]) and m[0].visible and m[0].global_position.distance_to(life.player.global_position)<3.2
func _offer_mate(m:Array)->bool:
	var target:Array=classroom.deskmate()
	if target.is_empty() and not classroom.mates.is_empty():target=classroom.mates[0]
	return not target.is_empty() and m[1].k==target[1].k
func chat(m:Array,p:Dictionary)->bool:
	if not _at_mate(m) or p.is_empty():return false
	if not is_instance_valid(pickup_point):_bind_lab()
	if not is_instance_valid(pickup_point):return false
	var r:=current()
	var id:=Npc.player_id(life.player.life)
	var near_:Callable=func():return _at_mate(m) and Npc.player_id(life.player.life)==id
	if r.is_empty():
		if life.s.get(L.REFUSED,false) or not _offer_mate(m) or life.day.hour<15.65 or life.day.hour>=17:return false
		life.hud.asks.ask(p.name,"南教学楼106通用技术教室登记桌上还有我的实训手册，今天17点前能帮我拿回来吗？我下午在这儿。",["答应，17点前还给你","今天还有事，婉拒"],func(i:int):
			if not near_.call() or life.day.hour>=17:return
			if i==0 and L.accept(life.s,p,m[1],now()):
				life.hud.say(p.name+"：谢谢！"+L.deadline(current())+"前拿到我们教室交给我。",7)
				_guide(pickup_point,"南教学楼106 · 实训手册")
			elif i==1 and L.decline(life.s):life.hud.say(p.name+"：没关系，我自己过去拿。",4)
			_refresh_view(),near_)
		return true
	if r.npc!=p.id:return false
	_sync_clock()
	if r.item=="手中" and carry.thing==handbook:
		life.hud.asks.ask(p.name,"你把我的实训手册拿来了？",["当面交给你","我再拿一会儿"],func(i:int):
			if i==0 and near_.call() and carry.thing==handbook and L.hand_over(life.s,p.id,now()):
				carry.free_hands();_sync_memory();_refresh_view()
				life.hud.say(p.name+("：太好了，没有耽误！" if r.state==L.HONORED else "：拿回来了就好，不过原来的约定已经错过。"),6),near_)
		return true
	if r.state==L.ACCEPTED:
		if not r.rescheduled and now()<=r.due:
			life.hud.asks.ask(p.name,"约的是"+L.deadline(r)+"。来得及的话今天交给我；不方便就提前说。",["改到下一个上学日早读前","按原约定"],func(i:int):
				if i==0 and near_.call():
					var next:int=life.day.date+1
					while not Story.school_day(next) and next<life.day.date+90:next+=1
					if L.reschedule(life.s,now(),next):life.hud.say(p.name+"：可以，"+L.deadline(current())+"前交还。",6),near_)
			return true
		life.hud.say(p.name+"：记得"+L.deadline(r)+"前，把南楼106的手册拿来。",5);return true
	if r.state==L.MISSED and r.item!="已归还":
		life.hud.say(p.name+"：咱们的约定过期了。如果方便，把手册补交回来吧。",6);return true
	if r.state==L.MISSED and not r.apologized:
		life.hud.asks.ask(p.name,"那天我等了你好久。",["对不起，让你等了","先聊别的"],func(i:int):
			if i==0 and near_.call() and L.apologize(life.s,p.id):life.hud.say(p.name+"：谢谢你来道歉。慢慢来吧。",5),near_)
		return true
	return false
func _guide(node:Node3D,title:String)->void:
	if not is_instance_valid(node):return
	var map=life.hud.atlas
	map.navigate(map._city+map.flat(life.world.city.to_local(node.global_position)),title)
func _pickup()->void:
	if not _at_book() or is_instance_valid(life.player.spare) or not L.pickup(life.s):return
	carry.take(handbook,func():return "将实训手册放回南楼106登记处",_put_back,_lost,.91)
	_refresh_view()
	_guide(classroom.room,"高中教室 · 归还手册")
	life.hud.say("拿到了实训手册，走回高中教室，找"+current().name+"当面归还。",6)
func _put_back()->void:
	if not _at_book():
		life.hud.say("到南楼106原登记桌才能把手册放回。也可以继续拿着走。",4);return
	if L.put_back(life.s):carry.free_hands();_refresh_view();life.hud.say("手册已放回原登记处。")
func _lost()->void:
	# 普通上车/离城可自由进行，但校内业务物件不能被带离。无报酬、无假交付。
	if life.active():L.put_back(life.s)
	if carry.thing:carry.free_hands()
	_refresh_view()
	life.hud.say("手册已由南楼106登记处保管，可回来继续取。",5)
func _sync_memory()->void:
	var r:=current()
	if r.is_empty() or r.state==L.ACCEPTED or r.memory_done:return
	if Time.get_ticks_msec()<retry_at:return
	retry_at=Time.get_ticks_msec()+1000
	var person:=Npc.get_(life.player.life,r.npc)
	if person.is_empty():return
	var who:=Npc.player_id(life.player.life)
	var d:=int(r.result_at/1440)
	Npc.Book.interaction(person,who,d,L.event(r),L.detail(r),r.id,r.id)
	var actual:Dictionary=Npc.Book.impression(person,who).outcomes.get(r.id,{})
	if actual.get("event","")==L.event(r) and actual.get("detail","")==L.detail(r) and actual.get("day",-1)==d:r.memory_done=true
func _sync_clock()->void:
	if not life.active():return
	var r:=current()
	if r.is_empty():return
	if L.expire(life.s,now()):
		life.hud.say("与"+r.name+"的实训手册约定已过期。仍可补交、道歉；过期结果不会重复结算。",6)
	_sync_memory()
func _refresh_view()->void:
	var r:=current()
	# 只收起本任务自己留下的导航；不能擦掉玩家随后自己设的目的地。
	if (r.is_empty() or r.get("item","")=="已归还") and life.hud.atlas.destination in ["高中教室 · 归还手册","南教学楼106 · 实训手册"]:
		life.hud.atlas.clear()
	if not is_instance_valid(handbook):return
	var show_:bool=_high() and not r.is_empty() and r.item!="已归还"
	if carry.thing!=handbook:handbook.position=SHELF;handbook.rotation=Vector3.ZERO
	handbook.visible=show_
	sign.visible=show_ and r.get("item","")=="登记处"
	pickup_point.collision_layer=2 if sign.visible else 0
	if carry.thing==handbook:sign.hide();pickup_point.collision_layer=0
func restore()->void:
	if is_instance_valid(carry.thing):carry.free_hands()
	_bind_lab()
	identity=Npc.player_id(life.player.life)
	retry_at=0
	_sync_clock()
	var r:=current()
	if is_instance_valid(handbook) and not r.is_empty() and r.item=="手中":
		if _high() and _player_free() and not is_instance_valid(life.player.spare):
			carry.take(handbook,func():return "将实训手册放回南楼106登记处",_put_back,_lost,.91)
		else:L.put_back(life.s)
	_refresh_view()
func tick()->void:
	if Npc.player_id(life.player.life)!=identity:restore()
	if _high() and life.world.in_city and not is_instance_valid(handbook):
		_bind_lab()
		if is_instance_valid(handbook) and current().get("item","")=="手中" and _player_free() and not is_instance_valid(life.player.spare):
			carry.take(handbook,func():return "将实训手册放回南楼106登记处",_put_back,_lost,.91)
	_sync_clock()
	if carry.thing and (not _high() or not life.world.in_city):_lost()
	var r:=current()
	var key:="%s:%s:%s"%[r.get("state",""),r.get("item",""),_high()]
	if key!=old_state:old_state=key;_refresh_view()
func upcoming()->int:
	var r:=current()
	return int(r.due/1440) if not r.is_empty() and r.state==L.ACCEPTED else -1
func waiting_today()->bool:return upcoming()==life.day.date and now()<=current().due
func result_for(person:Dictionary)->Dictionary:
	var r:=current()
	if r.is_empty() or r.npc!=person.id or r.state==L.ACCEPTED or not r.memory_done:return {}
	var archived:Dictionary=Npc.Book.impression(person,Npc.player_id(life.player.life)).outcomes.get(r.id,{})
	return r if archived.get("event","")==L.event(r) else {}
## 只介绍同一广场附近的实际公开招工牌；不录用，不发薪，不改变公共求职通道。
func nearby_vacancy(visitor:Node3D,person:Dictionary)->Node3D:
	var r:=result_for(person)
	if r.is_empty() or r.state!=L.HONORED or life.years()<18:return null
	var chosen:Node3D
	var best:=250.0
	for u in life.world.city.units:
		var post=u.get_node_or_null("岗位")
		if post==null or not post.has_method("hiring") or not post.hiring():continue
		if Career.qualification(life.s,post.job)!="" or life.years()<post.info().age:continue
		var d:float=visitor.global_position.distance_to(u.global_position)
		if d<best:best=d;chosen=u
	return chosen
