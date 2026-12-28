extends Node3D
## 花园静思：同一已确认离世的亲人仅一次个人追忆，没人被召回、没有收益。
const Book:=preload("res://脚本/亲人纪念账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const Handles:=preload("res://脚本/搬货.gd")
const GARDEN:=Vector3(79,.16,89)
var family:Node3D
var life
var nook:Node3D
var carry:=Carry.new()
var places:Array[Dictionary]=[]
var people:Array[Dictionary]=[]
var held:=-1
var poll:=0.0
func setup(owner:Node3D)->void:
	family=owner
	life=owner.life
	name="亲人纪念"
	add_child(carry)
	carry.player=life.player
	carry.build()
func site()->Transform3D:
	var mark:Node3D=life.world.city.get_node("地标/星华广场")
	return mark.global_transform.translated_local(GARDEN)
func here()->bool:
	return life and life.active() and life.s.alive and life.world.in_city
func near(at:Vector3,r:=2.5)->bool:
	var p:Player=life.player
	return here() and not p.locked and not p.flying and not p.riding and not p.baby and p.global_position.distance_to(at)<r
func known()->Array[Dictionary]:
	return Book.confirmed(life.player.life,life.s)
func label(parent:Node3D,words:String,at:Vector3,sz:=.067)->Label3D:
	var q:=Handles.text(parent,words,at,sz,Color("f1ede0"))
	q.outline_size=5
	q.shaded=false
	q.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	return q
func bouquet()->Node3D:
	var n:=Node3D.new()
	var s:=Shaper.quick()
	for i in 5:
		var a:float=i*TAU/5
		var top:=Vector3(cos(a)*.058,.21+sin(i*2.0)*.022,sin(a)*.058)
		s.tube(Vector3.ZERO,top,.005,.003,7,Shaper.PLAIN,Color("678064"),true)
		for j in 6:
			var ray:=j*TAU/6
			s.ell(top+Vector3(cos(ray)*.025,.004,sin(ray)*.025),Vector3(.024,.014,.023),9,5,Shaper.PLAIN,Color("f1ecdf"))
		s.ell(top+Vector3.UP*.014,Vector3(.012,.009,.012),8,5,Shaper.PLAIN,Color("c4b67f"))
		s.ell(top*.5+Vector3(.025,0,.025),Vector3(.028,.010,.016),8,5,Shaper.PLAIN,Color("748d70"))
	s.tube(Vector3.ZERO,Vector3(0,.098,0),.045,.031,12,Shaper.CLOTH,Color("d8d4be"),true)
	s.tube(Vector3(0,.057,0),Vector3(0,.070,0),.047,.047,12,Shaper.CLOTH,Color("b9b49c"),true)
	n.add_child(s.build("安静白花"))
	return n
func build(confirmed:Array[Dictionary])->void:
	reset()
	people=confirmed.duplicate(true)
	if people.is_empty():return
	nook=Node3D.new()
	nook.name="花园静思台"
	add_child(nook)
	nook.global_transform=site()
	var count:=people.size()
	var width:=maxf(1.3,count*.55+.20)
	var s:=Shaper.quick()
	# 低矮石木台，位于既有格架花园两排柱子之间，不占任何墓位或职业花架。
	for x in [-width*.5+.12,width*.5-.12]:
		s.box(x-.075,0,-.28,x+.075,.64,.28,Shaper.CONCRETE,Color("ada797"))
	s.box(-width*.5,.64,-.34,width*.5,.72,.34,Shaper.SLAB,Color("918b79"))
	s.box(-width*.5+.04,.72,-.29,width*.5-.04,.736,.29,Shaper.WOOD,Color("797765"))
	for i in count:
		var x:float=(i-(count-1)*.5)*.55
		s.box(x-.19,.74,-.28,x+.19,.78,-.02,Shaper.QUARTZ,Color("bbb6a5"))
		# 小石牌非墓碑：只是私人追忆的一束花位置。
		s.box(x-.18,.74,-.29,x+.18,.98,-.24,Shaper.SLAB,Color("a8a598"))
		s.lathe(Vector3(x,.74,.20),[[.12,0],[.12,.018],[.14,.05],[.12,.07],[.09,.05]],18,Shaper.GLOSS,Color("e1ddd1"))
		s.box(x-.16,.74,-.20,x+.16,.75,-.07,Shaper.WOOD,Color("cabfa6"))
	nook.add_child(s.build("静思台、石牌和白花小碟"))
	var solid:=StaticBody3D.new()
	nook.add_child(solid)
	var c:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(width,.72,.68)
	c.shape=box
	c.position=Vector3(0,.36,0)
	solid.add_child(c)
	label(nook,"花园静思 · 不必说话",Vector3(0,1.22,-.18),.09)
	for i in count:
		var r:Dictionary=people[i]
		var x:float=(i-(count-1)*.5)*.55
		var at:=Vector3(x,.81,.20)
		var to:=Vector3(x,.79,-.18)
		var flower:=bouquet()
		nook.add_child(flower)
		flower.position=at
		var source:=Spot.make(nook,at,Vector3(.27,.24,.22),"",pickup.bind(i))
		source.words=func():return "取一束白花 · "+r.role+r.name if not saved(i) and held<0 else ""
		var target:=Spot.make(nook,to,Vector3(.32,.35,.19),"",lay.bind(i))
		target.words=func():return ("已记下对"+r.name+"的追忆") if saved(i) else ("轻轻放下白花，纪念"+r.role+r.name if held==i else "静思 · "+r.role+r.name)
		var title:=label(nook,r.role+"\n"+r.name,Vector3(x,1.03,-.26),.051)
		places.append({"flower":flower,"source":source,"target":target,"at":at,"to":to,"label":title})
	refresh()
func saved(i:int)->bool:return Book.rows(life.s).has(people[i].id)
func refresh()->void:
	for i in places.size():
		var q:Dictionary=places[i]
		if i!=held:
			q.flower.position=q.to if saved(i) else q.at
			q.flower.rotation=Vector3.ZERO
		q.source.collision_layer=2 if held<0 and not saved(i) else 0
		q.target.collision_layer=2
		q.label.text=people[i].role+"\n"+people[i].name+("\n已追忆" if saved(i) else "")
func pickup(i:int)->void:
	if i>=places.size() or held>=0 or saved(i):return
	var q:Dictionary=places[i]
	var p:Player=life.player
	if not near(q.source.global_position) or p.spare!=null or p.held:return
	if not known().any(func(r):return r.id==people[i].id):return
	held=i
	carry.take(q.flower,func():return "放回白花",drop,drop,.92)
	refresh()
func drop()->void:
	if held<0:return
	carry.free_hands()
	held=-1
	refresh()
func lay(i:int)->void:
	if i>=places.size() or held!=i or saved(i) or not near(places[i].target.global_position):return
	if not Book.record(life.player.life,life.s,life.day.date,people[i].id):
		drop()
		return
	carry.free_hands()
	held=-1
	refresh()
	life.hud.say("白花已经放好。这是你自己的追忆。",5)
func reset()->void:
	if held>=0:drop()
	if is_instance_valid(nook):
		nook.hide()
		nook.queue_free()
	nook=null
	places.clear()
	people.clear()
func tick(dt:float)->void:
	if not here():
		if is_instance_valid(nook):reset()
		return
	var distance:float=life.player.global_position.distance_to(site().origin)
	if held>=0 and (distance>5.5 or life.player.riding or life.player.flying):drop()
	if distance>32:
		if is_instance_valid(nook):reset()
		return
	poll-=dt
	if poll>0:return
	poll=.75
	var current:=known()
	if current!=people:
		build(current)
