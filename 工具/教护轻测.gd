extends SceneTree
## 不加载全城，实测单位模型、互动射线目标和工资流程。
const Unit := preload("res://脚本/教护岗位.gd")
const Art := preload("res://脚本/医院陈设.gd")
const Work := preload("res://脚本/教护活计.gd")
const Spot := preload("res://脚本/人生互动.gd")
class TinyCity extends City:
	func _ready() -> void: pass
class Police extends Node3D:
	var cases = {"duty":false}
	var duty := false
class Map extends Node:
	var _city:=Vector2.ZERO
	var places:Dictionary={}
class Hud extends Node:
	var atlas:=Map.new()
	var asks:=preload("res://脚本/问答.gd").new()
	var player:Player
	func say(_line: String,_seconds: float=0.0) -> void: pass
class Clinic extends Node3D:
	var hall:=Node3D.new()
	var entry:=Marker3D.new()
	func _ready() -> void:
		add_child(hall)
		add_child(entry)
	func _inner(_n: Node) -> void: pass
class Life extends Control:
	var world:Travel
	var hud:Hud
	var hospital:Clinic
var fails:=0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: fails+=1
func run() -> void:
	for kind in [false,true]:
		for variant in 6:
			var variant_job:=Work.new()
			variant_job.configure(kind,variant)
			check(variant_job.options.size()==3 and variant_job.options.count(variant_job.options[variant_job.correct_card])==1 and variant_job.step_count()==6,"六种变体都只有一张正确实体卡")
			variant_job.free()
	var scene:=Node3D.new()
	root.add_child(scene)
	var life:=Life.new()
	scene.add_child(life)
	life.world=Travel.new()
	var w:=life.world
	w.player=preload("res://场景/玩家.tscn").instantiate()
	scene.add_child(w.player)
	w.player.set_physics_process(false)
	w.in_city=true
	w.city=TinyCity.new()
	scene.add_child(w.city)
	w.city.station=Police.new()
	w.city.add_child(w.city.station)
	w.city.firehouse=Police.new()
	w.city.add_child(w.city.firehouse)
	w.day_night=DayNight.new()
	w.day_night.hour=10.2
	life.hud=Hud.new()
	scene.add_child(life.hud)
	life.hud.add_child(life.hud.atlas)
	life.hud.add_child(life.hud.asks)
	life.hud.player=w.player
	life.hud.asks.setup(life.hud)
	life.hospital=Clinic.new()
	scene.add_child(life.hospital)
	for care in [false,true]:
		var u:=Unit.new()
		u.care=care
		u.name=Unit.HOSPITAL if care else Unit.SCHOOL
		var fixture:=room(care)
		w.city.add_child(fixture)
		fixture.add_child(u)
		if care: u.position.y=.08
		else:
			for n in fixture.get_children():
				if n is Label3D and n.text.begins_with("静夜思"): u.board=n
		u._install(life)
		var post=u.post
		var p:=w.player
		p.global_position=u.to_global(Vector3(0,0,-3.5))
		u._physics_process(.01)
		await physics_frame
		await physics_frame
		check(u._active_room and u.locker_spot.collision_layer==2,"实体可见，柜子可用")
		check(u.task_light and not u.task_light.shadow_enabled and u.task_light.light_energy>0,"低开销工作角补光")
		check(u.objects.values().all(func(obj): return obj.mesh and obj.mesh.get_surface_count()>0),"精细道具全部有真实网格")
		check(u.cards.size()==3 and u.cards.all(func(m): return m.mesh and m.mesh.get_surface_count()>0),"三张可操作卡片均为真实模型")
		var tex0=u.cards[0].get_node("共享纸面贴图").mesh.material.albedo_texture
		check(tex0!=null and tex0.get_size()==Vector2(128,128),"卡片有真实生成的纸纤维印刷贴图")
		check(u.cards[2].get_node("共享纸面贴图").mesh.material.albedo_texture==tex0,"卡片纹理共享不重复分配")
		if care:
			check(u.task_light.light_cull_mask==1<<13,"护理补光沿用医院专用图层")
			check(u.facts[0].get_parent()==u.objects["体温计"] and u.facts[1].get_parent()==u.objects["血压计"],"仪表读数贴在真实设备屏上")
			for n in fixture.get_children():
				if n.has_method("prompt") and n.prompt()=="综合体检": check(can_reach(u,n,p),"原体检业务照常能操作")
		else:
			check(u.pupils.size()==3 and u.classmates.size()==4,"七名学生活动模型、不挤占原学生班级")
			check(u.board!=null,"沿用原班级黑板")
		for spot in u.pieces.values()+[u.locker_spot, u.chief.actor.get_meta("spot")]:
			check(can_reach(u,spot,p),"真实室内碰撞和互动："+spot.prompt())
		var paths:=preload("res://工具/教护通行.gd").spots_reachable(u,p)
		check(paths.size()==u.pieces.size() and paths.all(func(ok): return ok),"从原教室双门/体检门可步行抵达所有实体站位（成年胶囊）")
		p.global_position=u.to_global(u.chief.at+Vector3(0,0,1.2))
		post.meet()
		check(life.hud.asks.asking(),"主管面谈")
		life.hud.asks.key(KEY_1)
		life.hud.asks.key(KEY_1)
		var piece=post.piece
		check(piece!=null and post.trying,"试工")
		if piece==null: continue
		for step in piece.step_count():
			var code:int=piece.expected()
			var target:StaticBody3D=u.pieces[code]
			if piece.choosing_card():
				var wrong_card:int=piece.card_base()+(piece.correct_card+1)%3
				u.pieces[wrong_card].use()
				check(piece.code==-1 and u.selected_card==-1 and piece.index==step,"错误的答案/记录卡不能确认")
				var unrelated:=Node3D.new()
				scene.add_child(unrelated)
				p.spare=unrelated
				target.use()
				check(p.spare==unrelated and piece.code==-1,"手里有别的物件不可覆盖原持物")
				p.spare=null
				unrelated.free()
			piece.use((code+1)%u.pieces.size())
			check(piece.code==-1,"错误目标不计件")
			target.use()
			p.target=target
			p.touch_keys[KEY_E]=1
			piece.tick(.4)
			check(u.feedback_running and u.feedback_kind==code,"实体动作/仪表动态反馈")
			if piece.choosing_card(): check(not u.cards[piece.correct_card].transform.is_equal_approx(u.card_home[piece.correct_card]),"选择卡片时真实纸卡轻抬")
			if not care and step==0: check(u.page_fx.visible,"备课本真实纸页翻开")
			if not care and step==4: check(u.stroke_fx.visible,"正确订正时出现实体红笔划")
			if care and code==1: check(u.meter_led.visible,"体温计实体状态灯")
			if care and code==2:
				check(u.cuff_fx.visible and not u.cuff_roll.visible and u.cuff_tubes.all(func(t): return t.visible),"测量时真实袖带切换并连接软管")
				check(u.cuff_fx.global_position.distance_to(u.patient.arms[0].global_position)<.001,"袖带附件与角色实际手臂同步")
			if care and code==0: check(u.water_fx.visible,"清洁时可见水流")
			if care and code==1: check("·" in u.facts[0].text,"测量中温度屏有反馈")
			if care and code==2: check("·" in u.facts[1].text,"测量中血压屏有反馈")
			if not care and code==1: check(u.chalk_fx.visible,"黑板上粉笔活动")
			if not care and not piece.choosing_card() and code!=1: check(u.pen_fx.visible,"纸面上红笔活动")
			p.touch_keys.erase(KEY_E)
			piece.tick(.4)
			check(piece.index==step and piece.elapsed==0,"松手停止")
			check(not u.feedback_running and u.feedback_kind==-1 and not u.pen_fx.visible and (not u.water_fx.visible if care else not u.chalk_fx.visible),"松手清理所有实体反馈")
			if u.selected_card>=0: check(u.has_card(),"松开操作键仍可拿卡自由走动")
			else: check(u.cards[piece.correct_card].transform.is_equal_approx(u.card_home[piece.correct_card]),"选卡中松手回原位")
			if care:
				check(u.cuff_roll.visible and not u.cuff_fx.visible and not u.meter_led.visible and u.cuff_tubes.all(func(t): return not t.visible),"松手袖带、软管、状态灯完全复位")
			else:
				check(not u.page_fx.visible and not u.stroke_fx.visible,"松手纸页和红笔划消失")
			target.use()
			p.target=target
			p.touch_keys[KEY_E]=1
			piece.tick(2.3)
			p.touch_keys.erase(KEY_E)
			if care and code==1: check(str(piece.temperature) in u.record_summary.text,"温度写入可阅读的实体记录夹")
			if care and code==2: check(str(piece.pressure.x) in u.record_summary.text,"压力写入可阅读的实体记录夹")
			if step==(4 if care else 3):
				check(u.selected_card==piece.correct_card and u.card_marks[piece.correct_card].visible,"正确实体卡才留下核对标记")
				check(u.card_marks.filter(func(mark): return mark.visible).size()==1,"仅正确卡片有标记")
				check(u.has_card() and u.card_carry.thing==u.cards[piece.correct_card] and p.spare==u.card_carry,"选对后拿走真实卡片，不是仅亮标记")
				p.stride=.91 # 模拟已有场地/动作步速，持纸卡不改原倍率。
				u.card_carry._physics_process(.016)
				check(not u.cards[piece.correct_card].transform.is_equal_approx(u.card_home[piece.correct_card]),"卡片与玩家手边变换同步")
				u.card_carry.use()
				check(not u.has_card() and p.spare==null and u.cards[piece.correct_card].transform.is_equal_approx(u.card_home[piece.correct_card]) and piece.index==step,"空处放下卡片可退回同一核对阶段")
				check(is_equal_approx(p.stride,.91),"归还纸卡不覆盖已有步速倍率")
				target.use()
				p.target=target
				p.touch_keys[KEY_E]=1
				piece.tick(2.3)
				p.touch_keys.erase(KEY_E)
				check(u.has_card(),"退回后可以再次拿正确卡")
				check(is_equal_approx(p.stride,.91),"持纸卡不覆盖已有步速倍率")
				p.stride=1.0
			if not care and step==2: check("!" in u.facts[piece.wrong].text,"找出错题后只标待订正")
			if not care and step==4: check("✓" in u.facts[piece.wrong].text,"选对答案且回实际错题桌才订正")
			if care and step==4: check("已选一致" in u.record_summary.text,"记录夹只标抄录一致，不作诊断")
		check(piece.over and post.row().on and post.row().count==1 and not u.feedback_running and u.selected_card==-1 and p.spare==null,"六步完成并录用，实体及持物恢复待工")
		post.locker()
		check(post.duty,"上岗")
		post._start(u.next_piece())
		piece=post.piece
		for step in piece.step_count():
			var target:StaticBody3D=u.pieces[piece.expected()]
			target.use()
			p.target=target
			p.touch_keys[KEY_E]=1
			piece.tick(2.3)
			p.touch_keys.erase(KEY_E)
		check(post.row().count==2 and post.row().done==1,"正式计件")
		post._start(u.next_piece())
		piece=post.piece
		for _i in (5 if care else 4):
			var pick:StaticBody3D=u.pieces[piece.expected()]
			pick.use()
			p.target=pick
			p.touch_keys[KEY_E]=1
			piece.tick(2.3)
			p.touch_keys.erase(KEY_E)
		check(u.has_card(),"读档前真实拿住卡片")
		# 触发真实生命周期的读档恢复信号，不写玩家存档。
		p.life.restored.emit()
		check(not post.duty and post.piece==null and p.spare==null and u.selected_card==-1 and u.cards.all(func(c): return c.transform.is_equal_approx(u.card_home[u.cards.find(c)])),"读档信号归还实体卡片和工服")
		check(post.row().count==2,"未完卡片任务读档不增加计件")
		post.locker()
		check(post.duty,"读档后可重新上岗")
		post._start(u.next_piece())
		piece=post.piece
		# 走到第三轮新动作中间再离岗；不是只离开第一步。
		for _i in (2 if care else 4):
			var prior:StaticBody3D=u.pieces[piece.expected()]
			prior.use()
			p.target=prior
			p.touch_keys[KEY_E]=1
			piece.tick(2.3)
			p.touch_keys.erase(KEY_E)
		p.target=u.pieces[piece.expected()]
		p.target.use()
		p.touch_keys[KEY_E]=1
		piece.tick(.4)
		p.touch_keys.erase(KEY_E)
		p.global_position=u.to_global(Vector3(0,0,30))
		u._physics_process(.01)
		check(not post.duty and post.piece==null and post.row().count==2 and not u.feedback_running and u.selected_card==-1 and p.spare==null,"自由离岗，动态和真实持卡状态清理")
		check(u.card_marks.all(func(m): return not m.visible) and u.card_labels.all(func(l): return l.text==""),"离岗清除全部实体卡标记")
		if care: check(u.cuff_roll.visible and not u.cuff_fx.visible and u.cuff_tubes.all(func(t): return not t.visible),"袖带测量半途离岗完整复位")
		var old:int=p.life.data.cash
		var owed:int=post.row().owed
		post.meet()
		check(p.life.data.cash==old+owed and post.row().owed==0,"工资只结算一次")
		post.reset()
		check(preload("res://脚本/行业账.gd").valid(p.life.data.trade),"存档结构有效")
		w.city.units.erase(u)
		fixture.free()
	# 延迟安装：最东头的教室和医院实际层级都已搭好后，才登记常设岗位。
	var campus:=Node3D.new()
	campus.name="星河小学"
	campus.position=Vector3(100,0,200)
	w.city.add_child(campus)
	var gate:=Marker3D.new()
	gate.name="校门口"
	campus.add_child(gate)
	var block:=Node3D.new()
	block.name="教学楼"
	campus.add_child(block)
	var west:=MeshInstance3D.new()
	block.add_child(west)
	west.position=Vector3(-28,0,-3.3)
	var east:=MeshInstance3D.new()
	block.add_child(east)
	east.position=Vector3(28,0,-3.3)
	life.hospital.position=Vector3(300,0,0)
	w.player.global_position=Vector3(500,0,500)
	Unit.install.call_deferred(life)
	await process_frame
	await process_frame
	check(w.city.units.size()==2,"延迟安装两处岗位")
	if w.city.units.size()==2:
		check(w.city.units[0].get_parent()==east,"教学助理选东头且不占人生模式教室")
		check(w.city.units[1].get_parent()==life.hospital.hall,"护士单位登记到医院走廊")
		check(life.hud.atlas.places[Unit.SCHOOL]==Vector2(100,200),"导航落在校园入口")
		check(life.hud.atlas.places[Unit.HOSPITAL]==Vector2(300,0),"导航落在医院入口")
	for n in [w.city.estates,w.city.juniors,w.city.seniors,w.city.tenants]: n.free()
	for n in w.city.units.duplicate(): n.free()
	w.city.units.clear()
	w.day_night.free()
	w.free()
	scene.queue_free()
	check(preload("res://脚本/行业账.gd").valid({}),"空旧账兼容")
	print("教护轻测失败数 ",fails)
	quit(fails)

# 用原教室网格和医院已有体检家具做局部夹具，检查新物件并未挡住通道和旧互动。
func room(care: bool) -> Node3D:
	var n:Node3D
	var s:=Shaper.quick()
	if care:
		n=Node3D.new()
		s.solid_box(-3,-.15,-10,3,.08,-1,Shaper.PLAIN,Color.WHITE)
		s.wall_x(-3,3,-1,.16,0,3.7,[[-1,1,0,2.55]],Shaper.PAINT,Color.WHITE)
		for x in [-3.0,3.0]: s.wall_z(-10,-1,x,.16,0,3.7,[],Shaper.PAINT,Color.WHITE)
		s.wall_x(-3,3,-10,.16,0,3.7,[],Shaper.PAINT,Color.WHITE)
		var tint:=Color("324e62")
		Art.bed(s,-1.88,-6.9,tint)
		Art.bedhead(s,-1.88)
		Art.curtain(s,-1.03,-9.3,-4.7,tint)
		Art.vitals(s,-2.55,-8.5)
		Art.stool(s,-.2,-6.2,tint)
		Art.desk(s,.62,-7.12,tint)
		Art.room(s,3,0,tint)
		Art.dress(s,3,0,tint)
		Spot.make(n,Vector3(.62,.08,-7.12),Vector3(2.35,1.95,1.1),"综合体检",func():pass)
	else:
		var school:=preload("res://脚本/小学楼.gd").new()
		school.primary_desks=true
		n=school._room(10,14,"教室")
		school.free()
		s.solid_box(-5,-.16,-10.7,5,0,0,Shaper.PLAIN,Color.WHITE)
		for x in [-5.0,5.0]: s.wall_z(-10.7,0,x,.16,0,3.7,[],Shaper.PAINT,Color.WHITE)
		s.wall_x(-5,5,-10.7,.16,0,3.7,[],Shaper.PAINT,Color.WHITE)
	n.add_child(s.build("原场景固定家具"))
	return n

func can_reach(u,spot: StaticBody3D,p:Player) -> bool:
	var at:Vector3=spot.to_global(spot.get_child(0).position)
	var space:=p.get_world_3d().direct_space_state
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.22
	capsule.height=1.68
	for distance in [.60,.88,1.2,1.50,1.8]:
		for n in 16:
			var a:=n*TAU/16
			var q:Vector3=u.to_local(at+Vector3(cos(a)*distance,0,sin(a)*distance))
			q.y=0
			if u.care and (absf(q.x)>2.65 or q.z>-1.2 or q.z<-9.7): continue
			if not u.care and (absf(q.x)>4.70 or q.z>-.2 or q.z<-10.4): continue
			var from:Vector3=u.to_global(q)+Vector3.UP*1.60
			var body:=PhysicsShapeQueryParameters3D.new()
			body.shape=capsule
			body.transform=Transform3D(Basis.IDENTITY,from-Vector3.UP*.70)
			body.collision_mask=1
			body.exclude=[p.get_rid()]
			if not space.intersect_shape(body,1).is_empty(): continue
			if from.distance_to(at)>2.7: continue
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(from,at,3,[p.get_rid()]))
			if hit.get("collider")==spot: return true
	return false
