extends "res://工具/楼宇岗位测试.gd"
## 运行真实主场景，同视角基线/修改后；必须有真实 GPU 窗口，不以 headless 冒充实拍。
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/ilm-photo" godot --windowed --resolution 1280x720 --script res://工具/ILM同事实拍.gd -- /absolute/out/dir
func shot(u,eye_at: Vector3,look: Vector3,name_: String,crew_name: String,phase: int,dir: String) -> void:
	p.global_position=u.to_global(eye_at)-Vector3.UP*p._cam_y
	p.velocity=Vector3.ZERO
	var v: Vector3=(u.to_global(look)-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	var n:=1800 if crew_name in u else 60
	for i in n:
		await physics_frame
		p.global_position=u.to_global(eye_at)-Vector3.UP*p._cam_y
		if crew_name in u and u.get(crew_name) and u.get(crew_name).active() and u.get(crew_name).phase>=phase: break
	for i in 10: await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(dir.path_join(name_+".png"))
	print("实拍 ",name_," ",err)
func run() -> void:
	if DisplayServer.get_name()=="headless":
		print("需实际游戏窗口，拒绝假截图");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var dir:=args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://.godot/ILM同事实拍")
	DirAccess.make_dir_recursive_absolute(dir)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(6)
	ui=current_scene.get_node("界面")
	world=ui.travel
	p=world.player
	world.day_night.running=false
	world.day_night.hour=10.2
	world.arrange(true)
	p.set_physics_process(false)
	await frames(10)
	var layout:=fixture()
	var tower:=Tower.new()
	tower.setup(layout,world.city)
	world.city.add_child(tower)
	for floor in layout.storeys:
		if "程序员" not in Order.roles(Folk.firm(layout,floor).n):continue
		tower.furnish(floor)
		while not tower._later.is_empty():tower._process(0)
		await frames(4)
		for u in tower.office_jobs:
			if u.role=="程序员":await shot(u,Vector3(.1,2.05,2.8),Vector3(.0,1.0,-.10),"I1程序员同事","ilm_crew",4,dir)
		break
	for u in world.city.units:
		if String(u.name)=="星华共享骑行维护站":
			await shot(u,Vector3(4.0,2.1,7.0),Vector3(0,1.0,4.0),"L6共享车维护","ilm_field_crew",3,dir)
		elif String(u.name)=="星河大学检测实训台":
			await shot(u,Vector3(0,1.95,1.5),Vector3(2.2,.9,-1.2),"M2样本复核","ilm_lab_crew",2,dir)
	quit()
