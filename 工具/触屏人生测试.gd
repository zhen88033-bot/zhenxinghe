extends SceneTree
## 人生模式只用手指玩：开人生面板、写作业、上课答题、起身走人、和同学来往、返回键。
## APPDATA 指向空目录再跑：Godot --headless --path . --script res://工具/触屏人生测试.gd
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
const Words := preload("res://脚本/触屏用语.gd")
var fails := 0
var pad

func _initialize() -> void:
	OS.set_environment("DREAM_TOUCH", "1")
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("通过  " if ok else "失败  ", what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await physics_frame
	for i in 3: await process_frame

func finger(id: int, pos: Vector2, down := true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = down
	root.push_input(e, true)

func tap(code: int) -> void:
	pad._process(0)
	if not pad.buttons.has(code):
		check(false, "找不到按钮 %d，现有 %s" % [code, pad.buttons.values().map(func(b): return b[1])])
		return
	var at: Vector2 = pad.buttons[code][0].get_center()
	finger(1, at)
	finger(1, at, false)
	pad._process(0)

func label(code: int) -> String:
	pad._process(0)
	return pad.buttons[code][1] if pad.buttons.has(code) else ""

## 按钮都在屏幕里，互相不压
func tidy(where: String) -> void:
	pad._process(0)
	var all: Array = pad.buttons.values()
	var ok := true
	for i in all.size():
		if not Rect2(Vector2.ZERO, pad.size).encloses(all[i][0]): ok = false
		for j in i:
			if all[i][0].get_center().distance_to(all[j][0].get_center()) < (all[i][0].size.x + all[j][0].size.x) * .5 - 6:
				ok = false
				print("  重叠 ", all[i][1], " ", all[j][1])
	check(ok, where + "：按钮不出屏、不重叠")

func run() -> void:
	check(Words.words("按 E 起身，按住空格，按 Tab 做决定", "哭", "起身") == "点「起身」，按住「哭」，点「人生」做决定", "提示换成按钮名")
	check(Words.words("按 1 层　大堂　VIP E座") == "按 1 层　大堂　VIP E座", "楼层和英文不误改")
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui = current_scene.get_node("界面")
	pad = ui.get_node("触控")
	var p: Player = ui.player
	var life = ui.life_story
	await frames(30)
	for i in 400:
		if life.active() and not p.locked: break
		await physics_frame
	while ui.travel._busy: await physics_frame
	pad._process(0)
	check(label(KEY_SPACE) == "哭" and not pad.buttons.has(KEY_F) and not pad.buttons.has(KEY_Y) and not pad.buttons.has(KEY_I), "婴儿只有用得上的按钮")
	tidy("婴儿")
	tap(KEY_TAB)
	check(life.opened and paused and not pad.visible, "点人生打开面板")
	for view in [Vector2i(1600,900),Vector2i(2000,900),Vector2i(1600,1200)]:
		root.size = view
		var safe := Rect2(Vector2(84,42),Vector2(view)-Vector2(128,102))
		Engine.set_meta("test_safe_rect",safe)
		for i in 5: await process_frame
		var ok: bool = life.size.is_equal_approx(Vector2(view))
		for b in life.buttons:
			if b.visible: ok = ok and safe.encloses(b.get_global_rect()) and b.get_global_rect().size.y>=44
		check(ok,"人生面板按钮与模拟安全区 "+str(life.size))
	Engine.remove_meta("test_safe_rect")
	root.size = Vector2i(1600,900)
	await process_frame
	ui.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not life.opened and not paused and not ui.settings.panel.visible, "返回键收起人生面板")
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	day.date += 1
	while not Story.school_day(day.date) or not life.schoolday.monday(): day.date += 1
	s.seed = 43210
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 6.5
	life._restored()
	await life.go_home()
	await frames(10)
	tidy("小学生")
	s.hw = ["数学", "语文"]
	s.hw_day = day.date
	var desk = life.home_scenes
	desk.refresh()
	desk._sit_homework()
	pad._process(0)
	check(pad.visible and label(KEY_E) == "起身" and label(KEY_2) == "2", "写作业时有答题和起身")
	tidy("写作业")
	tap(KEY_1 + desk.question.answer)
	for i in 300:
		if s.hw.size() == 1: break
		await physics_frame
	check(s.hw.size() == 1, "点选项写完一科")
	tap(KEY_E)
	check(not p.locked and desk.busy == "", "没写完也能起身")
	await life.go_school()
	await frames(10)
	var room: Node3D = life.classroom
	var at: Vector3 = room.seats[room.my_seat]
	p.global_position = room.room.to_global(Vector3(at.x + .6, .3, at.z + .95))
	day.hour = 7.4
	var end := Time.get_ticks_msec() + 15000
	while room.mates.is_empty() and Time.get_ticks_msec() < end: await process_frame
	await frames(5)
	finger(0, pad.stick - Vector2(0, 100))
	room.sit()
	pad._process(0)
	check(pad.fingers.is_empty() and p._key(KEY_W) == 0, "坐下时摇杆松开")
	check(pad.visible and label(KEY_7) == "背课文", "早读能选背课文")
	tidy("早读")
	tap(KEY_7)
	check(label(KEY_1) == "1", "出题后换成答案按钮")
	tap(KEY_1 + room.question.answer)
	check("背课文" in life.schoolday.today().done, "点答案完成早读")
	day.hour = 8.02
	await frames(20)
	check(room.period == 0 and label(KEY_7) == "画画" and label(KEY_SPACE) == "到下课", "上课时的按钮")
	tidy("上课")
	tap(KEY_5)
	check(room.mode == "记笔记", "点笔记开始记")
	var look: Vector2 = room._look
	finger(2, Vector2(pad.size.x * .5, 300))
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = Vector2(pad.size.x * .5 + 80, 300)
	drag.relative = Vector2(80, 0)
	root.push_input(drag, true)
	finger(2, drag.position, false)
	check(room._look != look, "坐着滑动能环顾")
	tap(KEY_E)
	check(not room.seated and not p.locked and pad.buttons.has(KEY_W) == false and label(KEY_V) == "视角", "课上到一半起身走人")
	# 对准同学
	var m: Array = room.mates[0]
	s.pupil.items["铅笔"] = 1
	p.set_physics_process(false)
	p.target = m[3]
	pad._process(0)
	check(label(KEY_1) == "交换" and label(KEY_5) == "做客", "对准同学出现来往按钮")
	tidy("对准同学")
	tap(KEY_2)
	check(m[1].get("loan", false), "点借还借出铅笔")
	p.target = null
	var sites = life.schoolday.sites
	sites.begin("折纸飞机")
	pad._process(0)
	check(label(KEY_1) == "对折" and label(KEY_3) == "放飞", "玩游戏时按钮写着动作")
	tap(KEY_1)
	check(sites.step == 1, "点一下折一步")
	sites.cancel()
	p.set_physics_process(true)
	print("TOUCH LIFE PASS" if fails == 0 else "TOUCH LIFE FAIL %d" % fails)
	quit(fails)
