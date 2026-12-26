extends SceneTree
## 设置 → 生活 → 无限钱：花不完、关掉还原、跟着存档走、零花钱、人生里也能开。
## DREAM_TEST=1，APPDATA 指向 .godot/test/roaming，加 --headless --script res://工具/无限钱测试.gd
const Life := preload("res://脚本/生存.gd")
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("通过  " if ok else "失败  ", message)
	if not ok: failed = true

func frames(n := 3) -> void:
	for i in n: await process_frame

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"): return quit(2)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(30)
	var ui = current_scene.get_node("界面")
	var s = ui.settings
	var life = ui.player.life
	s.change("rich", false)
	await frames()
	life.data.cash = 60
	life.data.enabled = true
	await frames()
	check(life.data.cash == 60 and not life.data.has("purse"), "关着时不动钱")
	check(not ui.phone.money(-1800, "买房"), "关着时钱不够买不了")
	s.change("rich", true)
	await frames()
	check(Life.yuan(life.data.cash) == "无限" and life.data.purse == 60, "打开后无限，原余额记着")
	for i in 3:
		check(ui.phone.money(-1800, "买房"), "花得出去")
		check(Life.yuan(life.data.cash) == "无限", "刚花完也显示无限")
		await frames()
	check(life.data.cash == Life.ENDLESS and life.data.purse == 60, "花多少都补满，真余额不动")
	life.data.cash += 135
	await frames()
	check(life.data.purse == 195, "挣的钱记进真余额")
	check(Life.valid(life.data), "开着时存档有效")
	var saved: Dictionary = life.data.duplicate(true)
	s.set_life_lock(true)
	check(s.v.rich, "人生里照样能用")
	s.change("rich", false)
	await frames()
	check(not s.v.rich and life.data.cash == 195 and not life.data.has("purse"), "人生里也能关，关掉换回真余额")
	s.set_life_lock(false)
	life.restore({"life": saved})
	await frames()
	check(life.data.cash == 195 and not life.data.has("purse"), "开着时存的档，关着读也还原")
	s.change("rich", true)
	life.restore({"life": saved})
	await frames()
	check(life.data.cash == Life.ENDLESS and life.data.purse == 195, "开着读档余额不丢")
	paused = true
	s.change("rich", false)
	await frames()
	check(life.data.cash == 195, "暂停着拨开关马上生效")
	paused = false
	# 零花钱和现金同一套，单独拿一份档案试
	var kid := Life.new()
	kid.data.story = {"pupil": {"money": 5}}
	kid.endless(true)
	kid.data.story.pupil.money -= 3
	kid.endless(true)
	check(kid.data.story.pupil.money == Life.ENDLESS, "零花钱也花不完")
	kid.endless(false)
	check(kid.data.story.pupil == {"money": 5} and kid.data.cash == 60, "零花钱还原")
	s._flush()
	print("无限钱测试 ", "FAIL" if failed else "PASS")
	quit(int(failed))
