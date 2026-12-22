extends SceneTree
## godot --headless --script res://工具/开局时间测试.gd

func _initialize() -> void:
	OS.set_environment("DREAM_BENCHMARK", "1")
	run.call_deferred()

func run() -> void:
	seed(20261222)
	var settings := preload("res://脚本/设置.gd").new()
	var day := DayNight.new()

	root.add_child(settings)
	settings.day = day
	assert(settings.v.start == 5 and settings.v.arrival < 0)
	for life in [false, true]:
		if life:
			settings.v.start = 4
			settings.v.arrival = 0
		var seasons := [0, 0, 0, 0]
		var hours := {}
		for i in 4000:
			settings.start_clock(life)
			seasons[day.quarter()] += 1
			assert(day.hour >= 0 and day.hour < 24)
			hours[floori(day.hour)] = true
		print("人生" if life else "探索", " 春夏秋冬 ", seasons, " 覆盖小时 ", hours.size())
		assert(seasons.min() > 850 and seasons.max() < 1150 and hours.size() == 24)
	settings.start_clock()
	assert(day.quarter() == 3 and day.hour == 0)
	settings.v.start = 0
	settings.v.arrival = 1290
	settings.start_clock()
	assert(day.date == DayNight.today() and day.hour == 21.5)
	for year in [2027, 2028]:
		var dates := {}
		for i in 12000:
			dates[DayNight.random_date(year)] = true
		for d in range(DayNight.day_of(year, 1, 1), DayNight.day_of(year + 1, 1, 1)):
			assert(dates.erase(d))
		assert(dates.is_empty())
	settings.free()
	day.free()
	print("开局时间测试通过")
	quit()

