extends Node3D
## 本科、研究生和职业教育共享的可走动学习/实训角：领取实体教材或练习盒，亲自搬到桌边，停留完成才记亲历课。
const Story:=preload("res://脚本/人生档案.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const FONT:=preload("res://资源/字体.tres")
const STAGES:=["大学","研究生","中专","大专"]
const PICK:=Vector3(-2.1,.82,0)
const DESK:=Vector3(2.1,.82,0)
const TIME:=5.0
var life
var senior_hub:Node3D
var degree_hub:Node3D
var carry:=Carry.new()
var specimen:Node3D
var pick_spot:StaticBody3D
var desk_spot:StaticBody3D
var notice:Label3D
var lecturer:Actor
var partner:Actor
var table_bodies:Array[StaticBody3D]=[]
var active:=false
var job:=""
var elapsed:=0.0
var last_day:=-1
var timer:=0.0
static func record(s:Dictionary,day:int,task:String)->bool:
	if task not in ["阅读","实训"]:return false
	var data:Dictionary=s.get_or_add("study_work",{"day":-1,"done":[],"read":0,"practice":0})
	if day<data.day:return false
	if day!=data.day:data.day=day;data.done=[]
	if task in data.done:return false
	data.done.append(task)
	var key:="read" if task=="阅读" else "practice"
	data[key]=mini(1000000,int(data[key])+1)
	s.class_today+=1
	if task=="阅读":
		s.skills["语文"]=minf(100,s.skills["语文"]+.35)
		s.skills["英语"]=minf(100,s.skills["英语"]+.18)
	else:
		s.skills["手艺"]=minf(100,s.skills["手艺"]+.55)
		s.skills["理科"]=minf(100,s.skills["理科"]+.25)
	return true
static func valid(v:Variant)->bool:
	if not v is Dictionary:return false
	if not v.get("day") is int or v.day< -1 or not v.get("done") is Array or v.done.size()>2:return false
	for k in v.done:if k not in ["阅读","实训"] or v.done.count(k)>1:return false
	for k in ["read","practice"]:if not v.get(k) is int or v[k]<0 or v[k]>1000000:return false
	return true
func setup(owner_life)->void:
	life=owner_life
	name="人生大学联合实训角"
	var campus:Node3D=life.world.city.get_node("星河大学南校区")
	var hall:Node3D=campus.get_node("卓越楼内景")
	hall.add_child(self)
	position=Vector3(-7.2,.06,1.8)
	var s:=Shaper.quick()
	for x in [-2.1,2.1]:
		s.box(x-.85,.72,-.6,x+.85,.8,.6,Shaper.WOOD,Color("b59373"))
		for dx in [-.73,.73]:
			for z in [-.48,.48]:s.box(x+dx-.04,0,z-.04,x+dx+.04,.72,z+.04,Shaper.INDUSTRIAL_STEEL,Color("67777b"))
		s.box(x-.9,.80,-.65,x+.9,.84,-.60,Shaper.PAINT,Color("4c788a"))
	add_child(s.build("学习和实训桌"))
	for x in [-2.1,2.1]:
		var b:=StaticBody3D.new();var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(1.7,.8,1.2);col.shape=shape;b.add_child(col);b.position=Vector3(x,.4,0);add_child(b);table_bodies.append(b)
	var roof:=Shaper.quick()
	roof.box(-1.55,1.45,-1.1,1.55,2.12,-1.01,Shaper.PAINT,Color("244450"))
	add_child(roof.build("联合实训牌"))
	notice=Label3D.new();notice.font=FONT;notice.font_size=48;notice.pixel_size=.0042;notice.position=Vector3(0,1.86,-.98);add_child(notice)
	specimen=Node3D.new();add_child(specimen);_make_specimen("阅读")
	lecturer=Actor.new();lecturer.classmate({"n":"韩老师","s":"女","k":554937},"");lecturer.gear=false;add_child(lecturer);lecturer.position=Vector3(-.15,0,-1.0)
	partner=Actor.new();partner.classmate({"n":"苏同学","s":"男","k":33727},"");partner.gear=false;add_child(partner);partner.position=Vector3(.5,0,.9)
	pick_spot=Spot.make(self,PICK-Vector3.UP*.14,Vector3(.60,.35,.65),"领一份实体学习材料",_pick)
	desk_spot=Spot.make(self,DESK-Vector3.UP*.16,Vector3(.6,.38,.65),"把材料放到学习桌",_desk)
	var teacher_spot:=Spot.make(lecturer,Vector3.ZERO,Vector3(.65,1.6,.65),"向老师请教",_teacher)
	teacher_spot.set_meta("study",true)
	add_child(carry);carry.player=life.player;carry.build();carry.hold=Vector3(0,-.65,.70)
	# 独立进阶校园活动，原阅读/实训桌及其记录不变。
	senior_hub=preload("res://脚本/人生升学工坊.gd").new()
	senior_hub.setup(life,true,life.world.city.get_node("星河高级中学"),Vector3(201.3,.07,18.5))
	degree_hub=preload("res://脚本/人生升学工坊.gd").new()
	degree_hub.setup(life,false,hall,Vector3(-11,.06,-3.4))
	refresh()
func guide()->void:
	var map=life.hud.atlas
	map.navigate(map._city+map.flat(life.world.city.to_local(global_position)),"卓越楼 · 学习实训角")
	life.hud.say("去星河大学南校区卓越楼学习实训角。职业教育可练实体项目，大学生可领教材研读；可随时离开；左侧卓越楼内还有专业、证书与生涯台。",6)
func _make_specimen(kind:String)->void:
	for child in specimen.get_children():child.queue_free()
	var s:=Shaper.quick()
	if kind=="阅读":
		for i in 3:
			var y:=i*.065
			s.box(-.20,y,-.14,.20,y+.060,.14,Shaper.PAINT,[Color("405d79"),Color("987451"),Color("40746a")][i])
			s.box(-.18,y+.009,.123,.18,y+.051,.145,Shaper.PLAIN,Color("eee6d9"))
	else:
		s.box(-.22,0,-.17,.22,.12,.17,Shaper.INDUSTRIAL_PAINT,Color("477588"))
		for i in 3:s.box(-.13+i*.10,.12,-.09,-.07+i*.10,.22,.07,Shaper.INDUSTRIAL_STEEL,Color("b5b8b9"))
	specimen.add_child(s.build("实际教材" if kind=="阅读" else "实际练习盒"))
	specimen.position=PICK
func refresh()->void:
	active=life.active() and life.s.alive and life.stage() in STAGES
	if not active:_reset()
	visible=active
	for b in table_bodies:b.collision_layer=3 if active else 0
	for node in [pick_spot,desk_spot,lecturer.get_child(-1)]:
		if is_instance_valid(node) and node is StaticBody3D:node.collision_layer=2 if active else 0
	if active:_label()
	if senior_hub:senior_hub.refresh()
	if degree_hub:degree_hub.refresh()
func _label()->void:
	if not active:return
	var q:Dictionary=life.s.get("study_work",{})
	var done:Array=q.get("done",[]) if q.get("day",-1)==life.day.date else []
	notice.text="校内学习／联合实训\n"+("完成："+ "、".join(done) if not done.is_empty() else "领取教材或练习盒 → 学习桌")
	pick_spot.label="领学习材料（已完成%d/2）"%done.size()
	desk_spot.label="放置材料并学习" if carry.thing else "先从领取桌拿材料"
func _near(node:Node3D,dist:=3.0)->bool:
	return active and life.world.in_city and life.player.global_position.distance_to(node.global_position)<dist and not life.player.locked and not life.player.flying and not life.player.riding
func _teacher()->void:
	if _near(lecturer):life.hud.say("韩老师：先拿教材或练习盒，到右边桌上完成。读书和实训各计一次亲历课程，想走随时走。",6)
func _pick()->void:
	if not _near(pick_spot) or carry.thing or job!="" or life.player.spare:return
	var q:Dictionary=life.s.get("study_work",{})
	var done:Array=q.get("done",[]) if q.get("day",-1)==life.day.date else []
	if done.size()>=2:life.hud.say("今天两项已经亲身完成，明天再来。",4);return
	job="实训" if life.stage() in ["中专","大专"] and "实训" not in done else ("阅读" if "阅读" not in done else "实训")
	_make_specimen(job)
	carry.take(specimen,func():return "E 放回学习材料",_reset,_reset)
	_label()
func _desk()->void:
	if not _near(desk_spot) or carry.thing!=specimen or job=="":return
	carry.free_hands()
	specimen.position=DESK
	elapsed=TIME
	life.hud.say("正在"+job+"，在桌边停留几秒即可完成；离开不会记成学过。",5)
	_label()
func _reset()->void:
	if carry.thing:carry.free_hands()
	if specimen:specimen.position=PICK
	job="";elapsed=0
func _process(dt:float)->void:
	if not life or get_tree().paused:return
	timer-=dt
	if timer<=0:
		timer=.4
		var was:=active
		var now:bool=life.active() and life.s.alive and life.stage() in STAGES
		if was!=now or (now and last_day!=life.day.date):
			_reset();refresh();last_day=life.day.date
	if not active:return
	if carry.thing and (not life.world.in_city or life.player.global_position.distance_to(global_position)>22):_reset();_label()
	if elapsed<=0:return
	if not _near(desk_spot,3.3):
		_reset();_label();return
	elapsed-=dt
	if elapsed<=0:
		if record(life.s,life.day.date,job):
			life.player.life.change(3,-2)
			life.hud.say("亲自完成了"+job+"，今日课时和能力已记录。",5)
		_reset();_label()
