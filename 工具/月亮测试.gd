extends SceneTree
## Godot --headless --script res://工具/月亮测试.gd
## 月相对照天文年历，再看月亮的升落、盈亏朝向、过夜、入梦和月光

var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _apart(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))

func _unix(text: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(text))

func _run() -> void:
	# 世界时，都是日食、月食或年历上的朔望，时刻准到分钟
	for q in [["2024-04-08T18:21:00", 0.0], ["2025-09-07T18:09:00", 180.0], ["2026-03-03T11:38:00", 180.0], ["2026-08-12T17:37:00", 0.0], ["2000-01-06T18:14:00", 0.0], ["2000-01-21T04:40:00", 180.0]]:
		var got := DayNight.real_moon(_unix(q[0])).x
		_check(_apart(got, q[1]) < 1.0, "%s 月相应为 %d 度，算出 %.2f" % [q[0], q[1], got])
	var scene := preload("res://场景/主场景.tscn").instantiate()
	root.add_child(scene)
	var day := scene.get_node("昼夜") as DayNight
	day.running = false
	day.date = DayNight.day_of(2026, 8, 15)  # 固定在八月中旬，和改真实日历前的节气一样
	for reach in [420.0, 72.0]:
		day.set_shadow_reach(reach)
		for light: DirectionalLight3D in [day.sunlight, day.starlight]:
			_check(light.directional_shadow_max_distance * light.directional_shadow_split_1 <= 18.0, "近处阴影范围过大")
	for h in [12.0, 0.0]:
		day.hour = h
		day.set_moon(180)
		var light := day.sunlight if h == 12.0 else day.starlight
		var changes := 0
		for i in 60:
			var before := light.basis
			day.hour += 1.0 / 3600.0
			if light.basis != before: changes += 1
			var dir := day.sun_direction() if h == 12.0 else day.moon_direction()
			_check(light.basis.z.angle_to(dir) < 0.001, "投影方向偏离日月")
		_check(changes > 0 and changes < 10, "一分钟内投影方向更新次数异常 %d" % changes)
	# 日、月都从同一套坐标来，太阳的两种算法要对得上（离地平线远的时候没有折射）
	for h in [1.0, 12.0, 15.0]:
		day.hour = h
		_check((day.sky_turn() * day._ecliptic(day._sun_longitude(), 0)).distance_to(day.sun_direction()) < 0.001, "黄道坐标和太阳对不上")
	day.hour = 0.0
	day.set_moon(180)
	_check(day.moon_direction().dot(day.sun_direction()) < -0.98, "满月应在太阳对面")
	_check(day.moon_direction().y > 0.3 and absf(day.moon_direction().x) < 0.2 and day.moon_direction().z > 0, "满月半夜应在正南")
	day.hour = 18.8
	day.set_moon(90)
	_check(absf(day.moon_direction().x) < 0.35 and day.moon_direction().z > 0, "上弦月傍晚应在正南附近")
	# 上弦月亮的是右半边（朝西，太阳落下的那边）
	_check(day.moon_direction().cross(day.sky_turn() * day._ecliptic(0, PI / 2)).dot(day.sun_direction()) > 0.5, "上弦月应右边亮")
	day.set_moon(270)
	_check(day.moon_direction().y < 0, "下弦月傍晚还没升起")
	# 过夜、往回拨，月相要连着走
	day.hour = 23.99
	day.set_moon(100)
	day.hour += 0.02
	_check(day.hour < 1 and _apart(day.moon_phase(), 100.01) < 0.01, "过了零点月相跳了")
	day.hour -= 0.02
	_check(day.hour > 23 and _apart(day.moon_phase(), 100) < 0.01, "往回拨过零点月相跳了")
	day.hour += 24.0
	_check(_apart(day.moon_phase(), 112.19) < 0.01, "一天应走 12.19 度")
	# 月光：满月亮，新月暗，灯从月亮那边照过来
	day.hour = 0.0
	day.set_moon(180)
	var bright := day.starlight.light_energy
	_check(day.starlight.basis.z.distance_to(day.moon_direction()) < 0.001, "月光方向不对")
	day.set_moon(0)
	_check(bright > 2.0 * day.starlight.light_energy and is_equal_approx(day.starlight.light_energy, day.night_starlight), "新月夜只该有星光")
	_check(day.starlight.basis.is_equal_approx(day._star_basis), "星光方向没还原")
	# 整晚月光不能跳变
	day.set_moon(130)
	day.hour = 18.0
	var last := day.starlight.light_energy
	var jump := 0.0
	for i in 1200:
		day.hour += 0.01
		jump = maxf(jump, absf(day.starlight.light_energy - last))
		last = day.starlight.light_energy
	_check(jump < 0.02, "月光跳变 %.3f" % jump)
	# 梦里还是原来的星河，醒来月相不变
	day.hour = 22.0
	day.set_moon(180)
	day.enter_dream()
	_check(is_equal_approx(day.starlight.light_energy, day._star_energy) and day.starlight.basis.is_equal_approx(day._star_basis) and day.starlight.light_color == day._star_color, "梦里的星光变了")
	day.leave_dream()
	_check(_apart(day.moon_phase(), 180) < 0.01, "醒来月相变了")
	print("月亮测试失败数 ", failures)
	quit(failures)
