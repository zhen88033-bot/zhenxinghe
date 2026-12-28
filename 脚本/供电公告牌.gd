extends Node3D
## 已签收的民用展示箱，现场更换客户服务公告牌，不操作真实电力设备。
const Supply := preload("res://脚本/供货链账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Spot := preload("res://脚本/人生互动.gd")
const RECEIVING := Vector3(-10.5,.06,-5.5)
const RACK := Vector3(0,0,-.42)
const BOARD := Vector3(-7.5,0,-.42)
const AT_RACK := Vector3(0,0,.83)
const AT_BOARD := Vector3(-7.5,0,.83)
const HOME := Vector3(1.5,0,1.55)
const INK := Color("263b40")
const WHITE := Color("f0f2e8")
const GREEN := Color("348477")
var unit
var carry := Carry.new()
var take_spot: StaticBody3D
var install_spot: StaticBody3D
var shelf: Label3D
var status: Label3D
var damaged: Node3D
var replaced: Node3D
var cartons: Array[MeshInstance3D] = []
var actor: Node3D
var actor_carton: MeshInstance3D
var actor_state := "等待"
var actor_timer := 20.0
var yaw := 0.0
var gait := 0.0
var npc_held := false
var requested := false
var day := -1
var slow := 0.0

func setup(host) -> void:
	unit=host
	name="D3客户公告牌周转点"
	position=RECEIVING
	unit._inner.add_child(self)
	add_child(carry)
	carry.setup(unit.player)
	_build()
	actor=unit._person(false,"电力工",36,6734)
	actor.reparent(self,false)
	actor.position=HOME
	actor_carton=Carry.carton("展示模块",GREEN)
	actor.add_child(actor_carton)
	actor_carton.position=Vector3(0,.94,-.42)
	actor_carton.hide()
	var person:=Spot.make(actor,Vector3.ZERO,Vector3(.58,1.55,.58),"",func(): _say("今天负责客户公告牌；"+actor_state+"。不用接触供电设备。"))
	person.words=func()->String:return "与客户服务员说话 · "+actor_state
	unit.player.life.restored.connect(reset)
	reset()

func _box(s: Shaper,at: Vector3,size: Vector3,c: Color,solid:=false) -> void:
	var lo:=at-size*.5
	var hi:=at+size*.5
	if solid:s.solid_box(lo.x,lo.y,lo.z,hi.x,hi.y,hi.z,Shaper.INDUSTRIAL_PAINT,c)
	else:s.box(lo.x,lo.y,lo.z,hi.x,hi.y,hi.z,Shaper.INDUSTRIAL_PAINT,c)
func _build() -> void:
	var s:=Shaper.quick()
	_box(s,RACK+Vector3(0,.14,0),Vector3(2.0,.20,.72),INK,true)
	_box(s,RACK+Vector3(0,.71,0),Vector3(2.0,.10,.72),Color("96a9a8"),true)
	_box(s,RACK+Vector3(0,1.28,0),Vector3(2.0,.10,.72),Color("96a9a8"),true)
	for x in [-.96,.96]:_box(s,RACK+Vector3(x,.72,-.29),Vector3(.08,1.45,.08),GREEN,true)
	_box(s,RACK+Vector3(0,1.54,-.25),Vector3(2.04,.35,.08),INK)
	_box(s,BOARD+Vector3(0,.08,0),Vector3(2.45,.16,.76),INK,true)
	for x in [-.86,.86]:_box(s,BOARD+Vector3(x,.83,0),Vector3(.10,1.55,.14),GREEN,true)
	_box(s,BOARD+Vector3(0,1.50,0),Vector3(2.44,1.26,.19),INK,true)
	_box(s,BOARD+Vector3(0,2.20,0),Vector3(2.55,.16,.32),GREEN)
	add_child(s.build("民用公告牌和备件柜"))
	unit._word("丁香电子 · 已签收展示模块",RACK+Vector3(0,1.57,-.194),.12,WHITE,0,self)
	shelf=unit._word("",RACK+Vector3(0,.44,.39),.12,INK,0,self)
	unit._word("供电营业所 · 客户服务公告",BOARD+Vector3(0,2.20,.19),.125,WHITE,0,self)
	status=unit._word("",BOARD+Vector3(0,.63,.11),.135,INK,0,self)
	for i in 6:
		var box:=Carry.carton("显示",GREEN)
		add_child(box)
		box.position=RACK+Vector3(-.61+float(i%3)*.61,.25+floorf(i/3.0)*.57,.01)
		cartons.append(box)
	var old:=Shaper.quick()
	_box(old,Vector3(0,0,.12),Vector3(2.19,1.01,.045),Color("4f5755"))
	old.path([Vector3(-.55,.46,.15),Vector3(-.17,.10,.15),Vector3(.23,.23,.15),Vector3(.61,-.44,.15)],.012,4,Shaper.PLAIN,Color("bebc9f"))
	damaged=old.build("磨损旧公告模块")
	damaged.position=BOARD+Vector3(0,1.50,0)
	add_child(damaged)
	unit._word("显示故障 · 待更换",Vector3(0,.03,.167),.16,Color("d6b36d"),0,damaged)
	var good:=Shaper.quick()
	_box(good,Vector3(0,0,.12),Vector3(2.19,1.01,.045),Color("195a68"))
	for x in [-.68,0.0,.68]:_box(good,Vector3(x,-.24,.15),Vector3(.60,.23,.012),Color("90b8a9"))
	replaced=good.build("新民用展示模块")
	replaced.position=BOARD+Vector3(0,1.50,0)
	add_child(replaced)
	unit._word("客户服务公告 · 显示正常",Vector3(0,.28,.164),.13,WHITE,0,replaced)
	unit._word("报障受理　进度查询　预约服务",Vector3(0,.03,.164),.115,WHITE,0,replaced)
	for i in 3:unit._word(["受理","查询","预约"][i],Vector3(-.68+i*.68,-.24,.168),.12,INK,0,replaced)
	take_spot=Spot.make(self,RACK+Vector3(0,.32,.43),Vector3(1.9,1.0,.17),"",take)
	take_spot.words=func()->String:return "领取已签收的展示模块箱" if stock()>0 and not npc_held else "查询备件 / 登记待料"
	install_spot=Spot.make(self,BOARD+Vector3(0,.93,.17),Vector3(2.15,1.14,.12),"",install)
	install_spot.words=func()->String:return "移交展示模块、确认公告牌恢复" if carry.held else "查看客户服务公告牌"

func now() -> int:return unit.world.day_night.date*24+floori(unit.world.day_night.hour)
func event_id() -> String:return "d3:public-display:"+str(day)
func stock() -> int:return Supply.available(unit.player.life,"d3","display")
func done() -> bool:return Supply.was_recorded(unit.player.life,event_id())
func _say(t: String) -> void:unit.hud.say(t,4)
func _free() -> bool:return unit.world.in_city and not unit.player.baby and not unit.player.riding and not unit.player.flying and not unit.player.locked
func reset() -> void:
	if carry.held:carry.clear()
	day=unit.world.day_night.date
	requested=false
	npc_held=false
	actor_state="今日已恢复" if done() else "等待"
	actor_timer=20.0
	if is_instance_valid(actor):
		actor.position=HOME
		actor_carton.hide()
	_refresh()
func _refresh() -> void:
	var have:=stock()
	var held:=int(not carry.held.is_empty() or npc_held)
	for i in cartons.size():cartons[i].visible=i<maxi(0,have-held)
	shelf.text="已签收 %d 箱 · 现场可领 %d"%[have,maxi(0,have-held)]
	var ready:=done()
	damaged.visible=not ready
	replaced.visible=ready
	status.text="今日已验收" if ready else ("更换中" if held else ("待料预约" if requested or have==0 else "有现货 · 等待更换"))

func take() -> void:
	if done():_say("今天公告牌已经验收，无需重复更换。");return
	if carry.held:_say("已领一箱，去左侧公告牌或放下归还。");return
	if not _free():return
	if npc_held or actor_state in ["去领箱","搬运","验收"]:_say("服务员正在办理，等候即可。");return
	if stock()==0:
		requested=true
		_say("仓库未签收成品，已登记待料。")
		_refresh()
		return
	var why:=carry.take({"title":"已签收民用展示模块箱","tag":"展示模块","tint":GREEN,"down_words":"放回备件，取消更换","down":cancel})
	if why!="":_say(why);return
	_say("请步行到左侧客户公告牌，移交后验收。")
	_refresh()

func cancel() -> void:
	if carry.held:carry.clear()
	actor_timer=12.0
	_refresh()
func _consume() -> bool:
	if done() or stock()<1:return false
	return Supply.consume(unit.player.life,"d3","display",1,event_id(),now())
func install() -> void:
	if not carry.held:
		_say("公告牌显示正常。" if done() else "公告牌待更换；先去备件柜领取已签收成品。")
		return
	if not _free():return
	if not _consume():
		cancel()
		_say("今日已验收或库存不足，未重复扣除。")
		return
	carry.clear()
	requested=false
	actor_state="今日已恢复"
	_say("客户公告牌已恢复显示，实际消耗一箱成品。")
	_refresh()

func _move(at:Vector3,dt:float) -> bool:
	var delta:=at-actor.position
	if delta.length()<.06:
		actor.position=at
		actor.pose(yaw,0,gait,false,false,npc_held,false,false)
		return true
	var player_at:=to_local(unit.player.global_position)
	var next:=actor.position.move_toward(at,dt*1.32)
	var blocked:=absf(player_at.y-next.y)<1.5 and Vector2(player_at.x-next.x,player_at.z-next.z).length()<.65 and (player_at-actor.position).dot(delta)>0
	if not blocked:
		actor.position=next
		yaw=lerp_angle(yaw,atan2(-delta.x,-delta.z),1-exp(-dt*9))
		gait+=dt*7.5
	actor.pose(yaw,0,gait,false,false,npc_held,false,false,Vector3.ZERO if blocked else Vector3(0,0,-1.32))
	if npc_held:
		actor.reach(0,Vector3(-.21,1.02,-.40))
		actor.reach(1,Vector3(.21,1.02,-.40))
	return false

func _npc(dt:float) -> void:
	match actor_state:
		"等待","待料":
			if done():actor_state="今日已恢复";return
			if carry.held:return
			if stock()==0:actor_state="待料";requested=true;actor_timer=10.0;return
			actor_timer-=dt
			if actor_timer<=0:actor_state="去领箱"
		"去领箱":
			if _move(AT_RACK,dt):
				if stock()<1 or carry.held:actor_state="返回";return
				npc_held=true
				actor_carton.show()
				actor_state="搬运"
				_refresh()
		"搬运":
			if _move(AT_BOARD,dt):actor_state="验收";actor_timer=1.6
		"验收":
			actor.pose(0,0,gait,false,false,true,false,false)
			actor.reach(0,Vector3(-.21,1.10,-.44))
			actor.reach(1,Vector3(.21,1.10,-.44))
			actor_timer-=dt
			if actor_timer<=0:
				if _consume():requested=false
				npc_held=false
				actor_carton.hide()
				actor_state="返回"
				_refresh()
		"返回":
			if _move(HOME,dt):
				actor_state="今日已恢复" if done() else "等待"
				actor_timer=10.0
		"今日已恢复":
			if actor.position.distance_to(HOME)>.06:_move(HOME,dt)

func _physics_process(dt:float) -> void:
	if not is_instance_valid(unit) or not unit.world:return
	if day!=unit.world.day_night.date:reset()
	var distance:=global_position.distance_to(unit.player.global_position)
	if carry.held and (not _free() or distance>45):cancel()
	var near: bool=unit.world.in_city and distance<65 and unit.world.day_night.hour>=7 and unit.world.day_night.hour<21
	actor.visible=near
	if near:_npc(dt)
	slow-=dt
	if distance<80 and slow<=0:
		slow=.3
		_refresh()
