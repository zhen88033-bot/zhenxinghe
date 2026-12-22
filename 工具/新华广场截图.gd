extends SceneTree
## 新华广场固定机位截图，改前改后各拍一次。机位照着改造后的航拍和夜景照片选。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/新华广场截图.gd -- 改前 [机位名 …]
## 图存到 .godot/新华广场/<第一个参数>/。
const FRAME := Transform3D(Basis(Vector3(0.935897,0,-0.352274),Vector3.UP,Vector3(0.352274,0,0.935897)),Vector3(-71,0,170))
## 广场自己的坐标：x 往东，z 往南。[机位, 看哪, 几点]
const VIEWS := {
	"俯视": [Vector3(-8,330,10),Vector3(-8,0,9),12.0],
	"南望北": [Vector3(-3,62,205),Vector3(-3,0,-30),10.5],
	"中轴": [Vector3(-3,1.9,34),Vector3(-3,4,-60),10.5],
	"旗杆": [Vector3(10,1.9,-78),Vector3(-3,6,-101),10.5],
	"下沉广场": [Vector3(-14,2.2,132),Vector3(-52,-3,108),10.5],
	"东侧绿地": [Vector3(60,2.0,62),Vector3(82,1,10),10.5],
	"台阶": [Vector3(-34,-3.4,114),Vector3(-12,-4.0,106),10.5],
	"地下街": [Vector3(-4,-3.5,98),Vector3(-4,-3.6,40),10.5],
	"西侧铺子": [Vector3(-20,-3.5,99.5),Vector3(-60,-3.8,92),10.5],
	"疏散楼梯": [Vector3(-42,2.2,-29),Vector3(-42,-3,-18),10.5],
	"车库坡道": [Vector3(-81,2.6,-47),Vector3(-86,-2,-20),10.5],
	"华灯": [Vector3(-48,1.9,20),Vector3(-62,4,-20),20.5],
	"东街底商": [Vector3(128,3.2,24),Vector3(146,2,9),10.5],
	"新华里": [Vector3(-98,2.2,30),Vector3(-116,2.5,0),10.5],
	"夜景": [Vector3(112,72,-150),Vector3(-15,0,20),20.5],
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/新华广场/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	for title: String in VIEWS:
		if args.size()>1 and not title in args.slice(1): continue
		var v: Array = VIEWS[title]
		travel.day_night.hour = v[2]
		var from: Vector3 = FRAME*v[0]
		travel.player.global_position = Vector3(from.x,minf(from.y,60),from.z)
		cam.look_at_from_position(from,FRAME*v[1],Vector3.UP if title!="俯视" else FRAME.basis*Vector3.FORWARD)
		travel._surround(true)
		for i in 45: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+title+".png")
		print("已拍 ",title)
	unload_current_scene()
	await create_timer(0.3).timeout
	quit()
