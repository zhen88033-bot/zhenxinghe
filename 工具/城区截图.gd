extends SceneTree
## 城区规划的固定机位截图：楼离马路多远、小区、沿街门脸、学校医院周边。改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/城区截图.gd -- 改前 [机位名 …]
## 图存到 .godot/城区截图/<第一个参数>/。机位是市区坐标 [从哪看, 看向哪]；名字带「俯瞰」的是正上方往下看，第三个数是看多宽。
const VIEWS := {
	"俯瞰广场": [Vector3(-71,900,170),Vector3(-71,0,170),900.0],
	"俯瞰医院": [Vector3(-1090,900,248),Vector3(-1090,0,248),900.0],
	"俯瞰小学": [Vector3(3230,900,-1420),Vector3(3230,0,-1420),900.0],
	"俯瞰中学": [Vector3(2466,900,-900),Vector3(2466,0,-900),900.0],
	"俯瞰城北": [Vector3(1500,900,-2600),Vector3(1500,0,-2600),1500.0],
	"医院门前": [Vector3(-1046.1,4,298.7),Vector3(-1091.4,7,258.7)],
	"广场西望": [Vector3(-88.5,2.2,208.6),Vector3(-163.2,6,183.3)],
	"新华大街": [Vector3(-215,3,68),Vector3(-330,6,101)],
	"小学南街": [Vector3(3235,4,-1378),Vector3(3100,5,-1334)],
	"鸟瞰医院": [Vector3(-960,130,470),Vector3(-1080,0,190)],
	"鸟瞰小学": [Vector3(3370,150,-1190),Vector3(3170,0,-1450)],
	"鸟瞰城北": [Vector3(1760,230,-2200),Vector3(1480,0,-2640)],
	"鸟瞰广场": [Vector3(150,200,470),Vector3(-110,0,120)],
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/城区截图/%s/" % (args[0] if args.size() else "现在")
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
	travel.day_night.hour = 10.5
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	var views := VIEWS.duplicate()
	views.merge(_estate(travel.city))
	for title: String in views:
		if args.size() > 1 and not title in args.slice(1): continue
		var v: Array = views[title]
		var down: bool = v.size() > 2
		travel.player.global_position = v[1]+Vector3.UP*2 if down else v[0]
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL if down else Camera3D.PROJECTION_PERSPECTIVE
		cam.position = v[0]
		if down:
			cam.size = v[2]*9/16
			cam.rotation = Vector3(-PI/2,0,0)
		else: cam.look_at_from_position(v[0],v[1])
		travel._surround(true)
		travel._env.fog_enabled = not down
		travel.city.follow(travel.player.global_position)
		for i in 40: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+title+".png")
	unload_current_scene()
	await create_timer(0.3).timeout
	quit()

## 小区大门、花园、商场、学校门口这些新东西，按规划数据找离广场最近的一处
func _estate(city: City) -> Dictionary:
	var r := {}
	for q in [["小区大门","板楼"],["高层小区大门","高层"],["独栋商场","商场"],["学校大门","小学"],["新医院","医院"],["菜市场","菜市场"]]:
		var best := {}
		var dist := INF
		for p: Dictionary in city.places:
			var d := Vector2(p.x-1200,p.z+1300).length()
			if p.k!=q[1] or not p.has("gyaw") or p.n=="附属医院" or d>=dist: continue
			best = p
			dist = d
		if best.is_empty(): continue
		var out := Vector3(sin(best.gyaw),0,cos(best.gyaw))
		var side := Vector3(out.z,0,-out.x)
		var gate := Vector3(best.gx,0,best.gz)
		var far: float = {"独栋商场":34.0,"新医院":17.0,"菜市场":10.0}.get(q[0],14.0)
		r[q[0]] = [gate+out*far+side*far*0.35+Vector3.UP*(2.2 if far<16 else 5.0),gate+Vector3.UP*(3.0 if far<20 else 9.0)]
		if q[1] in ["板楼","高层"]:
			var hub := Vector3(best.x,0,best.z)
			r[q[0].replace("大门","花园")] = [hub+Basis(Vector3.UP,best.yaw)*Vector3(17,5.5,16),hub+Vector3.UP]
	return r
