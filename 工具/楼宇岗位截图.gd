extends SceneTree
## 真实主场景，按实际写字楼/楼层/同机位分别拍改前和改后；不锁鼠标，不覆盖存档。
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/office-photo" godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/楼宇岗位截图.gd -- 改前
## 本轮改前：另建 04ba09b 的 detached worktree，原样复制此截图脚本进工具/ 再运行（不要改 main）。
## 第三轮改后：当前分支同命令末尾改后；两者同一工单来源与检测结果，新增流程走实际实体，不开启第一轮隐藏岗位的开关。
## Windows 将 XDG_DATA_HOME 换成 APPDATA。输出 .godot/楼宇实拍。
const Folk := preload("res://脚本/户籍.gd")
const Order := preload("res://脚本/楼宇工作单.gd")
var camera := Camera3D.new()
var world: Travel
var p: Player
var out := ""
var before := false

func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless":
		print("请设置 DREAM_TEST=1 并以 --windowed 运行；headless Dummy 不产生实拍。")
		quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	before = "改前" in OS.get_cmdline_user_args()
	OS.unset_environment("DREAM_OFFICE_BEFORE")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"): quit(2); return
	out = "res://.godot/楼宇实拍/"+("改前" if before else "改后")+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(18)
	var ui = current_scene.get_node("界面")
	world = ui.travel
	p = world.player
	ui.hide()
	world.day_night.running = false
	world.day_night.preview = 2
	world.day_night.date = 20804
	world.day_night.hour=10.5
	world.arrange(true)
	p.set_physics_process(false)
	current_scene.add_child(camera)
	camera.current = true
	camera.fov=78
	camera.far=9000
	var targets := {}
	var towers: Array = Folk.around(world.city,Vector2.ZERO,6000,"towers")
	# 同一个游戏种子下，按距离顺序找确实有空位且可进入的公司楼层；两次拍摄完全相同。
	for t: Dictionary in towers:
		if targets.size()>=Order.ROLES.size(): break
		if t.high.size.x<28 or t.high.size.z<27: continue
		var matches := []
		for n in t.storeys:
			var roles := Order.roles(Folk.firm(t,n).n)
			if roles.any(func(r): return not targets.has(r)): matches.append(n)
		if matches.is_empty(): continue
		var lobby := Folk.lobby_step(t)
		p.global_position=world.city.to_global(Vector3(lobby.x,.2,lobby.y))
		world.city.follow(p.global_position)
		for i in 90:
			await physics_frame
			if world.city.tenants.tower and world.city.tenants.tower.info.at.distance_to(t.at)<.2: break
		var tower = world.city.tenants.tower
		if not tower or tower.info.at.distance_to(t.at)>.2: continue
		for floor: int in matches:
			p.global_position=tower.to_global(Vector3(0,tower.level(floor)+.08,-2))
			world.city.follow(p.global_position)
			await frames(26)
			if tower.storey!=floor: tower.furnish(floor)
			while not tower._later.is_empty(): tower._process(0)
			for j in tower.job_sites:
				if targets.has(j.role): continue
				var at: Vector3 = j.at
				p.global_position=tower.to_global(at+Vector3(0,.06,1.1))
				var unit: Node3D
				for u in tower.office_jobs:
					if u.role==j.role:
						unit=u
						break
				if not unit: continue
				unit.post._try()
				var work = unit.post.piece
				if not work: continue
				unit.buttons[0].use()
				# 复制到第二轮基准时没有新资料盘；当天同一岗位都打开原始记录。
				var source = unit.get("reference_spot")
				if source: source.use()
				camera.look_at_from_position(tower.to_global(at+Vector3(-.18,1.75,2.38)),tower.to_global(at+Vector3(-.12,1.05,-.15)))
				await frames(25)
				for i in 5: await RenderingServer.frame_post_draw
				var code := root.get_texture().get_image().save_png(out+j.role+".png")
				if code!=OK: quit(3); return
				unit.buttons[work.correct+1].use()
				if work.needs_part(): unit.buttons[6].use()
				unit.buttons[4].use()
				if not work.tested: quit(4); return
				camera.look_at_from_position(tower.to_global(at+Vector3(.65,1.48,1.48)),tower.to_global(at+Vector3(.35,.91,-.21)))
				await frames(35)
				for i in 5: await RenderingServer.frame_post_draw
				code=root.get_texture().get_image().save_png(out+j.role+"-核验.png")
				if code!=OK: quit(3); return
				var archive = unit.get("archive_spot")
				var receipt = unit.get("receipt_spot")
				if receipt: receipt.use()
				if archive: archive.use()
				camera.look_at_from_position(tower.to_global(at+Vector3(-1.65,1.53,1.18)),tower.to_global(at+Vector3(-1.58,.88,-.33)))
				await frames(16)
				for i in 5: await RenderingServer.frame_post_draw
				code=root.get_texture().get_image().save_png(out+j.role+"-归档.png")
				if code!=OK: quit(3); return
				targets[j.role]=true
				print("实拍 ",j.role," ",tower.title," ",floor+2,"层")
				for u in tower.office_jobs:
					if u.post.trying and u.post.piece: u.post._abandon()
	print("实拍岗位数 ",targets.size())
	quit(0 if targets.size()==Order.ROLES.size() else 1)
