extends SceneTree
## 手机的实拍：掏出来、桌面、各个应用、边走边看导航、取景、打电话、手电筒。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/手机截图.gd -- [只拍哪几张]
## 图存到 .godot/手机图/改后/。
const OUT := "res://.godot/手机图/改后/"
var ui
var p: Player
var only := []

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(title: String, wait := 24) -> void:
	if only and not title in only: return
	await frames(wait)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+title+".png")
	print("截图 ",title)

func app(title: String) -> void:
	ui.phone.main_page()
	ui.phone.go(title)

func run() -> void:
	only = Array(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	var phone = ui.phone
	ui.day_night.running = false
	ui.day_night.hour = 11
	await frames(40)
	ui.settings.change("season",1)
	ui.settings.change("weather",1)
	ui.travel.arrange(true)
	var spot: Node3D = ui.travel.city.get_node("进城的地方")
	p.global_position = spot.global_position
	p.look_to(spot.global_rotation.y,0)
	await frames(200)
	ui.day_night.hour = 11
	phone.receive("枕星驿站","您的快递到站了，取件码 2-1-03。请凭码到架上自取，出门记得扫码。")
	phone.open()
	await shot("锁屏",9)
	await shot("首页",70)
	p.global_position=phone.city.friends[0].global_position+Vector3(0,.1,-1)
	phone.city.friend_meet(0)
	p.life.data.city.contacts[0] = 6
	p.life.data.city.chat[0] = "你好呀，常联系！"
	for title in ["求职","住房与车辆","朋友","网购","点外卖","钱包","天气","设置","电话","信息"]:
		app(title)
		await shot(title)
	app("朋友")
	phone.tap("友0")
	phone.tap("聊近况")
	await shot("正在等回复",20)
	phone.tap("约望山路")
	await shot("聊天",120)
	app("朋友")
	await shot("已预约朋友聚会",60)
	app("现实联系人")
	await shot("现实联系人",60)
	app("朋友圈")
	await shot("朋友圈",60)
	phone.route("望山路")
	await shot("地图")
	app("相机")
	await shot("相机")
	phone.tap("倍2")
	await shot("相机放大",20)
	phone.tap("快门")
	for i in 40: await process_frame
	app("相册")
	await shot("相册")
	phone.tap("图0")
	await shot("照片")
	phone.main_page()
	phone.close()
	ui.emergency.talk.dial("110")
	await shot("通话",200)
	ui.emergency.talk.hang()
	ui.day_night.hour = 22.5
	phone.open()
	phone.tap("页手电筒")
	await shot("夜里",90)
	phone.close()
	p.look_to(p._yaw,-0.35)
	phone.lit = false
	await shot("手电筒关",60)
	phone.lit = true
	await shot("手电筒",60)
	quit()
