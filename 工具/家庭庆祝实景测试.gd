extends "res://工具/人生家庭学习实景测试.gd"
const N:=preload("res://脚本/NPC人生接入.gd")
const NB:=preload("res://脚本/NPC人生账.gd")
var total:=0
func check(ok:bool,title:String)->void:
	total+=1
	super(ok,title)
func aim_from(s:StaticBody3D,at:Vector3)->bool:
	await place_global(at)
	var center:Vector3=s.to_global((s.get_child(0) as CollisionShape3D).position)
	var d:Vector3=(center-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await draw_frames(6)
	p._find_target()
	return p.target==s
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await draw_frames(10)
	ui=current_scene.get_node("界面")
	p=ui.player
	travel=ui.travel
	life_story=ui.life_story
	travel.arrange(true)
	ui.day_night.running=false
	var today:=date(2026,10,17)
	story=S.born(862,today-30*365)
	story.track="待业"
	story.track_start=today
	story.married=true
	story.partner="林清禾"
	story.last=today-1
	ui.day_night.date=today
	ui.day_night.hour=16.3
	p.life.data.story=story
	p.life.data.cash=321
	p.life.data.enabled=true
	Fm.ensure(story,today).bond=80
	life_story._restored()
	await draw_frames(15)
	var family=life_story.family_world
	var party=family.ceremony
	await place_global(family.to_global(family.plaza()+Vector3(12,.25,-2)))
	check(await until(func():return is_instance_valid(party.venue) and family.members.has("partner") and family.members.partner.actor.visible and family.members.partner.zone=="plaza",15),"真实广场有临时庆祝场地与原伴侣")
	if not is_instance_valid(party.venue) or not family.members.has("partner"):
		quit(1);return
	var row:Dictionary=family.members.partner
	var actor:Node3D=row.actor
	var uid:=N.player_id(p.life)
	var profile:=N.get_(p.life,N.partner_id(story))
	profile.health=90
	profile.mood=75
	var id:String=profile.id
	var people_count:int=N.book(p.life).people.size()
	# 实际场地地面与中央可通行宽度（不干扰原广场道路）。
	for at in [Vector3(0,.06,.70),Vector3(0,.06,-.20),Vector3(.72,.06,-1.60),Vector3(2.0,.06,.70)]:
		var q:Vector3=party.venue.to_global(at)
		var hit:=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.6,q-Vector3.UP*.5,1,[p.get_rid()]))
		check(not hit.is_empty() and absf((hit.position as Vector3).y-q.y)<.40,"真实铺装有承重地面 "+str(at))
		var b:=BoxShape3D.new()
		b.size=Vector3(.60,1.55,.60)
		var query:=PhysicsShapeQueryParameters3D.new()
		query.shape=b
		query.transform=Transform3D(Basis.IDENTITY,q+Vector3.UP*.83)
		query.collision_mask=1
		query.exclude=[p.get_rid()]
		check(p.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"中央及外侧通道可站人 "+str(at))
	check(await aim_from(party.board_spot,party.venue.to_global(Vector3(-2.13,.06,2.10))),"实体庆祝牌实际准星")
	if p.target==party.board_spot:p.target.use()
	check(party.stage==1 and not p.locked,"自愿邀约无锁定")
	await capture("家庭庆祝-邀约")
	await place_global(actor.global_position+Vector3(0,.06,1.1))
	for i in 12:
		if family.near("partner"):break
		await place_global(actor.global_position+Vector3(0,.06,1.1))
	check(await aim_from(row.spot,actor.global_position+Vector3(0,.06,1.1)),"真实伴侣本人可对准")
	if p.target==row.spot:p.target.use()
	check(party.stage==2 and family.members.partner.actor==actor,"同一真实伴侣应邀，未新增角色")
	var base:int=story.memories.size()
	for i in 2:
		var source:Vector3=party.venue.to_global(Vector3(party.source_at[i].x,.06,.95))
		check(await aim_from(party.sources[i],source),"实际准星拿鲜花 "+str(i))
		if p.target==party.sources[i]:p.target.use()
		check(party.held==i and party.carry.thing==party.flowers[i],"原鲜花抱在手中 "+str(i))
		await capture("家庭庆祝-拿花"+str(i))
		var goal:Vector3=party.venue.to_global(Vector3(-.35,.06,-.55) if i==0 else Vector3(1.35,.06,-.05))
		var aisle:Vector3=party.venue.to_global(Vector3(-.35,.06,1.0))
		# 实际按W沿桌边走到花框，若阻碍则记录失败而不是传送代替。
		check(await move_city(travel.city.to_local(aisle),.18,10),"抱花走出桌边至中央通道 "+str(i))
		check(await move_city(travel.city.to_local(goal),.30,15),"抱花实际步行到指定花框 "+str(i))
		check(await aim_from(party.stands[i],p.global_position),"实际准星花框 "+str(i))
		if p.target==party.stands[i]:p.target.use()
		check(party.prepared[i] and party.held==-1 and not p.locked,"花束真实归位 "+str(i))
	check(party.stage==3 and story.get("family_play",{}).get("ceremony",{}).is_empty(),"摆完花未提前记忆")
	await capture("家庭庆祝-摆好鲜花")
	check(await until(func():return actor.position.distance_to(party.goal)<.55,20),"同一伴侣步行到真实花框前")
	check(await aim_from(row.spot,party.venue.to_global(Vector3(.72,.06,-.38))),"花框前面对本人准星")
	if p.target==row.spot:p.target.use()
	check(party.stage==4 and story.family_play.get("ceremony",{}).get("partner_id","")==id,"本人交流后才记持久庆祝")
	check(story.memories.size()==base+1 and NB.impression(profile,uid).memory.any(func(m):return m.event=="家庭庆祝"),"玩家与真实配偶共享亲历记忆")
	check(p.life.data.cash==321 and N.get_(p.life,id).id==id and N.book(p.life).people.size()==people_count,"无现金变化、无亲属或伴侣分身")
	check(S.valid(story) and preload("res://脚本/生存.gd").valid(p.life.data),"完整旧兼容存档校验")
	await capture("家庭庆祝-本人共同纪念")
	print("家庭庆祝完整测试 ",total," 项，失败 ",failed)
	travel.arrange(false)
	unload_current_scene()
	await frames(5)
	quit(1 if failed else 0)
