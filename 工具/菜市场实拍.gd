extends SceneTree
## 菜市场的固定机位，改前、改后各拍一套，图在 .godot/菜市场/：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/菜市场实拍.gd -- 改后
## 头一回拍会把机位记进 机位.json，以后都照它拍，前后对得上。
const OUT := "res://.godot/菜市场/"
var travel: Travel
var you: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	create_timer(100,true,false,true).timeout.connect(func():
		push_error("实拍超时")
		quit(1))
	run.call_deferred()

func shot(title: String,eye: Vector3,aim: Vector3,hour: float) -> void:
	var city := travel.city
	travel.day_night.hour = hour
	you.global_position = city.to_global(eye)
	you.velocity = Vector3.ZERO
	travel._surround(true)
	for i in 90:
		you.global_position = city.to_global(eye)
		travel.day_night.hour = hour
		travel.day_night.preview = 2
		you.velocity = Vector3.ZERO
		await physics_frame
	var d := (city.to_global(aim)-you.eye()).normalized()
	you.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+title+".png")
	print("拍了 ",title)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	you = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	var tag: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "改后"
	var file := OUT+"机位.json"
	if not FileAccess.file_exists(file):
		var best := {}
		var dist := INF
		for p: Dictionary in travel.city.places:
			if p.k!="菜市场": continue
			var g := Vector2(p.gx,p.gz)
			var out := Vector2(sin(p.gyaw),cos(p.gyaw))
			var at := g-out*6.52
			var side := Vector2(out.y,-out.x)
			var ok := false   # 楼够宽，摆得下四间
			var mid := g
			for x in range(-1,2):
				for z in range(-1,2):
					var b: PackedFloat32Array = travel.city.boxes.get(Vector2i(floori(g.x/1250)+x,floori(g.y/1250)+z),PackedFloat32Array())
					for i in range(0,b.size(),7):
						var v := Vector2(b[i],b[i+1])-at
						if absf(v.dot(out))>0.1 or b[i+2]<12 or absf(v.dot(side))>b[i+2]: continue
						ok = true   # 市场占离牌子最近的四间，机位对着四间的正中
						var cols := floori(b[i+2]*2/4.2+0.001)
						var w := b[i+2]*2/cols
						var first := clampi(roundi(-v.dot(side)/w+cols/2.0-2),0,cols-4)
						mid = Vector2(b[i],b[i+1])+out*6.52+side*((first+2)*w-b[i+2])
			if ok and g.length()<dist:
				dist = g.length()
				best = {gx=mid.x,gz=mid.y,gyaw=p.gyaw,n=p.n}
		FileAccess.open(file,FileAccess.WRITE).store_string(JSON.stringify([best.gx,best.gz,best.gyaw,best.n]))
	var q: Array = JSON.parse_string(FileAccess.get_file_as_string(file))
	var t := Transform3D(Basis(Vector3.UP,q[2]),Vector3(q[0],0,q[1]))
	print(q)
	await shot(tag+"_门外",t*Vector3(9.6,0.2,5.2),t*Vector3(-2.5,1.9,-1),9)
	await shot(tag+"_门口",t*Vector3(0,0.2,3.6),t*Vector3(0,1.2,-6),9)
	await shot(tag+"_夜里",t*Vector3(9.6,0.2,5.2),t*Vector3(-2.5,1.9,-1),21.5)
	if tag!="改前":
		await shot("场内",t*Vector3(5.4,0.2,-1.3),t*Vector3(-5,1.0,-7),9)
		await buy(t)
	quit()

## 真的买一趟：挑、称、付，每一步拍一张，顺带量帧时间
func buy(t: Transform3D) -> void:
	var m = travel.city._details.interiors.sellers
	you.life.data.cash = 60
	var s: Dictionary = m.stalls[0]
	for g in m.people: if g.node.position.distance_to(s.at.origin)<4: g.node.position.x *= -1
	var hall: Transform3D = m.b.face
	var stand := func(x: float,look: Vector3) -> void:
		var eye: Vector3 = hall*(s.at*Vector3(x,0.05,0.62))
		for i in 6:
			you.global_position = travel.city.to_global(eye)
			you.velocity = Vector3.ZERO
			await physics_frame
			var d: Vector3 = (travel.city.to_global(hall*(s.at*look))-you.eye()).normalized()
			you.look_to(atan2(-d.x,-d.z),asin(d.y))
		await process_frame
	var snap := func(title: String) -> void:
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+title+".png")
		print("拍了 ",title," 提示：",you.target.prompt() if you.target else "")
	await stand.call(-0.9,s.bins[0].pieces[4].xf.origin)
	await snap.call("买_1挑")
	for q in [[0,4],[0,1],[1,2]]:
		await stand.call(-0.9,s.bins[q[0]].pieces[q[1]].xf.origin)
		if you.target: you.target.use()
	await stand.call(1.2,m.Bazaar.SCALE+Vector3(0,0.2,0))
	if you.target: you.target.use()
	for i in 100: await physics_frame
	await snap.call("买_2称")
	await stand.call(0.7,Vector3(0.95,1.4,-1.25))
	await snap.call("买_3付")
	if you.target: you.target.use()
	print("付完 ¥",you.life.data.cash,"　",you.life.data.pantry)
