extends SceneTree
## DREAM_TEST=1，隔离 APPDATA，--windowed --fixed-fps 15 --resolution 1280x720 --audio-driver Dummy --script res://工具/公用事业截图.gd
## 同一脚本可放回旧版拍城南原址。参数可选机位。
const OUT := "res://.godot/公用事业/"
const PARK := Transform3D(Basis(Vector3.UP,-0.53206288726748),Vector3(-2390.0087890625,0,3395.37841796875))
const VIEWS := {
	"变电站":[Vector3(-29,4.8,-27),Vector3(-39,3,-41)],
	"换热站":[Vector3(-104.9,1.8,-10.65),Vector3(-106.8,1.6,-16)],
	"沉淀池":[Vector3(62,12,-35),Vector3(44,1,-49)],
	"光伏近景":[Vector3(13,2.4,-75),Vector3(17,1,-81)],
	"滤池内景":[Vector3(41,3.5,-13),Vector3(51,1,-23)],
	"城南园区":[Vector3(-18,72,18),Vector3(0,2,-45)],
	"水厂":[Vector3(69,22,-27),Vector3(38,1,-39)],
	"风机光伏":[Vector3(1,12,-55),Vector3(37,9,-91)],
	"暖气":[Vector3(-96.2,1.65,-30.3),Vector3(-93.8,1,-27.25)],
	"查灶":[Vector3(-94.8,1.55,-31.9),Vector3(-95.7,1.2,-33.7)],
	"抢修":[Vector3(45,2.3,8),Vector3(49,0.8,4.3)],
	"配电箱":[Vector3(-26,1.45,2.93),Vector3(-26,1.2,1.3)],
	"停电":[Vector3(-28,9,-2),Vector3(-7,5,39)],
	"来电":[Vector3(-28,9,-2),Vector3(-7,5,39)],
	"汽机房":[Vector3(21,3.5,46.7),Vector3(34,2,40)],
	"集控室":[Vector3(17.6,1.65,38.7),Vector3(17.6,1.25,37.2)]
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var city = ui.travel.city
	ui.day_night.running = false
	ui.travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,10,18)
	ui.day_night.climate = Vector4.ZERO
	p.life.data.enabled = false
	ui.hide()
	var only := OS.get_cmdline_user_args()
	if not "works" in city: only = PackedStringArray(["城南园区"])
	var prev := ""
	for title in VIEWS:
		if only.size() and not title in only: continue
		var site: Transform3D = city.coal.transform if title in ["汽机房","集控室"] else PARK
		var v: Array = VIEWS[title]
		var eye: Vector3 = site*v[0]
		var d: Vector3 = (site*v[1]-eye).normalized()
		ui.day_night.hour = 21.0 if title in ["停电","来电"] else 10.5
		# 换岗位前让上一套工服先退出渲染队列。
		if "works" in city and title!="停电":
			for u in city.units:
				if u.post.duty: u.post.leave()
		for i in (100 if prev=="" or title=="汽机房" else 20):
			p.velocity = Vector3.ZERO
			p.global_position = city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await physics_frame
		if "works" in city:
			city.works.finish_now()
			for u in city.units:
				if u.name not in ["城南供电所","城南自来水厂","枕钢热电厂"]: continue
				if (title=="抢修" and u.name=="城南自来水厂") or (title=="配电箱" and u.name=="城南供电所"):
					u.finish_now()
					u.post.row(true).on = true
					u.post.row(true).last = u.post.today()
					u.post.locker()
					u.post._start(u._make("抢修" if title=="抢修" else "跳闸"))
					if title=="配电箱": u._open(u.post.piece.box,true)
				if title=="停电" and u.name=="城南供电所": u.dark(u.CABINETS[0],150)
				if title=="来电" and u.name=="城南供电所": u.lit()
		for i in (85 if title in ["停电","来电"] else 30):
			p.velocity = Vector3.ZERO
			p.global_position = city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await physics_frame
		for i in 8:
			p.velocity = Vector3.ZERO
			p.global_position = city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png(OUT+title+".png")
		if err!=OK:
			quit(1)
			return
		print("截图 ",title)
		prev = title
	quit()
