extends SceneTree
## 星河乐园固定机位截图。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/游乐园截图.gd -- [机位名 …]
## 图存到 .godot/游乐园/。「坐」开头的是真坐上去、从玩家眼睛里看出去。
## 园子自己的坐标：x 往东，z 往南。[机位, 看哪, 几点]
const VIEWS := {
	"俯视": [Vector3(0,190,10),Vector3(0,0,-1),12.0],
	"大门": [Vector3(66,2.4,87),Vector3(64,6,40),10.5],
	"主路": [Vector3(60,2.2,70),Vector3(62,5,10),10.5],
	"木马": [Vector3(56,2.2,20),Vector3(62,2.6,10),10.5],
	"摩天轮": [Vector3(58,2,-14),Vector3(48,18,-42),10.5],
	"过山车": [Vector3(8,30,30),Vector3(-46,4,-20),10.5],
	"翻圈": [Vector3(-50,3,-6),Vector3(-79,9,-20),10.5],
	"海盗船": [Vector3(29,3.2,0),Vector3(16,5,-14),10.5],
	"碰碰车": [Vector3(33,2.4,24),Vector3(20,0.6,22),10.5],
	"套圈": [Vector3(55.2,1.9,48),Vector3(50,0.6,48),10.5],
	"夜景": [Vector3(86,34,96),Vector3(30,8,-20),21.0],
	"夜摩天轮": [Vector3(60,2,-6),Vector3(50,15,-42),21.0],
	"夜主路": [Vector3(60,2.2,56),Vector3(62,5,10),21.0],
}
const RIDES := {"坐过山车":[5,13.0,Vector2(0,-0.12)],"坐摩天轮":[0,60.0,Vector2(0,-0.25)],"坐碰碰车":[4,9.0,Vector2(0,-0.1)],"坐过山车三人称":[5,14.0,Vector2(0.5,-0.2)]}
var park

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/游乐园/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var p := travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	park = travel.city.park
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
		var from: Vector3 = park.global_transform*v[0]
		p.global_position = Vector3(from.x,minf(from.y,60),from.z)
		cam.look_at_from_position(from,park.global_transform*v[1],Vector3.UP if title!="俯视" else park.global_basis*Vector3.FORWARD)
		travel._surround(true)
		for i in 26: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out+title+".jpg",0.9)
	p.cam.current = true
	p.set_physics_process(true)
	travel.day_night.hour = 10.5
	p.life.data.cash = 500
	for title: String in RIDES:
		if args.size() and not title in args: continue
		var q: Array = RIDES[title]
		var r: Node3D = park.rides[q[0]]
		p.global_position = park.to_global(Vector3(64,0.3,62))
		for i in 40: await physics_frame
		r.finish(3.0)
		if q[0]==5: r.gone = 0
		var pick := -1
		for i in r.seats.size():
			if not r.seats[i].guest and (q[0]!=0 or absf(r.turn_of(floori(i/2.0)))<0.17) and pick<0: pick = i
		if pick<0: r.angle = 0; pick = 0 if not r.seats[0].guest else 1
		p.third_person = title.ends_with("三人称")
		park.board(r,pick)
		if q[0]==4: p.touch_keys[KEY_W] = 1.0
		for i in int(q[1]*60):
			r.tick(1.0/60,true)   # 快进，不用真等那么久
			if i%30==0: await physics_frame
		p.touch_keys.clear()
		p.look_to(p._yaw,p._pitch)
		park._rel = q[2]
		park._sent = Vector2(p._yaw,p._pitch)
		park._settle = 0.0
		for i in 14: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out+title+".jpg",0.9)
		park._drop()
	quit()
