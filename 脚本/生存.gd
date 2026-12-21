extends RefCounted

signal collapsed
signal expired
signal message(words: String)
const NAMES := ["健康", "饱腹", "水分", "精力", "卫生", "心情"]
const STOPS := ["东院大门", "十字路口", "新华广场", "人民会堂", "中山路", "附属医院"]
const Citizen := preload("res://脚本/市民档案.gd")
const INITIAL := {"city":Citizen.START, "needs":[100.0, 72.0, 68.0, 78.0, 85.0, 75.0], "cash":60, "food":2, "water":3,
	"job":"", "bonus":0.0, "orders":0, "enabled":true}
var data := INITIAL.duplicate(true)

static func valid(d: Variant) -> bool:
	if d is Dictionary and d.has("city") and not Citizen.valid(d.city): return false
	if not d is Dictionary or not d.get("needs") is Array or d.needs.size() != NAMES.size(): return false
	for n in d.needs:
		if not n is float or not is_finite(n) or n < 0 or n > 100: return false
	for key in ["cash","food","water","orders"]:
		if not d.get(key) is int or d[key] < 0 or d[key] > 1000000000: return false
	return d.get("enabled") is bool and d.get("job") is String and (d.job == "" or d.job in STOPS) \
		and d.get("bonus") is float and is_finite(d.bonus) and d.bonus >= 0 and d.bonus <= 3

func restore(saved: Dictionary) -> void:
	data = saved.get("life", INITIAL).duplicate(true)
	if not data.has("city"): data.city = Citizen.START.duplicate(true)

func can_run() -> bool:
	var n: Array = data.needs
	return not data.enabled or (n[0] > 20 and n[1] > 5 and n[2] > 5 and n[3] > 10)

func change(index: int, amount: float) -> void:
	data.needs[index] = clampf(data.needs[index] + amount, 0, 100)

# 只结算实际度过的小时，调天色和读档不会重复扣除。
func advance(hours: float, running := false, sleeping := false) -> void:
	if not data.enabled or hours <= 0: return
	data.city.hours += hours
	if data.city.lease > 0:
		data.city.lease = maxf(0, data.city.lease - hours)
		if data.city.lease == 0:
			expired.emit()
			message.emit("租期已满，续租后恢复家具与回家服务")
	var n: Array = data.needs
	var before := can_run()
	var bonus: float = data.bonus
	data.bonus = maxf(0, bonus - hours)
	if bonus > 0 and data.bonus == 0: message.emit("加急奖励已过期，仍可送达领取运费")
	while hours > 0:
		var h := minf(hours, 0.1)
		hours -= h
		change(1, -h * (3 if sleeping else 11 if running else 7))
		change(2, -h * (4 if sleeping else 16 if running else 10))
		change(3, h * (13 if sleeping else -11 if running else -5))
		change(4, -h * (7 if running else 3))
		change(5, h * (2 if sleeping else -8 if n[4] < 25 else -2))
		if minf(n[1], minf(n[2], n[3])) <= 0:
			change(0, -22 * h)
		elif minf(n[1], minf(n[2], n[3])) >= 40:
			change(0, h * (7 if sleeping else 2))
		if n[0] <= 0:
			var bill := mini(50, data.cash)
			data.cash -= bill
			data.needs = [55.0, 45.0, 45.0, 45.0, 40.0, 30.0]
			data.job = ""
			data.bonus = 0.0
			collapsed.emit()
			message.emit("体力透支，已原地急救　医疗费 ¥%d　配送中止" % bill)
			return
	if before and not can_run(): message.emit("身体虚弱，暂时不能跑步　按 I 补给或休息")

func reward() -> int:
	return (18 if data.job in ["东院大门","十字路口"] else 48) + (12 if data.bonus > 0 else 0) + (5 if data.needs[5] >= 70 else 0)
