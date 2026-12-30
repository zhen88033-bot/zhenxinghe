extends SceneTree
## 初次接入真实城市场景、已有居民/学校/家庭/户籍工位，档案只读，不通过手机更改人生。
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Personal:=preload("res://脚本/NPC人生账.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Survival:=preload("res://脚本/生存.gd")
const Folk:=preload("res://脚本/户籍.gd")
var fail_n:=0
var pass_n:=0
var ui
var travel:Travel
var p:Player
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("通过 " if ok else "失败 ",msg)
	if ok:pass_n+=1
	else:fail_n+=1
func frames(n:int)->void:
	for i in n:await physics_frame
	for i in 3:await process_frame
func shot(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 8:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/npc-life-shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/npc-life-shots/"+title+".jpg",.94)
func put(at:Vector3)->void:
	p.global_position=at;p.velocity=Vector3.ZERO;travel._surround(true);await frames(12)
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(7);change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(12)
	ui=current_scene.get_node("界面");travel=ui.travel;p=ui.player
	travel.arrange(true);ui.day_night.running=false;var day:=DayNight.day_of(2026,9,7);ui.day_night.date=day;ui.day_night.hour=10
	p.life.data.erase("npc_lives");p.life.data.erase("story");p.life.npc_generation+=1
	var flow=travel.get_node("街上");var street=flow.neighborhood
	p.global_position=street.sites["附属医院"].origin-travel.origin();street.seconds=1;flow._physics_process(0.0)
	var doctor=street.get_node("白宁")
	check(street.roster.size()>=50 and Npc.book(p.life,false).people.size()>=street.roster.size(),"固定真实街坊均建立独立档案")
	check(doctor.visible and doctor.activity=="出诊" and not doctor.npc_profile.is_empty(),"原医院医生实际在场及稳定身份")
	var id:String=doctor.npc_profile.id;var d:Dictionary=doctor.npc_profile
	check(d.name==String(doctor.name) and d.job=="医生" and Personal.age_at(d,day)>20 and d.home==doctor.address,"姓名年龄职业实际地址来自真实角色")
	var child=street.roster.filter(func(r):return r.name=="豆豆")[0];var parent=street.roster.filter(func(r):return r.name=="王岩")[0]
	check(child.npc_profile.links.has(parent.npc_profile.id) and "父母" in child.npc_profile.links[parent.npc_profile.id].roles,"广场一家三口真实家庭图")
	var class_a=street.roster.filter(func(r):return r.name=="许晴")[0];var class_b=street.roster.filter(func(r):return r.name=="许朗")[0]
	check(class_a.npc_profile.links.has(class_b.npc_profile.id) and "同学" in class_a.npc_profile.links[class_b.npc_profile.id].roles,"实际同校角色关系图")
	p.global_position=doctor.global_position+Vector3(0,.05,1.0);doctor.use()
	var old_player:=Npc.player_id(p.life);var r:=Personal.impression(d,old_player)
	check(r.memory.size()==1 and r.memory[0].event=="初次见面" and r.memory[0].detail.contains("附属医院"),"从可见实体医生实际互动产生记忆")
	doctor.use();doctor.use();check(Personal.impression(d,old_player).memory.size()<=2,"同日重复互动不刷爆NPC记忆")
	await shot("真实NPC面对面相识")
	var cash:int=p.life.data.cash;var bank:int=p.life.data.bank;var earned:int=d.earned;var last:int=d.last_day
	ui.day_night.date=day+1;p.life.sync_npcs(day+1)
	check(d.last_day==day+1 and d.last_day>last and d.earned>earned and p.life.data.cash==cash and p.life.data.bank==bank,"NPC离屏名义工资与独立生活费用不增玩家钱")
	var snapshot:=d.duplicate(true);p.life.sync_npcs(day+1);check(snapshot==d,"同一日期不能重复结算")
	p.global_position=street.sites["附属医院"].origin-travel.origin();flow._physics_process(0.0)
	p.global_position=doctor.global_position+Vector3(0,.05,1.0);doctor.use()
	check(Personal.impression(d,old_player).memory.back().day==day+1,"次日实际再次相遇，旧记忆仍存在")
	# 新功能为只读人物日记，不点击凭空改变 NPC 的生活、关系或钱。
	ui.phone.open();ui.phone.go("人物名录")
	check(ui.phone.page=="人物名录" and ui.phone.rows.any(func(row):return row.get("text","")==d.name),"手机仅展示真实相识的人物名录")
	ui.phone.tap("档"+id)
	check(ui.phone.page=="人物档案" and ui.phone.rows.any(func(row):return String(row.get("text","")).contains("名义日收入")) and ui.phone.rows.any(func(row):return String(row.get("text","")).contains("共同记忆")),"可检查完整人物档案和共同记忆")
	await shot("人物日记实际档案")
	ui.phone.close()
	var save:Dictionary=bytes_to_var(var_to_bytes(p.life.data))
	check(Survival.valid(save),"实际NPC档案纳入原生完整游戏存档校验")
	p.life.restore({"life":save});street.register_npcs(day+1)
	flow._physics_process(0.0)
	doctor=street.get_node("白宁")
	check(doctor.npc_profile.id==id and doctor.npc_profile.name==d.name and Personal.impression(doctor.npc_profile,old_player).memory==Personal.impression(d,old_player).memory,"读档同一实际演员仍保留档案与共同记忆")
	# 切至人生模式的真实住宅与学校，旧自由探索印象保持隔离。
	var s:=Story.born(732,day-14*365);s.track="初中";s.track_start=day-2*365;s.edu="小学";s.last=day
	s.family="工薪双职工";s.away=[false,false];s.kin_alive=[true,true]
	var rng:=RandomNumberGenerator.new();rng.seed=732;Story.new_class(s,rng,true,17)
	p.life.data.story=s;p.life.data.enabled=true
	ui.life_story._restored();await frames(10)
	var father:=Npc.get_(p.life,Npc.parent_id(s,0));var mother:=Npc.get_(p.life,Npc.parent_id(s,1))
	var new_player:=Npc.player_id(p.life)
	check(new_player!=old_player and Personal.impression(Npc.get_(p.life,id),new_player).memory.is_empty(),"另一人生不会凭空继承自由探索时的熟人印象")
	check(not father.is_empty() and father.name==s.father and not mother.is_empty() and mother.name==s.mother,"真实父母人物各有独立档案")
	check(father.links.has(mother.id) and "伴侣" in father.links[mother.id].roles and "子女" in Personal.impression(father,new_player).roles,"原有真实父母与玩家家庭关系")
	ui.day_night.hour=21.8;await put(ui.life_story.landing().global_position)
	var parent_index:int=0 if ui.life_story.family[0].visible else 1
	var actual_parent=ui.life_story.family[parent_index]
	check(actual_parent.visible,"真实家人按作息回到同一住宅")
	if actual_parent.visible:
		await put(actual_parent.global_position+Vector3(0,.08,1.0));ui.life_story._talk(parent_index)
		var fp:=Npc.get_(p.life,Npc.parent_id(s,parent_index))
		check(Personal.impression(fp,new_player).memory.size()>0,"实体家人当面谈话的共同记忆")
	# 实际原中学课堂，确定同学实体、座位、关系及真实聊天。
	var c=ui.life_story.classroom
	ui.day_night.hour=8.8;await put(c.room.to_global(c.seats[c.my_seat]+Vector3(0,.1,.8)))
	for i in 500:
		if not c.mates.is_empty():break
		await physics_frame
	check(not c.mates.is_empty(),"真实中学班级人物出现")
	if not c.mates.is_empty():
		var m:Array=c.mates[0]
		var mp:=Npc.mate(p.life,s,m[1],String(c.get_parent().name),day+1)
		check(mp.name==m[1].n and "同学" in Personal.impression(mp,new_player).roles and not mp.links.is_empty(),"真实同学名册和关系网络绑定")
		await put(m[0].global_position+Vector3(0,.05,.8));c._chat(0)
		check(Personal.impression(mp,new_player).memory.size()>0,"实际课间聊天进共同记忆")
		await shot("真实同学的课间交流")
	# 使用原户籍名册和真实办公人物模型的确定性楼宇夹具（Dummy不能保证城区楼宇多网格索引）。
	var tower:Dictionary={"at":Vector2(175,230),"form":Transform3D(Basis.IDENTITY,Vector3(175,0,230)),"storeys":2,"seed":38201,"low":{"size":Vector3(36,10,34)},"high":{"size":Vector3(33,7.4,31)}}
	var roster:=Folk.roster(travel.city,tower)
	var w:Dictionary=roster.staff[0][2]
	var tenants=travel.city.tenants
	tenants.set_process(false)
	var body=tenants._spawn(w,travel.city,Vector3(130,.05,-80),"司")
	p.global_position=body.actor.global_position+Vector3(0,.05,.8)
	tenants._talk(body)
	tenants._drop(body)
	tenants.set_process(true)
	var office:=Npc.get_(p.life,"居民:"+String(w.id))
	check(office.name==w.name and office.job==w.job and office.links.size()>=2 and w.firm in office.groups,"原户籍工位人物及实际同事关联")
	check(Personal.impression(office,new_player).memory.size()>0,"真实办公室角色对话绑定同一档案")
	# 城市旧有三位朋友的实体身份和当面互动。
	var city_life=ui.phone.city
	var actual_friend:Node3D=city_life.friends[0]
	await put(actual_friend.global_position+Vector3(0,.05,.85))
	city_life.friend_meet(0)
	var fr:Dictionary=city_life.friend_profile(0)
	check(fr.name=="小满" and fr.job=="会计" and not Personal.impression(fr,new_player).memory.is_empty(),"固定城市朋友当面相识并记录")
	# 让历史真实同学过了八年；确保仍为同一档案而非生成陌生人。
	var future:=day+8*365
	s.last=future-1;s.track="工作"
	ui.day_night.date=future;ui.day_night.hour=17.5
	p.life.sync_npcs(future)
	var past:=Personal.reunion_candidates(Npc.book(p.life,false),new_player,future)
	check(not past.is_empty(),"只选择有实际共同记忆的成年旧同学")
	var rw=ui.life_story.reunion_world
	p.global_position=rw.to_global(rw.stay())+Vector3(0,.05,1.0)
	rw._process(1.0)
	if not is_instance_valid(rw.visitor):rw._process(1.0)
	check(is_instance_valid(rw.visitor) and rw.visitor_id in past,"旧同学在实际广场按作息出现")
	if is_instance_valid(rw.visitor):
		var rp:=Npc.get_(p.life,rw.visitor_id)
		var memories:int=Personal.impression(rp,new_player).memory.size()
		p.global_position=rw.visitor.global_position+Vector3(0,.05,.8)
		rw._talk()
		check(Personal.impression(rp,new_player).memory.size()==memories+1,"重逢沿用旧身份并记录新共同回忆")
		await shot("旧同学在广场重逢")
	check(Survival.valid(p.life.data),"融合街坊、家人、班级、同事的完整存档有效")
	print("NPC WORLD ",pass_n," passed / ",fail_n," failed")
	quit(0 if fail_n==0 else 1)
