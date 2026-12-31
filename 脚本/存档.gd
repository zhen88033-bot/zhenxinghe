extends RefCounted
## 单个存档位，手动存档和自动存档共用。先完整写入临时文件，读回校验后再替换。
const PATH := "user://village.save"
const TEMP := PATH + ".tmp"
const BACKUP := PATH + ".bak"
const Life := preload("res://脚本/生存.gd")
const Names := preload("res://脚本/旧地名.gd")
const VERSION := 2
const FASTEST := 1500.0  # 飞行速度最多能调到多快
static var pending := false
static var fresh_life := false  ## 封面点了「开始一生」

## 封面据此决定显不显示「继续游戏」：正档坏了还有备份也算。
static func has_save() -> bool:
	return not read_file(PATH).is_empty() or not read_file(BACKUP).is_empty()

static func read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 36 or file.get_length() > 1048576:
		return {}
	var digest := file.get_buffer(32)
	var data := file.get_buffer(file.get_length() - 32)
	if digest != _digest(data): return {}
	var value = Names.fix(bytes_to_var(data))
	if value is Dictionary and value.get("version") == VERSION and _valid(value):
		return value
	return {}

static func _digest(data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()

static func _valid(d: Dictionary) -> bool:
	if not d.get("date",3) is int or not d.get("weather_preview",-1) is int: return false
	if d.has("life") and not Life.valid(d.life): return false
	for key in ["position", "home", "town_home"]:
		if not d.get(key) is Vector3 or not d[key].is_finite(): return false
	for key in ["look", "home_look"]:
		if not d.get(key) is Vector2 or not d[key].is_finite(): return false
	for key in ["speed", "hour", "town_home_yaw"]:
		if not d.get(key) is float or not is_finite(d[key]): return false
	if d.speed < 2 or d.speed > FASTEST or d.hour < 0 or d.hour >= 24: return false
	for key in ["running", "flying", "in_city", "lamp"]:
		if not d.get(key) is bool: return false
	for key in ["pillow", "riding"]:
		if not d.get(key) is String: return false
	for key in ["doors", "trikes"]:
		if not d.get(key) is Dictionary: return false
	for key in d.trikes:
		if not key is String or not d.trikes[key] is Transform3D or not d.trikes[key].is_finite(): return false
	for key in d.doors:
		if not key is String or not d.doors[key] is bool: return false
	if not d.get("maintenance",{}) is Dictionary: return false
	if not d.get("lift", Vector3.ZERO) is Vector3 or not d.get("lift", Vector3.ZERO).is_finite(): return false  # 旧存档没有这一项
	if not d.get("birth_lift", Vector3.ZERO) is Vector3 or not d.get("birth_lift", Vector3.ZERO).is_finite(): return false
	if not d.get("moon", 0.0) is float or not is_finite(d.get("moon", 0.0)): return false  # 同上
	return true

# 场景里的门和车辆，按路径取名。电灯开关和窗帘也有 is_open，跟门记在一起。人在城里时村子不在场景里，也要算上
static func _things(scene: Node, travel: Travel) -> Dictionary:
	var roots := scene.get_children()
	for n in travel.village:
		if not n in roots: roots.append(n)
	var r := {"doors": {}, "trikes": {}}
	for root in roots:
		for n in [root] + root.find_children("*", "PhysicsBody3D", true, false):
			if not (n is Door or n is DriveVehicle or n is LampSwitch or n is Curtain): continue
			r["trikes" if n is DriveVehicle else "doors"][str(root.name) if n == root else "%s/%s" % [root.name, root.get_path_to(n)]] = n
	return r

static func save_game(scene: Node, dream: Dream, travel: Travel) -> bool:
	if scene.has_meta("online"): return false
	var p := dream.player
	if dream.state == Dream.BUSY or p.locked: return false
	var day := dream.day_night
	var asleep := dream.state == Dream.DREAMING
	p.life.sync_shops(day)
	p.life.sync_npcs(day.date)
	var things := _things(scene, travel)
	var doors: Dictionary = things.doors
	var trikes: Dictionary = things.trikes
	var snapshot := {
		"life": p.life.data, "version": VERSION, "position": travel.saved_position(),
		"third_person": p.third_person, "look": Vector2(p.cam.rotation.y, p.cam.rotation.x),
		"speed": p.fly_speed, "flying": p.flying,
		"date": day.date, "weather_preview": day.preview,
		"hour": day._awake_hour if asleep else day.hour, "running": day.running, "moon": day.moon_base,
		"pillow": str(scene.get_path_to(dream._pillow)) if asleep else "",
		"home": dream._from, "home_look": Vector2(dream._yaw, dream._pitch),
		"riding": trikes.find_key(p.riding) if p.riding else "", "lamp": p.riding != null and p.riding.lamp,
	}
	snapshot.merge(travel.snapshot())
	if travel.city.demolition: snapshot.demolition = travel.city.demolition.snapshot()
	if travel.house: snapshot.lift = travel.house.lift.snapshot()
	if travel.birth_home and travel.birth_home.lift: snapshot.birth_lift = travel.birth_home.lift.snapshot()
	for key in doors: doors[key] = doors[key].is_open
	snapshot.maintenance = {}
	snapshot.car_fires = {}
	for key in trikes:
		if trikes[key].damage_fx and trikes[key].damage_fx.age >= 0:
			snapshot.car_fires[key] = trikes[key].damage_fx.age
		snapshot.maintenance[key] = Vector2(trikes[key].fuel,trikes[key].condition)
		trikes[key] = trikes[key].transform
	snapshot.doors = doors
	snapshot.trikes = trikes
	var data := var_to_bytes(snapshot)
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	if not file: return false
	file.store_buffer(_digest(data))
	file.store_buffer(data)
	file.close()
	if read_file(TEMP).is_empty(): return false
	if not read_file(PATH).is_empty():
		if DirAccess.rename_absolute(PATH, BACKUP) != OK: return false
	return DirAccess.rename_absolute(TEMP, PATH) == OK

static func restore(scene: Node, dream: Dream, travel: Travel) -> String:
	if scene.has_meta("online"): return "同游中不能读档"
	var p := dream.player
	if dream.state == Dream.BUSY or p.locked: return "请等入梦、醒来或进城以后再读档"
	for path in [PATH, BACKUP]:
		var d := read_file(path)
		if d.is_empty(): continue
		p.locked = true  # 骑着车的先下来
		travel.arrange(false)
		var pillow := scene.get_node_or_null(d.pillow) as Pillow if d.pillow else null
		if d.pillow and not pillow:
			p.locked = false
			continue
		var things := _things(scene, travel)
		p.global_position = d.position
		# 沿用旧存档的 trikes 字段，新增车型在旧档里从初始停车点出发。
		for key in things.trikes:
			var car: DriveVehicle = things.trikes[key]
			var state = d.get("maintenance",{}).get(key,Vector2(100,100))
			if state is Vector2 and state.is_finite():
				car.fuel = clampf(state.x,0,100)
				car.condition = clampf(state.y,0,100)
			car.park(d.trikes.get(key, car.initial_transform))
			if car.damage_fx: car.damage_fx.restore(d.get("car_fires",{}).get(key,-1.0))
		for key in d.doors:
			if things.doors.has(key): things.doors[key].restore_open(d.doors[key])
		if travel.city.demolition: travel.city.demolition.restore(d.get("demolition",{}))
		travel.arrange(d.in_city)
		p.global_position = d.position
		if travel.house: travel.house.lift.restore(d.get("lift", Vector3(0, 0, -1)))
		p.look_to(d.look.x, d.look.y)
		p.flying = d.flying
		p.locked = false
		p.reset_physics_interpolation()
		dream.day_night.date = DayNight.from_legacy(int(d.get("date",3)))
		dream.day_night.preview = clampi(int(d.get("weather_preview",-1)),-1,7)
		dream.restore_sleep(pillow, d.home, d.home_look, d.hour, d.running)
		if d.has("moon"): dream.day_night.moon_base = d.moon  # 旧存档没记，就用现在的月相
		if things.trikes.has(d.riding):
			things.trikes[d.riding].mount(p, false)
			things.trikes[d.riding].lamp = d.lamp
		p.life.restore(d)
		# 切换人生模式会重新应用设置，随后恢复存档中允许玩家调整的项目。
		p.third_person = d.get("third_person", false) == true
		if not p.life.data.has("story"):
			p.fly_speed = d.speed
			dream.day_night.running = d.running
		# 人生住宅由 life.restore 按本次档案重建，初次从封面读档时此前还没有家门。
		if travel.birth_home:
			for door: Door in travel.birth_home.find_children("*", "Door", true, false):
				var key := "%s/%s" % [travel.city.name,travel.city.get_path_to(door)]
				door.restore_open(d.doors.get(key,door.is_open))
			if travel.birth_home.lift: travel.birth_home.lift.restore(d.get("birth_lift", Vector3(0, 0, -1)))
		travel.settle(d)
		return "已读取存档" if path == PATH else "已恢复上一次的备份"
	return "没有可用存档，文件可能已损坏或版本不兼容"
