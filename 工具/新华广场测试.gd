extends SceneTree
## 新华广场：铺装不漏、洞口有栏杆、能一步步走下台阶逛地下街再走上来、长椅能坐能起、旗按时辰升降。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/新华广场测试.gd
const Plaza := preload("res://脚本/新华广场.gd")
const Saves := preload("res://脚本/存档.gd")
var failed := 0
var p: Player
var plaza: Node3D
var travel: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok:
		failed += 1
		push_error(title)

func at() -> Vector3: return plaza.to_local(p.global_position)

func put(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = plaza.to_global(v)
	for i in 4: await physics_frame

## 朝目标走，走到 0.6 米内或时间用完
func walk(to: Vector3, seconds := 20.0) -> bool:
	for i in int(seconds*60):
		var d := to-at()
		if Vector2(d.x,d.z).length()<0.6:
			p.touch_keys.clear()
			return true
		p.look_to(plaza.global_rotation.y+atan2(-d.x,-d.z),0)
		p.touch_keys[KEY_W] = 1.0
		await physics_frame
	p.touch_keys.clear()
	return false

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,12,22)
	ui.day_night.hour = 4
	travel.arrange(true)
	plaza = travel.city.get_node("新华广场实景")
	p.global_position = travel.city.get_node("进城的地方").global_position
	for i in 20: await physics_frame
	check(absf(at().y-Plaza.TOP)<0.06 and not p.held,"落在铺装上 %s"%at())

	# 铺装：洞口外处处踩得到，洞口里露得出地下
	var space := p.get_world_3d().direct_space_state
	var bad := 0
	for x in range(-84,91,3):
		for z in range(-114,142,3):
			var q := Vector2(x+0.4,z+0.4)
			var q3 := Vector3(q.x,0,q.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(plaza.to_global(q3+Vector3.UP*0.9),plaza.to_global(q3+Vector3.DOWN*8),1,[p.get_rid(),travel.wild.get_node("碰撞").get_rid()]))
			var y: float = plaza.to_local(hit.position).y if hit else -99.0
			var open: bool = (Plaza.COURTS+Plaza.WELLS+Plaza.RAMPS).any(func(r: Rect2) -> bool: return r.has_point(q))
			if hit and y>0.1 and not open: continue
			if open and hit and y>=Plaza.LOW-0.1: continue
			bad += 1
			if bad<8: print("  漏 ",q," ",y)
	check(bad==0,"铺装和地下没有漏洞 %d"%bad)

	# 从桥头走下西边台阶，穿过门洞和地下街，到地铁口
	await put(Vector3(-18,0.2,122.6))
	check(await walk(Vector3(-34,0,122.6)),"走下西侧台阶 %s"%at())
	check(absf(at().y-Plaza.LOW)<0.1,"到了地下一层 %.2f"%at().y)
	check(await walk(Vector3(-34,0,110)) and await walk(Vector3(-4,0,110)),"桥下过道 %s"%at())
	check(await walk(Vector3(-4,0,95)) and await walk(Vector3(2.2,0,88)) and await walk(Vector3(2.2,0,40)) and await walk(Vector3(-4,0,38.4)),"走完地下街 %s"%at())
	check(absf(at().y-Plaza.LOW)<0.1,"一路没被顶回地面 %.2f"%at().y)
	var gate: Node3D = plaza.get_node("地下地铁口")
	p.look_to(plaza.global_rotation.y,0)
	for i in 5: await physics_frame
	check(p.target==gate,"对得准地铁口")
	# 存档读档还在地下
	check(Saves.save_game(current_scene,ui.dream,travel),"地下存档")
	await put(Vector3(0,0.2,20))
	Saves.restore(current_scene,ui.dream,travel)
	for i in 20: await physics_frame
	check(absf(at().y-Plaza.LOW)<0.15,"读档还在地下 %s"%at())
	# 从东边走回地面
	await put(Vector3(24,Plaza.LOW+0.05,110))
	check(await walk(Vector3(25,0,122.6)) and await walk(Vector3(9,0,122.6)),"走上东侧台阶 %s"%at())
	check(absf(at().y-Plaza.TOP)<0.1 and not plaza.below,"回到地面 %.2f"%at().y)
	# 门洞通地下街
	await put(Vector3(-40,Plaza.LOW+0.05,106))
	var through := false
	for k in 14:
		await put(Vector3(-74+k*4,Plaza.LOW+0.05,104))
		if await walk(Vector3(-74+k*4,0,98),2.5): through = true
	check(through,"玻璃门脸有敞开的门洞")

	for r: Rect2 in Plaza.WELLS:
		await put(Vector3(r.position.x+2,0.2,r.position.y-1.5))
		check(await walk(Vector3(r.position.x+2,0,r.end.y-0.8),8) and at().y<Plaza.LOW+0.2,"疏散楼梯下得去 %s"%at())
		check(await walk(Vector3(r.position.x+2,0,r.position.y-1.5),9) and at().y>0.05,"疏散楼梯上得来 %s"%at())
	for r: Rect2 in Plaza.RAMPS:
		await put(Vector3(r.end.x-0.5,0.3,r.position.y-3))
		check(await walk(Vector3(r.end.x-0.7,0,r.end.y-1),25) and at().y<Plaza.LOW+0.6,"车库坡道走得下 %s"%at())
	# 栏杆拦得住
	await put(Vector3(-50,0.2,99))
	await walk(Vector3(-50,0,108),4)
	check(at().y>0.0 and at().z<102,"下沉广场栏杆拦人 %s"%at())
	await put(Vector3(-4,0.2,60))
	check(absf(at().y-Plaza.TOP)<0.1,"站在采光玻璃上 %.2f"%at().y)

	# 长椅：坐下、一迈步就起身
	plaza.sit(Vector3(-59.6,Plaza.TOP+0.45,-2.5),-PI/2)
	for i in 5: await physics_frame
	check(p.held and p.sunk>0,"坐下")
	p.touch_keys[KEY_W] = 1.0
	for i in 5: await physics_frame
	p.touch_keys.clear()
	for i in 20: await physics_frame
	check(not p.held and p.sunk==0 and absf(at().y-Plaza.TOP)<0.1,"迈步起身 %s"%at())

	plaza.raise(3.0)
	check(not plaza.flag.visible,"夜里不挂旗")
	plaza.raise(6.1)
	var half: float = plaza.flag.position.y
	plaza.raise(12.0)
	check(plaza.flag.position.y>half and plaza.flag.position.y>25,"清早升到顶")
	# 店门前没有东西挡着
	for title in travel.city.get_node("新华商业街").rooms:
		var room: Node3D = travel.city.get_node("新华商业街").rooms[title]
		if title=="加油站": continue
		p.global_position = room.to_global(Vector3(0,0.15,12))
		p.velocity = Vector3.ZERO
		for i in 3: await physics_frame
		check(not p.test_move(p.global_transform.translated(Vector3.UP*0.2),room.global_basis*Vector3(0,0,-5.5)),"店门前通畅 "+title)
	print("新华广场测试 ","全过" if failed==0 else "没过 %d 项"%failed)
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed>0))
