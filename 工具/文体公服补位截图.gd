extends SceneTree
## 实际游戏实拍，非渲染示意。DREAM_TEST=1 godot --windowed --resolution 1280x720 --script res://工具/文体公服补位截图.gd -- /绝对输出目录 后
## 彩电大楼已有建筑改造须对比：在 f85c9b2 的独立 worktree 复制本脚本，最后参数填 前。其余纯新增，只跑后。
var p: Player
var ui
var out := ""
var before := false
const TITLES := ["彩电大楼·新闻采编室","朔原博物院·便民阅览厅","枕川体育场·训练场","星河网咖·机务台","星华广场·街头艺人","星华路口·交通协勤","星华社区·居委会","星华法院·公开庭审"]

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(label: String,at: Vector3,look: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at
	await frames(35)
	var dir := (look-p.eye()).normalized()
	p.look_to(atan2(-dir.x,-dir.z),asin(dir.y))
	await frames(10)
	for i in 3: await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.is_empty(): push_error("实拍无画面")
	else: print(label," ",img.save_png(out.path_join(label+".png")))

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("实拍必须使用真实显示环境")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.size()<2:
		quit(1)
		return
	out = args[0]
	before = args[1]=="前"
	DirAccess.make_dir_recursive_absolute(out)
	var window := root
	window.size = Vector2i(1280,720)
	window.set_flag(Window.FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(2)
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 11.5
	ui.travel.arrange(true)
	await frames(36)
	var plaza: Node3D = ui.travel.city.get_node("星华广场实景")
	var tv := plaza.global_transform*Transform3D(Basis(Vector3.UP,-.082),Vector3(-4,.16,-178)).translated_local(Vector3(31,0,8))
	await shot("R1彩电大楼-"+("改前" if before else "改后"),tv*Vector3(0,.05,7.0),tv*Vector3(0,1.6,0))
	if before:
		quit()
		return
	for i in range(1,8):
		var u := ui.travel.city.get_node_or_null(TITLES[i]) as Node3D
		if not u: continue
		var body := Vector3(0,.04,5.0)
		var target := Vector3(0,1.2,-.8)
		if i==3: body = Vector3(.05,.05,2.3)
		if i==5: body = Vector3(0,.05,2.9)
		if i==7:
			body = Vector3(0,.05,4)
			target = Vector3(0,1.3,-3.5)
		await shot(TITLES[i],u.to_global(body),u.to_global(target))
	quit()
