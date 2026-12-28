extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const Fam:=preload("res://脚本/人生家庭账.gd")
const Book:=preload("res://脚本/亲人纪念账.gd")
const N:=preload("res://脚本/NPC人生接入.gd")
const NB:=preload("res://脚本/NPC人生账.gd")
const Family:=preload("res://脚本/人生家庭场景.gd")
const Memorial:=preload("res://脚本/人生亲人纪念.gd")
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
var capture:=OS.has_environment("MEMORIAL_CAPTURE") and DisplayServer.get_name()!="headless"
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	checks+=1
	print(("通过 " if ok else "失败 ")+title)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func shot(title:String)->void:
	if not capture:return
	for i in 5:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/亲人纪念实拍")
	root.get_texture().get_image().save_png("res://.godot/亲人纪念实拍/"+title+".png")
func aim(p:Player,s:StaticBody3D,at:Vector3)->bool:
	p.global_position=at
	p.velocity=Vector3.ZERO
	await frames(4)
	var center:=s.to_global((s.get_child(0) as CollisionShape3D).position)
	var d:Vector3=(center-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(4)
	p._find_target()
	return p.target==s
func run()->void:
	var host:=Node3D.new()
	root.add_child(host)
	if capture:
		var env:=WorldEnvironment.new()
		env.environment=Environment.new()
		env.environment.background_mode=Environment.BG_COLOR
		env.environment.background_color=Color("b4c9d0")
		env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color=Color("e4e0d6")
		env.environment.ambient_light_energy=.7
		host.add_child(env)
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-52,-25,0)
		sun.light_energy=.9
		sun.shadow_enabled=true
		host.add_child(sun)
	var city:=Node3D.new()
	host.add_child(city)
	var landmark:=Node3D.new()
	landmark.name="地标"
	city.add_child(landmark)
	var mark:=Node3D.new()
	mark.name="星华广场"
	mark.rotation.y=.36
	landmark.add_child(mark)
	var real:=preload("res://脚本/新华广场.gd").new()
	city.add_child(real)
	real.transform=mark.transform
	real.build()
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	host.add_child(p)
	p.set_physics_process(false)
	var life:=Life.new()
	var day:=20900
	life.s=Story.born(3317,day-43*365)
	life.s.track="待业"
	life.s.kin_alive=[true,true]
	life.s.married=true
	life.s.partner="林清禾"
	life.s.kids=1
	life.day={"date":day,"hour":16.0}
	life.world={"city":city,"in_city":true}
	life.player=p
	p.life.data.story=life.s
	p.life.data.cash=345
	life.s.kin_alive[0]=false
	check(Book.confirmed(p.life,life.s).is_empty(),"只有故事标记、无稳定已知NPC不制造死者")
	life.s.kin_alive[0]=true
	var kin:=N.family(p.life,life.s,day,[])
	var father:Dictionary=kin[0]
	var mother:Dictionary=kin[1]
	life.s.kin_alive[0]=false
	check(Book.confirmed(p.life,life.s).is_empty(),"故事与真实NPC死亡状态不一致拒绝")
	N.family(p.life,life.s,day,[])
	check(Book.confirmed(p.life,life.s).size()==1,"真实故事父亲离世和既有NPC死亡一致方可")
	var old_phase:String=mother.phase
	mother.alive=false;mother.phase="离世"
	check(Book.confirmed(p.life,life.s).size()==1,"母亲故事仍在世不凭NPC假定离世")
	mother.alive=true;mother.phase=old_phase
	var f:=Fam.ensure(life.s,day)
	var spouse:=N.family_member(p.life,life.s,day,"partner")
	spouse.alive=false;spouse.phase="离世";spouse.income=0
	var child:=N.family_member(p.life,life.s,day,"c0")
	child.alive=false;child.phase="离世";child.income=0
	var all:=Book.confirmed(p.life,life.s)
	check(all.size()==3 and all.any(func(r):return r.id==spouse.id) and all.any(func(r):return r.id==child.id),"已有稳定伴侣与子女确认离世才出现纪念位")
	check(not Book.record(p.life,life.s,day,"life:999:999"),"陌生身份不可追忆虚构亲属")
	var npc_before:Dictionary=N.book(p.life).duplicate(true)
	var needs_before:Array=p.life.data.needs.duplicate()
	var memory_count:int=life.s.memories.size()
	var family:=Family.new()
	city.add_child(family)
	family.life=life
	family.set_process(false)
	var memorial:=Memorial.new()
	family.add_child(memorial)
	family.memorial=memorial
	memorial.setup(family)
	p.global_position=memorial.site().origin+Vector3(0,0,1.2)
	memorial.tick(1)
	check(is_instance_valid(memorial.nook) and memorial.places.size()==3 and family.members.is_empty(),"真实花园仅台面与白花，无死者实体")
	await frames(5)
	for at in [Vector3(0,.06,1.15),Vector3(0,.06,-1.15),Vector3(1.4,.06,0),Vector3(-1.4,.06,0)]:
		var q:Vector3=memorial.nook.to_global(at)
		var floor:=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.6,q-Vector3.UP*.5,1,[p.get_rid()]))
		check(not floor.is_empty() and absf((floor.position as Vector3).y-q.y)<.4,"原花园铺装真实地面 "+str(at))
		var b:=BoxShape3D.new()
		b.size=Vector3(.6,1.6,.6)
		var query:=PhysicsShapeQueryParameters3D.new()
		query.shape=b
		query.transform=Transform3D(Basis.IDENTITY,q+Vector3.UP*.85)
		query.collision_mask=1
		query.exclude=[p.get_rid()]
		check(p.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"花园格架与纪念台之间可站人 "+str(at))
	var r:Dictionary=memorial.places[0]
	var source:Vector3=memorial.nook.to_global(Vector3(r.at.x,.03,1.1))
	check(await aim(p,r.source,source),"真实准星取白花")
	if p.target==r.source:p.target.use()
	check(memorial.held==0 and memorial.carry.thing==r.flower and p.spare==memorial.carry,"抱起原实体白花且未记忆")
	await shot("取白花")
	p.global_position=memorial.nook.to_global(Vector3(0,0,7))
	memorial.tick(.1)
	check(memorial.held==-1 and p.spare==null and Book.rows(life.s).is_empty() and life.s.memories.size()==memory_count,"走开白花归位无纪念记录")
	check(await aim(p,r.source,source),"再次真实取花")
	if p.target==r.source:p.target.use()
	memorial.lay(1)
	check(memorial.held==0 and Book.rows(life.s).is_empty(),"错误亲人台位不记忆")
	var place:Vector3=memorial.nook.to_global(Vector3(r.to.x,.03,-1.1))
	check(await aim(p,r.target,place),"原花台另一侧真实准星")
	if p.target==r.target:p.target.use()
	check(memorial.held==-1 and Book.rows(life.s).has(father.id) and r.flower.position==r.to,"实际放下白花才保存个人追忆")
	await shot("静思献花")
	check(life.s.memories.size()==memory_count+1 and not Book.record(p.life,life.s,day+1,father.id),"同一稳定亲人仅一次追忆，禁止跨日重复")
	var second:=1
	for i in memorial.people.size():
		if memorial.people[i].id==spouse.id:second=i
	var peer:Dictionary=memorial.places[second]
	check(await aim(p,peer.source,memorial.nook.to_global(Vector3(peer.at.x,.03,1.1))),"可自愿走到已故伴侣自己的花位取花")
	if p.target==peer.source:p.target.use()
	check(await aim(p,peer.target,memorial.nook.to_global(Vector3(peer.to.x,.03,-1.1))),"已故伴侣独立花台真实准星")
	if p.target==peer.target:p.target.use()
	check(Book.rows(life.s).has(spouse.id) and not Book.rows(life.s).has(child.id) and life.s.memories.size()==memory_count+2,"只纪念本人选择的亲人，不自动纪念其他人")
	check(N.book(p.life)==npc_before,"未向任何死者写互动、发回应或改变好感")
	check(p.life.data.cash==345 and p.life.data.needs==needs_before and not p.locked,"不奖惩现金/需求、不锁玩家")
	check(f.get("memorials",{}).size()==2 and Story.valid(life.s) and preload("res://脚本/生存.gd").valid(p.life.data),"个人追忆完整存档合法")
	var save:Dictionary=p.life.data.duplicate(true)
	p.life.restore({"life":save})
	check(not Book.record(p.life,p.life.data.story,day+1,father.id) and Book.rows(p.life.data.story).has(father.id),"读档后稳定纪念保留、不重复")
	check(Book.valid({}) and not Book.valid({father.id:{"day":-1,"name":father.name,"role":"父亲"}}),"旧档缺字段兼容，异常日期拒绝")
	host.queue_free()
	await frames(3)
	print("亲人纪念实际花园轻测 ",checks," 项，失败 ",fails)
	quit(1 if fails else 0)
