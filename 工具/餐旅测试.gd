extends "res://工具/物流测试.gd"
## DREAM_TEST=1 APPDATA=.godot/test/hospitality godot --headless --fixed-fps 60 --script res://工具/餐旅测试.gd
const Hos := preload("res://脚本/餐旅岗位.gd")
const Ops := preload("res://脚本/餐旅营业账.gd")
func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.day_night.hour = 12
	travel.arrange(true)
	p.life.data.enabled = true
	p.life.data.cash = 500
	p.can_drive = true
	p.set_physics_process(false)
	await frames(5)
	for k in [5,7,6,4,14]:
		var base := Node3D.new()
		travel.city.add_child(base)
		base.position = Vector3(80+10*k,0.1,-80)
		var u
		if k==4:
			var food_spot := StaticBody3D.new()
			food_spot.collision_layer=2
			base.add_child(food_spot)
			u = Hos.canteen(travel,{node=base,d=8.0,w=6.0,hospitality_food_spot=food_spot},"测试医院")
		else:
			u = Hos.shop(travel,{root=base,open=true,b={title="测试"+str(k),layout=k,door=0.0,w=4.2,variant=0}})
		check(is_instance_valid(u),"接入岗位 "+str(k))
		if not is_instance_valid(u): continue
		check(u.post.info().trade=="H"+str([5,7,6,4,14].find(k)+1),"行业编号 "+str(k))
		p.global_position = base.to_global(Vector3(0,0,-5.8))
		check(u.post._refuse()=="","成年可以应聘 "+str(k))
		u.post._try()
		check(is_instance_valid(u.post.piece) and u.post.trying,"试工 "+str(k))
		if k==4: check(u.customer_spot.collision_layer==0,"员工工位让出原打饭交互")
		await complete(u)
		check(u.service.ledger.player_done==1 and u.service.ledger.served==1 and u.service.ledger.sales>0,"真实交付后营业入账 "+str(k))
		check(u.post.row().on and u.post.row().owed>0 and u.post.row().count==1,"试工计件录用 "+str(k))
		if k==4: check(u.customer_spot.collision_layer==2,"完工恢复顾客买饭")
		u.post.locker()
		check(p._avatar.duty==u.post.info().uniform and not p._avatar.look.is_empty(),"工服切换 "+str(k))
		check(u.post.duty and travel.city.at_work()==u,"上岗 "+str(k))
		await next_order(u,k==14)
		var next = u.next_piece()
		check(next!=null,"下一张实单 "+str(k))
		if not next: continue
		u.post._start(next)
		await complete(u)
		check(u.post.row().done==1 and u.post.row().count==2,"当班计件 "+str(k))
		var cash: int = p.life.data.cash
		var owed: int = u.post.row().owed
		u.post.leave()
		u.post._settle(u.post.row(true))
		check(p.life.data.cash==cash+owed and u.post.row().owed==0,"领薪不重复 "+str(k))
		u.post.locker()
		await next_order(u,false)
		next=u.next_piece()
		check(next!=null,"第三张实单 "+str(k))
		if next:u.post._start(next)
		u.unmount()
		check(not u.post.duty and u.post.piece==null and p.spare==null and u.post.row().count==2,"随时离开不奖未完成单 "+str(k))
		await frames(1)
		var again
		if k==4: again=Hos.canteen(travel,{node=base,d=8.0,w=6.0},"测试医院")
		else: again=Hos.shop(travel,{root=base,open=true,b={title="测试"+str(k),layout=k,door=0.0,w=4.2,variant=0}})
		check(again==u and again.post.row().on,"重新进店保留录用 "+str(k))
		check(again.service.ledger.player_done==2 and Ops.valid(Ops.data(p.life,false)),"重进保存营业账 "+str(k))
		p.global_position=again.room.to_global(Vector3(1.7,.02,-.5))
		var count:int=again.service.ledger.npc_done
		var sales:int=again.service.ledger.sales
		check(again.service.make_ticket(),"无人接单时生成真实顾客 "+str(k))
		for q in 320:
			again.service.tick(.2)
			if again.service.ledger.npc_done>count:break
		check(again.service.ledger.npc_done==count+1 and again.service.ledger.sales>sales,"NPC走动加工交付收银 "+str(k))
		check(again.post.row().count==2,"NPC工单不给玩家冒记计件 "+str(k))
		if k==7:
			await next_order(again,false)
			again.post.locker()
			next=again.next_piece()
			if next:
				again.post._start(next)
				var real=again.post.piece
				var old_stock:int=again.service.ledger.stock
				p.global_position=real.target.global_position+Vector3(0,-1.1,1)
				real._use()
				check(again.service.ledger.stock==old_stock-1 and real.stage==1,"玩家真实领取一次原料")
				var same_item=real.held
				again.post.leave()
				check(again.service.ticket.get("recover",false) and is_instance_valid(same_item) and again.service.station_prop==same_item,"原手中同一个实体放回交接台供同事接手")
				p.global_position=again.room.to_global(Vector3(1.7,.02,-.5))
				count=again.service.ledger.npc_done
				var recovered:=false
				for q in 320:
					again.service.tick(.2)
					if not again.service.ticket.get("recover",false) and is_instance_valid(same_item) and again.service.held==same_item:recovered=true
					if again.service.ledger.npc_done>count:break
				check(recovered,"同事从实际交接台抱起剩料")
				check(again.service.ledger.npc_done==count+1 and again.service.ledger.stock==old_stock-1,"交同事继续剩余工序不二次扣料")
				check(again.post.row().count==2,"放弃单不能领玩家计件工资")
			else:check(false,"交接测试真实工单")
		u.unmount()
		base.queue_free()
		await frames(1)
	print("餐旅测试失败数 ",failed)
	quit(1 if failed else 0)

func next_order(u,hotel_checkout:bool) -> void:
	# 在真实场景的服务组件推进实际顾客脚步，而非跳过营业账。
	p.global_position=u.room.to_global(Vector3(1.7,.02,-.5))
	if hotel_checkout:
		check(u.service.ledger.room=="入住" and u.next_piece()==null,"住客入住时不派铺床抢房")
		for i in 250:
			u.service.guest_tick(.1)
			if u.service.guest_mode=="客房":break
		travel.day_night.hour+=6
		for i in 250:
			u.service.guest_tick(.1)
			if u.service.ledger.room=="待清理":break
		check(u.service.ledger.room=="待清理","真实住客离店后才可清理")
		travel.day_night.hour=12
	else:
		for i in 250:
			u.service.guest_tick(.1)
			if not is_instance_valid(u.service.guest):break
	await process_frame

func complete(u) -> void:
	var piece = u.post.piece
	if not is_instance_valid(piece): return
	for i in piece.rows.size():
		if not is_instance_valid(u.post.piece): break
		var old: int = piece.stage
		p.global_position = piece.target.global_position+Vector3(0,-1.1,1)
		if piece.rows[i][3]=="cash":
			check(piece.choices.size()==3,"三种实物找零")
			piece._cash_pick(piece.change_due+1)
			check(piece.stage==old,"找错不能结算")
			piece._cash_pick(piece.change_due)
			check(piece.stage==old+1,"正确找零")
			continue
		if piece.is_dose(piece.rows[i][3]):
			var action:String=piece.rows[i][3]
			var required:int=piece.ticket[action]
			var correct:Node3D
			var wrong:Node3D
			check(piece.target.collision_layer==0 and piece.choices.size()==3,"实体量杯三种剂量")
			for choice in piece.choices:
				if choice.get_meta("dose")==required:correct=choice
				else:wrong=choice
			if not is_instance_valid(correct) or not is_instance_valid(wrong):
				check(false,"实际剂量实体存在");return
			wrong.use()
			check(piece.stage==old and not piece.ticket.has("measured_"+action),"错误剂量拒绝，不倒入杯中")
			correct.use()
			check(piece.stage==old+1 and piece.ticket.get("measured_"+action)==required,"正确实体计量")
			await process_frame
			continue
		check(piece.target.collision_layer==2 and piece._prompt()!="","现场互动 "+piece.step())
		if piece.rows[i][4]>0:
			piece._use()
			check(piece.stage==old,"未到火候不能取")
			piece.tick(float(piece.rows[i][4])+0.01)
		piece._use()
		check(piece.stage==old+1,"工序完成 "+str(i))
		await process_frame
	check(u.post.piece==null and p.spare==null,"完工清空双手")
