extends SceneTree
## 九家厂子和手作坊的实拍。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/厂子截图.gd -- [机位名 …]
## 图存到 .godot/厂子/。[哪家, 机位, 看哪, 几点, 正在干哪样活]，坐标是厂子自己的
const OUT := "res://.godot/厂子/"
const VIEWS := {
	"外景": ["水岸乳品厂",Vector3(-20,6,22),Vector3(4,3,-24),10.5,""],
	"俯瞰": ["水岸乳品厂",Vector3(52,34,18),Vector3(6,0,-32),10.5,""],
	"门口": ["水岸乳品厂",Vector3(6,1.7,-11),Vector3(11,2,-20),10.5,""],
	"办公室": ["水岸乳品厂",Vector3(13,1.6,-20.9),Vector3(17,1.0,-24.4),10.5,""],
	"参观廊": ["水岸乳品厂",Vector3(-17,1.7,-22),Vector3(-10,1.2,-31),10.5,""],
	"乳品车间": ["水岸乳品厂",Vector3(5.5,3.2,-28),Vector3(-12,0.8,-38),10.5,""],
	"乳品盯机": ["水岸乳品厂",Vector3(-10.4,1.62,-28.1),Vector3(-11,1.3,-31),10.5,"盯机"],
	"乳品挑": ["水岸乳品厂",Vector3(-4,1.62,-29.5),Vector3(-5.5,0.95,-31),10.5,"挑"],
	"乳品接罐": ["水岸乳品厂",Vector3(29.5,2.2,-37),Vector3(24,1.2,-31),10.5,"接罐"],
	"农场到货": ["水岸乳品厂",Vector3(29.5,2.2,-37),Vector3(24,1.2,-31),12.5,"接罐"],
	"库房": ["水岸乳品厂",Vector3(-5.6,2.1,-39.2),Vector3(6,0.6,-43.6),10.5,"叉车"],
	"夜里": ["水岸乳品厂",Vector3(-18,2.4,10),Vector3(4,3,-24),21.0,""],
	"食品": ["光明食品厂",Vector3(5.5,3.2,-28),Vector3(-12,0.8,-38),10.5,""],
	"服装": ["白桦绒纺服装厂",Vector3(-9.0,1.9,-36.6),Vector3(-12.5,0.8,-40.5),10.5,"刷"],
	"家具": ["星月家具厂",Vector3(-10.6,1.7,-44.9),Vector3(-12.2,1.0,-47),10.5,"机台"],
	"水泥": ["东篱水泥制品厂",Vector3(-6.0,2.4,-35.6),Vector3(-8,0.8,-46),10.5,"刷"],
	"机械": ["枕钢机械厂",Vector3(6.5,4.5,-28),Vector3(-10,1.0,-42),10.5,""],
	"印刷": ["马兰印刷厂",Vector3(5.5,3.2,-28),Vector3(-6,0.8,-42),10.5,""],
	"制药": ["牧歌制药厂",Vector3(-4,1.62,-29.5),Vector3(-5.5,0.95,-31),10.5,"挑"],
	"电子": ["丁香电子厂",Vector3(-4,1.62,-29.5),Vector3(-5.5,0.95,-31),10.5,"挑"],
	"手作坊": ["手作坊",Vector3(2.5,1.7,10.5),Vector3(0,2.0,0),10.5,""],
	"手作坊里": ["手作坊",Vector3(1.2,1.7,1.5),Vector3(-2.0,0.9,-4),10.5,""],
	"机械抽检": ["枕钢机械厂",Vector3(-3.7,1.7,-44.8),Vector3(-3.7,1.35,-47.1),10.5,"抽检"],
	"电子抽检": ["丁香电子厂",Vector3(-4.4,2.0,-44.6),Vector3(-3.5,1.3,-47.1),10.5,"抽检"],
	"机械设备岛": ["枕钢机械厂",Vector3(-2.5,2.2,-36.9),Vector3(-6.1,1.15,-39.1),10.5,""],
	"制药洁净区": ["牧歌制药厂",Vector3(4.2,2.0,-43.7),Vector3(4,1.6,-48.4),10.5,""],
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
			if v[4]:
				post.row(true).on = true
				post.row(true).last = post.today()
				if not post.duty: post.locker()
				if title=="农场到货":
					var farm: Dictionary = preload("res://脚本/农场账.gd").book(p.life)
					farm.milk.runs = [[ui.day_night.date*24.0+12.0,348.0,1]]
				var job = unit._make(v[4])
				if "dark" in job: job.dark = false
				post._start(job)
				if title=="机械抽检":
					job.lift(job.sample)
					job._measure()
		last = v[0]
		for i in (60*13 if v[4]=="挑" else 60*9 if v[4]=="盯机" else 40):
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
