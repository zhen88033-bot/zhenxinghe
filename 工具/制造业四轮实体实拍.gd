extends SceneTree
## 九家厂子实际合装成品、抽检样品及工具，含手作坊、叉车与奶罐车。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/制造业四轮实体实拍.gd -- [机位名 …]
## 图存到 .godot/制造四轮/。[哪家, 机位, 看哪, 几点, 正在干哪样活]，坐标是厂子自己的
const OUT := "res://.godot/制造四轮/"
const VIEWS := {
	"乳品成品": ["水岸乳品厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"乳品抽检件": ["水岸乳品厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"乳品原料": ["水岸乳品厂",Vector3(-18.2,1.25,-36.2),Vector3(-19.6,0.25,-37),10.5,"上料"],
	"食品成品": ["光明食品厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"食品抽检件": ["光明食品厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"食品原料": ["光明食品厂",Vector3(-18.2,1.25,-36.2),Vector3(-19.6,0.25,-37),10.5,"上料"],
	"绒纺成品": ["白桦绒纺服装厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"绒纺抽检件": ["白桦绒纺服装厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"绒纺机台": ["白桦绒纺服装厂",Vector3(-11.4,1.65,-45.4),Vector3(-12,1.37,-47),10.5,""],
	"家具成品": ["星月家具厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"家具抽检件": ["星月家具厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"水泥成品": ["东篱水泥制品厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"水泥抽检件": ["东篱水泥制品厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"机械成品": ["枕钢机械厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"机械抽检件": ["枕钢机械厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"机械原料": ["枕钢机械厂",Vector3(-18.2,1.25,-36.2),Vector3(-19.6,0.25,-37),10.5,"上料"],
	"机械机台": ["枕钢机械厂",Vector3(-11.4,1.65,-45.4),Vector3(-12,1.37,-47),10.5,""],
	"印刷成品": ["马兰印刷厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"印刷抽检件": ["马兰印刷厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"印刷机台": ["马兰印刷厂",Vector3(-11.4,1.65,-45.4),Vector3(-12,1.37,-47),10.5,""],
	"制药成品": ["牧歌制药厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"制药抽检件": ["牧歌制药厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"电子成品": ["丁香电子厂",Vector3(-17.72,1.72,-41.95),Vector3(-17.72,1.22,-43),10.5,"合装"],
	"电子抽检件": ["丁香电子厂",Vector3(-5.3,1.8,-45.92),Vector3(-5.3,1.22,-47),10.5,"抽检"],
	"电子机台": ["丁香电子厂",Vector3(-11.4,1.65,-45.4),Vector3(-12,1.37,-47),10.5,""],
	"家具叉车": ["星月家具厂",Vector3(-0.6,1.8,-39.7),Vector3(-3.4,1.05,-42.5),10.5,"叉车"],
	"手作陈列": ["手作坊",Vector3(3.05,1.44,1.46),Vector3(4.35,1.32,1.46),10.5,""],
	"乳品奶罐车": ["水岸乳品厂",Vector3(29.6,1.75,-22.8),Vector3(25.4,1.35,-27.1),10.5,"接罐"],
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
				if v[4]=="合装":
					for i in 3:
						job.lift(job.inputs[job.wanted])
						job._at_jig()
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
