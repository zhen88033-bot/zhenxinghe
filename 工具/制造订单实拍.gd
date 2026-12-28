extends SceneTree
const Hall := preload("res://脚本/厂房内景.gd")
const F := Hall.F
const OUT := "C:/枕星河-Dot-C订单实拍/九厂专线/"
const NAMES := ["冷链装箱","礼盒排布","样衣整叠","家具试装","建材均衡","样轴测配","双向套印","包装追溯","灯板检测"]
var p: Player
var ui
var unit
var o
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func put(q: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(q)
	await frames(5)
func aim(world_at: Vector3) -> void:
	var d := (world_at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func use(spot: StaticBody3D) -> bool:
	await put(Vector3(spot.position.x,F,spot.position.z-1.0))
	aim(spot.get_child(0).global_position)
	await frames(5)
	if p.target!=spot:
		print("未命中 ",spot.prompt()," 实际 ",p.target.prompt() if p.target else "空")
		return false
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	k.pressed = true
	root.push_input(k,true)
	await frames(4)
	return true
func shot(title: String,eye: Vector3,look: Vector3,n:=16) -> void:
	for i in n:
		p.velocity = Vector3.ZERO
		p.global_position = unit.to_global(eye)-Vector3.UP*p._cam_y
		aim(unit.to_global(look))
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.94)
	print("截图 ",title)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 10.5
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.climate = Vector4.ZERO
	ui.travel.arrange(true)
	p.life.data.enabled = false
	p.cam.fov = 83.0
	for title in preload("res://脚本/厂子表.gd").PLANTS:
		unit = ui.travel.city.units.filter(func(u): return u.name==title)[0]
		await put(Vector3(-2,F,-23.0))
		unit.finish_now()
		await frames(10)
		o = unit.orders
		var c = unit.crew
		var post = unit.post
		var id: String = unit.info.id
		var n: String = NAMES[int(id.substr(1))-1]
		post.reset()
		o.reset()
		o.chat = 999.0
		await frames(4)
		for w in c.crew: w.chat = 999.0
		c.passed = 2
		c.boxes = 0
		post.row(true).on = true
		post.row(true).last = post.today()
		post.locker()
		post._next = 0.0
		if post.piece: post._put_down()
		ui.show()
		if not await use(o.tickets[0]): quit(2); return
		for action in o.special.steps(o.special.v):
			if not await use(o.special.buttons[action]): quit(2); return
		# 实际按键形成各厂不同的真实状态，才拍对应工装和操作点。
		await shot(id+"-"+n,Vector3(-13.52,1.78,-28.82),Vector3(-13.49,1.27,-27.02),20)
		if not await use(o.special.buttons[3]) or not o.special.done: quit(3); return
		if not await use(o.seal_spot): quit(3); return
		if id=="C1": await shot("C1-实际封签箱验收",Vector3(-5.4,1.75,-28.46),Vector3(-5.24,1.03,-27.04))
		if not await use(o.output_spot): quit(3); return
		post.leave()
		o.chat = 0.0
		if id in ["C3","C6","C9"]:
			c.passed = 5
			c.boxes = 2
			await put(Vector3(-5,F,-29.1))
			var active := false
			for i in 60*24:
				await physics_frame
				if o.npc_phase=="专线工序" and o.special.npc_progress>0 or o.npc_phase=="专线验收":
					active = true
					break
			if not active:
				push_error("未捕捉到专线工友真实操作 "+id)
				quit(1)
				return
			ui.hide()
			await shot(id+"-工友专线操作",Vector3(-10.65,1.92,-29.32),Vector3(-11.37,1.24,-27.52),8)
		for w in c.crew: w.chat = 0.0
	quit(0)
