extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/office" godot --headless --fixed-fps 60 --path . --script res://工具/楼宇岗位测试.gd
## 实际主场景、同一个 Travel/Player/Unit/行业账。Dummy 不提供楼宇 MultiMesh 数据时用同一真实写字楼脚本搭出确定性楼宇夹具。
const Folk := preload("res://脚本/户籍.gd")
const Tower := preload("res://脚本/写字楼.gd")
const Order := preload("res://脚本/楼宇工作单.gd")
const Book := preload("res://脚本/行业账.gd")
const Table := preload("res://脚本/行业表.gd")
var fails := 0
var world: Travel
var p: Player
var ui

class TestHall extends Node:
	var player: Player
	var atlas := {places={}, _city=Vector2.ZERO}
	var asks := preload("res://脚本/问答.gd").new()
	func say(_text: String, _sec := 4.0) -> void: pass
class TestCity extends City:
	func _ready() -> void: pass
class TestTravel extends Travel:
	func _ready() -> void: pass
	func _physics_process(_dt: float) -> void: pass
class TestDepartment extends Node3D:
	var cases := {duty=false}
	var duty := false

func light_setup() -> void:
	ui = TestHall.new()
	ui.name = "界面"
	root.add_child(ui)
	p = preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	ui.player = p
	ui.asks.setup(ui)
	ui.add_child(ui.asks)
	world=TestTravel.new()
	root.add_child(world)
	world.player=p
	world.in_city=true
	world.city=TestCity.new()
	root.add_child(world.city)
	world.city.travel=world
	world.city.station=TestDepartment.new()
	world.city.firehouse=TestDepartment.new()
	world.city.add_child(world.city.station)
	world.city.add_child(world.city.firehouse)
	world.day_night=DayNight.new()
	world.day_night.sunlight=DirectionalLight3D.new()
	world.day_night.starlight=DirectionalLight3D.new()
	root.add_child(world.day_night.sunlight)
	root.add_child(world.day_night.starlight)
	world.day_night.hour=10.2

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("通过 " if ok else "失败 ",label)
	if not ok: fails+=1

func frames(n: int) -> void:
	for i in n: await physics_frame

func fixture() -> Dictionary:
	var at := Vector2(175,230)
	var f := Transform3D(Basis.IDENTITY, Vector3(at.x,0,at.y))
	var chosen := 38201
	for candidate in range(38201,38301):
		var found := {}
		for floor in 38:
			for role in Order.roles(Folk.firm({seed=candidate},floor).n): found[role]=true
		if found.size() == Order.ROLES.size():
			chosen=candidate; break
	return {at=at,form=f,low={size=Vector3(36,10,34),color=Color("a6a7a7"),data=Color(2,3.7,0,0)},high={size=Vector3(33,3.7*38,31),color=Color("959d9f"),data=Color(1,3.7,0,0)},storeys=38,seed=chosen}

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("测试必须隔离存档目录")
		quit(2); return
	seed(7)
	var light := "轻量" in OS.get_cmdline_user_args()
	if light: light_setup()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await frames(6)
		ui = current_scene.get_node("界面")
		world = ui.travel
		p = world.player
		world.day_night.running = false
		world.day_night.hour = 10.2
		world.arrange(true)
	p.set_physics_process(false)
	p.life.data.enabled = true
	p.life.data.cash = 500
	p.can_drive = true
	await frames(4)
	var towers := [] if light else Folk.around(world.city,Vector2.ZERO,2000,"towers")
	var layout := fixture()
	if not towers.is_empty():
		for t: Dictionary in towers:
			if t.storeys>=20 and t.high.size.x>=28 and t.high.size.z>=27:
				layout=t; break
	else: print("Headless Dummy：使用真实写字楼脚本构建确定性楼宇夹具")
	var tower := Tower.new()
	tower.setup(layout,world.city)
	world.city.add_child(tower)
	var visited := {}
	for floor in layout.storeys:
		var firm := Folk.firm(layout,floor)
		var roles := Order.roles(firm.n)
		if roles.is_empty() or roles.all(func(r): return visited.has(r)): continue
		tower.furnish(floor)
		while not tower._later.is_empty(): tower._process(0)
		await frames(2)
		for u in tower.office_jobs:
			if visited.has(u.role): continue
			visited[u.role] = String(u.name)
			p.global_position = u.to_global(Vector3(0,.05,1.05))
			p.velocity = Vector3.ZERO
			await frames(2)
			check(world.city.units.has(u),u.role+" 已挂进城市岗位")
			check(is_instance_valid(u._detail_mesh) and u._detail_mesh.mesh != null and u._equipment_screens.size()==3,u.role+" 精细机具、材质网格、设备铭牌")
			check(not u._selection.visible and not u._signal.visible,u.role+" 空闲时没有虚假工作状态")
			check(u.buttons.size()==(7 if u.role in ["通信维护员","机房技术员"] else 6) and is_instance_valid(u.chief.actor),u.role+" 实体控制及领班")
			check(not u.post._refuse().length(),u.role+" 成人可申请")
			var post = u.post
			p.can_drive=false
			check(not post._refuse().is_empty(),u.role+" 未成年不能应聘")
			p.can_drive=true
			world.day_night.hour=21
			check(u.trial()==null,u.role+" 闭店不能开始试工")
			world.day_night.hour=10.2
			post.meet()
			ui.asks.key(KEY_2)
			ui.asks.key(KEY_1)
			var piece = post.piece
			check(piece!=null,u.role+" 开始试工")
			if not piece: continue
			u.buttons[5].use()
			check(post.piece==piece and not post.row().on,u.role+" 禁止未验收交付")
			u.buttons[0].use()
			check(piece.stage==1,u.role+" 读取工单")
			check(u._signal.visible and not u._selection.visible,u.role+" 工单到达时状态灯启动")
			u.buttons[1+(piece.correct+1)%3].use()
			check(u._selection.visible and is_equal_approx(u._selection.position.x,-.58+piece.option*.43),u.role+" 选择后真实设备指示定位")
			if piece.needs_part():
				u.buttons[4].use()
				check(piece.stage==2 and not piece.tested,u.role+" 未换件不能检测")
				u.buttons[6].use()
				check(piece.replaced and not u.spare_part.visible,u.role+" 换件后备用件消耗显示")
			u.buttons[4].use()
			check(piece.stage==1 and not piece.tested,u.role+" 拒绝错误实物/数据")
			u.buttons[1+piece.correct].use()
			if piece.needs_part(): u.buttons[6].use()
			u.buttons[4].use()
			check(piece.stage==3 and piece.tested,u.role+" 正确核验")
			check(u._selection.visible and u._signal.visible,u.role+" 通过后保留真实设备反馈")
			u.buttons[5].use()
			check(post.row().on and post.row().owed>0 and post.piece==null,u.role+" 试工记一次工资")
			check(not u._signal.visible and not u._selection.visible,u.role+" 交付后清空物理指示")
			var pay: int = post.row().owed
			u.buttons[5].use()
			check(post.row().owed==pay,u.role+" 重复点击不重付")
			post.locker()
			check(post.duty and world.city.at_work()==u,u.role+" 工服和在岗")
			for i in 3:
				var job = u.next_piece()
				var expected: int = Table.pay(u.role, job.minutes,post.row().count)
				var before: int = post.row().owed
				post._start(job)
				u.buttons[0].use()
				u.buttons[job.correct+1].use()
				if job.needs_part(): u.buttons[6].use()
				u.buttons[4].use()
				u.buttons[5].use()
				check(post.row().owed==before+expected,u.role+" 正式计件工资符合岗位表，无无条件补贴")
			post._start(u.next_piece())
			u.buttons[0].use()
			post.leave()
			check(not post.duty and post.piece==null and post.row().owed>=pay,u.role+" 中途离开保留已赚工资")
			var money: int = p.life.data.cash
			var due: int = post.row().owed
			post.meet()
			check(p.life.data.cash==money+due and post.row().owed==0,u.role+" 当面结薪")
			# 实际物理射线对准每个控制，从工作台前走道能接到，而非隔墙/穿桌。
			for b: StaticBody3D in u.buttons:
				var shape := b.get_child(0) as CollisionShape3D
				var aim: Vector3 = shape.global_position
				var from: Vector3 = u.to_global(Vector3(b.position.x,1.58,.8))
				var ray := PhysicsRayQueryParameters3D.create(from,aim,3,[p.get_rid()])
				var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
				check(hit.get("collider")==b,u.role+" 可从走道准星对准实体控制 %d"%u.buttons.find(b))
		# 重新上岗、离开这一层，检查 city.units 无僵尸和工服归还。
		if not tower.office_jobs.is_empty():
			var u = tower.office_jobs[0]
			if u.post.row().on:
				p.global_position=u.to_global(Vector3(0,.05,1.15))
				u.post.locker()
			var old: Array = tower.office_jobs.duplicate()
			tower.furnish(-1)
			check(old.all(func(unit): return not world.city.units.has(unit)),"流式楼层卸载自动注销岗位")
			check(world.city.at_work()==null,"离开楼层自动脱掉工服")
			check(not Order.saved_place(String(old[0].name)).is_empty(),"楼层卸载后可从工资账恢复楼址")
			if not light:
				var records: Array = ui.phone._office_records()
				check(records.any(func(rec): return rec.title==String(old[0].name)),"卸载后手机仍列在职楼址")
		if visited.size()==Order.ROLES.size(): break
	check(visited.size()==Order.ROLES.size(),"8 个不同岗位均有实体工作台")
	check(Book.valid(p.life.data.trade),"工资账存档结构有效")
	check(Order.saved_place("不是办公岗位").is_empty(),"不误识别其他岗位账")
	tower.close_jobs()
	tower.queue_free()
	await frames(1)
	print("楼宇岗位失败数 ",fails)
	quit(1 if fails else 0)
