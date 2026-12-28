extends SceneTree
## 九家厂子和手作坊的实拍。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/制造业五轮空间实拍.gd -- [机位名 …]
## 图存到 .godot/制造五轮/。[哪家, 机位, 看哪, 几点, 正在干哪样活]，坐标是厂子自己的
const OUT := "res://.godot/制造五轮/"
const VIEWS := {
	"乳品厂外": ["水岸乳品厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"乳品生产线": ["水岸乳品厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"乳品工作区": ["水岸乳品厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"食品厂外": ["光明食品厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"食品生产线": ["光明食品厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"食品工作区": ["光明食品厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"绒纺厂外": ["白桦绒纺服装厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"绒纺生产线": ["白桦绒纺服装厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"绒纺工作区": ["白桦绒纺服装厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"家具厂外": ["星月家具厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"家具生产线": ["星月家具厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"家具工作区": ["星月家具厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"水泥厂外": ["东篱水泥制品厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"水泥生产线": ["东篱水泥制品厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"水泥工作区": ["东篱水泥制品厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"机械厂外": ["枕钢机械厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"机械生产线": ["枕钢机械厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"机械工作区": ["枕钢机械厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"印刷厂外": ["马兰印刷厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"印刷生产线": ["马兰印刷厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"印刷工作区": ["马兰印刷厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"制药厂外": ["牧歌制药厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"制药生产线": ["牧歌制药厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"制药工作区": ["牧歌制药厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"电子厂外": ["丁香电子厂",Vector3(39,12,12),Vector3(-3,4,-30),10.5,""],
	"电子生产线": ["丁香电子厂",Vector3(-9.2,2.1,-28.25),Vector3(-13.0,1.90,-31.15),10.5,""],
	"电子工作区": ["丁香电子厂",Vector3(5.7,2.55,-38.3),Vector3(-15,1.5,-46.3),10.5,""],
	"乳品参观廊": ["水岸乳品厂",Vector3(-8.0,1.68,-22.35),Vector3(-18.0,1.25,-25.7),10.5,""],
	"机械办公室": ["枕钢机械厂",Vector3(13.9,1.70,-21.6),Vector3(17.3,1.15,-24.2),10.5,""],
	"电子更衣室": ["丁香电子厂",Vector3(2.1,1.65,-22.85),Vector3(7.0,1.1,-25.3),10.5,""],
	"手作坊内": ["手作坊",Vector3(1.2,1.7,1.5),Vector3(-2.0,0.9,-4),10.5,""],
	"乳品工艺段": ["水岸乳品厂",Vector3(-4.50,1.93,-28.20),Vector3(-7.65,1.95,-31.2),10.5,""],
	"食品工艺段": ["光明食品厂",Vector3(-4.50,1.93,-28.20),Vector3(-7.65,1.95,-31.2),10.5,""],
	"绒纺工艺段": ["白桦绒纺服装厂",Vector3(-4.50,1.93,-28.20),Vector3(-7.65,1.95,-31.2),10.5,""],
	"印刷工艺段": ["马兰印刷厂",Vector3(-4.50,1.93,-28.20),Vector3(-7.65,1.95,-31.2),10.5,""],
	"电子工艺段": ["丁香电子厂",Vector3(-4.50,1.93,-28.20),Vector3(-7.65,1.95,-31.2),10.5,""],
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
