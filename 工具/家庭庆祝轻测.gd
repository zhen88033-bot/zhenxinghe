extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const Fam:=preload("res://脚本/人生家庭账.gd")
const Ceremony:=preload("res://脚本/家庭庆祝账.gd")
const N:=preload("res://脚本/NPC人生接入.gd")
const NB:=preload("res://脚本/NPC人生账.gd")
const Family:=preload("res://脚本/人生家庭场景.gd")
const Party:=preload("res://脚本/人生家庭庆祝.gd")
class Hud extends RefCounted:
	func say(_s:String,_t:float=4.0)->void:pass
class Life extends RefCounted:
	var s:Dictionary
	var day:Dictionary
	var world:Dictionary
	var player:Player
	var hud:=Hud.new()
	func active()->bool:return true
	func years()->float:return float(day.date-s.born)/365.25
var checks:=0
var fails:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	checks+=1
	print(("通过 " if ok else "失败 ")+title)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func face(p:Player,target:StaticBody3D,at:Vector3)->void:
	p.global_position=at
	p.velocity=Vector3.ZERO
	await frames(3)
	var center:Vector3=target.global_position+(target.get_child(0) as CollisionShape3D).position
	var aim:Vector3=(center-p.eye()).normalized()
	p.look_to(atan2(-aim.x,-aim.z),asin(aim.y))
	await frames(3)
	p._find_target()
func run()->void:
	var host:=Node3D.new()
	root.add_child(host)
	var city:=Node3D.new()
	host.add_child(city)
	var mark:=Node3D.new()
	mark.name="地标"
	city.add_child(mark)
	var plaza:=Node3D.new()
	plaza.name="星华广场"
	mark.add_child(plaza)
	var real:=Node3D.new()
	if "广场实景" in OS.get_cmdline_user_args():
		real=preload("res://脚本/新华广场.gd").new()
		real.rotation.y=.36
		city.add_child(real)
		real.build()
	else:real.free()
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	host.add_child(p)
	p.set_physics_process(false)
	var l:=Life.new()
	var day:=20900
	l.s=Story.born(812,day-30*365)
	l.s.track="待业"
	l.s.married=true
	l.s.partner="林清禾"
	l.s.kin_alive=[true,true]
	l.day={"date":day,"hour":16.5}
	l.world={"city":city,"in_city":true}
	l.player=p
	p.life.data.story=l.s
	p.life.data.cash=123
	var f:=Fam.ensure(l.s,day)
	f.bond=80
	var spouse:=N.family_member(p.life,l.s,day,"partner")
	spouse.health=90
	spouse.mood=75
	var id:=N.partner_id(l.s)
	var uid:=N.player_id(p.life)
	var original_count:int=N.book(p.life).people.size()
	check(Ceremony.ready(l.s,day,spouse,id),"真实已婚身份才有资格")
	var impostor:=spouse.duplicate(true)
	impostor.id="life:999:12345"
	check(not Ceremony.ready(l.s,day,impostor,impostor.id),"同名的另一稳定身份不能冒充配偶")
	check(Ceremony.valid({}) and not Ceremony.valid({"partner_id":id,"day":-1}),"旧档缺庆祝兼容，异常日期拒绝")
	var bad:=l.s.duplicate(true)
	bad.married=false
	check(not Ceremony.ready(bad,day,spouse,id),"未婚不能借庆祝成家")
	spouse.alive=false
	check(not Ceremony.ready(l.s,day,spouse,id),"已逝伴侣不能虚假出席")
	spouse.alive=true
	spouse.mood=20
	check(not Ceremony.ready(l.s,day,spouse,id),"本人状态不好不强迫庆祝")
	spouse.mood=75
	var family:=Family.new()
	city.add_child(family)
	family.life=l
	family.set_process(false)
	var party:=Party.new()
	family.add_child(party)
	family.ceremony=party
	party.setup(family)
	var row:=family._person("partner",l.s.partner,spouse.sex,spouse.appearance_seed,30)
	var actor:Node3D=row.actor
	actor.position=Vector3(4,.16,-4.7)
	actor.show()
	row.zone="plaza"
	row.spot.collision_layer=2
	party.build()
	if "广场实景" in OS.get_cmdline_user_args():
		await frames(4)
		for at in [Vector3(0,.06,.70),Vector3(0,.06,-.20),Vector3(.72,.06,-1.60),Vector3(2.0,.06,.70)]:
			var q:Vector3=party.venue.to_global(at)
			var hit:=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.6,q-Vector3.UP*.5,1))
			check(not hit.is_empty() and absf((hit.position as Vector3).y-q.y)<.40,"实际广场石材铺装 "+str(at))
			var b:=BoxShape3D.new()
			b.size=Vector3(.60,1.55,.60)
			var query:=PhysicsShapeQueryParameters3D.new()
			query.shape=b
			query.transform=Transform3D(Basis.IDENTITY,q+Vector3.UP*.83)
			query.collision_mask=1
			query.exclude=[p.get_rid()]
			check(p.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"真实宽通道无障碍 "+str(at))
	await face(p,party.board_spot,party.venue.to_global(Vector3(-2.13,.04,2.1)))
	check(p.target==party.board_spot,"真实邀约牌射线")
	if p.target==party.board_spot:p.target.use()
	check(party.stage==1 and f.get("ceremony",{}).is_empty(),"邀约未自动庆祝、未写记忆")
	await face(p,row.spot,actor.global_position+Vector3(0,.01,1.2))
	check(p.target==row.spot,"真人伴侣原实体可当面说话")
	if p.target==row.spot:p.target.use()
	check(party.stage==2 and family.members.partner.actor==actor and row.goal==party.goal and row.route.size()>0,"本人同意后原角色实际路径，无分身")
	check(not p.locked and p.life.data.cash==123,"自愿活动不锁移动、不扣钱")
	var count:int=l.s.memories.size()
	await face(p,party.sources[0],party.venue.to_global(Vector3(-2.01,.03,.95)))
	check(p.target==party.sources[0],"真实第一束花可对准")
	if p.target==party.sources[0]:p.target.use()
	check(party.held==0 and party.carry.thing==party.flowers[0],"确实拿起原鲜花")
	p.global_position=party.venue.global_position+Vector3(45,0,0)
	party.tick(.1)
	check(party.stage==0 and party.held==-1 and p.spare==null and l.s.memories.size()==count and f.get("ceremony",{}).is_empty(),"离场取消鲜花复位且无虚假记忆")
	await face(p,party.board_spot,party.venue.to_global(Vector3(-2.13,.04,2.1)))
	if p.target==party.board_spot:p.target.use()
	await face(p,row.spot,actor.global_position+Vector3(0,.01,1.2))
	if p.target==row.spot:p.target.use()
	for i in 2:
		var source:Vector3=party.venue.to_global(Vector3(party.source_at[i].x,0,.95))
		await face(p,party.sources[i],source)
		check(p.target==party.sources[i],"真花束准星 "+str(i))
		if p.target==party.sources[i]:p.target.use()
		party.place_flower(1-i)
		check(not party.prepared[1-i] or i==1,"错花盆不提前完成")
		var target:Vector3=party.venue.to_global(Vector3(-.35,0,-.55) if i==0 else Vector3(1.35,0,-.05))
		await face(p,party.stands[i],target)
		check(p.target==party.stands[i],"真实花盆准星 "+str(i))
		if p.target==party.stands[i]:p.target.use()
		check(party.prepared[i] and party.held==-1,"原实体花束安装归还双手 "+str(i))
	check(party.stage==3 and f.get("ceremony",{}).is_empty(),"全花已摆但本人不到场不计庆祝")
	await face(p,row.spot,actor.global_position+Vector3(0,.01,1.2))
	row.spot.use()
	check(f.get("ceremony",{}).is_empty(),"提前和未到场伴侣说话不结算")
	# 通过真实家庭成员的逐帧走路，而不是瞬移到场。
	for i in 900:
		family._move(row,1.0/60)
		if row.route.is_empty():break
	# 玩家站在花框前原伴侣附近。
	await face(p,row.spot,party.venue.to_global(Vector3(.72,.02,-.38)))
	check(row.actor.position.distance_to(party.goal)<.55 and family.members.partner.actor==actor and p.target==row.spot,"同一伴侣实际走到花框")
	if p.target==row.spot:p.target.use()
	check(party.stage==4 and f.ceremony.partner_id==id,"现场本人交流完成且保存")
	var m:Array=NB.impression(spouse,uid).memory
	check(m.any(func(q):return q.event=="家庭庆祝") and l.s.memories.size()==count+1,"双方亲历共同记忆各写一次")
	check(not Ceremony.record(l.s,day,spouse,id,uid) and p.life.data.cash==123 and N.book(p.life).people.size()==original_count,"不重复计、不增现金、不凭空造亲属")
	check(Story.valid(l.s) and preload("res://脚本/生存.gd").valid(p.life.data),"人生和NPC完整存档合法")
	var saved:Dictionary=p.life.data.duplicate(true)
	p.life.restore({"life":saved})
	check(p.life.data.story.family_play.ceremony.partner_id==id and not Ceremony.ready(p.life.data.story,day, N.get_(p.life,id),id),"读档后已有真实庆祝不能再办")
	host.queue_free()
	await frames(3)
	print("家庭庆祝轻测 ",checks," 项，失败 ",fails)
	quit(1 if fails else 0)
