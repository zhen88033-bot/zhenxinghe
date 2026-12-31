extends RefCounted

signal collapsed
signal restored
signal expired
signal message(words: String)
const NAMES := ["健康", "饱腹", "水分", "精力", "卫生", "心情"]
const STOPS := ["东院大门", "十字路口", "星华广场", "万民会堂", "望山路", "附属医院"]
const Citizen := preload("res://脚本/市民档案.gd")
const Story := preload("res://脚本/人生档案.gd")
const Shops := preload("res://脚本/店铺经营.gd")
const NpcLives := preload("res://脚本/NPC人生接入.gd")
const MilkMarket := preload("res://脚本/奶链市场.gd")
const NpcBook := preload("res://脚本/NPC人生账.gd")
const SUPPLIES := ["food","water","medicine"]
const Tea := preload("res://脚本/茶点.gd")
const DROP_LIMIT := 48
const INITIAL := {"outerwear":true,"inner":false,"bladder":25.0,"treats":{},"in_hand":"","drops":[],"shops":{},"city":Citizen.START, "needs":[100.0, 72.0, 68.0, 78.0, 85.0, 75.0], "cash":60, "food":2, "water":3,
	"job":"", "bonus":0.0, "orders":0, "enabled":true,
	"bank":0, "medicine":0, "housing":0, "decor":false, "room":false,
	"ticket":0, "meal":false, "car":"", "fleet":{}, "pantry":{}, "station":{}, "firehouse":{}, "trade":{}, "logistics":{}, "farm":{}, "phone":{}}
var held := {} # 尚未付款的实物，读档时退回货架
var data := INITIAL.duplicate(true)
var npc_generation := 0
var _npc_day := -1000001

func sync_npcs(date: int) -> void:
	if date==_npc_day:return
	_npc_day=date
	NpcLives.tick(self,date)
	if not data.shops.is_empty():MilkMarket.tick(self,date)

static func valid(d: Variant) -> bool:
	if d is Dictionary and d.get("explorer_sex", "男") not in ["男","女"]: return false
	if d is Dictionary and d.has("city") and not Citizen.valid(d.city): return false
	if d is Dictionary and d.has("story"):
		if not Story.valid(d.story): return false
		var switches = d.story.get("interior", {})
		if not switches is Dictionary: return false
		for key in switches:
			if key not in ["灯","电视","窗帘","衣柜门","冰箱门","抽屉","水龙头"] or not switches[key] is bool: return false
	if not d is Dictionary or not d.get("needs") is Array or d.needs.size() != NAMES.size(): return false
	if not d.get("outerwear",true) is bool or not d.get("inner",false) is bool: return false
	if d.get("inner",false) and d.get("outerwear",true): return false
	var bladder = d.get("bladder",25.0)
	if not (bladder is float or bladder is int) or not is_finite(bladder) or bladder < 0 or bladder > 100: return false
	var treats = d.get("treats",{})
	if not treats is Dictionary: return false
	for key in treats:
		if key not in Tea.MENU or not treats[key] is int or treats[key]<1 or treats[key]>9: return false
	if d.get("in_hand","")!="" and not treats.has(d.in_hand): return false
	var drops = d.get("drops",[])
	if not drops is Array or drops.size() > DROP_LIMIT: return false
	for item in drops:
		if not item is Dictionary or not item.get("key") is String: return false
		if item.key in Tea.MENU:
			if item.has("liang") or item.has("fresh"): return false
		elif item.key not in SUPPLIES:
			if item.key not in FRUIT and not SOLO.has(item.key): return false
			if not item.get("liang") is int or item.liang < 1 or item.liang > PORTION: return false
			if not item.get("fresh") is float or not is_finite(item.fresh) or item.fresh < 0 or item.fresh > 1: return false
		if not item.get("at") is Vector3 or not item.at.is_finite() or item.at.length() > 1000000: return false
		if not item.get("city") is bool: return false
	if d.has("hotel_card") and not preload("res://脚本/宾馆房卡.gd").valid(d.hotel_card):return false
	if d.has("npc_lives") and not NpcBook.validate(d.npc_lives): return false
	if not preload("res://脚本/校园约定账.gd").cross_valid(d):return false
	if d.has("career_development") and not preload("res://脚本/代表职业账.gd").valid(d.career_development):return false
	if not preload("res://脚本/家庭日常账.gd").valid(d.get("home_daily",{})): return false
	if not Shops.valid(d.get("shops",{})): return false
	if not preload("res://脚本/诊疗.gd").valid(d.get("visit",{})): return false
	if not preload("res://脚本/派出所.gd").valid(d.get("station",{})): return false
	if not preload("res://脚本/消防训练.gd").valid(d.get("firehouse",{})): return false
	if not preload("res://脚本/行业账.gd").valid(d.get("trade",{})): return false
	if not preload("res://脚本/物流账.gd").valid(d.get("logistics",{})): return false
	if not preload("res://脚本/农场账.gd").valid(d.get("farm",{})): return false
	if not preload("res://脚本/手机账.gd").valid(d.get("phone",{})): return false
	var sports = d.get("sports",{})
	if not sports is Dictionary: return false
	for kind in sports:
		if kind not in ["足球","篮球","排球","乒乓球","羽毛球","网球"]: return false
		if not sports[kind] is int or sports[kind]<0 or sports[kind]>100: return false
	var neighbors = d.get("neighbors",{})
	if not neighbors is Dictionary: return false
	for key in neighbors:
		var record = neighbors[key]
		if not key is StringName and not key is String: return false
		if not record is Dictionary or not record.get("score") is int or record.score < 0 or record.score > 10: return false
		if not record.get("place") is String or not record.get("action") is String: return false
	for n in d.needs:
		if not n is float or not is_finite(n) or n < 0 or n > 100: return false
	for key in ["cash","food","water","orders"]:
		if not d.get(key) is int or d[key] < 0 or d[key] > 1000000000: return false
	if not d.get("purse",0) is int or d.get("purse",0) < 0 or d.get("purse",0) > 1000000000: return false
	for key in ["bank","medicine","housing","ticket"]:
		var cap := 2 if key in ["housing","ticket"] else 9 if key == "medicine" else 1000000000
		if not d.get(key,0) is int or d.get(key,0) < 0 or d.get(key,0) > cap: return false
	if not d.get("pantry",{}) is Dictionary: return false
	for title in d.get("pantry",{}):   # 菜市场买的菜：几两、多新鲜
		var q: Variant = d.pantry[title]
		if not title is String or not q is Dictionary or not q.get("liang") is int or q.liang < 0 or q.liang > 999: return false
		if not q.get("fresh") is float or not is_finite(q.fresh) or q.fresh < 0 or q.fresh > 1: return false
	for key in ["decor","room","meal"]:
		if not d.get(key,false) is bool: return false
	if not d.get("car","") is String or not d.get("fleet",{}) is Dictionary: return false
	for model in d.get("fleet",{}):
		var car: Variant = d.fleet[model]
		if not model is String or not car is Dictionary: return false
		for k in ["fuel","condition"]:
			if not car.get(k) is float or not is_finite(car[k]) or car[k] < 0 or car[k] > 100: return false
		if not car.get("blue") is bool or not car.get("tuned") is bool: return false
	return d.get("enabled") is bool and d.get("job") is String and (d.job == "" or d.job in STOPS) \
		and d.get("bonus") is float and is_finite(d.bonus) and d.bonus >= 0 and d.bonus <= 3

func medicine_block() -> String:
	if data.get("story",{}).get("injury","") != "" or not data.get("visit",{}).is_empty(): return "请到附属医院完成诊疗"
	if data.needs[0] >= 100: return "身体健康，无需治疗"
	if not data.medicine: return "请先买药"
	return ""

func restore(saved: Dictionary) -> void:
	held.clear()
	npc_generation+=1
	_npc_day=-1000001
	data = INITIAL.duplicate(true)
	data.merge(saved.get("life",{}).duplicate(true),true)
	if data.has("npc_lives") and NpcBook.validate(data.npc_lives):NpcBook.migrate(data.npc_lives)
	preload("res://脚本/行业账.gd").adopt(data)
	restored.emit()

## 无限钱：打开时手头的钱一直补到 ENDLESS，真正的余额记在 purse 里跟着存档走，关掉就换回来。
## 开着时花钱不动真余额，挣的、领的照样记进去。小学的零花钱同样处理
const ENDLESS := 900000000

func endless(on: bool) -> void:
	_endless(data,"cash",on)
	var pupil: Variant = data.get("story",{}).get("pupil")
	if pupil is Dictionary: _endless(pupil,"money",on)

static func _endless(d: Dictionary, key: String, on: bool) -> void:
	if on:
		if not d.has("purse"): d.purse = d[key]
		elif d[key] > ENDLESS: d.purse = mini(d.purse+d[key]-ENDLESS,ENDLESS)
		d[key] = ENDLESS
	elif d.has("purse"):
		d[key] = d.purse
		d.erase("purse")

## 界面上怎么写这笔钱：刚花掉一点、还没补满的也算无限
static func yuan(amount: int) -> String:
	return "无限" if amount > ENDLESS/2 else str(amount)

func vehicle(model: String) -> Dictionary:
	if not data.fleet.has(model):
		data.fleet[model] = {"fuel":100.0,"condition":100.0,"blue":false,"tuned":false}
	return data.fleet[model]

func can_run() -> bool:
	var n: Array = data.needs
	return not data.enabled or (n[0] > 20 and n[1] > 5 and n[2] > 5 and n[3] > 10)

## 手头的菜能做什么：[菜名, 用哪几样]，没有菜就是空的。前头几道是家常搭配，都凑不齐就单炒一样
const DISHES := [["葱爆羊肉",["羊腿肉","大葱"]],["鲤鱼炖豆腐",["鲤鱼","豆腐"]],["猪肉白菜炖粉条",["五花肉","大白菜","粉条"]],["土豆炖牛肉",["牛腱子","土豆"]],["红烧排骨",["排骨","土豆"]],
	["番茄炒鸡蛋",["番茄","鸡蛋"]],["香菇青菜",["香菇","菠菜"]],["菠菜炒鸡蛋",["菠菜","鸡蛋"]],["白菜豆腐汤",["大白菜","豆腐"]],["豆腐干炒豆芽",["豆腐干","豆芽"]],["拍黄瓜配莜面",["莜面","黄瓜"]],["红枣小米粥",["小米","红枣"]]]
const SOLO := {"蜂蜜":"蜂蜜水","鲫鱼":"清炖鲫鱼","五花肉":"红烧肉","羊腿肉":"手把羊肉","排骨":"清炖排骨","牛腱子":"酱牛肉","鲤鱼":"红烧鲤鱼","带鱼":"干煎带鱼","大虾":"白灼虾","花甲":"辣炒花甲","番茄":"糖拌番茄","土豆":"炒土豆丝","黄瓜":"拍黄瓜","茄子":"红烧茄子",
	"大白菜":"醋熘白菜","菠菜":"清炒菠菜","香菇":"蚝油香菇","豆腐":"家常豆腐","豆腐干":"炒豆腐干","豆芽":"清炒豆芽","粉条":"酸辣粉条","鸡蛋":"煎鸡蛋","小米":"小米粥","莜面":"莜面窝窝","红枣":"红枣茶","大葱":"葱花汤"}
const FRUIT := ["苹果","橙子","香蕉","葡萄"]
const PORTION := 5   ## 做一顿每样最多用几两

func dish(preferred := "") -> Array:
	var shelf: Dictionary = data.get("pantry",{})
	for row in DISHES:
		if preferred and preferred not in row[1]: continue
		if row[1].all(func(k): return shelf.has(k)): return row
	if preferred:
		return [SOLO[preferred],[preferred]] if SOLO.has(preferred) and shelf.has(preferred) else []
	for k in SOLO: if shelf.has(k): return [SOLO[k],[k]]
	return []

## 从菜里拿出一份，返回用掉的平均有多新鲜
func take(names: Array) -> float:
	var sum := 0.0
	for k in names:
		var q: Dictionary = data.pantry[k]
		sum += q.fresh
		q.liang -= mini(q.liang,PORTION)
		if q.liang<=0: data.pantry.erase(k)
	return sum/names.size()

func change(index: int, amount: float) -> void:
	if data.enabled and index in [1,2] and amount > 0:
		fill_bladder(minf(amount,100.0-data.needs[index]) * (.8 if index == 2 else .2))
	data.needs[index] = clampf(data.needs[index] + amount, 0, 100)

var preferences := {}

func fill_bladder(amount: float) -> void:
	var previous: float = data.bladder
	data.bladder = clampf(previous+amount,0,100)
	if previous < 80 and data.bladder >= 80: message.emit("有点憋了，找找公园公厕、家里或医院的卫生间")

func _rate(key: String) -> float:
	return preferences.get(key, 100) / 100.0

# 只结算实际度过的小时，调天色和读档不会重复扣除。
func advance(hours: float, running := false, sleeping := false) -> void:
	if not data.enabled or hours <= 0: return
	fill_bladder(hours*4)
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
		change(1, -h * _rate("hunger") * (3 if sleeping else 11 if running else 7))
		change(2, -h * _rate("thirst") * (4 if sleeping else 16 if running else 10))
		change(3, h * (13 * _rate("rest") if sleeping else (-11 if running else -5) * _rate("energy")))
		change(4, -h * _rate("hygiene") * (7 if running else 3))
		change(5, h * (2 if sleeping else (-8 if n[4] < 25 else -2) * _rate("mood")))
		if minf(n[1], minf(n[2], n[3])) <= 0:
			change(0, -22 * h * _rate("health_loss"))
		elif minf(n[1], minf(n[2], n[3])) >= 40:
			change(0, h * _rate("recovery") * (7 if sleeping else 2))
		if n[0] <= 0:
			var bill := mini(50, data.cash)
			data.cash -= bill
			data.needs = [55.0, 45.0, 45.0, 45.0, 40.0, 30.0]
			data.job = ""
			data.bonus = 0.0
			collapsed.emit()
			message.emit("体力透支，已原地急救　医疗费 ¥%d　配送中止" % bill)
			return
	if before and not can_run(): message.emit("身体虚弱，暂时不能跑步　打开生活面板补给或休息")

func reward() -> int:
	return (18 if data.job in ["东院大门","十字路口"] else 48) + (12 if data.bonus > 0 else 0) + (5 if data.needs[5] >= 70 else 0)

func sync_shops(day: DayNight) -> void:
	var tick := day.date*24+floori(day._awake_hour if day.dream>0 else day.hour)
	if data.shops.is_empty(): data.shops = Shops.create(tick,day.preview)
	MilkMarket.tick(self,day.date)
	if tick!=data.shops.last or day.preview!=data.shops.preview:
		Shops.advance(data.shops,tick,day.preview,Callable(),held,self)
