extends SceneTree
## DREAM_TEST=1 godot --headless --fixed-fps 60 --script res://工具/文体公服补位测试.gd [-- fixture]
const Unit := preload("res://脚本/文体公服补位.gd")
const Cross := preload("res://脚本/路口.gd")
var fails := 0
var passes := 0
var p: Player
var ui
var travel: Travel
var fixture := false
var clock: DayNight

class MockAtlas:
	var places := {}
	var _city := Vector2.ZERO
class MockAsk:
	var visible := false
	var who := ""
class MockPhone:
	var photos := []
class MockUI:
	var atlas := MockAtlas.new()
	var asks := MockAsk.new()
	var phone := MockPhone.new()
	func say(_s: String,_sec: float = 4) -> void: pass
class MockFlow:
	var cross := Cross.new()

func _initialize() -> void: run.call_deferred()
func check(ok: bool,label: String) -> void:
	if ok:
		passes += 1
		print("通过 ",label)
	else:
		fails += 1
		push_error("失败 "+label)

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func use_spot(u, i: int) -> void:
	var sp: Node3D = u.spots[i]
	var point := sp.global_position+Vector3.UP*.30
	var ok := false
	for n in [Vector3(0,0,1.1),Vector3(.28,0,.8),Vector3(-.28,0,.8),Vector3(0,0,.65)]:
		p.velocity = Vector3.ZERO
		p.global_position = point+u.global_basis*n-Vector3.UP*1.22
		await frames(2)
		aim(point)
		await frames(3)
		p._find_target()
		if p.target==sp:
			ok = true
			break
	if not ok:
		var hit = p.ray.get_collider()
		print("射线碰到 ",p.target," 原目标 ",sp," 碰撞 ",hit," 路径 ",hit.get_path() if hit is Node else "")
	check(ok,"%s · 实体射线%d"%[u.name,i])
	if ok: p.target.use()
	else: sp.use()

func run() -> void:
	fixture = "fixture" in OS.get_cmdline_user_args()
	var units: Array = []
	var court
	if fixture:
		var ground := StaticBody3D.new()
		root.add_child(ground)
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(170,.2,20)
		c.shape = b
		c.position = Vector3(60,-.1,0)
		ground.add_child(c)
		p = load("res://场景/玩家.tscn").instantiate()
		root.add_child(p)
		p.set_physics_process(false)
		travel = Travel.new()
		clock = DayNight.new()
		clock.hour = 11
		travel.player = p
		travel.day_night = clock
		travel.in_city = true
		ui = MockUI.new()
		for i in 8:
			var u := Unit.new()
			u.configure(i)
			root.add_child(u)
			u.position.x = 16*i
			u.world = travel
			u.player = p
			u.hud = ui
			u.set_physics_process(false)
			if i==7:
				court = u
			else:
				u.link_post(Unit.JOBS[i],travel,ui)
				u.post.set_physics_process(false)
				units.append(u)
			if i==5:
				u.traffic = MockFlow.new()
				u.junction = Cross.Junction.new()
				u.junction.shift = 0.0
			u.build()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await physics_frame
		ui = current_scene.get_node("界面")
		p = ui.player
		travel = ui.travel
		clock = ui.day_night
		clock.running = false
		clock.hour = 11
		travel.arrange(true)
		await frames(30)
		units = travel.city.units.filter(func(u): return u is Unit)
		court = travel.city.get_node_or_null(Unit.NAMES[7])
	check(units.size()==7,"七处实体岗位")
	check(court!=null and court.seat_sign!=null and court.post==null,"法院仅旁听，没有岗位")
	if court:
		check(court.get_node_or_null("旁听法庭")!=null,"真实法庭房间有入口")
	for u in units:
		if "S3" in OS.get_cmdline_user_args() and u.id!=5: continue
		p.global_position = u.to_global(Vector3(0,.1,2.7))
		await frames(4)
		check(u.spots.size()==3 and u.props.size()==3,"实体设施 "+String(u.name))
		check(u.post.info().trade in ["R1","R3","R4","R6","R7","S3","S5"],"行业代码")
		var before: int = u.post.row().owed
		u.post._try()
		check(u.post.trying and u.post.piece!=null,"现场试工")
		if not u.post.piece: continue
		u.spots[2].use()
		check(u.phase==0,"不能跳过前两步")
		if u.id==5:
			check(u.junction!=null,"真实十字路口")
			if u.junction and not fixture:
				# 测试固定在直行绿灯相位；只改测试时钟。
				u.traffic.cross.elapsed = fposmod(-u.junction.shift+1.0,80.0 if u.junction.big else 48.0)
		await use_spot(u,0)
		check(u.phase==1 and p.spare==u.token_spot,"领取工作物")
		if p.spare!=u.token_spot:
			u.post._abandon()
			continue
		u.token_spot.use()
		check(p.spare==null and u.token_spot.collision_layer==2,"物件自由放下")
		u.token_spot.use()
		check(p.spare==u.token_spot,"物件重新捡起")
		await use_spot(u,1)
		if u.animation>0:
			check(u.phase==1,"等待真实设备确认")
			if u.id==5:
				check(u.traffic.cross.light(u.junction,u.junction.hand)[0]==2,"新方向先保持红灯")
				if fixture: u.traffic.cross.elapsed+=6.0
			if fixture: u.work_tick(6.0)
			else: await frames(ceili(u.animation*60)+8)
		check(u.phase==2,"第二步确认")
		if u.id==5:
			check(u.traffic.cross.light(u.junction,u.junction.hand)[0]==0 and u.traffic.cross.light(u.junction,1-u.junction.hand)[0]==2,"实车共享信号放行一组、另一组红灯")
		await use_spot(u,2)
		if u.animation>0:
			if fixture: u.work_tick(6.0)
			else: await frames(ceili(u.animation*60)+8)
		check(u.post.piece==null and p.spare==null and u.post.row().owed>before and u.post.row().on,"完工记薪并释放物件")
		if u.id==5:
			check(not u.traffic_active and not u.junction.has_meta("玩家协勤"),"信号交还自动控制")
			check(u.traffic.cross.light(u.junction,0)[0]==2 and u.traffic.cross.light(u.junction,1)[0]==2,"交还时全红清场")
		u.post._start(u.trial())
		u.post._abandon()
		check(u.post.piece==null and p.spare==null,"玩家可随时离开")
	print("总计 %d 项通过，%d 项失败"%[passes,fails])
	if fixture:
		travel.free()
		clock.free()
	quit(fails)
