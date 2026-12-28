extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/o/data" godot --headless --path . --fixed-fps 60 --script res://工具/居民服务测试.gd
## Headless Dummy 无店铺 MultiMesh 时，按实装沿街家具/店面创建三份真实布局测试夹具。窗口模式另外用居民服务实拍.gd。
const Orders := preload("res://脚本/居民服务订单账.gd")
const Unit := preload("res://脚本/居民服务岗位.gd")
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var travel: Travel
var folk
var stream
var fails := 0
var checks := 0
var lightweight := false

# 只用于无显卡云机的低内存工序回归：真实 Player 场景、实际门店/工件脚本、
# 真实 Post/账、交互层；不创建庞大全城、山地和其它行业数据。
class MiniCity extends City:
	func _ready() -> void: pass
class MiniTravel extends Travel:
	func _ready() -> void: pass
	func _physics_process(_dt: float) -> void: pass
	func _process(_dt: float) -> void: pass
class MiniStation extends Node3D:
	var cases := {"duty":false}
	var duty := false
class MiniHUD extends Node:
	var asks = MiniAsk.new()
	var atlas = MiniAtlas.new()
	var player: Player
	func say(_words: String,_seconds := 4.0) -> void: pass
class MiniAtlas extends RefCounted:
	var places := {}
	var _city := Vector2.ZERO
class MiniAsk extends RefCounted:
	var visible := false
	var who := ""
	var act: Callable
	func ask(speaker: String,_words: String,_answers: Array,next: Callable,_near: Callable) -> void:
		who = speaker
		act = next
		visible = true
	func close() -> void: visible = false
	func key(k: Key) -> void:
		if not visible: return
		close()
		act.call([KEY_1,KEY_2,KEY_3].find(k))
class MiniGarage extends Node3D:
	var rooms := {}
	var fronts := {"g02":{}}
	var daily := {}
	func unavailable(_action: String) -> String: return ""


func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("失败 ",what)

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	lightweight = "轻量" in OS.get_cmdline_user_args()
	if lightweight:
		var terrain := Node3D.new()
		root.add_child(terrain)
		current_scene = terrain
		p = preload("res://场景/玩家.tscn").instantiate()
		terrain.add_child(p)
		travel = MiniTravel.new()
		travel.player = p
		travel.in_city = true
		travel.city = MiniCity.new()
		travel.day_night = DayNight.new()
		travel.day_night.hour = 12.0
		travel.day_night.running = false
		travel.day_night.date = DayNight.day_of(2026,10,14)
		terrain.add_child(travel.city)
		terrain.add_child(travel)
		travel.city.travel = travel
		travel.city.station = MiniStation.new()
		travel.city.firehouse = MiniStation.new()
		travel.city.add_child(travel.city.station)
		travel.city.add_child(travel.city.firehouse)
		ui = MiniHUD.new()
		ui.name = "界面"
		ui.player = p
		terrain.add_child(ui)
		stream = preload("res://脚本/沿街内景.gd").new()
		folk = preload("res://脚本/沿街店面.gd").new()
		folk.setup(travel.city,stream)
		travel.city.add_child(folk)
		folk.warm()
		stream.folk = folk
		var street := MiniGarage.new()
		terrain.add_child(street)
		var room := StaticBody3D.new()
		street.add_child(room)
		street.rooms["汽修店"] = room
		street.daily = {"world":travel}
		var u = Unit.new()
		u.install_garage(street)
		u.link(travel,ui)
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await physics_frame
		ui = current_scene.get_node("界面")
		travel = ui.travel
		p = travel.player
		ui.day_night.running = false
		ui.day_night.date = DayNight.day_of(2026,10,14)
		ui.day_night.hour = 12.0
		travel.arrange(true)
		await frames(4)
		# 工序夹具与真实城市场景并存；固定城市原点和当前流送格，不让测试的跨街瞬移清走受测门店。
		travel.set_physics_process(false)
		stream = travel.city._details.interiors
		folk = stream.folk
	folk.set_physics_process(false)
	p.life.data.cash = 500
	p.set_physics_process(false)
	var i := 0
	for q in [[9,"美发沙龙"],[13,"洗衣干洗"],[11,"手机维修"]]:
		var b := {layout=q[0],title=q[1],key=Vector3(8881+i,0,-9999),seed_id=14,index=4+i,w=4.2,variant=i%2,door=0.0,face=Transform3D(Basis.IDENTITY,Vector3(5000+i*20,0,-5000)),near=true}
		i += 1
		var room := Node3D.new()
		travel.city.add_child(room)
		room.transform = b.face
		stream.art.room(room,b,true)
		folk.open(b)
		var s: Dictionary = folk.shops[b.key]
		while s.todo: s.todo.pop_front().call()
		check(is_instance_valid(s.get("resident_work")),"真实店面自动接岗位 "+q[1])
		if not is_instance_valid(s.get("resident_work")): continue
		var u = s.resident_work
		await verify(u)
		await verify_npc(u)
		check(s.resident_work==u and u.get_parent()==s.root,"真实开间位置")
		var dept := String(u.name)
		folk.close(s)
		check(not travel.city.units.has(u),"流送卸载退单位")
		await frames(2)
		folk.open(b)
		s = folk.shops[b.key]
		while s.todo: s.todo.pop_front().call()
		u = s.resident_work
		check(String(u.name)==dept and u.post.row().on,"重新进入同店保留录用")
		folk.close(s)
		room.queue_free()
		await frames(2)
	var garage = travel.city.units.filter(func(u): return u.get_script() == preload("res://脚本/居民服务岗位.gd") and u.kind==3)
	check(garage.size()==1,"固定真实汽修店")
	if garage.size():
		await verify(garage[0])
		await verify_npc(garage[0])
	check(Orders.valid(p.life.data.trade.service_orders),"O业务独立账存档校验")
	check(Book.valid(p.life.data.trade),"行业账兼容")
	print("居民服务测试结束 ",fails,"，共 ",checks," 项断言")
	if lightweight: travel.day_night.free()
	quit(1 if fails else 0)

func verify(u) -> void:
	check(is_instance_valid(u.draw_root) and is_instance_valid(u.task_light),"岗位专属陈设及补光已挂真实单位")
	check(u.draw_root.find_children("*","MeshInstance3D",true,false).size()>=3,"门店个性化合批陈设")
	check(not u.task_light.shadow_enabled and u.task_light.omni_range<=4.2,"近距离无阴影光源限预算")
	check(u.draw_root.find_children("*","StaticBody3D",true,false).is_empty(),"纯饰面不新加过道碰撞")
	print("验证 ",u.name," ",u.kind)
	p.global_position = u.to_global(u.desk+Vector3(0,-.9,1.4))
	p.velocity = Vector3.ZERO
	u._physics_process(.28)
	check(is_instance_valid(u.light_lens) and u.light_lens.material_override.emission_enabled and u.task_light.visible,"明亮实体灯罩与近距光源一致")
	var near_pos:=p.global_position
	p.global_position += Vector3(30,0,0)
	u._physics_process(.28)
	check(not u.task_light.visible and not u.light_lens.material_override.emission_enabled,"远处只留灯罩，不点亮局部灯")
	p.global_position=near_pos
	u._physics_process(.28)
	check(u.post.hiring() and u.boss_in(),"招工营业")
	u.post.meet()
	ui.asks.key(KEY_1)
	ui.asks.key(KEY_1)
	check(u.post.trying and u.post.piece!=null,"面谈进入试工")
	if not u.post.piece: return
	await work(u)
	check(u.post.row().on and not u.post.trying,"试工完成录用")
	if u.kind==9:
		check(u.departing and is_instance_valid(u.client) and u.client.look.style=="短发","顾客剪完新发型站起出门")
		# 实际步行走出门，不把身体锁在椅子上。
		for n in 180: u._physics_process(.05)
		check(not u.departing,"顾客离店")
	u.post.locker()
	check(u.post.duty and travel.city.at_work()==u,"真实工服上岗")
	var old_count: int = u.post.row().count
	u.post._start(u.order(1))
	await work(u)
	check(u.post.row().count==old_count+1,"计一件钱")
	if u.kind==9:
		for n in 180: u._physics_process(.05)
	u.post._start(u.order(2))
	var a = u.post.piece
	if a:
		# 松手/转头不会自动干完；半路下班没有新工资。
		var sp = a.stage_spots[0]
		move_near(sp,u)
		p.target = sp
		sp.use()
		a.tick(.03)
		p.target = null
		a.tick(3.0)
		check(a.index==0,"转头停止工序")
		u.post.leave()
	check(not u.post.duty and not u.post.piece and not is_instance_valid(p.spare),"下班清理")
	check(u.post.row().count==old_count+1,"未完成不记钱")
	var owed: int = u.post.row().owed
	var cash: int = p.life.data.cash
	u.post.meet()
	check(owed>0 and p.life.data.cash==cash+owed and u.post.row().owed==0,"只结一次现金")
	u.post.meet()
	check(p.life.data.cash==cash+owed,"重复领薪不会加钱")
	u.post.locker()
	u.post._start(u.order(0))
	u.post.reset()
	check(not u.post.piece and not u.post.duty and u.chair==-1 and u.washer==-1,"读档恢复顾客/洗衣机与工服")

func verify_npc(u) -> void:
	var id := String(u.name)
	var before := Orders.read(p.life,id)
	var cash: int = p.life.data.cash
	var wage: int = u.post.row().owed
	var done: int = u.post.row().count
	p.global_position = u.to_global(u.desk+Vector3(0,-.9,1.4))
	u.npc_wait=0.0
	var saw_worker := false
	var saw_guest := false
	var saw_prop := false
	for n in 1600:
		u._physics_process(.12)
		if is_instance_valid(u.npc_guest) or is_instance_valid(u.client): saw_guest=true
		if is_instance_valid(u.npc_worker): saw_worker=true
		if is_instance_valid(u.npc_work) and u.npc_work.index>=1: saw_prop=true
		if Orders.read(p.life,id).npc>before.npc: break
		if n%100==0: await frames(1)
	var after := Orders.read(p.life,id)
	check(saw_guest and saw_worker,"NPC实体顾客和店员都到工位 "+id)
	check(saw_prop and after.npc==before.npc+1,"NPC完成同一套实体工序且仅一单 "+id)
	check(after.gross==before.gross+Orders.PRICE[u.kind][0] and after.materials==before.materials+Orders.PRICE[u.kind][1],"营业收入/耗材独立结算 "+id)
	check(p.life.data.cash==cash and u.post.row().owed==wage and u.post.row().count==done,"NPC完成不冒领玩家工资 "+id)
	for n in 300: u._physics_process(.12)
	check(Orders.read(p.life,id).npc==after.npc,"当日同店NPC不无限刷单 "+id)
	# 下一天才允许新客户；走远时取消并释放实体工位，不给虚假收入。
	travel.day_night.date+=1
	u.npc_wait=0.0
	for n in 700:
		u._physics_process(.12)
		if is_instance_valid(u.npc_work): break
		if n%100==0: await frames(1)
	if is_instance_valid(u.npc_work):
		p.global_position+=Vector3(50,0,0)
		u._physics_process(.12)
		check(not is_instance_valid(u.npc_work) and u.chair==-1 and u.washer==-1 and Orders.read(p.life,id).gross==after.gross,"自由离店取消未完工单和工位 "+id)
	else: check(false,"下一日NPC新单 "+id)
	await frames(2)

func move_near(spot: Node3D,u) -> void:
	p.global_position = spot.global_position+u.global_basis.z*.8
	p.global_position.y = u.global_position.y+.11

## 真实 RayCast/capsule 核对：扫描物件四周正常站立点，并且不落进家具碰撞。
func ray_at(spot: Node3D,u) -> bool:
	var center: Vector3 = spot.global_position+spot.get_meta("mid",Vector3.ZERO)
	var body := p.get_node("身体") as CollisionShape3D
	var cs := PhysicsShapeQueryParameters3D.new()
	cs.shape = body.shape
	cs.collision_mask = 1
	cs.exclude = [p.get_rid()]
	for r in [.8,1.1,1.45,1.8,2.1]:
		for i in 16:
			var delta := Vector3(cos(i*TAU/16)*r,0,sin(i*TAU/16)*r)
			var at := center+delta
			at.y = u.global_position.y+.13
			var local: Vector3 = u.to_local(at)
			if u.kind!=3 and (absf(local.x)>u.shop.b.w/2-.27 or local.z<-7.69 or local.z>-.2): continue
			if u.kind==3 and (absf(local.x)>5.1 or absf(local.z)>4.8): continue
			cs.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*body.position.y)
			if not p.get_world_3d().direct_space_state.intersect_shape(cs,1).is_empty(): continue
			p.global_position = at
			var d := center-p.eye()
			p.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
			p._find_target()
			if p.target==spot: return true
	return false

func work(u) -> void:
	var a = u.post.piece
	if not a or a.fail:
		check(false,"无活计")
		return
	check(a.scene.find_children("工单夹*","MeshInstance3D",true,false).size()>0,"真实编号工单夹")
	var returned := false
	var returned_cut := false
	while is_instance_valid(a) and not a.over:
		var i: int = a.index
		if a.kind==9 and i==0:
			check(is_instance_valid(a.client_cape),"顾客围布真实附着")
			await frames(2)
			var w=a.stage_spots[2]
			check(ray_at(w,u),"非当前剪刀可见可检查")
			move_near(w,u)
			w.use()
			check(a.index==0 and a.props[2].visible,"错误工具不跳工序")
		for q in a.wrong_spots:
			if q.stage!=i: continue
			await frames(2)
			check(ray_at(q.node,u),"错误物件从真实站位能核对")
			move_near(q.node,u)
			q.node.use()
			check(a.index==i,"错件拒绝且无进度")
		if a.kind==11 and i==2:
			move_near(a.spots_extra[(a.correct_screen+1)%3],u)
			a.spots_extra[(a.correct_screen+1)%3].use()
			check(a.index==2,"错屏不接受")
			await frames(2)
			check(ray_at(a.spots_extra[a.correct_screen],u),"实体备件准星可达")
			move_near(a.spots_extra[a.correct_screen],u)
			a.spots_extra[a.correct_screen].use()
			var box=a.props[2].get_child(a.correct_screen)
			check(box.visible and not box.get_node("屏件").visible,"只拿走实际备件，周转盒仍在原位")
			verify_carry(a)
			if not returned:
				a.payload.use()
				check(a.index==2 and box.get_node("屏件").visible and not is_instance_valid(p.spare),"备件放回原盒后可重取")
				returned=true
				continue
		elif a.kind==13 and i==3:
			check(a.wash_bubbles.visible,"洗衣机实际泡沫可见")
			a.tick(7.0)
			check(not a.wash_bubbles.visible,"清洗结束不继续空转效果")
		if a.over or a.index!=i: continue
		var sp = a.stage_spots[i]
		await frames(2)
		if not ray_at(sp,u):
			check(false,"%s 工序 %d 实际站立准星不可达"%[a.title,i])
			move_near(sp,u)
		p.target = sp
		p.touch_keys[KEY_E] = 1.0
		sp.use()
		if a.kind==9 and i==3 or a.kind==3 and i==0 or a.kind==11 and i==1 or a.kind==13 and i==4:
			a.tick(.3)
			var done_before:float=a.elapsed
			p.touch_keys.erase(KEY_E)
			p.target=null
			a.tick(.6)
			check(a.index==i and is_equal_approx(a.elapsed,done_before),"松手停工且已有物理进度保留")
			if a.kind==9 and i==3 and not returned_cut:
				a.payload.use()
				check(a.index==2 and a.resumes.get(3,0.0)>=done_before and a.props[2].visible,"放回剪刀不复原已经剪过的头发")
				returned_cut=true
				continue
			p.target=sp
			p.touch_keys[KEY_E]=1.0
			sp.use()
			a.tick(.05)
			check(a.elapsed>done_before,"重新操作继续原工序")
		# 检查动态表现来自有效互动过程中，而不是仅在模型树里存在。
		if a.kind==13 and i==4:
			a.tick(.7)
			check(a.steam.visible and a.fresh.scale.y<1.0,"熨烫蒸汽和布料形变")
		if a.kind==3 and i==0:
			a.tick(.5)
			check(a.car.position.y>.05 and a.jack_lift.position.y>.18,"千斤顶举升及机械臂联动")
		if a.kind==11 and i==4:
			a.tick(.4)
			check(a.screen_lamp.material_override.emission_enabled and a.panel_text.visible,"真屏幕通电进度")
		if a.kind==9 and i==1:
			a.tick(.4)
			check(a.wet_hair.visible,"润发水珠在实际操作中出现")
		a.tick(4.0)
		p.touch_keys.erase(KEY_E)
		p.target = null
		check(a.over or a.index!=i,"%s 工序 %d"%[a.title,i])
		if a.kind==9 and i==0 or a.kind==13 and i==0 or a.kind==3 and i==2:
			if not a.over:
				verify_carry(a)
				if not returned:
					a.payload.use()
					check(a.index==i and a.props[i].visible and not is_instance_valid(p.spare),"物件可放回原位重新取用")
					returned=true
					continue
		if a.kind==11 and i==1:
			check(a.screen_detached and a.old_screen.get_parent()==a.screen_scrap and a.old_screen.visible,"旧裂屏真实移入周转盒")
		if a.kind==3 and i==1:
			check(a.used_wheel.visible and a.lug_bolts.all(func(q):return q.visible),"旧轮和拆下螺帽实际保留")
		if a.kind==3 and i==3: check(not a.lug_bolts.any(func(q):return q.visible),"重新紧固后磁盘中螺帽清空")
		if a.kind==9 and i==3: check(a.clippings.all(func(q):return q.visible),"剪下发丝可见")
		if a.kind==13 and i==4: check(a.packed_band.visible,"整烫成品有真实封带")
		if a.kind==11 and i==4: check(a.screen_icons.visible,"测试成功实际显示屏图标")
		if not a.over and a.index==i: break
		if a.kind==3 and not a.over and a.index==2: check(not a.wheel.visible and a.wheel_hub.visible and a.car.position.y>.2,"千斤顶、卸下轮子、露出真实轮毂")
		if a.kind==9 and not a.over and a.index==4: check(is_instance_valid(u.client),"真人保留")
	check(a.completed,"订单完成")
	await frames(2)

func verify_carry(a) -> void:
	check(is_instance_valid(a.payload),"真实手持工件存在")
	if not is_instance_valid(a.payload): return
	p.third_person=false
	a.payload.pose_tool()
	check(p._avatar.visible and a.payload.visible,"第一人称复用工服手臂")
	p.third_person=true
	p._avatar.show()
	p._avatar.pose(p.body_yaw,0,0,false,false,true)
	a.payload.pose_tool()
	var both: bool=a.kind in [3,13]
	var wrist: Vector3=(p._avatar.hands[0].global_position+p._avatar.hands[1].global_position)/2 if both else p._avatar.hands[1].global_position
	check(a.payload.global_position.distance_to(wrist)<.14,"第三人称工件实际贴近玩家手腕")
	p.third_person=false
	a.payload.pose_tool()
