extends SceneTree
## 星华派出所固定机位截图。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/派出所截图.gd -- [机位名 …]
## 图存到 .godot/派出所/。坐标是派出所自己的：+Z 朝望山路，x 往南。[机位, 看哪, 几点]
const VIEWS := {
	"俯视": [Vector3(0,75,6),Vector3(0,0,5.9),12.0],
	"正面": [Vector3(12.5,2.0,24.2),Vector3(1.5,3.4,0),10.5],
	"院子": [Vector3(-9,1.9,15),Vector3(6,2.2,-2),10.5],
	"警车": [Vector3(5.6,1.7,11.5),Vector3(12.5,0.8,5),10.5],
	"大厅": [Vector3(6.8,1.95,-1.9),Vector3(-3.4,1.5,-8),10.5],
	"柜台": [Vector3(-0.2,1.75,-4.3),Vector3(-1.2,1.4,-8),10.5],
	"长椅": [Vector3(-2.2,1.7,-4.6),Vector3(-4.8,0.9,-1.6),10.5],
	"调解室": [Vector3(-8.6,1.9,-1.5),Vector3(-11.6,1.0,-6.5),10.5],
	"值班室": [Vector3(-8.7,1.9,-8.4),Vector3(-12.4,1.3,-13.4),10.5],
	"办公区": [Vector3(7,2.0,-9.7),Vector3(-3,1.0,-12.8),10.5],
	"照相室": [Vector3(9,1.9,-1.6),Vector3(11.6,1.2,-7.4),10.5],
	"失物招领": [Vector3(8.8,1.9,-9.4),Vector3(11.8,1.0,-13.6),10.5],
	"韩警官": [Vector3(4.4,1.6,4.2),Vector3(5.3,1.2,1.4),10.5],
	"单车": [Vector3(21,1.7,24.4),Vector3(26.5,0.4,21.4),10.5],
	"路锥": [Vector3(37.4,1.8,24.4),Vector3(40.4,0.3,21.8),10.5],
	"奶奶": [Vector3(-243.6,1.7,23.4),Vector3(-246.3,1.1,21.5),10.5],
	"夜景": [Vector3(11.5,2.0,23.4),Vector3(1,3.2,0),21.0],
	"站台": [Vector3(6,6,30),Vector3(-4,1,22),10.5],
	"监控墙": [Vector3(-11.9,2.0,-11.9),Vector3(-12.05,1.85,-13.8),10.5],
	"调解": [Vector3(-8.6,1.9,-1.5),Vector3(-11.6,1.0,-6.5),10.5],
	"更衣柜": [Vector3(-6.6,2.0,-10.6),Vector3(-6.4,1.1,-13.6),10.5],
	"驾驶座": [Vector3.ZERO,Vector3.ZERO,10.5],
	"开警车": [Vector3(4.5,1.9,34),Vector3(9.8,0.9,27.5),19.0],
	"追人": [Vector3(-83.6,1.7,24.6),Vector3(-88,0.95,23.4),10.5],
	"抓住": [Vector3(-88.4,1.6,26.6),Vector3(-90.4,0.6,23.4),10.5],
	"剐蹭": [Vector3(3.8,3.0,7.5),Vector3(-3.4,0.5,0.6),10.5],
	"争执": [Vector3(3.2,1.9,5.4),Vector3(-0.3,1.1,0),10.5],
	"小区剐蹭": [Vector3(3.8,3.0,7.5),Vector3(-3.4,0.5,0.6),10.5],
	"后座": [Vector3(12.6,1.7,30.6),Vector3(10.4,0.9,27.5),10.5],
	"老人": [Vector3(1.6,1.6,2.6),Vector3(0,1.0,0),10.5],
	"夜大厅": [Vector3(-1,1.9,4.5),Vector3(0,1.9,-6),21.0],
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/派出所/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var p := travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	var st: Node3D = travel.city.station
	st.book().found = 5
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 72
	cam.current = true
	p.set_physics_process(false)
	for title: String in VIEWS:
		if args.size() and not title in args: continue
		var v: Array = VIEWS[title].duplicate()
		if st.get("cases"): v = await _stage(st,p,title,v)
		travel.day_night.hour = v[2]
		var from: Vector3 = st.global_transform*v[0]
		p.global_position = Vector3(from.x,minf(from.y,60),from.z)
		cam.look_at_from_position(from,st.global_transform*v[1],Vector3.UP if title!="俯视" else st.global_basis*Vector3.FORWARD)
		travel._surround(true)
		for i in 26: await RenderingServer.frame_post_draw
		if title=="驾驶座":
			cam.global_transform = Transform3D(Basis(Vector3.UP,st.patrol.yaw())*Basis(Vector3.RIGHT,-0.12),st.patrol.eye())
			for i in 8: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out+title+".jpg",0.9)
	quit()

## 把警情摆到要拍的那一步。剐蹭、争执、老人的机位是现场自己的坐标
func _stage(st: Node3D, p: Player, title: String, v: Array) -> Array:
	var c = st.cases
	c.clear()
	st.patrol.siren = false
	st.patrol.park(st.BAY)
	st.patrol.get_node("车架/车身").set_instance_shader_parameter("crew",0.0)
	var pick: int = {"追人":0,"抓住":0,"监控墙":3,"剐蹭":1,"小区剐蹭":5,"后座":0,"争执":3,"老人":2}.get(title,-1)
	if pick>=0:
		c.duty = true
		c.alarm(pick)
	match title:
		"开警车","驾驶座":
			st.patrol.park(Transform3D(Basis(Vector3.UP,PI if title=="开警车" else 0.0),Vector3(10,0.05,27.5)))
			st.patrol.lamp = title=="开警车"
			if title=="开警车": st.patrol.get_node("车架/车身").set_instance_shader_parameter("crew",1.0)
			st.patrol.siren = true
		"追人":
			c.folk["跑的人"].at.x = -86.0
			c.stage = 1
			c.folk["丢包的人"].at.x = -78.0
		"抓住":
			c.folk["跑的人"].at.x = -90.0
			c.stage = 2
			c._drop_bag(c.folk["跑的人"].at)
			c.folk["丢包的人"].at.x = -92.5
		"后座":
			st.patrol.park(Transform3D(Basis.IDENTITY,Vector3(10,0.05,27.5)))
			c.stage = 4
			c.guest = c.folk["跑的人"]
			c.guest_name = "他"
			c._board()
		"剐蹭","小区剐蹭":
			for i in 3: c._cones[i].show()
	if title in ["剐蹭","小区剐蹭","争执","老人"]:
		v[0] = c.spot*v[0]
		v[1] = c.spot*v[1]
	# 人走近了东西才搭，先站过去等一会儿
	p.global_position = st.to_global(v[0])
	for i in 6: await physics_frame
	return v
