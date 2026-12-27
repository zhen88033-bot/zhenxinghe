extends "res://工具/物流测试.gd"
## DREAM_TEST=1 XDG_DATA_HOME=$PWD/.godot/test/教护 godot --headless --fixed-fps 60 --script res://工具/教护测试.gd
func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请隔离测试存档")
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui=current_scene.get_node("界面")
	travel=ui.travel
	p=travel.player
	travel.day_night.running=false
	travel.day_night.hour=10.2
	travel.arrange(true)
	ui.freight.auto=false
	p.life.data.enabled=true
	p.life.data.cash=500
	await frames(10)
	var units=travel.city.units.filter(func(n): return n.name in ["星河小学教学助理","附属医院护理助理"])
	check(units.size()==2,"两个真实场所岗位已登记")
	for u in units:
		var post=u.post
		var near_at:=Vector3(0,.2,-3.5)
		await put(u,near_at)
		travel._surround(true)
		await frames(25)
		check(u._active_room,"看得到实体："+String(u.name))
		check(u.locker_spot.collision_layer==2,"能互动的更衣柜")
		check(u.task_light and u.task_light.light_energy>0 and not u.task_light.shadow_enabled,"实体低成本工作灯")
		check(u.cards.size()==3 and u.cards.all(func(card): return card.mesh!=null),"工作角新增三张实际模型卡片")
		check(u.cards[0].get_node("共享纸面贴图").mesh.material.albedo_texture==u.cards[2].get_node("共享纸面贴图").mesh.material.albedo_texture,"真实纸纹贴图共享")
		if u.care:
			check(u.task_light.light_cull_mask==1<<13,"医院照明层正确")
			check(u.record_summary and u.facts[0].get_parent()==u.objects["体温计"],"设备读数与实体记录板")
			var found:=false
			for n in travel.hospital.get_children():
				if n is StaticBody3D and n.has_method("prompt") and n.prompt().begins_with("综合体检"):
					found=can_reach(u,n)
					break
			check(found,"原综合体检业务仍有正常交互射线")
		else:
			check(u.pupils.size()+u.classmates.size()==7 and u.board!=null,"原教室黑板和七名学生")
		check(ui.atlas.places.has(String(u.name)),"地图导航存在")
		check(post._refuse()=="","成人可应聘")
		for spot in u.pieces.values()+[u.locker_spot]:
			check(can_reach(u,spot),"实体进入正常2.7米互动距离："+spot.prompt())
		var paths:=preload("res://工具/教护通行.gd").spots_reachable(u,p)
		check(paths.size()==u.pieces.size() and paths.all(func(ok): return ok),"从原教室双门/体检门可步行抵达所有实体站位（成年胶囊）")
		var old:int=p.life.data.cash
		post._try()
		var piece=post.piece
		check(piece!=null and post.trying,"试工")
		if piece==null: continue
		# 错的实体不能推进，松手不能完成。
		piece.use((piece.expected()+1)%u.pieces.size())
		check(piece.index==0 and piece.code==-1,"错目标不计件")
		var first:int=piece.expected()
		u.pieces[first].use()
		p.target=u.pieces[first]
		p.touch_keys[KEY_E]=1.0
		piece.tick(.3)
		check(u.feedback_running and u.feedback_kind==first,"保持按E显示实体动态")
		p.touch_keys.erase(KEY_E)
		piece.tick(.3)
		check(piece.index==0 and piece.elapsed==0 and not u.feedback_running,"松手中断并清除实体动态")
		await do_piece(u,piece)
		check(post.row().on and post.row().count==1,"试工录用")
		check(post.row().owed>0 and p.life.data.cash==old,"计件尚未支付")
		post.locker()
		check(post.duty and travel.city.at_work()==u,"换工服上岗")
		check(p._avatar.duty==post.info().uniform,"实际更衣")
		var task=u.next_piece()
		post._start(task)
		await do_piece(u,task)
		check(post.row().done==1 and post.row().count==2,"上岗完成一件")
		var reading=u.next_piece()
		post._start(reading)
		for _i in (5 if u.care else 4):
			var pick:Node3D=u.pieces[reading.expected()]
			pick.use()
			p.target=pick
			p.touch_keys[KEY_E]=1.0
			reading.tick(2.3)
			p.touch_keys.erase(KEY_E)
		check(u.has_card(),"完整场景读档前有手持卡片")
		post.reset() # restored 信号的同一回调；整城不执行实际切档。
		check(p.spare==null and u.selected_card==-1 and not u.has_card() and post.piece==null and post.row().count==2,"持卡读档回调不留手持实体或多计工资")
		post.locker()
		check(post.duty,"持卡读档后仍可正常上岗")
		var stop=u.next_piece()
		post._start(stop)
		for _i in (2 if u.care else 4):
			var prior:Node3D=u.pieces[stop.expected()]
			prior.use()
			p.target=prior
			p.touch_keys[KEY_E]=1.0
			stop.tick(2.3)
			p.touch_keys.erase(KEY_E)
		u.pieces[stop.expected()].use()
		p.target=u.pieces[stop.expected()]
		p.touch_keys[KEY_E]=1.0
		stop.tick(.5)
		p.touch_keys.erase(KEY_E)
		p.global_position=u.to_global(Vector3(0,0,26))
		u._physics_process(.1)
		check(not post.duty and post.piece==null and stop.over and u.selected_card==-1 and not u.feedback_running and p.spare==null,"自由走远脱工服且归还手中卡片/袖带工作")
		check(post.row().count==2,"离岗未完成不计件")
		check(p._avatar.duty=="","自动脱工作服")
		await put(u,near_at)
		var owed:int=post.row().owed
		post.meet()
		check(p.life.data.cash==old+owed and post.row().owed==0,"当面领钱")
		post.meet()
		check(p.life.data.cash==old+owed,"不会重领")
		post.reset()
		check(u._held==null,"读档清掉未完成的互动")
		await frames(2)
	check(preload("res://脚本/行业账.gd").valid(p.life.data.trade),"行业记账有效")
	print("教护失败数 ",failed)
	quit(failed)

func do_piece(u,piece) -> void:
	for i in piece.step_count():
		var code:int=piece.expected()
		var target:Node3D=u.pieces[code]
		if piece.choosing_card():
			u.pieces[piece.card_base()+(piece.correct_card+1)%3].use()
			check(piece.code==-1 and u.selected_card==-1,"错误卡片拒绝，仍可自由走动")
		# 直接调用与 E 共用的实体 use，之后保持准星和触屏键模拟按住 E。
		target.use()
		p.target=target
		p.touch_keys[KEY_E]=1.0
		var original:=target.transform
		piece.tick(.3)
		check(u.feedback_running and target.transform.is_equal_approx(original),"动态反馈不移动真实互动点")
		if u.care and code==2: check(u.cuff_fx.visible and not u.cuff_roll.visible and u.cuff_tubes.all(func(t): return t.visible),"虚构测量时实际组件联动")
		if piece.choosing_card(): check(not u.cards[piece.correct_card].transform.is_equal_approx(u.card_home[piece.correct_card]),"实体卡片实际移动")
		piece.tick(2.3)
		p.touch_keys.erase(KEY_E)
		check(not u.feedback_running,"本步完成清除反馈")
		if i==(4 if u.care else 3): check(u.selected_card==piece.correct_card and u.card_marks[piece.correct_card].visible and u.has_card() and p.spare==u.card_carry,"校验正确后真实拿着实体卡片")
	check(piece.over and u.post.piece==null and u.selected_card==-1 and p.spare==null,"六步实体顺序任务完成并归还真实持物")
	await frames(1)

# 在室内挑几处真实未被静态碰撞占用的站位，同时检查准星射线不穿墙、不穿别的物件。
func can_reach(u,spot: StaticBody3D) -> bool:
	var shape=spot.get_child(0)
	var at:Vector3=spot.to_global(shape.position)
	var space:=p.get_world_3d().direct_space_state
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.22
	capsule.height=1.68
	for distance in [.60,.88,1.2,1.50,1.8]:
		for n in 16:
			var a:=n*TAU/16
			var q:Vector3=u.to_local(at+Vector3(cos(a)*distance,0,sin(a)*distance))
			q.y=0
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
