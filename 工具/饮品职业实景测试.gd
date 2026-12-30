extends "res://工具/餐旅营业实景测试.gd"
## 使用原城地图中的营业饮品店、真实准星和 E 键。DREAM_TEST=1 隔离 data。
const Beverage:=preload("res://脚本/餐旅活计.gd")
const Rank:=preload("res://脚本/岗位资历.gd")
const Hos:=preload("res://脚本/餐旅岗位.gd")

func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	seed(7)
	var combinations:Dictionary={}
	for serial in range(1,10):
		var dose:=Beverage.drink_order(serial)
		check(dose.sugar in [0,1,2] and dose.milk in [1,2,3],"合法订单剂量 "+str(serial))
		combinations[Vector2i(dose.sugar,dose.milk)]=true
	check(combinations.size()==9,"九种不同糖奶组合")
	check(Beverage.rows_for(6,"咖啡店")[5][2]=="咖啡" and Beverage.rows_for(6,"奶茶店")[5][2]=="奶茶","咖啡和奶茶保持原本不同的出杯")
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	ui=current_scene.get_node("界面");travel=ui.travel;p=travel.player
	ui.day_night.running=false;travel.arrange(true);ui.day_night.hour=12
	p.life.data.enabled=true;p.life.data.cash=500;p.can_drive=true
	p.set_physics_process(false)
	stream=travel.city._details.interiors;folk=stream.folk
	# headless 若读不到烘焙 MultiMesh 店面，显式选择模板测试而不是冒充自然地图。
	if "模板" in OS.get_cmdline_user_args():
		var base:=Node3D.new();base.name="测试用饮品店原版模板";travel.city.add_child(base)
		base.position=Vector3(130,.1,-80)
		var b:Dictionary={title="咖啡烘焙",layout=6,door=0.0,w=4.2,variant=0}
		stream.art.room(base,b,true)
		var u=Hos.shop(travel,{root=base,open=true,b=b})
		check(is_instance_valid(u) and is_instance_valid(b.get("furniture")),"主世界中挂载原游戏饮品店模板及原家具碰撞")
		if is_instance_valid(u):
			p.global_position=base.to_global(Vector3(0,.13,-2.1));await frames(8)
			await operation(u)
		print("BEVERAGE WORLD TEMPLATE ",assertions," assertions; ",failed," failed (原模板夹具，非自然地图流送)")
		quit(0 if failed==0 else 1);return
	var spots:Array[Vector3]=[Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list:=travel.city.places.filter(func(q):return q.k==kind)
		list.sort_custom(func(a,b):return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,3):spots.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	for at in spots:
		# 流送由真实 Player 位置驱动，不能只调用远处 follow() 一次就立刻读。
		p.global_position=travel.city.to_global(at+Vector3.UP*.15)
		p.velocity=Vector3.ZERO;travel._surround(true)
		for i in 24:
			travel.city.follow(p.global_position)
			await physics_frame
		print("现场近景 ",at," live=",travel.city._details.live.size()," cells=",travel.city._details.cells.size())
		for cell in travel.city._details.live.values():
			if not cell or not cell.has_meta("bays"):continue
			for b in cell.get_meta("bays"):
				if b.layout==6 and stream.business(b.seed_id,b.index,12):
					check(true,"真实地图营业饮品店 "+String(b.title))
					await visit(6,b.face)
					print("BEVERAGE REAL WORLD ",assertions," assertions; ",failed," failed")
					quit(0 if failed==0 else 1);return
	check(false,"找到实际营业饮品店")
	quit(1)

## 尝试同一实体周围可操作的几个方向，准星必须实际命中该碰撞体才允许按 E。
func hit(u,h:StaticBody3D,label:String)->bool:
	if not is_instance_valid(h):check(false,label+" 实体不存在");return false
	for radius in [1.20,1.65,2.1]:
		for i in [2,1,3,0,4,7,5,6]:
			var a:=float(i)*TAU/8
			var local:Vector3=u.room.to_local(h.global_position)+Vector3(cos(a)*radius,0,sin(a)*radius)
			local.y=.12
			p.global_position=u.room.to_global(local);p.velocity=Vector3.ZERO
			await frames(2)
			var to:Vector3=h.to_global(h.get_meta("mid",Vector3.UP*.07))
			aim(to);await frames(2);p._find_target()
			if p.target==h:
				check(true,label+" 实际准星可达")
				press();await frames(3);return true
	print("MISS ",label," ",p.target," ",p.ray.get_collider()," pos ",p.global_position," at ",h.global_position)
	check(false,label+" 实际准星未命中")
	return false

func wait_player(u)->bool:
	p.global_position=u.room.to_global(Vector3(1.6,.12,-.35))
	for i in 650:
		if u.service.can_player():return true
		u.service.tick(.20)
		if i%15==0:await physics_frame
	return false

func measure(u,piece,wrong_too:=true)->bool:
	var action:String=piece.rows[piece.stage][3]
	var amount:int=piece.ticket[action]
	var old:int=piece.stage
	var stock:int=u.service.ledger.stock
	var cup:Node3D=piece.held
	var correct:StaticBody3D
	var wrong:StaticBody3D
	check(piece.choices.size()==3 and piece.target.collision_layer==0,"三个实际量杯，中央工位不能跳过计量")
	for choice in piece.choices:
		if choice.get_meta("dose")==amount:correct=choice
		else:wrong=choice
	if wrong_too:
		if not await hit(u,wrong,"错误"+action):return false
		check(piece.stage==old and piece.ticket.get("measured_"+action,-1)==-1,"错量不推进、不记剂量")
	if not await hit(u,correct,"正确"+action):return false
	check(piece.stage==old+1 and piece.ticket.get("measured_"+action,-1)==amount,"订单剂量准确记录")
	check(is_instance_valid(cup) and piece.held==cup and u.kit.thing==cup and u.service.ledger.stock==stock,"始终同一实际杯，不额外扣材料")
	return piece.stage==old+1

func operation(u)->void:
	var s=u.service
	if not await wait_player(u):check(false,"真实顾客可接单");return
	var count:int=u.post.row().count
	var cash:int=p.life.data.cash
	var stock:int=s.ledger.stock
	var sales:int=s.ledger.sales
	u.post._try()
	if not is_instance_valid(u.post.piece):check(false,"真实饮品店试工");return
	var piece=u.post.piece
	var ticket:Dictionary=piece.ticket
	check(ticket.item.contains("糖") and ticket.item.contains("奶"),"顾客订单明确糖奶量")
	for i in piece.rows.size():
		if not is_instance_valid(u.post.piece):break
		var old:int=piece.stage
		var action:String=piece.rows[old][3]
		if Beverage.is_dose(action):
			if not await measure(u,piece):return
			continue
		var delay:float=piece.rows[old][4]
		if delay>0:
			if not await hit(u,piece.target,"未到等待时间取杯"):return
			check(piece.stage==old,"未到时间不能取杯")
			# 真游戏工位会随物理帧计时；不直接设置 stage 或营业流水。
			await frames(ceili(delay*60)+6)
		if not await hit(u,piece.target,piece.rows[old][0]):return
		if is_instance_valid(u.post.piece):check(piece.stage==old+1,"实体操作推进工序")
	check(u.post.piece==null and p.spare==null,"完成后释放杯子和职业工位")
	check(s.ledger.stock==stock-1 and s.ledger.sales==sales+int(ticket.price) and ticket.paid and ticket.done,"原料扣一次、实际交付收银一次")
	check(u.post.row().on and u.post.row().count==count+1 and p.life.data.cash==cash,"试工录用，计件记账而非直接加钱")
	var before_npc:int=s.ledger.npc_done
	var before_count:int=u.post.row().count
	u.post.locker()
	if not await wait_player(u):check(false,"真实新饮品订单");return
	u.post._start(u.next_piece());piece=u.post.piece
	if not is_instance_valid(piece):check(false,"上岗接单");return
	stock=s.ledger.stock;sales=s.ledger.sales
	if not await hit(u,piece.target,"取第二个空杯"):return
	if not await measure(u,piece,false):return
	var same:Node3D=piece.held
	var q:Dictionary=piece.ticket
	var sugar:int=q.measured_sugar
	u.post.leave()
	var wages:int=u.post.row().owed
	check(q.stage==2 and q.measured_sugar==sugar and s.station_prop==same and s.ticket.get("recover",false),"量糖后离岗，同一杯放回取料台且保留配方")
	p.global_position=u.room.to_global(Vector3(1.7,.12,-.3))
	var recovered:=false
	for i in 480:
		s.tick(.2)
		if is_instance_valid(same) and s.held==same and same.get_parent()==s.worker:recovered=true
		if s.ledger.npc_done>before_npc:break
		if i%15==0:await physics_frame
	check(recovered,"同事真实走动接过原杯")
	check(s.ledger.npc_done==before_npc+1 and q.measured_sugar==sugar and q.measured_milk==q.milk and q.done,"同事接剩余奶量并完成相同订单")
	check(s.ledger.stock==stock-1 and s.ledger.sales==sales+int(q.price),"交接不重复扣库存或收钱")
	check(u.post.row().count==before_count and u.post.row().owed==wages,"同事订单不冒领玩家工钱")
	var before_pay:int=s.ledger.wages
	u.post._settle(u.post.row(true))
	check(p.life.data.cash==cash+wages and s.ledger.wages==before_pay+wages,"真实原岗位工资一次结算")
	u.post._settle(u.post.row(true))
	check(p.life.data.cash==cash+wages and s.ledger.wages==before_pay+wages,"重复领薪不加钱")
	check(HBook.valid(HBook.data(p.life,false)),"旧存档兼容的营业账守恒")
