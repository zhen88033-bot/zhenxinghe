extends SceneTree
const Areas := preload("res://脚本/建筑协作样板.gd")
var p
var failed := 0
func _initialize(): run.call_deferred()
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,name_: String):
	print("通过 " if ok else "没过 ",name_)
	if not ok: failed += 1
func walk(u,path: Array) -> bool:
	p.global_position = u.to_global(path[0])
	p.velocity = Vector3.ZERO
	await frames(10)
	for j in range(1,path.size()):
		var dest: Vector3 = u.to_global(path[j])
		var got := false
		p.touch_keys[KEY_W] = 1.0
		for i in 60*18:
			var d := Vector2(dest.x-p.global_position.x,dest.z-p.global_position.z)
			if d.length()<.35:
				got = true
				break
			p.look_to(atan2(-d.x,-d.y),0)
			await physics_frame
		p.touch_keys.erase(KEY_W)
		await frames(5)
		if not got:
			print("卡在 ",u.to_local(p.global_position)," 目标 ",path[j])
			return false
	return absf(p.global_position.y-u.to_global(path[-1]).y)<1.2
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel = ui.travel
	p = travel.player
	travel.arrange(true)
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,5,12)
	ui.day_night.hour = 10.5
	ui.day_night.weather_mode = 2
	p.life.data.enabled = false
	var site = travel.city.get_node("春晖新居工地")
	var road = travel.city.get_node("春晖市政养护班")
	var fit = travel.city.get_node("春晖装修队")
	p.set_flying(false)
	p.global_position = site.to_global(Vector3(0,.3,-6))
	await frames(40)
	site.update_day()
	site.borrow()
	check(await walk(site.yard,[Vector3(0,.12,16.6),Vector3(0,.12,13.3),Vector3(-10,.12,13.3),Vector3(-10,.12,10.1)]),"E1从真实围挡门步行至放线坪")
	site.helmet = false
	check(await walk(road,[Vector3(11.2,.12,-5.2),Vector3(13.6,.12,-7.0),Vector3(13.0,.12,-9.7),Vector3(11.8,.12,-9.7)]),"E2从值班房侧步行至安全便道坪")
	var house: Node3D = fit.find_child(Areas.TITLES[2],true,false).get_parent()
	check(await walk(house,[Vector3(0,.10,.65),Vector3(0,.10,-1.5),Vector3(4.8,.10,-1.5)]),"E3从真实入户门进入软装区")
	check(await walk(house,[Vector3(7.1,9.08,-.7),Vector3(6,9.08,-.9),Vector3(-4.7,9.08,-1.2),Vector3(-4.7,9.08,-3.9)]),"E4从原爬梯落脚点沿屋顶走入查验区")
	print("建筑协作步行失败数 ",failed)
	quit(1 if failed else 0)
