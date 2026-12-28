extends "res://工具/餐旅测试.gd"
const Rank:=preload("res://脚本/岗位资历.gd")
const WorkBook:=preload("res://脚本/行业账.gd")
## 店面真实工作台、通过实体操作完成工单，主管当面申请及交接考核。
func shot_rank(title: String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 6: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/service-stage-shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/service-stage-shots/"+title+".jpg",.94)
# H 经营循环新增真实顾客离店、同事接单和低库存补货；等待实际物件状态，而非造假订单。
func wait_order(u)->bool:
	await next_order(u,false)
	p.global_position=u.room.to_global(Vector3(1.7,.02,-.5))
	for i in 750:
		if u.service.can_player():return true
		u.service.tick(.2)
		if i%25==0:await process_frame
	return false
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");travel=ui.travel;p=travel.player
	ui.day_night.running=false;ui.day_night.hour=12
	travel.arrange(true);p.life.data.enabled=true;p.life.data.cash=500;p.can_drive=true;p.set_physics_process(false)
	var base:=Node3D.new();travel.city.add_child(base);base.position=Vector3(130,0.1,-80)
	var u=Hos.shop(travel,{root=base,open=true,b={title="资历验收早点铺",layout=5,door=0.0,w=4.2,variant=0}})
	if not is_instance_valid(u):quit(1);return
	await frames(4)
	p.global_position=base.to_global(u.positions.boss)+Vector3(0,-1,1)
	u.post._try();await complete(u)
	check(u.post.row().on and Rank.data(u.post.row()).pieces==1,"真实试工录用计入资历")
	var start: int=ui.day_night.date
	for day in 3:
		ui.day_night.date=start+day;ui.day_night.hour=12
		p.global_position=base.to_global(u.positions.boss)+Vector3(0,-1,1)
		u.post.locker()
		check(u.post.duty,"实际换装上岗第%d天"%day)
		for i in (2 if day==0 else 3):
			if not await wait_order(u):check(false,"等待真实新工单及补货");quit(1);return
			u.post._start(u.next_piece());await complete(u)
		u.post.leave()
		p.global_position=base.to_global(u.positions.boss)+Vector3(0,-1,1)
		var before_wages:int=u.service.ledger.wages
		var owed:int=u.post.row().owed
		u.post._settle(u.post.row(true))
		check(u.service.ledger.wages==before_wages+owed,"实际支付的岗位工资记入店铺营业账且只一次")
	var r: Dictionary=u.post.row(true)
	check(Rank.data(r).days==3 and Rank.data(r).pieces==9 and Rank.eligible(r),"实际三个日期完成九件才有资格")
	u.post.meet()
	check(ui.asks.visible and ui.asks.options[0]=="申请考核","实体红牌主管当面评定")
	await shot_rank("主管现场申请考核")
	ui.asks.key(KEY_1)
	check(Rank.next_assessment(r)==1,"接受考核")
	u.post.locker()
	if not await wait_order(u):check(false,"等待真实考核工单");quit(1);return
	u.post._start(u.next_piece())
	check(u.post._assessment==1,"真实工单被派为考核")
	await shot_rank("接到实体考核工单")
	u.post.leave()
	check(Rank.data(r).proof==0 and not Rank.ready(r) and u.post.piece==null,"中途离开没有考核成绩")
	p.global_position=u.room.to_global(Vector3(1.7,.02,-.5))
	var prev_npc:int=u.service.ledger.npc_done
	for i in 750:
		u.service.tick(.2)
		if u.service.ledger.npc_done>prev_npc:break
		if i%25==0:await process_frame
	check(u.service.ledger.npc_done==prev_npc+1 and Rank.data(r).proof==0,"同事真实接手剩余工单不算玩家考核")
	u.post.locker()
	if not await wait_order(u):check(false,"等待新的真实考核工单");quit(1);return
	u.post._start(u.next_piece());await complete(u)
	check(Rank.ready(r) and Rank.data(r).rank==0,"实际完工后仍需本人交接")
	u.post.leave();p.global_position=base.to_global(u.positions.boss)+Vector3(0,-1,1)
	u.post._settle(r);u.post.meet()
	check(ui.asks.visible and ui.asks.options[0]=="当面交接考核","主管接收考核工单")
	await shot_rank("考核结果当面交接")
	ui.asks.key(KEY_1)
	check(Rank.data(r).rank==1 and is_equal_approx(Rank.multiplier(r),1.1),"真实交接评定熟练岗")
	check(WorkBook.valid(p.life.data.trade),"职业资历纳入原存档验证")
	u.unmount();base.queue_free();await frames(1)
	print("QUALIFICATION WORLD failures ",failed)
	quit(0 if failed==0 else 1)
