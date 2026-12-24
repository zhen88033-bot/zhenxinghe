extends SceneTree
## 星华消防救援站固定机位截图。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/消防站截图.gd -- [机位名 …]
## 图存到 .godot/消防站/。坐标是站里自己的：x 往东，z 往南朝马路。[机位, 看哪, 几点]
const Station := preload("res://脚本/消防站.gd")
const VIEWS := {
	"俯瞰": [Vector3(34,34,42),Vector3(0,0,-10),10.5],
	"正门": [Vector3(6,2.0,20),Vector3(-3,3.2,0),10.5],
	"车库": [Vector3(0.6,1.8,-1.5),Vector3(-8,1.6,-9),10.5],
	"器材间": [Vector3(3.6,1.8,-8.2),Vector3(9.5,1.3,-13.5),10.5],
	"值班室": [Vector3(11.4,1.8,-0.8),Vector3(5.4,1.3,-5.2),10.5],
	"楼上": [Vector3(11.2,5.5,-6.6),Vector3(4,4.3,-8),10.5],
	"训练场": [Vector3(20,3.0,-20),Vector3(-6,2.8,-32),10.5],
	"夜景": [Vector3(12,4.0,24),Vector3(-4,3,0),21.0],
	"消防车": [Vector3(3,2.4,14),Vector3(-7,1.6,8),10.5],
	"车尾": [Vector3(-12.6,2.2,-0.2),Vector3(-7,1.5,8),10.5],
}
## 从玩家眼睛里看出去的几张
const PLAY := ["开车","开车三人称","驾驶位","喷水","喷水三人称","灭车火","夜里救火"]
var st
var p: Player
var travel: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, n := 20) -> void:
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/消防站/"+title+".jpg",0.9)

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/消防站/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.climate = Vector4.ZERO
	st = travel.city.firehouse
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	p.set_physics_process(false)
	for title: String in VIEWS:
		if args.size() and not title in args: continue
		var v: Array = VIEWS[title]
		travel.day_night.hour = v[2]
		if title in ["消防车","车尾"]: st.truck.position = Vector3(-7,Station.TOP,8)
		p.global_position = st.global_transform*(Vector3(v[0].x,0.2,v[0].z) if title!="楼上" else v[0]-Vector3.UP*1.6)
		cam.look_at_from_position(st.global_transform*v[0],st.global_transform*v[1])
		for q in st._shutters:
			q[0].scale.y = 0.04
			q[2] = 1.0
		travel._surround(true)
		await shot(title,26)
	st.truck.park(st.truck.initial_transform)
	p.cam.current = true
	p.set_physics_process(true)
	p.life.data.cash = 500
	ui.show()
	for title: String in PLAY:
		if args.size() and not title in args: continue
		travel.day_night.hour = 21.0 if title.begins_with("夜") else 10.5
		p.third_person = title.ends_with("三人称") or title=="夜里救火"
		if title in ["开车","开车三人称","驾驶位"]:
			if p.riding: p.riding.release()
			st.truck.park(Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-7,Station.TOP,3)))
			st.alarm(0)
			st.truck.mount(p,false)
			p.look_to(st.truck.yaw(),-0.12)
			await frames(30)
			if title=="驾驶位": p.look_to(p._yaw,-0.35)
			elif title=="开车三人称": p.look_to(p._yaw+0.5,-0.16)
			await shot(title,12)
			p.riding.release()
			st._clear_fire()
			st.truck.park(st.truck.initial_transform)
			continue
		if not st.duty: st._change()
		var f
		if title in ["灭车火","夜里救火"]:
			var pick := 0 if title=="灭车火" else 2
			var q: Array = Station.SITES[pick]
			st.alarm(pick)
			f = st.fire
			p.global_position = travel.city.to_global(q[1])+Basis(Vector3.UP,q[2])*Vector3(4.5,0.2,6)
			st.truck.global_transform = Transform3D(Basis(Vector3.UP,q[2]+2.4),travel.city.to_global(q[1])+Basis(Vector3.UP,q[2])*Vector3(9,0.05,-4 if pick==0 else 9))
		else:
			f = st.drill
			f.ignite(5)
			p.global_position = st.global_transform*(Station.PAN+Vector3(-1,0.1,6.5))
		await frames(20)
		for i in 5*60: f.tick(1.0/60)
		st.gun.drop()
		if f==st.fire: st._hose(st.truck)
		else: st._hose(null)
		await frames(3)
		aim(f.global_position+Vector3.UP*1.5)
		p.touch_keys[KEY_E] = 1.0
		await frames(3)
		st.gun._ready_to = true
		await frames(50)
		await shot(title,8)
		p.touch_keys.clear()
		st.gun.drop()
		if f==st.drill: f.quench()
	quit()

func frames(n: int) -> void:
	for i in n: await physics_frame
