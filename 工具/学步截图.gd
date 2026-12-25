extends "res://工具/学步测试.gd"
## 学步期的实拍，存到 .godot/学步截图/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --resolution 1280x720 --fixed-fps 60 --script res://工具/学步截图.gd
func snap(title: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/学步截图")
	root.get_texture().get_image().save_png("res://.godot/学步截图/%s.png" % title)

func from_behind(yaw: float, pitch := -.25) -> void:
	p.third_person = true
	p.look_to(yaw, pitch)
	await step_frames(40)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 10.0
	await world.go(true, world.city.get_node("进城的地方"))
	await toddler(2.4)
	nurse._rest = 900.0
	await step_frames(200)
	var home = world.birth_home
	# 积木
	var all := bricks()
	for i in 5: all[i].put(home.to_global(Vector3(.004 * (i % 3), .036 + .0702 * i, 1.85)))
	for i in 5: all[i].settle(true)
	at_spot(Vector3(0, 0, 2.35))
	hands.take(all[5])
	await step_frames(30)
	look_at_it(all[4].global_position + Vector3.UP * .035)
	await step_frames(20)
	await snap("积木")
	hands.drop()
	# 画墙
	var side := Vector3(-home.block.h + .06, .68, 3.15)
	at_spot(side * Vector3(1, 0, 1) + Vector3(.6, 0, 0))
	hands.take(toy("蜡笔"))
	await step_frames(20)
	var c: Vector3 = home.to_global(side)
	var z: Vector3 = home.global_basis.z
	var strokes := []
	var head := []
	for i in 46: head.append(c + z * cos(TAU * i / 42) * .13 + Vector3.UP * (sin(TAU * i / 42) * .12 + .08))
	strokes.append(head)
	for d in [-1, 1]:
		var eye := []
		for i in 8: eye.append(c + z * (.045 * d + .01 * cos(i)) + Vector3.UP * (.11 + .01 * sin(i)))
		strokes.append(eye)
	var smile := []
	for i in 16: smile.append(c + z * lerpf(-.06, .06, i / 15.0) + Vector3.UP * (.03 - .03 * sin(PI * i / 15.0)))
	strokes.append(smile)
	for d in [-1, 1]:
		var leg := []
		for i in 16: leg.append(c + z * d * (.04 + .003 * i) - Vector3.UP * (.04 + .015 * i))
		strokes.append(leg)
	for q in strokes:
		keys([])
		look_at_it(q[0])
		await step_frames(4)
		for v in q:
			look_at_it(v)
			keys([KEY_E])
			await step_frames(2)
	keys([])
	play._fresh = 0
	look_at_it(c + z * .1)
	await step_frames(260)
	await snap("画墙")
	hands.drop()
	# 大人来看画
	nurse._rest = 0.0
	nurse._start(nurse._awake()[0], "", [["起"], ["看画"]])
	at_spot(home.floor_near(side + Vector3(1.6, 0, .9)))
	await until(func(): return play.asking > 0, 30)
	look_at_it(home.to_global(side + Vector3(.5, .35, 0)))
	await step_frames(30)
	await snap("大人来看画")
	play._titled("爸爸")
	nurse.reset(false)
	nurse._rest = 900.0
	# 够饼干
	play.stool.position = Vector3(-home.block.h + .3, 0, play.rack_at().z)
	at_spot(Vector3(-home.block.h + .36, play.STEP + .01, play.rack_at().z))
	await step_frames(260)
	look_at_it(play.jar.global_position)
	await step_frames(10)
	await snap("够饼干")
	await from_behind(home.global_rotation.y + PI / 2 + .75, -.1)
	await snap("够饼干·旁人看")
	p.third_person = false
	# 趴下
	at_spot(Vector3(0, 0, 2.6))
	keys([KEY_C])
	await step_frames(20)
	at_spot(home.nooks[0])
	await step_frames(200)
	p.look_to(home.global_rotation.y + PI, 0)
	await step_frames(10)
	await snap("床底下")
	keys([])
	at_spot(Vector3(0, 0, 2.6))
	await step_frames(30)
	# 捂着眼数数
	nurse._rest = 0.0
	nurse._start(nurse._awake()[0], "", [["起"], ["数"]])
	await until(func(): return nurse.steps and nurse.steps[0][0] == "数" and nurse.t > 1.0, 15)
	var who = nurse.who
	at_spot(home.floor_near(who.at + Vector3(.3, 0, 1.5)))
	await step_frames(80)
	look_at_it(who.actor.to_global(Vector3(0, 1.2, 0)))
	await step_frames(10)
	await snap("数到十")
	nurse.reset(false)
	nurse._rest = 900.0
	# 递拖鞋
	who = life.household.people[0]
	who.out = true
	who.steps = [["进屋"], ["换鞋"]]
	who.at = Vector3(0, 0, home.plan.d - .75)
	who.ease = 0.0
	life.household._show(who, true)
	hands.take(toy("拖鞋"))
	at_spot(home.floor_near(Vector3(0, 0, home.plan.d - 2.1)))
	await step_frames(20)
	look_at_it(who.actor.to_global(Vector3(0, 1.0, 0)))
	await step_frames(60)
	await snap("递拖鞋")
	quit()
