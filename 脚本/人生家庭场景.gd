extends Node3D
## 家庭成员实际出现在广场与住宅，人在场时按可行走路线活动；玩家可以交谈、作决定、陪伴孩子或离开。
const Book:=preload("res://脚本/人生家庭账.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const NpcBook:=preload("res://脚本/NPC人生账.gd")
const Adult:=preload("res://脚本/人生成年家庭活动.gd")
var life
var members:Dictionary={}
var poll:=0.0
var walked:=0.0
var walk_last:=Vector3.INF
var walk_date:=-1
var identity:=-1
var adult_play:Node3D
var ceremony:Node3D
var memorial:Node3D
func setup(owner_life)->void:
	life=owner_life
	name="真实成年家庭"
	life.world.city.add_child(self)
	adult_play=Adult.new();add_child(adult_play);adult_play.setup(self)
	ceremony=preload("res://脚本/人生家庭庆祝.gd").new();add_child(ceremony);ceremony.setup(self)
	memorial=preload("res://脚本/人生亲人纪念.gd").new();add_child(memorial);memorial.setup(self)
func reset()->void:
	if is_instance_valid(ceremony):ceremony.reset()
	if is_instance_valid(memorial):memorial.reset()
	if is_instance_valid(adult_play):adult_play.reset()
	for row in members.values():
		if is_instance_valid(row.actor):row.actor.queue_free()
	members.clear();identity=-1
	walked=0;walk_last=Vector3.INF;walk_date=-1
func plaza()->Vector3:
	var mark:Node3D=life.world.city.get_node("地标/星华广场")
	return to_local(mark.global_position)
func guide()->void:
	var map=life.hud.atlas
	map.navigate(map._city+map.flat(plaza()),"星华广场 · 家庭见面")
	if life.years()>=60:life.hud.say("上午到星华广场看家人同行牌；周末孙辈可能来访，客厅照料台可以拿绘本和管理养老备用金。",6)
	elif life.years()>=35:life.hud.say("回住宅客厅边几照料父母、陪孩子读绘本、存取家庭备用金；下午广场也可同行。",6)
	else:life.hud.say("朋友有独立作息。下午到星华广场见面、一起步行；家中可实际存取家庭备用金。",6)
func near(key:String)->bool:
	if not members.has(key) or not life.world.in_city:return false
	var a:Node3D=members[key].actor
	return a.visible and not life.player.locked and a.global_position.distance_to(life.player.global_position)<3.1
func _person(key:String,words:String,sex:String,seed:int,age:float)->Dictionary:
	var band:=0 if age<3 else 1 if age<6 else 2 if age<12 else 3 if age<15 else 4 if age<18 else 5 if age<30 else 6 if age<45 else 7 if age<60 else 8 if age<75 else 9
	if members.has(key) and members[key].tag==words and members[key].get("age_band",-1)==band:
		var existing:Dictionary=members[key]
		existing.actor.scale=Vector3.ONE*_height(age,sex)
		return existing
	if members.has(key):members[key].actor.queue_free()
	var a:=Actor.new()
	if age>=18:a.grown("退休居民" if age>=60 else "家人",sex=="女",seed,int(age),false)
	else:a.classmate({"n":words,"s":sex,"k":seed},"初中" if age>=12 and age<15 else ("高中" if age>=15 and age<18 else ""))
	a.gear=false
	add_child(a)
	a.name="家庭成员_"+key
	a.scale=Vector3.ONE*_height(age,sex)
	var spot:=Spot.make(a,Vector3.ZERO,Vector3(.62,1.65,.62),"和"+words+"说话",_talk.bind(key))
	spot.collision_layer=0;a.hide()
	var row:Dictionary={"actor":a,"spot":spot,"tag":words,"zone":"","goal":Vector3.INF,"route":PackedVector3Array(),"exiting":false,"walk":0.0,"age_band":band}
	members[key]=row
	return row
func _height(age:float,sex:String)->float:
	var a:=clampf(age,0,100)
	var h:float=lerpf(.58,1.48,a/12.0) if a<12 else lerpf(1.48,1.72 if sex=="男" else 1.62,clampf((a-12)/6.0,0,1))
	if a>65:h-=minf(.06,(a-65)*.004)
	return h/1.7
func _home_point(key:String,hour:float,entry:=false)->Vector3:
	var home:Node3D=life.world.birth_home
	if entry:return to_local(home.to_global(home.floor_near(home.entry.position)))
	var i:=0 if key=="partner" else int(key.substr(1))+1
	if key.begins_with("v"):i+=3
	if key.begins_with("g"):i+=6
	var dx:float=[-.90,.85,-.90,.85,-1.45,1.45,-1.2,.1,1.2,.6][clampi(i,0,9)]
	var z:float=.65 if i<2 else (-.75 if i<6 else .30+float(i%2)*.45)
	var q:Vector3=home.rug.position+Vector3(dx,0,z)
	# 房内地毯与桌边真实可通行格，避免家人站在家具里面。
	if key=="partner" and hour>=19.0 and hour<20.0:q=home.spots.get("饭桌0",{"at":q}).at
	return to_local(home.to_global(home.floor_near(q)))
func _point(zone:String,key:String,hour:float,entry:=false)->Vector3:
	if zone=="home":return _home_point(key,hour,entry)
	var offset:=0.0 if key=="partner" else 1.5+float(int(key.substr(1)))*1.2+(1.0 if key.begins_with("v") else 2.5 if key.begins_with("g") else 0.0)
	return plaza()+Vector3((8.0 if entry else 4.0+sin(hour*1.5)*2.0)+offset,.10,-8.0 if entry else -4.7)
func _path(zone:String,a:Vector3,b:Vector3)->PackedVector3Array:
	var q:=PackedVector3Array()
	if zone=="home" and life.world.birth_home:
		var home:Node3D=life.world.birth_home
		for point in home.route(home.to_local(to_global(a)),home.to_local(to_global(b))):
			q.append(to_local(home.to_global(point)))
		if q.is_empty() and a.distance_to(b)<1.0:q.append(b)
	else:q.append(b)
	return q
func _hide(row:Dictionary)->void:
	row.actor.hide();row.spot.collision_layer=0;row.zone="";row.route=PackedVector3Array();row.exiting=false;row.goal=Vector3.INF
func _update_member(key:String,row:Dictionary,zone:String,hour:float)->void:
	var a:Node3D=row.actor
	if key=="partner" and zone=="plaza" and a.visible and is_instance_valid(ceremony) and ceremony.owns_partner():return
	if is_instance_valid(adult_play) and adult_play.walk_key==key and zone=="plaza" and a.visible:return
	if zone=="home" and not life.world.birth_home:zone=""
	if zone=="" or not life.world.in_city:
		if a.visible and not row.exiting and life.world.in_city and a.global_position.distance_to(life.player.global_position)<30 and row.zone!="":
			row.exiting=true;row.goal=_point(row.zone,key,hour,true);row.route=_path(row.zone,a.position,row.goal)
		elif not row.exiting or not life.world.in_city:_hide(row)
		return
	var target:=_point(zone,key,hour)
	if to_global(target).distance_to(life.player.global_position)>120:
		_hide(row);return
	if row.zone!=zone and a.visible:
		if not row.exiting:
			row.exiting=true;row.goal=_point(row.zone,key,hour,true);row.route=_path(row.zone,a.position,row.goal)
		return
	if row.exiting:return
	if not a.visible:
		row.zone=zone
		# 玩家见到附近新来的家人时，让其从门口/广场边走来，而不是在眼前跳到目标。
		a.position=_point(zone,key,hour,true) if to_global(target).distance_to(life.player.global_position)<25 else target
		row.goal=target;row.route=_path(zone,a.position,target)
		a.show();row.spot.collision_layer=2
	elif row.goal.distance_to(target)>.65:
		row.goal=target;row.route=_path(zone,a.position,target)
func _move(row:Dictionary,dt:float)->void:
	var a:Node3D=row.actor
	if not a.visible:return
	var queue:PackedVector3Array=row.route
	if queue.is_empty():
		if row.exiting:_hide(row)
		return
	var target:=queue[0]
	var delta:=target-a.position
	var flat:=Vector2(delta.x,delta.z)
	if flat.length()<.08:
		queue.remove_at(0);row.route=queue;return
	var companion_walk:bool=is_instance_valid(adult_play) and not adult_play.walk_key.is_empty() and members.has(adult_play.walk_key) and members[adult_play.walk_key].actor==a
	var pace:=1.1
	if companion_walk:
		# 同行不是追赶比赛：老人慢一些，家人会在前方等候。
		if a.global_position.distance_to(life.player.global_position)>6.5:return
		pace=minf(pace,maxf(.38,life.player.walk_speed*.8))
	var next:=a.position.move_toward(target,dt*pace)
	if to_global(next).distance_to(life.player.global_position)<.63:
		if companion_walk and flat.length()>.12:
			# 广场开阔处主动绕开站在前面的玩家，而不是永远卡在同一条线。
			var player_at:=to_local(life.player.global_position)
			var aside:=Vector3(-flat.y,0,flat.x).normalized()
			var away:=a.position-player_at;away.y=0.0
			if aside.dot(away)<0:aside=-aside
			var detour:=a.position+aside*1.10+away.normalized()*.25
			detour.y=a.position.y
			if to_global(detour).distance_to(life.player.global_position)>.95:
				queue.insert(0,detour);row.route=queue
		return
	a.position=next;row.walk+=dt*6.0
	a.pose(atan2(-delta.x,-delta.z),0,row.walk,false,false,false,false,false,Vector3(0,0,-1))
func _talk(key:String)->void:
	if not near(key) or not life.active() or not life.s.alive:return
	var s:Dictionary=life.s
	var day:int=life.day.date
	if key=="partner" and is_instance_valid(ceremony) and ceremony.talked():return
	if key.begins_with("v") or key.begins_with("g"):
		var idx:=int(key.substr(1))
		var person:=grand_profile(idx,day) if key.begins_with("g") else companion_profile(idx,day)
		if not person.is_empty():Npc.encounter(life.player.life,person,day,"家里" if members[key].zone=="home" else "星华广场","实际见面聊天","祖父母" if key.begins_with("g") else "")
		life.hud.say("%s：%s"%[members[key].tag,"我们一起读绘本吧！去家中照料台拿上一本。" if key.begins_with("g") else "今天来看看你们，孩子也有自己的生活。"],5)
		return
	var pf:=Npc.family_member(life.player.life,s,day,key)
	if not pf.is_empty():Npc.encounter(life.player.life,pf,day,"家里" if members[key].zone=="home" else "星华广场","共同相处","伴侣" if key=="partner" and s.married else "父母" if key!="partner" else "")
	if key=="partner":
		var first:=Book.talk(s,day)
		if first:life.player.life.change(5,5)
		var f:=Book.ensure(s,day)
		if Book.can_marry(s,day):
			life.hud.asks.ask(s.partner,"这段日子一起走了不少路。要不要以后一起生活？",["愿意一起生活","再多相处一些"],func(i:int)->void:
				if i==0 and near(key) and Book.marry(s,day):
					var spouse:=Npc.family_member(life.player.life,s,day,key)
					if not spouse.is_empty():Npc.encounter(life.player.life,spouse,day,"星华广场","共同决定成家","伴侣","合作")
					life.hud.say("你们约定共同生活，以后傍晚可以在家见面。",6),func()->bool:return near(key))
		elif s.married and f.bond>=65 and life.years()<42 and s.kids<3:
			var words:="要不要一起商量迎接一个新家庭成员？" if f.due<0 else "我们已经有了家庭计划，你有什么想法？"
			life.hud.asks.ask(s.partner,words,["继续家庭计划" if f.due>=0 else "想要孩子","暂时不急"],func(i:int)->void:
				if not near(key):return
				if i==0:
					if Book.plan_child(s,day):life.hud.say("家庭计划记下了，约九个月后迎接新成员。",6)
				elif f.due>=0 and Book.cancel_plan(s,day):life.hud.say("先按现在的生活安排过日子。",5),func()->bool:return near(key))
		else:life.hud.say("%s：%s　·　关系 %d"%[s.partner,"今天聊得很开心" if first else "一天已经聊过啦，明天再见",f.bond],5)
	else:
		var index:=int(key.substr(1))
		var f:=Book.ensure(s,day)
		if index>=f.children.size():return
		var child:Dictionary=f.children[index]
		var age:=float(day-child.born)/365.25
		var done:=Book.care_child(s,index,day)
		if done:
			life.player.life.change(5,5)
			life.hud.say("%s：%s　·　亲密度 %d"%[child.name,"抱抱！" if age<3 else ("我们一起玩会儿吧" if age<12 else "今天回家看看你"),child.bond],5)
		else:life.hud.say(child.name+"：今天我们已经一起待了一会儿。",4)
func _retirement_walk(dt:float)->void:
	var s:Dictionary=life.s
	if s.track!="退休" or not life.world.in_city or life.player.locked or life.player.riding or life.player.flying:
		walk_last=Vector3.INF;return
	var date:int=life.day.date
	if date!=walk_date:walk_date=date;walked=0;walk_last=Vector3.INF
	var at:=to_local(life.player.global_position)
	if at.distance_to(plaza())>50:
		walk_last=Vector3.INF;return
	if walk_last.is_finite():
		var dx:=Vector2(at.x-walk_last.x,at.z-walk_last.z).length()
		if dx<maxf(1.2,dt*9.0):walked+=dx
	walk_last=at
	if walked>=90 and Book.walk(s,date):
		life.player.life.change(5,5)
		life.hud.say("在星华广场亲自散步90米，今天的退休锻炼已记下。",5)
func _process(dt:float)->void:
	if not life or not life.active() or not life.s.alive:
		if not members.is_empty() or (is_instance_valid(adult_play) and (is_instance_valid(adult_play.station) or is_instance_valid(adult_play.plaza_node))) or (is_instance_valid(ceremony) and is_instance_valid(ceremony.venue)) or (is_instance_valid(memorial) and is_instance_valid(memorial.nook)):reset()
		return
	if get_tree().paused:return
	var s:Dictionary=life.s
	if identity!=s.seed:
		reset();identity=s.seed
	poll-=dt
	if poll<=0:
		poll=.45
		var age:float=life.years()
		var day:int=life.day.date
		var hour:float=life.day.hour
		var weekend:bool=Time.get_date_dict_from_unix_time(day*86400).weekday in [0,6]
		if age>=22 and age<45 and not s.married and life.world.in_city and to_local(life.player.global_position).distance_to(plaza())<110:
			Book.candidate(s,day)
		var f:=Book.data(s,false)
		var name_:String=s.partner if not s.partner.is_empty() else f.get("candidate","")
		if not name_.is_empty():
			var zone:=""
			if s.married:
				if hour>=18 or hour<8:zone="home"
				elif age>=60 and hour>=9 and hour<11.5:zone="plaza"
				# 成家后也保留周末或下班后散步的自己的时间，不瞬移召来伴侣。
				elif (weekend and hour>=15 and hour<18) or (hour>=17 and hour<18):zone="plaza"
			elif (weekend and hour>=10 and hour<20) or (hour>=16 and hour<20):zone="plaza"
			var partner_profile:=Npc.family_member(life.player.life,s,day,"partner")
			var partner_sex:String=partner_profile.get("sex","未知")
			if partner_sex not in ["男","女"]:partner_sex="女" if s.sex=="男" else "男"
			var partner_seed:int=partner_profile.get("appearance_seed",posmod(int(s.seed)+131211,1000000000))
			var partner_age:float=maxf(18.0,float(day-int(partner_profile.get("born",day-int(maxf(22,age-1.0)*365.25))))/365.25)
			var row:=_person("partner",name_,partner_sex,partner_seed,partner_age)
			# 大学真实同学在校园出场，毕业后沿用同一档案与外貌，不生成广场分身。
			if not s.married and life.stage() in ["大学","大专","研究生"] and f.get("partner_npc_id","")!="" and f.get("partner_npc_id","")==s.get("study_path",{}).get("mate_key",""):zone=""
			if not partner_profile.is_empty() and not partner_profile.alive:zone=""
			_update_member("partner",row,zone,hour)
		if s.kids>0:
			f=Book.ensure(s,day)
			for i in f.children.size():
				var child:Dictionary=f.children[i]
				var years:=maxf(0.0,float(day-child.born)/365.25)
				var visiting:=years<6 or (years<18 and (weekend or hour<8 or hour>=16.5)) or (years>=18 and weekend and hour>=17 and hour<=21)
				var zone:="home" if visiting else ""
				if years>=18 and weekend and hour>=10 and hour<12:zone="plaza"
				var k:="c"+str(i)
				var row:=_person(k,child.name,child.sex,child.seed,years)
				var profile:=Npc.family_member(life.player.life,s,day,k)
				if not profile.is_empty():
					profile=Npc.ensure(life.player.life,profile.id,{"name":child.name,"sex":child.sex,"appearance_seed":child.seed},day)
					if not profile.alive:zone=""
				_update_member(k,row,zone,hour)
				if years>=24:visit_descendant(i,zone,hour,day,profile)
			var a:=Book.adult(s,day)
			for i in a.grandchildren.size():
				var g:Dictionary=a.grandchildren[i]
				var gage:=maxf(0.0,float(day-g.born)/365.25)
				var zone:="home" if weekend and hour>=17 and hour<21 else ("plaza" if weekend and hour>=10 and hour<12 else "")
				if gage<12:
					var parent_key:="c"+str(g.parent)
					if not members.has(parent_key) or not members[parent_key].actor.visible or members[parent_key].zone!=zone:zone=""
				var key:="g"+str(i)
				var row:=_person(key,g.name,g.sex,g.seed,gage)
				var existing:=Npc.get_(life.player.life,Npc.person_id(g.seed,g.born))
				if not existing.is_empty() and not existing.alive:zone=""
				_update_member(key,row,zone,hour)
				if row.actor.visible and row.actor.global_position.distance_to(life.player.global_position)<12:grand_profile(i,day)
	if is_instance_valid(adult_play) and life.years()>=18:adult_play.tick(dt)
	if is_instance_valid(ceremony):ceremony.tick(dt)
	if is_instance_valid(memorial):memorial.tick(dt)
	for row in members.values():_move(row,dt)
	_retirement_walk(dt)


func companion_profile(i:int,day:int)->Dictionary:
	var a:=Book.adult(life.s,day,false)
	var q:Dictionary=a.get("households",{}).get(str(i),{})
	if q.is_empty():return {}
	var id:=Npc.person_id(q.seed,q.born)
	var existing:=Npc.get_(life.player.life,id)
	if not existing.is_empty():return existing
	var key:="v"+str(i)
	if not members.has(key) or not members[key].actor.visible or members[key].actor.global_position.distance_to(life.player.global_position)>12:return {}
	return Npc.ensure(life.player.life,id,{"name":q.name,"sex":q.sex,"born":q.born,"appearance_seed":q.seed,"autonomy":true,"inferred":["born"]},day)
func _other_partner(p:Dictionary,id:String)->bool:
	for k in p.get("links",{}):
		if k!=id and "伴侣" in p.links[k].roles:return true
	for r in p.get("players",{}).values():
		if "伴侣" in r.roles:return true
	return false
func visit_descendant(i:int,zone:String,hour:float,day:int,child:Dictionary)->void:
	var s:Dictionary=life.s
	var a:=Book.adult(s,day,false);var q:Dictionary=a.get("households",{}).get(str(i),{})
	if q.is_empty():
		if zone=="" or not life.world.in_city or not members["c"+str(i)].actor.visible:return
		q=Book.companion(s,i,day)
	if q.is_empty():return
	var key:="v"+str(i)
	var prior:=Npc.get_(life.player.life,Npc.person_id(q.seed,q.born))
	var row:=_person(key,q.name,q.sex,q.seed,maxf(22,float(day-q.born)/365.25))
	if (not prior.is_empty() and not prior.alive) or child.is_empty() or not child.alive:zone=""
	_update_member(key,row,zone,hour)
	var peer:=companion_profile(i,day)
	if peer.is_empty() or child.is_empty() or not peer.alive or not child.alive:return
	var other:Dictionary=members["c"+str(i)]
	if row.actor.visible and other.actor.visible and row.actor.global_position.distance_to(other.actor.global_position)<5 and row.actor.global_position.distance_to(life.player.global_position)<9 and other.actor.global_position.distance_to(life.player.global_position)<9:
		if Book.companion_seen(s,i,day):
			if not child.links.has(peer.id):Npc.link(life.player.life,child.id,peer.id,"朋友",day)
			else:Npc.social(life.player.life,child.id,peer.id,day,true)
	var together:bool=child.links.has(peer.id) and "伴侣" in child.links[peer.id].roles
	if Book.ready_union(s,i,day) and not _other_partner(child,peer.id) and not _other_partner(peer,child.id):
		if together or NpcBook.link(Npc.book(life.player.life),child.id,peer.id,"伴侣",day,"人生模拟"):
			Book.record_union(s,i,q.decision)
			together=true
	if together:Book.grand_arrival(s,i,day,true)

func grand_profile(i:int,day:int)->Dictionary:
	var a:=Book.adult(life.s,day,false)
	if i<0 or i>=a.get("grandchildren",[]).size():return {}
	var g:Dictionary=a.grandchildren[i]
	var id:=Npc.person_id(g.seed,g.born)
	var key:="g"+str(i)
	if not members.has(key) or not members[key].actor.visible:return {}
	var p:=Npc.ensure(life.player.life,id,{"name":g.name,"sex":g.sex,"born":g.born,"appearance_seed":g.seed,"autonomy":true,"inferred":["born"]},day)
	if p.is_empty():return p
	NpcBook.relation_player(p,Npc.player_id(life.player.life),"祖父母",day)
	var child:=Npc.family_member(life.player.life,life.s,day,"c"+str(g.parent))
	var peer:=companion_profile(g.parent,day)
	if not child.is_empty():NpcBook.link(Npc.book(life.player.life),p.id,child.id,"父母",day,"人生模拟")
	if not peer.is_empty():NpcBook.link(Npc.book(life.player.life),p.id,peer.id,"父母",day,"人生模拟")
	return p
