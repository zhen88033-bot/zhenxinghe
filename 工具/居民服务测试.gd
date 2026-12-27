extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/o/data" godot --headless --path . --fixed-fps 60 --script res://工具/居民服务测试.gd
## Headless Dummy 无店铺 MultiMesh 时，按实装沿街家具/店面创建三份真实布局测试夹具。窗口模式另外用居民服务实拍.gd。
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
	var garage = travel.city.units.filter(func(u): return u.trade=="居民服务" and u.kind==3)
	check(garage.size()==1,"固定真实汽修店")
	if garage.size(): await verify(garage[0])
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
	while is_instance_valid(a) and not a.over:
		var i: int = a.index
		if a.kind==11 and i==2:
			move_near(a.spots_extra[(a.correct_screen+1)%3],u)
			a.spots_extra[(a.correct_screen+1)%3].use()
			check(a.index==2,"错屏不接受")
			await frames(2)
			check(ray_at(a.spots_extra[a.correct_screen],u),"实体备件准星可达")
			move_near(a.spots_extra[a.correct_screen],u)
			a.spots_extra[a.correct_screen].use()
		elif a.kind==13 and i==3:
			a.tick(7.0)
		if a.over or a.index!=i: continue
		var sp = a.stage_spots[i]
		await frames(2)
		if not ray_at(sp,u):
			check(false,"%s 工序 %d 实际站立准星不可达"%[a.title,i])
			move_near(sp,u)
		p.target = sp
		p.touch_keys[KEY_E] = 1.0
		sp.use()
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
		if not a.over and a.index==i: break
		if a.kind==3 and not a.over and a.index==2: check(not a.wheel.visible and a.wheel_hub.visible and a.car.position.y>.2,"千斤顶、卸下轮子、露出真实轮毂")
		if a.kind==9 and not a.over and a.index==4: check(is_instance_valid(u.client),"真人保留")
	check(a.completed,"订单完成")
	await frames(2)
