extends SceneTree
## 真游戏同机位截图：DREAM_TEST=1 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/教师职业实拍.gd -- 改前/改后
## 此脚本能复制到未开发教师分支；改前仅拍原课堂，改后同机位再拍新增教务台及实物。
var p:Player
var ui
var u
var label_:="改后"
func _initialize():
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless":quit(2);return
	run.call_deferred()
func frames(n:int):
	for i in n:await physics_frame
func pose(eye:Vector3,look:Vector3):
	p.global_position=u.to_global(eye)-Vector3.UP*p._cam_y;p.velocity=Vector3.ZERO
	var d:Vector3=(u.to_global(look)-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func shot(title:String,eye:Vector3,look:Vector3):
	for i in 40:
		pose(eye,look);await physics_frame
	for i in 8:
		pose(eye,look);await RenderingServer.frame_post_draw
	var path:="res://.godot/教师职业实拍/"+title+".png"
	print("实拍 ",path," ",root.get_texture().get_image().save_png(path))
func run():
	label_="改前" if "改前" in OS.get_cmdline_user_args() else "改后"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/教师职业实拍"))
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");p=ui.player;ui.travel.arrange(true)
	ui.day_night.running=false;ui.day_night.date=DayNight.day_of(2026,10,14);ui.day_night.hour=10.2
	ui.day_night.preview=2;ui.day_night.weather_mode=2
	u=ui.travel.city.units.filter(func(n):return n.name=="星河小学教学助理")[0]
	p.global_position=u.to_global(Vector3(0,.1,-3.5));p.velocity=Vector3.ZERO
	ui.travel._surround(true);await frames(80)
	p.cam.fov=80
	# 原课堂同一状态：前两步教师实际完成准备和板书，再固定同机位。
	u.post._try()
	if not u.post.piece:quit(1);return
	var w=u.post.piece
	for i in 2:
		var spot:StaticBody3D=u.pieces[w.expected()]
		p.global_position=spot.global_position+Vector3(.7,-.8,0)
		p.target=spot;p.touch_keys[KEY_E]=1
		spot.use();w.tick(2.3);p.touch_keys.erase(KEY_E)
	ui.hide()
	await shot("实际课堂-"+label_,Vector3(2.1,2.02,-3.2),Vector3(-2.6,1.1,-5.6))
	if label_=="改后" and u.get("teacher_desk")!=null:
		await shot("新增教师实物教研与档案",Vector3(-2.15,1.87,-7.2),Vector3(-4.68,1.05,-7.2))
		await shot("新增主管教务归档与评定",Vector3(-1.98,1.74,-8.45),Vector3(-3.85,.92,-8.85))
	quit(0)
