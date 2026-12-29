extends SceneTree
## 车里的东西对得准、按得动，指针挡把跟着车走。APPDATA 隔离到 .godot/test/ 后，用 --headless --fixed-fps 60 运行。
const CARS := {"轿车":"","出租":"","越野":"","两厢":"","面包":"","货车":"","警车":"","消防车":"","皮卡":"旷野/东院外皮卡","跑车":"旷野/东院外跑车","流星":"旷野/东院外流星","逐日":"旷野/东院外逐日","破晓":"旷野/东院外破晓"}
var failures := 0
var p: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func press(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	p._unhandled_input(e)

func aim(at: Vector3) -> void:
	p._slip = Vector3.ZERO
	p._swing = Vector2.ZERO
	p.global_position = p.riding.eye()-Vector3.UP*p._cam_y
	p._look(0.016)
	var v := (at-p.cam.global_position).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	p._look(0.016)
	p._find_target()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	var flow = travel.get_node("街上")
	flow.set_physics_process(false)
	for a in flow.cars+flow.riders+flow.people:
		flow._drop(a)
		if a.shell: a.shell.collision_layer = 0
	for person in flow.neighborhood.residents: person.retire()
	p = travel.player
	p.third_person = false
	p.set_physics_process(false)
	travel.day_night.running = false
	travel.day_night.hour = 11
	await frames(3)
	var only := OS.get_cmdline_user_args()
	var spare: Transform3D = current_scene.get_node(CARS["跑车"]).global_transform
	if only!=PackedStringArray(["跑车"]): current_scene.get_node(CARS["跑车"]).global_position += Vector3(0,0,400)   # 街车和特种车轮流用跑车的车位
	for title: String in CARS:
		if only.size() and not title in only: continue
		var v: DriveVehicle
		if CARS[title]:
			v = current_scene.get_node(CARS[title])
			if title=="跑车": v.global_transform = spare
		else:   # 街上借的、派出所和消防站的，摆到跑车旁边的空地上
			v = load("res://脚本/%s.gd"%title).make() if title in ["警车","消防车"] else load("res://脚本/街车驾驶.gd").of(title)
			travel.wild.add_child(v)
			v.global_transform = spare
			v.set_terrain(travel.get_node("../村子/地面/碰撞"),travel.wild.get_node("碰撞"),travel.wild.get_node("公路碰撞"))
			await physics_frame
			await physics_frame
		var parking := v.transform
		var c = v.cabin
		check(c!=null,title+"有内饰")
		if c==null: continue
		check(not c.is_processing(),title+"没人坐时不费事")
		v.use()
		check(p.riding==v and c.is_processing(),title+"上车")
		await frames(3)
		# 每样东西坐着都对得准、按下去有反应
		for s in c.spots:
			if s.kind.begins_with("换座"): continue
			if s.kind.begins_with("开门") or s.kind=="警灯":   # 按了就下车、拉响警笛，单独查
				aim(s.global_position)
				check(p.target and p.target.get("kind")==s.kind,"%s 对准%s"%[title,s.kind])
				continue
			aim(s.global_position)
			var got: String = p.target.kind if p.target and p.target.get("kind") else "空"
			check(got==s.kind,"%s 对准%s，得到%s"%[title,s.kind,got])
			if got!=s.kind: continue
			var before: String = p.target.prompt()
			press(KEY_E)
			check(p.riding==v,title+" 对着%s按 E 不下车"%s.kind)
			if s.kind!="喇叭": check(c.prompt_of(s.kind)!=before,"%s %s按了有变化"%[title,s.kind])
		await frames(150)
		for k in c.open: check(c.open[k] and is_equal_approx(c._at[k],1),title+k+"打开到位")
		check(c.station==1 and c._radio.playing,title+"收音机响着")
		check(c._dome_light.visible,title+"顶灯亮着")
		if c.open.has("车窗左"):
			check(c._parts["车窗左"].position.y< -0.5 and is_equal_approx(v.muffle,0),"车窗摇到底，听得见外头")
		# 往前看不会挡着下车
		p.look_to(v.yaw(),0.0)
		p._look(0.016)
		p._find_target()
		check(p.target==null,title+"平视前方不对着东西")
		# 换座
		if c.has_node("换座右"):
			aim(c.get_node("换座右").global_position)
			check(p.target and p.target.kind=="换座右",title+"对准副驾")
			press(KEY_E)
			check(c.aside,title+"坐到副驾")
			var at := v.global_position
			for i in 60: p._ride_move(1,0,false,1.0/60)
			check(v.global_position.distance_to(at)<0.05,title+"在副驾开不了车")
			aim(c.get_node("换座左").global_position)
			check(p.target and p.target.kind=="换座左",title+"对准驾驶位")
			press(KEY_E)
			check(not c.aside,title+"坐回驾驶位")
		# 开起来，指针和挡把跟着动
		var gears := {}
		for i in (90 if CARS[title] else 150):
			p._ride_move(1,0.25 if title=="流星" else 0.0,false,1.0/60)
			c._process(1.0/60)
			gears[c.gear] = true
		check(v.speed>3,title+"开得动 %.1f"%v.speed)
		check(gears.size()>=2 or title=="皮卡","%s换过挡 %s"%[title,gears.keys()])
		if c._parts.has("针_车速"): check(c._parts["针_车速"].rotation.x> -0.5*c.SWEEP+0.05,title+"车速表动了")
		check(not c._parts["盘"].is_visible_in_tree()==false,title+"看得见方向盘")
		# 行驶中不能换座
		if c.has_node("换座右"):
			c.operate("换座右")
			check(not c.aside,title+"行驶中不能换座")
		for i in 400:
			p._ride_move(0,0,true,1.0/60)
			if v.speed==0: break
		# 坐在副驾下车，下回上车还在驾驶位
		if c.has_node("换座右"): c.operate("换座右")
		var side: float = v.get_node("车架/眼睛").position.z
		p.look_to(v.yaw(),0.0)
		p._look(0.016)
		p._find_target()
		press(KEY_E)
		check(p.riding==null,title+"下车")
		check(not c.is_processing() and c.station==0 and not c._radio.playing and not c._dome_light.visible,title+"下车后都关了")
		if side>0: check(v.get_node("车架/眼睛").position.z<0 and v.near_side<0,title+"眼睛回到驾驶位")
		v.mount(p,false)
		await frames(2)
		check(not c.aside,title+"再上车在驾驶位")
		p.third_person = true
		p._look(0.016)
		p._find_target()
		check(p.target==null,title+"第三人称不碰车里的东西")
		p.third_person = false
		v.release()
		# 路试刹停处可能有路障，回原车位验证左右门，避免自动改从另一侧下车。
		v.park(parking)
		await physics_frame
		# 对着门把手按一下，从那一侧开门下车
		for s in c.spots:
			if not s.kind.begins_with("开门"): continue
			v.mount(p,false)
			c.operate(s.kind)
			var side_ := 1.0 if s.kind=="开门右" else -1.0
			check(p.riding==null,title+s.kind+"下了车")
			check(v.doors[side_].goal==1,title+s.kind+"门开着")
			check(p.climbing(),title+"有下车的动作")
			for i in 200: p.step_move(0,0,0,false,1.0/60)
			check(not p.climbing() and p._slip.length()<0.02,title+"下车站稳了")
		if not CARS[title]: v.queue_free()
		elif title=="跑车" and not only.size(): v.global_position += Vector3(0,0,400)  # 给紧挨着的流星留出试车路线
		print(title," 查完")
	if only.size():
		print("车内测试失败数 ",failures)
		quit(failures)
		return
	# 天黑上车，顶灯先亮一会儿，按一下就灭
	travel.day_night.hour = 23
	await frames(3)
	var night := current_scene.get_node(CARS["跑车"]) as DriveVehicle
	night.use()
	await frames(3)
	check(night.lamp and night.cabin._dome_light.visible and night.cabin.prompt_of("顶灯")=="关顶灯","天黑上车灯先亮")
	night.cabin.operate("顶灯")
	await frames(2)
	check(not night.cabin._dome_light.visible,"按一下顶灯就灭")
	night.release()
	check(travel.city.get_node("广场皮卡").cabin!=null,"城里的皮卡也有内饰")
	var bus := travel.city.get_node("生活公交")
	check(bus.get("cabin")==null and bus.get_node("车架/车身").mesh==preload("res://脚本/公交造型.gd").kit().body,"生活公交使用公交专用车身和乘客区")
	print("车内测试失败数 ",failures)
	quit(failures)
