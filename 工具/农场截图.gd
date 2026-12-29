extends SceneTree
## 农场的固定机位截图。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/农场截图.gd -- [机位名 …]
## 图存到 .godot/农场/。[哪片, 机位, 看哪, 几点, 季节]，坐标是那片自己的；片名空着就是整个农场的
const VIEWS := {
	"瓜菜全区":["菜地",Vector3(21,10,15),Vector3(12,0,-3),10.0,1],
	"南菌果":["苗圃",Vector3(-3,6,28),Vector3(-11,0.7,18),10.0,1],
	"南蜂场":["羊圈",Vector3(-10,7,35),Vector3(-18,0.6,24),10.0,1],
	"西塘埂":["鱼塘",Vector3(-30,7,13),Vector3(-21,0.6,0),10.0,1],
	"装车台":["菜地",Vector3(15.5,2.55,12.5),Vector3(12.1,0.7,8.45),10.0,1],
	"扩建瓜架":["菜地",Vector3(17.5,6.2,11),Vector3(12,0.6,2),10.0,1],
	"扩建林下":["苗圃",Vector3(-11,6.7,21),Vector3(-18,0.8,11),10.0,1],
	"扩建蜂场":["羊圈",Vector3(-11,5.6,21),Vector3(-18,0.55,11),10.0,1],
	"扩建水产":["鱼塘",Vector3(18,5.3,16),Vector3(6,0.8,10.32),10.0,1],
	"瓜架":["菜地",Vector3(11,1.95,9),Vector3(10,0.75,6),10.0,1],
	"林下":["苗圃",Vector3(-15,1.95,10),Vector3(-16,0.75,7),10.0,1],
	"蜂场":["羊圈",Vector3(-15,1.95,10),Vector3(-16,0.75,7),10.0,1],
	"水产":["鱼塘",Vector3(8,2.55,13.5),Vector3(7,1.05,10),10.0,1],
	"路口": ["",Vector3(-214,2.6,5),Vector3(-180,3.2,0),10.0,1],
	"俯瞰": ["",Vector3(-120,58,75),Vector3(-30,0,-12),10.0,1],
	"俯瞰东": ["",Vector3(130,50,80),Vector3(40,0,0),10.0,1],
	"场部": ["场部",Vector3(6,3.0,13),Vector3(-2,1.2,0),10.0,1],
	"菜地": ["菜地",Vector3(9,3.4,15),Vector3(-3,0.3,2),10.0,1],
	"水泵": ["菜地",Vector3(-7.6,1.7,-7.8),Vector3(-10.6,0.6,-10.6),10.0,1],
	"大棚外": ["大棚",Vector3(16,5,18),Vector3(-2,1.5,0),8.0,1],
	"大棚里": ["大棚",Vector3(11.5,1.8,2.6),Vector3(0,1.0,-0.5),10.0,1],
	"牧场": ["牧场",Vector3(17,5,6),Vector3(-3,1.4,-14),10.0,1],
	"奶厅": ["牧场",Vector3(5,1.8,-7.6),Vector3(-2,1.0,-11),10.0,1],
	"运动场": ["牧场",Vector3(12,3,-17),Vector3(-3,0.8,-30),10.0,1],
	"口子近看": ["",Vector3(-206,1.7,1),Vector3(-190,3.4,0),10.0,1],
	"奶牛近看": ["牧场",Vector3(3,1.7,-22),Vector3(-1,0.9,-27),10.0,1],
	"产房": ["牧场",Vector3(-13,2.2,-6),Vector3(-16,0.8,-12),10.0,1],
	"羊圈": ["羊圈",Vector3(11,4.0,12),Vector3(-2,0.6,-2),10.0,1],
	"鸡舍": ["羊圈",Vector3(-12.5,2.0,4),Vector3(-16.5,0.8,-2),10.0,1],
	"苗圃": ["苗圃",Vector3(24,4,14),Vector3(0,1,-2),10.0,0],
	"鱼塘": ["鱼塘",Vector3(27,7,-22),Vector3(-4,0,2),10.0,1],
	"鱼塘架": ["鱼塘",Vector3(-7,1.9,-9.2),Vector3(-8.5,0.8,-15),10.0,1],
	"冬天鱼塘": ["鱼塘",Vector3(-23,4,14),Vector3(2,0,-2),10.0,3],
	"冬天苗圃": ["苗圃",Vector3(-24,2.6,2),Vector3(-6,1.2,-9),10.0,3],
	"大田春": ["",Vector3(-60,5,-44),Vector3(-62,0.3,-66),10.0,0],
	"大田夏": ["",Vector3(-60,5,-44),Vector3(-62,0.3,-66),10.0,1],
	"大田秋": ["",Vector3(-60,5,-44),Vector3(-62,0.3,-66),10.0,2],
	"招工牧场": ["牧场",Vector3(7.6,1.7,0.6),Vector3(4.6,1.6,-3.4),10.0,1],
	"招工大棚": ["大棚",Vector3(-19.5,1.7,-1.6),Vector3(-14,1.5,-1.6),10.0,1],
	"夜里场部": ["场部",Vector3(6,3.0,13),Vector3(-2,1.2,0),19.4,1],
}
var f
var p: Player
var travel: Travel
var ui
var cam := Camera3D.new()
var args := []

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, n := 20) -> void:
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/农场/"+title+".jpg",0.9)

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func want(title: String) -> bool: return args.is_empty() or title in args

func season(q: int) -> void:
	if travel.day_night.quarter()==q and f.season()==q: return
	travel.day_night.set_season(q)
	f.book().last = f.now()
	await frames(4)

func come(a) -> void:
	for i in 600:
		if a.people.all(func(q): return q.actor!=null): return
		await physics_frame

func run() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	args = OS.get_cmdline_user_args()
	seed(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/农场/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(3)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	f = current_scene.get_node("农场")
	ui.day_night.running = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	await season(1)
	_fill()
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	p.set_physics_process(false)
	var first_view := true
	for title: String in VIEWS:
		if not want(title): continue
		var v: Array = VIEWS[title]
		var n: Node3D = f.areas[v[0]] if v[0] else f
		await season(v[4])
		travel.day_night.hour = v[3]
		var at := n.to_global(Vector3(v[1].x,0.2,v[1].z))
		p.global_position = at
		cam.look_at_from_position(n.to_global(v[1]),n.to_global(v[2]))
		if title=="装车台":
			var dock: Vector3 = f.harvest.docks[0]
			for k in 6:
				var kind := "黄瓜" if k%2 else "菠菜"
				f.book().baskets.append(f.basket(kind,10,"地",f.harvest._slot(dock,k)))
			f.sync()
		if v[0]: await come(n)
		await shot(title,105 if first_view else 45)
		first_view = false
	if want("分水闸") or want("水车"):
		await season(1)
		travel.day_night.hour = 10.0
		if want("分水闸"):
			var a: Node3D = f.areas["菜地"]
			var patch = a.patch
			p.global_position = a.to_global(Vector3(0,0.1,0))
			cam.look_at_from_position(a.to_global(Vector3(4.4,2.7,-1.5)),a.to_global(Vector3(-0.6,0.25,3.35)))
			patch._split_use()
			patch._valve()
			await frames(400)
			await shot("分水闸")
			patch.shut()
		if want("水车"):
			var a: Node3D = f.areas["鱼塘"]
			p.global_position = a.to_global(Vector3(15,0.7,-11.6))
			cam.look_at_from_position(a.to_global(Vector3(16.0,2.4,-12.9)),a.to_global(Vector3(11.8,0.65,-8.5)))
			a._toggle_aerator()
			await shot("水车",38)
			a._toggle_aerator()
	p.set_physics_process(true)
	p.cam.current = true
	ui.show()
	await play()
	await work_closeups()
	quit()

func work_closeups() -> void:
	if not want("分拣量果") and not want("树盘覆盖") and not want("活鱼暂养") and not want("奶罐量表") and not want("鸡群吃食"): return
	await season(1)
	travel.day_night.hour = 14.0
	travel.day_night.preview = 2
	f.clear()
	p.third_person = false
	if want("鸡群吃食"):
		var a = f.areas["羊圈"]
		a._hen_bucket()
		var mid: Vector3 = a._grain_spot.global_transform*(a._grain_spot.get_meta("mid") as Vector3)
		await hold(a,a.COOP+Vector3(1.62,0.1,3.08),mid,"鸡舍添食实作",1.65)
		await frames(350)
	if want("活鱼暂养"):
		var a = f.areas["鱼塘"]
		a.today()["网"] = true
		a._carry_catch()
		var mid: Vector3 = a._tank.global_transform*(a._tank.get_meta("mid") as Vector3)
		await hold(a,a.LIVE_TANK+Vector3(0,0.1,2.20),mid,"倒鱼实作",1.95)
	ui.hide()
	p.set_physics_process(false)
	cam.current = true
	if want("鸡群吃食"):
		var a = f.areas["羊圈"]
		await closeup(a,a.COOP+Vector3(4.5,1.99,4.8),a.HEN_FEED+Vector3(0,0.18,0),"鸡群吃食")
	if want("分拣量果"):
		var a = f.areas["大棚"]
		f.clear()
		f.take({kind="果箱",title="果箱",mesh=a._crate_mesh(6),two=true,n=6,weights=[3,5,5,3,3,5]})
		a._pour()
		a._bin(0)
		a._bin(1)
		a._measure_fruit()
		await closeup(a,a.TABLE+Vector3(1.38,1.62,2.5),a.TABLE+Vector3(0,1.1,-0.34),"分拣量果")
	if want("树盘覆盖"):
		var a = f.areas["苗圃"]
		for i in [5,6,7,8]:
			f.book().trees[i] = [5,f.now()-24.0*(i-4),0.0]
			a.refresh()
		for i in [5,6,8]:
			a._take_mulch()
			a._cover_pit(i)
		await closeup(a,a._pit(6)+Vector3(3.9,2.5,4.2),a._pit(6)+Vector3(0,0.68,0),"树盘覆盖")
	if want("奶罐量表"):
		var a = f.areas["牧场"]
		f.book().milk.tank = 56.0
		await closeup(a,a.GAUGE+Vector3(1.34,1.64,2.67),a.GAUGE+Vector3(0.18,0.95,-0.48),"奶罐量表")
	if want("活鱼暂养"):
		var a = f.areas["鱼塘"]
		await closeup(a,a.LIVE_TANK+Vector3(0.56,2.50,2.45),a.LIVE_TANK+Vector3(0,0.74,0),"活鱼暂养")
	p.set_physics_process(true)

func closeup(area: Node3D, eye: Vector3, look: Vector3, title: String) -> void:
	p.global_position = area.to_global(Vector3(eye.x,0.2,eye.z))
	cam.look_at_from_position(area.to_global(eye),area.to_global(look))
	await shot(title,38)

## 地里种上东西，各阶段都有；地头摆几筐货
func _fill() -> void:
	for key in ["地","棚"]:
		var plot: Array = f.book().plots[key]
		plot[0] = f.day.date+9
		var a: PackedFloat32Array = plot[1]
		var n: Vector2i = f.Book.SIZE[key]
		for i in n.x*n.y:
			var x := i%n.x
			if x>=n.x-2 and key=="地" and i/n.x>4: continue
			a[i*4] = 1
			if x==n.x-1: continue
			a[i*4+1] = 1+x%f.Book.CROPS.size()
			a[i*4+2] = minf(1,0.25+(i/n.x)*0.14)
			a[i*4+3] = 8.0 if x<5 else 0.0
		plot[1] = a
	var b: Array = f.book().baskets
	b.append(f.basket("番茄",10,"地",f.areas["场部"].position+Vector3(3.5,0.03,5.4)))
	b.append(f.basket("大白菜",3,"地",f.areas["场部"].position+Vector3(4.4,0.03,5.2)))
	for a in f.areas.values(): a.refresh()
	f.sync()

func hold(n: Node3D, v: Vector3, at: Vector3, title: String, sec: float, third := false) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = n.to_global(v)
	p.third_person = third
	await frames(12)
	aim(at)
	await frames(4)
	p.touch_keys[KEY_E] = 1.0
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	root.push_input(key,true)
	await frames(int(sec*60))
	await shot(title,1)
	p.touch_keys.erase(KEY_E)
	await frames(2)

func fix(n: Node3D, v: Vector3, at: Vector3, title: String, third := false) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = n.to_global(v)
	p.third_person = third
	await frames(12)
	aim(at)
	await shot(title,30)

func play() -> void:
	travel.day_night.hour = 10.0
	await season(1)
	var a
	if want("翻地") or want("翻地三人称"):
		a = f.areas["菜地"]
		f.take_tool("锄头")
		var patch = a.patch
		var i: int = patch.n.x*6-2
		var m: Vector3 = patch.middle(i)
		await hold(patch,Vector3(m.x,0.1,m.z+1.1),patch.to_global(m+Vector3.UP*0.1),"翻地",0.75)
		await hold(patch,Vector3(m.x,0.1,m.z+1.1),patch.to_global(m+Vector3.UP*0.1),"翻地三人称",0.85,true)
		f.clear()
	if want("抱筐"):
		a = f.areas["场部"]
		p.global_position = a.to_global(Vector3(3.5,0.1,7))
		f.lift(f.book().baskets[0])
		await fix(a,Vector3(3.5,0.1,3.8),a.to_global(Vector3(3.4,0.8,1.6)),"抱筐")
		await fix(a,Vector3(5.5,0.1,7),a.to_global(Vector3(1,1.0,0)),"抱筐三人称",true)
		f.put_down()
	if want("放牛"):
		a = f.areas["牧场"]
		f.today()["gate"] = true
		p.global_position = a.to_global(Vector3(-2,0.1,-24))
		await come(a)
		await fix(a,Vector3(-1,0.1,-27),a.to_global(Vector3(0,0.9,-20)),"放牛")
	if want("放羊"):
		a = f.areas["羊圈"]
		for i in a.flock.size(): a.flock[i].at = Vector2(-6+i*1.5,14+(i%3)*1.6)
		p.global_position = a.to_global(Vector3(-2,0.1,20))
		await fix(a,Vector3(-2,0.1,22),a.to_global(Vector3(0,0.8,8)),"放羊",true)
	if want("拉网"):
		a = f.areas["鱼塘"]
		p.global_position = a.to_global(Vector3(-17.5,1.0,10.8))
		await come(a)
		await frames(10)
		a._grab()
		p.look_to(-PI/2,0)
		p.touch_keys[KEY_W] = 1.0
		await frames(420)
		p.touch_keys.clear()
		await fix(a,a.mine(),a.to_global(Vector3(a._pull-3,0.4,-4)),"拉网")
		await fix(a,a.mine(),a.to_global(Vector3(a._pull-3,0.4,-4)),"拉网三人称",true)
	if want("运奶"):
		a = f.areas["牧场"]
		var t = a.truck
		var r: Dictionary = f.jobs["牧场"].post.row(true)
		r.on = true
		t.reset()
		f.book().milk.last = f.day.date*2-1
		travel.day_night.hour = 10.2
		p.global_position = a.to_global(Vector3(14.6,0.1,2))
		await come(a)
		f.wear("牧场")
		await frames(4)
		t._car.position = Vector3(18,0,12)
		t._way = [Vector3(31,0,12)]
		for i in 60*20:
			if t.state=="倒": break
			await physics_frame
		await frames(200)
		await fix(a,Vector3(5,0.1,8),a.to_global(Vector3(17,1.4,0)),"奶罐车倒车")
		for i in 60*40:
			if t.state=="停": break
			await physics_frame
		p.global_position = a.to_global(Vector3(15.4,0.1,-4.0))
		await frames(4)
		t._grab()
		await fix(a,Vector3(15.6,0.1,-8.4),a.to_global(Vector3(17.6,1.1,-7.6)),"接奶管")
		await fix(a,Vector3(15.4,0.1,-3.2),a.to_global(Vector3(15,0.9,-8)),"接奶管三人称",true)
		t._port()
		t._valve()
		await fix(a,Vector3(16.0,0.1,-2.9),a.to_global(Vector3(14.6,0.8,-6.6)),"灌奶")
		await fix(a,Vector3(22,0.1,-13),a.to_global(Vector3(16,1.4,-5)),"灌奶远看",true)
		f.take_off()
	if want("下地"):
		a = f.areas["大田"]
		for q in [[0,"点播器","点种"],[1,"锄头","锄草"]]:
			await season(q[0])
			f.take_tool(q[1])
			var m: Vector3 = a.middle("玉米",37*a.lands["玉米"].n+10)
			await hold(a,m+Vector3(0,0.1,1.2),a.to_global(m),q[2],0.4)
			await hold(a,m+Vector3(0,0.1,1.2),a.to_global(m),q[2]+"三人称",0.4,true)
			if q[0]==1:
				var at := m+Vector3(0,0.1,1.2)
				await fix(a,at,a.to_global(m),"锄前")
				await hold(a,at,a.to_global(m),"锄完",0.9)
				await fix(a,at,a.to_global(m),"锄后")
			f.clear()
		await season(2)
		f.take({kind="背篓",title="背篓",mesh=a.pack("玉米",10),two=true,n=10,what="玉米"})
		var m: Vector3 = a.middle("玉米",37*a.lands["玉米"].n+10)
		await fix(a,m+Vector3(0,0.1,1.2),a.to_global(m),"掰玉米")
		a.today()["斗"] = 70
		a._show_load()
		await fix(a,a.CART+Vector3(-3,0.1,1.5),a.to_global(a.CART+Vector3(0,0.9,0)),"倒玉米",true)
		f.clear()
		await season(1)
	if want("菜园"):
		a = f.areas["菜园"]
		var v: Vector3 = a.plants[11][3]-a.HERE
		p.global_position = a.to_global(Vector3(-2,0.1,v.z))
		await frames(10)
		for i in [10,11,12,5,6]: a.put_cell(i,[0.1,-1.0,0.5,0.3,0.7][i%5],8.0)
		await fix(a,Vector3(-2.0,0.1,v.z),a.to_global(Vector3(v.x,0.1,v.z)),"菜园空窝")
		f.take({kind="水桶",title="水桶（8 瓢）",mesh=f.Art.load_mesh("桶"),two=true,n=8})
		await fix(a,Vector3(-2.0,0.1,v.z+0.6),a.to_global(Vector3(v.x+0.6,0.2,v.z)),"菜园浇水",true)
		f.clear()
	if want("地图"):
		p.third_person = false
		p.global_position = f.to_global(Vector3(-60,0.1,0))
		ui.atlas.set_expanded(true)
		await shot("地图",40)
