extends Node3D
## 星华广场小型家庭庆祝。使用家庭场景中唯一的伴侣实体，实际拿放鲜花、本人见面。
const Book:=preload("res://脚本/家庭庆祝账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const Handles:=preload("res://脚本/搬货.gd")
const NAME:="家庭庆祝"
var family:Node3D
var life
var venue:Node3D
var board:Label3D
var board_spot:StaticBody3D
var cancel_spot:StaticBody3D
var flowers:Array[Node3D]=[]
var sources:Array[StaticBody3D]=[]
var stands:Array[StaticBody3D]=[]
var source_at:Array[Vector3]=[]
var stand_at:Array[Vector3]=[]
var prepared:Array[bool]=[false,false]
var carry:=Carry.new()
var held:=-1
var stage:=0 # 0闲置、1邀约、2摆花、3就绪、4已完成
var day:=-1
var invite_hour:=0.0
var who:=""
var goal:=Vector3.ZERO
var clock:=0.0
var lights:Array[OmniLight3D]=[]
var linger:=0.0

func setup(owner:Node3D)->void:
	family=owner
	life=owner.life
	add_child(carry)
	carry.player=life.player
	carry.build()

func current()->Dictionary:
	if not life or not life.active():return {}
	var id:=Npc.partner_id(life.s)
	return Npc.get_(life.player.life,id)

func daily()->bool:
	return life and life.active() and life.s.alive and life.s.married and life.world.in_city

func eligible()->bool:
	return daily() and Book.ready(life.s,life.day.date,current(),Npc.partner_id(life.s))

func near(at:Vector3,r:=2.7)->bool:
	var p:Player=life.player
	return daily() and not p.locked and not p.riding and not p.flying and not p.baby and p.global_position.distance_to(at)<r

func text(parent:Node3D,words:String,at:Vector3,scale:=.085)->Label3D:
	var q:=Handles.text(parent,words,at,scale,Color("f6e6cd"))
	q.outline_size=5
	q.shaded=false
	q.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	return q

func solid(at:Vector3,size:Vector3)->void:
	var body:=StaticBody3D.new()
	venue.add_child(body)
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	c.shape=shape
	body.add_child(c)
	c.position=at

func build()->void:
	if is_instance_valid(venue):return
	venue=Node3D.new()
	venue.name="星华广场家庭庆祝小庭"
	add_child(venue)
	# 退休同行线路在 z=-9~-15。本处位于另一侧小型铺装、保留中间通道。
	venue.position=family.plaza()+Vector3(12,.16,-3.0)
	var s:=Shaper.quick()
	# 不做整片封闭台面，浅色木桌靠左，一条红色布巾。中间保持两米以上通道。
	s.box(-2.16,0,-.60,-1.98,.68,-.44,Shaper.WOOD,Color("8a553c"))
	s.box(-1.44,0,-.60,-1.26,.68,-.44,Shaper.WOOD,Color("8a553c"))
	s.box(-2.16,0,.24,-1.98,.68,.40,Shaper.WOOD,Color("8a553c"))
	s.box(-1.44,0,.24,-1.26,.68,.40,Shaper.WOOD,Color("8a553c"))
	s.box(-2.22,.68,-.65,-1.19,.76,.46,Shaper.WOOD,Color("936c4d"))
	s.box(-2.25,.755,-.47,-1.16,.77,.24,Shaper.CLOTH,Color("b55e59"))
	for x in [-1.35,1.35]:
		s.box(x-.26,0,-1.37,x+.26,.06,-.85,Shaper.WOOD,Color("765448"))
		s.box(x-.065,.06,-1.17,x+.065,.83,-1.05,Shaper.WOOD,Color("9c7055"))
		s.box(x-.24,.82,-1.34,x+.24,.89,-.87,Shaper.WOOD,Color("c7aa80"))
		s.lathe(Vector3(x,.90,-1.10),[[.10,0],[.11,.04],[.14,.24],[.10,.28],[.075,.26]],16,Shaper.GLOSS,Color("e9d6b5"))
		# 一对小木花框，轻巧临时陈设，非职业花架。
		for side in [-1,1]:
			s.tube(Vector3(x+side*.22,.88,-1.27),Vector3(x+side*.22,1.88,-1.27),.022,.022,8,Shaper.WOOD,Color("9c7055"),true)
		s.tube(Vector3(x-.24,1.88,-1.27),Vector3(x+.24,1.88,-1.27),.024,.024,8,Shaper.WOOD,Color("9c7055"),true)
		for j in 5:
			var q:float=x-.20+j*.10
			s.ell(Vector3(q,1.87+sin(j*2)*.04,-1.23),Vector3(.068,.035,.04),9,6,Shaper.CLOTH,Color("d6b992"))
	# 邀约牌靠左外侧，告知而非菜单。
	s.box(-2.33,0,.87,-1.94,.055,1.18,Shaper.WOOD,Color("785444"))
	s.box(-2.17,.055,.99,-2.10,.92,1.06,Shaper.WOOD,Color("ad8368"))
	s.box(-2.45,.61,.97,-1.81,1.15,1.03,Shaper.WOOD,Color("a35a50"))
	venue.add_child(s.build("木桌、花框与邀约牌"))
	solid(Vector3(-1.71,.38,-.10),Vector3(1.03,.76,1.11))
	for x in [-1.35,1.35]:solid(Vector3(x,.44,-1.10),Vector3(.44,.88,.44))
	board=text(venue,"家庭小庆祝",Vector3(-2.13,1.27,1.0),.09)
	board_spot=Spot.make(venue,Vector3(-2.13,.58,1.0),Vector3(.72,.62,.15),"",begin)
	board_spot.words=prompt
	cancel_spot=Spot.make(venue,Vector3(-1.72,.73,-.05),Vector3(.17,.13,.17),"",cancel)
	cancel_spot.words=func()->String:return "收起筹备（不记庆祝）" if stage in [1,2,3] else ""
	var box:=Shaper.quick()
	box.box(-.08,0,-.08,.08,.05,.08,Shaper.WOOD,Color("c49768"))
	box.box(-.055,.05,-.055,.055,.06,.055,Shaper.PAINT,Color("dbe0cb"))
	venue.add_child(box.build("收起筹备木牌"))
	venue.get_child(venue.get_child_count()-1).position=Vector3(-1.72,.77,-.05)
	source_at=[Vector3(-1.99,.79,-.33),Vector3(-1.39,.79,-.33)]
	stand_at=[Vector3(-1.35,1.09,-1.10),Vector3(1.35,1.09,-1.10)]
	for i in 2:
		var flower:=bouquet(i)
		venue.add_child(flower)
		flowers.append(flower)
		var pick:=Spot.make(venue,source_at[i],Vector3(.28,.33,.28),"",pickup.bind(i))
		pick.words=func():return "拿起%s花束"%["左侧","右侧"][i] if stage==2 and not prepared[i] and held<0 else ""
		sources.append(pick)
		var place:=Spot.make(venue,stand_at[i]-Vector3.UP*.12,Vector3(.45,.48,.45),"",place_flower.bind(i))
		place.words=func():return "把第%d束花放入花盆"%(i+1) if stage==2 and not prepared[i] else ""
		stands.append(place)
		text(venue,["左花盆","右花盆"][i],stand_at[i]+Vector3.UP*.60,.07)
		var lantern:=Shaper.quick()
		lantern.ell(Vector3(0,0,0),Vector3(.079,.10,.079),12,8,Shaper.GLOSS,Color("e6bc8b"))
		lantern.tube(Vector3(0,.08,0),Vector3(0,.15,0),.01,.01,7,Shaper.METAL,Color("99774f"))
		var shell:=lantern.build("花框暖灯")
		venue.add_child(shell)
		shell.position=stand_at[i]+Vector3(0,.79,-.20)
		var lamp:=OmniLight3D.new()
		lamp.position=shell.position
		lamp.light_color=Color("ffe1b1")
		lamp.omni_range=1.9
		lamp.light_energy=.6
		venue.add_child(lamp)
		lights.append(lamp)
	goal=family.to_local(venue.to_global(Vector3(.72,0,-1.60)))
	refresh()

func bouquet(i:int)->Node3D:
	var n:=Node3D.new()
	n.name="实际花束"+str(i+1)
	var s:=Shaper.quick()
	var tint:=Color("d47c81") if i==0 else Color("f0d8aa")
	for j in 7:
		var a:=j*TAU/7.0
		var top:=Vector3(cos(a)*.095,.29+sin(j*2)*.035,sin(a)*.095)
		s.tube(Vector3(0,.015,0),top,.006,.004,7,Shaper.PLAIN,Color("4c7747"),true)
		s.ell(top,Vector3(.046,.040,.046),12,7,Shaper.PLAIN,tint)
		for k in 5:
			var ray:=k*TAU/5.0
			s.ell(top+Vector3(cos(ray)*.031,.006,sin(ray)*.031),Vector3(.026,.022,.026),8,5,Shaper.PLAIN,tint.lightened(.14))
		s.ell(top+Vector3.UP*.025,Vector3(.017,.009,.017),9,5,Shaper.PLAIN,Color("c99549"))
		s.ell(top*.55+Vector3(.04,0,.03),Vector3(.046,.012,.022),9,5,Shaper.PLAIN,Color("569359"))
	s.tube(Vector3.ZERO,Vector3(0,.12,0),.06,.041,12,Shaper.CLOTH,Color("cdb69b"),true)
	s.tube(Vector3(0,.075,0),Vector3(0,.094,0),.062,.062,12,Shaper.CLOTH,Color("a95150"),true)
	n.add_child(s.build("鲜花、绿叶与丝带"))
	return n

func prompt()->String:
	if stage==4 or life.s.get("family_play",{}).get("ceremony",{}).get("partner_id","")==Npc.partner_id(life.s):return "已与"+life.s.partner+"共同庆祝"
	if stage==1:return "请亲自找伴侣商量，或收起筹备"
	if stage==2:return "亲手摆花 · %d/2"%prepared.count(true)
	if stage==3:return "两束花已摆好，等伴侣走到花框前，当面说话"
	return "与已有伴侣筹备小庆祝（自愿・免费）" if eligible() else "只供已有且愿意到场的伴侣庆祝"

func begin()->void:
	if stage!=0 or not eligible() or not near(board_spot.global_position):return
	if is_instance_valid(family.adult_play) and not family.adult_play.walk_key.is_empty():return
	# 本人须在附近真实广场活动；没有把人从家中传送来或另造角色。
	if not family.members.has("partner"):return
	var row:Dictionary=family.members.partner
	if row.zone!="plaza" or not row.actor.visible or row.exiting or row.actor.global_position.distance_to(venue.global_position)>25:
		life.hud.say("周末十五到十八点、平日十七点后，或退休者上午到广场，遇到伴侣再一起商量。",5);return
	who=Npc.partner_id(life.s)
	day=life.day.date
	invite_hour=life.day.hour
	stage=1
	life.hud.say("先走到伴侣身边，亲自问问是否愿意庆祝。",5)
	refresh()

func owns_partner()->bool:
	if stage==4:
		return linger>0 and daily() and current().get("alive",false) and who==Npc.partner_id(life.s) and life.day.date==day and near(venue.global_position,5.5)
	return stage in [2,3] and eligible() and who==Npc.partner_id(life.s) and life.day.date==day

func talked()->bool:
	if stage not in [1,2,3] or not family.near("partner"):return false
	if not eligible() or Npc.partner_id(life.s)!=who or life.day.date!=day:
		cancel();return true
	var row:Dictionary=family.members.partner
	if row.zone!="plaza" or row.exiting:return false
	if stage==1:
		if is_instance_valid(family.adult_play) and not family.adult_play.walk_key.is_empty():
			life.hud.say("先结束正在进行的家人同行，再商量庆祝。",4);return true
		# 玩家先提议，本人状态符合既有真实关系与健康心情才同意，走原家庭角色的路线。
		stage=2
		row.goal=goal
		row.route=family._path("plaza",row.actor.position,goal)
		life.hud.say("%s：好啊，我们慢慢布置，你先把两束花摆上，我走过去。"%life.s.partner,6)
		refresh()
		return true
	if stage==2:
		life.hud.say("%s：不着急，一起把花摆好吧。"%life.s.partner,4)
		return true
	if row.actor.position.distance_to(goal)>.55 or not near(venue.global_position,4.0):
		life.hud.say("等伴侣走到花框前，再一起庆祝。",4);return true
	if not Book.record(life.s,day,current(),who,Npc.player_id(life.player.life)):
		life.hud.say("今天的庆祝尚未记下，可以稍后再来。",4);return true
	stage=4
	linger=6.0
	var toward:Vector3=family.to_local(life.player.global_position)-row.actor.position
	row.actor.pose(atan2(-toward.x,-toward.z),0,0,false,false)
	life.hud.say("%s：谢谢你亲手准备的花，我们会记得今天的。"%life.s.partner,6)
	refresh()
	return true

func pickup(i:int)->void:
	var p:Player=life.player
	if stage!=2 or held>=0 or prepared[i] or p.spare!=null or p.held or not near(sources[i].global_position):return
	held=i
	carry.take(flowers[i],func():return "放回第%d束鲜花"%(i+1),drop,drop,.88)
	refresh()

func drop()->void:
	if held<0:return
	var i:=held
	carry.free_hands()
	held=-1
	if is_instance_valid(venue) and is_instance_valid(flowers[i]):
		flowers[i].position=source_at[i]
		flowers[i].rotation=Vector3.ZERO
	refresh()

func place_flower(i:int)->void:
	if stage!=2 or held!=i or prepared[i] or not near(stands[i].global_position):return
	carry.free_hands()
	held=-1
	prepared[i]=true
	flowers[i].position=stand_at[i]
	flowers[i].rotation=Vector3.ZERO
	if prepared.all(func(v):return v):
		stage=3
		life.hud.say("两束鲜花都摆好了，等伴侣走到花框前再当面说话。",5)
	refresh()

func cancel()->void:
	if stage==4:return
	if held>=0:drop()
	stage=0
	who=""
	day=-1
	prepared=[false,false]
	refresh()

func reset()->void:
	if held>=0:drop()
	stage=0
	prepared=[false,false]
	who=""
	day=-1
	if is_instance_valid(venue):venue.queue_free()
	venue=null
	board=null
	board_spot=null
	cancel_spot=null
	flowers.clear()
	lights.clear()
	linger=0.0
	sources.clear()
	stands.clear()

func refresh()->void:
	if not is_instance_valid(venue):return
	board.text=prompt()
	cancel_spot.collision_layer=2 if stage in [1,2,3] else 0
	for i in 2:
		if i!=held:
			flowers[i].position=stand_at[i] if prepared[i] else source_at[i]
		flowers[i].visible=stage in [2,3,4]
		lights[i].visible=prepared[i]
		sources[i].collision_layer=2 if stage==2 and held<0 and not prepared[i] else 0
		stands[i].collision_layer=2 if stage==2 and not prepared[i] else 0

func tick(dt:float)->void:
	if not daily():
		if stage in [1,2,3]:cancel()
		if is_instance_valid(venue):venue.hide();board_spot.collision_layer=0
		return
	var close:=family.to_global(family.plaza()).distance_to(life.player.global_position)<65
	if close and not is_instance_valid(venue):build()
	if not is_instance_valid(venue):return
	if stage in [1,2,3]:
		var p:Player=life.player
		var row:Dictionary=family.members.get("partner",{})
		if not eligible() or life.day.date!=day or life.day.hour-invite_hour>1.5 or p.global_position.distance_to(venue.global_position)>35 or row.is_empty() or not row.actor.visible or row.exiting:
			cancel()
		elif stage in [2,3] and not row.route.is_empty() and row.goal.distance_to(goal)>.1:
			row.goal=goal
			row.route=family._path("plaza",row.actor.position,goal)
	if stage==4:linger=maxf(0.0,linger-dt)
	if stage==4 and not close:
		# 完成后撤去临时物件；完成记录在原家庭账中保留。
		reset()
		return
	venue.visible=close
	board_spot.collision_layer=2 if close else 0
	clock+=dt
	if clock>.4:
		clock=0
		refresh()
