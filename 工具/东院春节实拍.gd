extends SceneTree
## 真实运行新增年货台，不使用合成 UI 截图。
## DREAM_TEST=1 <隔离 XDG> godot --windowed --resolution 1280x720 --script res://工具/东院春节实拍.gd -- <绝对目录>
const Calendar:=preload("res://脚本/社区节日历.gd")
const B:=preload("res://脚本/乡村春节账.gd")
var p:Player
var w:Travel
var h:Node3D
var folder:String
func _initialize()->void:run.call_deferred()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or DisplayServer.get_name()=="headless" or OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	folder=args[0];DirAccess.make_dir_recursive_absolute(folder);DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed
	var ui=current_scene.get_node("界面")
	w=ui.travel;p=w.player
	w.arrange(false);w.day_night.running=false;w.day_night.date=Calendar.day_of(2027,Calendar.SPRING[2027-1901]);w.day_night.hour=16
	p.life.data.enabled=true
	# 明示实拍初始已置办年货，随后实体拆开与第一次用餐。
	B.order(p.life.data.city,w.day_night.date)
	h=ui.phone.city.spring_home;h.refresh()
	await snap("东院春节年货箱")
	p.target=h.box_spot;h.box_spot.use()
	await snap("东院春节餐桌")
	quit(0)
func snap(name:String)->void:
	p.global_position=h.global_position+Vector3(0,.10,1.55)
	p.velocity=Vector3.ZERO
	for i in 5:await physics_frame
	var d:Vector3=(h.global_position+Vector3.UP*.85-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 10:await physics_frame
	for i in 4:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))
