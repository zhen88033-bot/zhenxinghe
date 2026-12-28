extends SceneTree
## 九处现有柜台实际场景：玩家准星、实体业务、NPC 同事与顾客、实际经营账。
var ui
var p: Player
var u
var b
var fails := 0
var total := 0
var shot := false
var out := "C:/枕星河-Dot-F实拍/新玩法/"
func _initialize(): run.call_deferred()
func frames(n: int):
	for i in n: await physics_frame
func until(f: Callable,seconds: float) -> bool:
	for i in int(seconds*60):
		if f.call(): return true
		await physics_frame
	return f.call()
func check(ok: bool,msg: String):
	total+=1
	print("通过 " if ok else "失败 ",msg)
	if not ok: fails+=1
func put(q: Vector3):
	p.velocity=Vector3.ZERO
	p.global_position=u.to_global(q)
	await frames(4)
func aim(at: Vector3):
	var d := (at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func use_at(h: StaticBody3D) -> bool:
	var q: Vector3=u.to_local(h.global_position)
	await put(Vector3(q.x,.12,q.z+1.25))
	aim(h.get_child(0).global_position)
	await frames(5)
	if p.target!=h:
		print("      准星没有命中 ",h.prompt()," 实际 ",p.target.prompt() if p.target and p.target.has_method("prompt") else "空"," 站位 ",u.to_local(p.global_position))
		return false
	h.use()
	await frames(3)
	return true
func tap(i: int) -> bool:
	if not b.job:return false
	var ok:=await use_at(b.spots[i])
	check(ok,"%s 实物按键 %d"%[b.NAMES[u.id],i])
	return ok
func photo(title: String,eye: Vector3,look: Vector3):
	if not shot:return
	for i in 8:
		p.velocity=Vector3.ZERO
		p.global_position=u.to_global(eye)-Vector3.UP*p._cam_y
		aim(u.to_global(look))
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out+"F%d-%s.jpg"%[u.id,title],.94)
	print("实拍 ",u.id," ",title)
func run():
	shot="实拍" in OS.get_cmdline_user_args()
	if shot: DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,14)
	ui.day_night.climate=Vector4.ZERO
	ui.travel.arrange(true)
	p.life.data.enabled=false
	p.life.data.cash=1800
	await frames(25)
	var units=ui.travel.city.units.filter(func(v):return v.trade=="批零")
	check(units.size()==9,"九处独有业务")
	for v in units:
		u=v
		b=u.business
		print("—— F",u.id," ",u.name)
		ui.day_night.hour=19.0 if u.id==9 else 8.0 if u.id==1 else 12.0
		if u.id==9:u.shelter.show()
		await put(Vector3(0,.25,3.1))
		await frames(35)
		u.post.reset()
		u.post.row(true).on=true
		u.post.row(true).last=u.post.today()
		u.post.locker()
		u.post._next=0
		if u.post.piece:u.post._put_down()
		b.day=u.post.today()
		b.passed=0
		b.open_request()
		await frames(2)
		check(u.post.duty,"正式当班")
		var owed: int=u.post.row().owed
		check(await use_at(b.sign),"接客牌实体交互")
		check(b.job!=null and u.post.piece==b.job,"玩家接真实顾客单")
		if not b.job:
			u.post.reset();continue
		match u.id:
			1:
				await tap(3);check(b.n==0 and b.job!=null,"没取样不许登记")
				for i in 3:
					await tap(0)
					check(b.holding and u.carry.held,"真实样件抱起")
					var bad: bool=b.item_bad()
					if i==0:
						await tap(1 if bad else 2);check(b.n==0 and b.holding,"分错筐拒绝")
					await tap(2 if bad else 1)
					check(not u.carry.held and b.n==i+1,"实际样件归筐")
				await photo("分级验货",Vector3(0,1.68,2.48),Vector3(0,1.24,.08))
				await tap(3)
				check(b.accepted+b.isolated==3,"分级数量守恒")
			2:
				await tap(0);await tap(3);check(b.job!=null,"缺斤少份不交付")
				await tap(2);check(b.a==0,"撤回最后一份")
				for i in b.target_a(): await tap(0)
				for i in b.target_b(): await tap(1)
				await photo("实物秤盘",Vector3(.2,1.7,2.38),Vector3(.3,1.19,.08))
				await tap(3)
			3:
				await tap(0);await tap(0);check(b.scan.count(true)==1,"重复扫描不重复计价")
				await tap(3);check(not b.changed,"漏扫不进入找零")
				await tap(1);await tap(2);await tap(3)
				check(b.changed,"进入顾客付现找零")
				await tap(3);check(b.job!=null,"错误找零退回")
				var remain: int=b.change_due()
				while remain>0:
					var i:=2 if remain>=5 else 1 if remain>=2 else 0
					await tap(i);remain-=[1,2,5][i]
				await photo("收银配币",Vector3(0,1.68,2.5),Vector3(0,1.22,.08))
				await tap(3)
			4:
				await tap(3);check(b.job!=null,"没有试穿不能交货")
				for x in b.seed:await tap(0)
				for x in (b.seed+1)%3:await tap(1)
				await tap(2);check(b.measured,"顾客确认色码")
				await photo("实际试衣人台",Vector3(0,1.7,2.45),Vector3(.1,1.35,.05))
				await tap(3)
			5:
				await tap(3);check(b.job!=null,"不完整花束不交付")
				for i in b.recipe: await tap(i)
				check(b.bouquet==b.recipe,"实际花材按顺序插入")
				await photo("实物定制花束",Vector3(.22,1.72,2.45),Vector3(.17,1.26,.08))
				await tap(3)
			6:
				await tap(0);check(b.guide_started,"顾客开始同行")
				var side: int=b.guide_side()
				var sign_: float=-1 if side==0 else 1
				# 分段通过实际公共走廊；NPC 不能瞬移到目的地。
				for x in [0.0,2.0,4.0,6.0,7.3]:
					await put(Vector3(x*sign_,.12,2.25));await frames(105)
				check(await until(func(): return u.buyer.at.distance_to(b.guide_models[side].position)<1.6,5),"实际顾客跟随到正确定位柱")
				await photo("陪客导览",Vector3(7.3*sign_,1.78,4.15),Vector3(7.3*sign_,1.04,2.1))
				check(await use_at(b.guides[side]),"真实定位柱确认到达")
			7:
				await tap((b.seed+1)%3);check(u.carry.held!=null and not u.carry.held.is_empty(),"虚构封样盒真实抱起")
				await tap(3);check(b.job!=null and b.picked<0,"错误标号退回不结账")
				await tap(b.seed)
				await photo("封样追溯",Vector3(.2,1.76,2.38),Vector3(.25,1.19,.05))
				await tap(3)
			8:
				await tap(1);await tap(2);await tap(3);check(b.job!=null and not b.measured,"长度错误重新做样")
				for i in b.cut_target():await tap(1)
				await tap(2);check(b.measured,"实体刻度确认")
				await photo("量裁木样",Vector3(0,1.67,2.45),Vector3(.17,1.15,.05))
				await tap(3)
			9:
				await tap(0);await tap(0);check(b.grill[0]==1,"火候未到不能翻面")
				await tap(1);await frames(75)
				await tap(0);await tap(1);check(b.grill==[2,2],"两串分别翻面")
				await frames(75)
				await tap(0);await tap(1);check(b.grill==[3,3],"两串各自达到摆盘状态")
				await photo("模拟双面果串",Vector3(0,1.72,2.5),Vector3(0,1.15,.06))
				await tap(3)
		check(b.job==null and u.post.piece==null and b.player_passed>=1,"玩家专属业务完整完成")
		check(u.post.row().owed>owed,"实际岗位计薪")
		u.post._next=0
		u.post.leave()
		b.passed=0
		b.open_request();b.clock=7.2
		await put(Vector3(0,.25,3.6))
		var npc0: int=b.npc_passed
		if shot:
			await until(func():return b.stage=="同事处理",3)
			await frames(55)
			await photo("NPC实际服务",Vector3(0,1.78,3.0),Vector3(0,1.15,.08))
		check(await until(func():return b.npc_passed>npc0,34),"同事自主执行同一种实体业务")
		check(u.post.piece==null,"NPC 不冒领玩家岗位单")
		await photo("顾客和同事",Vector3(0,1.75,3),Vector3(0,1.25,.04))
		b.open_request()
		u.post.locker();u.post._next=0
		if u.post.piece:u.post._put_down()
		await use_at(b.sign)
		if b.job:
			u.post._put_down();check(not b.job and not u.carry.held,"主动交回未完成活，清除样货")
		u.post.leave()
		# 仍能独立执行原有班组工作单。
		b.deactivate()
		check(not b.active and u.spots[0].collision_layer==2,"原工作台重新可用")
		if u.id==2 and not shot:
			u._buy(0)
			u._shop.stock=12;u._shop.staff=true;u._shop.price=9
			b.passed=0;b.open_request();b.clock=7.2
			await put(Vector3(0,.25,3.8))
			var sale0: int=u._shop.sales
			check(await until(func():return u._shop.sales>sale0,25),"自营受雇 NPC 现场真实售出")
			check(u._shop.stock==11 and u._shop.staff_live==1,"现场账只记一件")
			u.Ledger.advance(u._shop,u.post.today()+1)
			check(u._shop.stock==7,"日结补剩余四件而非重复记现场一件")
			check(u.Ledger.valid(p.life.data.trade.retail),"新经营账有效")
			# 本测试下一个样板无需保留拥有状态。
			p.life.data.trade.retail.erase(String(u.name));u._restore()
		print("F",u.id," done, failures ",fails)
	print("批零新业务失败数 ",fails," / ",total)
	quit(0 if fails==0 else 1)
