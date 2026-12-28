extends SceneTree
## 九家厂子和手作坊的实拍。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/制造业二轮实拍.gd -- [机位名 …]
## 图存到 .godot/制造二轮/。[哪家, 机位, 看哪, 几点, 正在干哪样活]，坐标是厂子自己的
const OUT := "res://.godot/制造二轮/"
const VIEWS := {
	"乳品合装区": ["水岸乳品厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"食品合装区": ["光明食品厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"绒纺合装区": ["白桦绒纺服装厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"家具合装区": ["星月家具厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"水泥合装区": ["东篱水泥制品厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"机械合装区": ["枕钢机械厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"印刷合装区": ["马兰印刷厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"制药合装区": ["牧歌制药厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"电子合装区": ["丁香电子厂",Vector3(-15.0,2.2,-39.6),Vector3(-18.6,1.25,-43),10.5,"合装"],
	"乳品总览": ["水岸乳品厂",Vector3(5.5,3.2,-28),Vector3(-12,0.8,-38),10.5,""],
	"机械总览": ["枕钢机械厂",Vector3(6.5,4.5,-28),Vector3(-10,1,-42),10.5,""],
	"印刷总览": ["马兰印刷厂",Vector3(5.5,3.2,-28),Vector3(-6,0.8,-42),10.5,""],
	"乳品厂院": ["水岸乳品厂",Vector3(31,5,-12),Vector3(15,2.5,-33),10.5,""],
	"机械厂院": ["枕钢机械厂",Vector3(31,5,-12),Vector3(15,2.5,-33),10.5,""],
	"手作坊": ["手作坊",Vector3(1.2,1.7,1.5),Vector3(-2.0,0.9,-4),10.5,""],
	"机械合装中": ["枕钢机械厂",Vector3(-17.5,1.72,-40.9),Vector3(-17.72,1.2,-43),10.5,"合装"],
	"家具合装完成": ["星月家具厂",Vector3(-17.6,1.92,-40.55),Vector3(-17.72,1.2,-43),10.5,"合装"],
	"手作花样架": ["手作坊",Vector3(2.4,1.57,1.5),Vector3(4.25,1.39,1.48),10.5,""],
}
var p: Player
var travel: Travel
var ui

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled = false
	var only := OS.get_cmdline_user_args()
	var last := ""
	for title in VIEWS:
		if only.size() and not title in only: continue
		var v: Array = VIEWS[title]
		var unit: Node3D = travel.city.crafts if v[0]=="手作坊" else travel.city.units.filter(func(u): return u.name==v[0])[0]
		ui.day_night.hour = v[3]
		p.set_flying(false)
		p.global_position = unit.to_global(v[1])-Vector3.UP*p._cam_y
		for i in (150 if last!=v[0] else 20):   # 悬着拍，不飞：飞起来算下班
			p.velocity = Vector3.ZERO
			p.global_position = unit.to_global(v[1])-Vector3.UP*p._cam_y
			await physics_frame
		p.global_position = unit.to_global(v[1])-Vector3.UP*p._cam_y
		if v[0]!="手作坊":
			unit.finish_now()
			var post = unit.post
			if post.piece: post._put_down()
			if post.duty and v[4]=="": post.leave()
			if v[4] and v[4] in unit.info.work:
				post.row(true).on = true
				post.row(true).last = post.today()
				if not post.duty: post.locker()
				var job = unit._make(v[4])
				post._start(job)
				if title in ["机械合装中","家具合装完成"]:
					var n := 2 if title=="机械合装中" else 3
					for i in n:
						job.lift(job.inputs[job.wanted])
						job._at_jig()
					if title=="家具合装完成":
						job.held_time = float(job.recipe.seconds)
						job._finish_shape()
		last = v[0]
		for i in 40:
			p.velocity = Vector3.ZERO
			p.global_position = unit.to_global(v[1])-Vector3.UP*p._cam_y
			await physics_frame
		aim(unit.to_global(v[2]))
		for i in 12:
			p.velocity = Vector3.ZERO
			p.global_position = unit.to_global(v[1])-Vector3.UP*p._cam_y
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.88)
		print("截图 ",title)
	quit()
