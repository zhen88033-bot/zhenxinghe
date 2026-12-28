extends RefCounted
## 快递、外卖和物流园的账，存在 life.data.logistics 里。时间都用绝对整点：日期 * 24 + 几点。
## 快递：{item, code, due, state}，state 是 路上、到站、取走。没人看见货车时，到了 due 也算到站。
## 网上能买的：[价钱, 拆开得到什么, 说明]
const GOODS := {
	"便当礼盒":[34,{food=4},"四份便当，比扫码买便宜"],
	"整箱矿泉水":[10,{water=5},"五瓶水"],
	"家庭药箱":[14,{medicine=2},"两盒常用药"],
	"牛肉干":[22,{food=1,mood=18},"草原风干的，越嚼越香"],
	"毛绒小羊":[26,{mood=35},"抱着很舒服"],
	"洗护套装":[16,{clean=70},"拆开就能用"],
}
## 老家寄来的，拆开进菜篮子
const HOME := {"老家的土豆":["土豆",20],"老家的鸡蛋":["鸡蛋",15],"老家的小米":["小米",20],"老家的大葱":["大葱",12]}
const MEALS := {"热菜套餐":["点菜","x03",16,{food=1}],"零食饮料":["零食","x01",6,{food=1}],"便当":["选便当","x02",10,{food=1}]}
const FEE := 4            ## 外卖配送费
const MOST := 6           ## 同时在路上和站里的快递最多几件
const HOURS := 5          ## 下单以后最晚几个钟头到站
const HOME_EVERY := 6     ## 老家隔几天寄一回

static func fresh() -> Dictionary: return {parcels=[],serial=0,sorted=0,sent=0,home=-1}

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	if d.is_empty(): return true
	if d.has("driver") and not load("res://脚本/司机经营账.gd").valid(d.driver): return false
	for k in ["serial","sorted","sent","home"]:
		if not d.get(k) is int or d[k]<-1 or d[k]>1000000000: return false
	if not d.get("parcels") is Array or d.parcels.size()>MOST+2: return false
	for q in d.parcels:
		if not q is Dictionary or not q.get("item") is String or not (GOODS.has(q.item) or HOME.has(q.item)): return false
		if not q.get("code") is String or q.code.length()>12 or not q.get("due") is int or absi(q.due)>2400000: return false
		if not q.get("state") in ["路上","到站","取走"]: return false
	return true

static func of(data: Dictionary) -> Dictionary:
	if data.get("logistics",{}).is_empty(): data.logistics = fresh()
	return data.logistics

## 记一件快递。取件码是 货架-层-号，照着码到驿站找
static func post(data: Dictionary, item: String, tick: int) -> Dictionary:
	var book := of(data)
	var taken: Array = book.parcels.map(func(q): return q.code)
	var code := ""
	while code=="" or code in taken:
		book.serial += 1
		var n: int = book.serial*7%36
		code = "%d-%d-%02d" % [1+n/12,1+n/4%3,1+n%4]
	var q := {item=item,code=code,due=tick+HOURS,state="路上"}
	book.parcels.append(q)
	return q

## 拆开。返回一句话，背包装不下时返回空的
static func open(data: Dictionary, item: String, change: Callable) -> String:
	if HOME.has(item):
		var row: Array = HOME[item]
		var shelf: Dictionary = data.pantry
		var had: int = shelf[row[0]].liang if shelf.has(row[0]) else 0
		shelf[row[0]] = {liang=mini(999,had+row[1]),fresh=1.0}
		change.call(5,15)
		return "老家寄来的%s，纸条上写着：别光吃外卖。放进菜篮子了" % row[0]
	var gain: Dictionary = GOODS[item][1]
	for k in ["food","water","medicine"]:
		if gain.has(k) and data.get(k,0)>=9: return ""
	for k in ["food","water","medicine"]:
		if gain.has(k): data[k] = mini(9,data.get(k,0)+gain[k])
	if gain.has("mood"): change.call(5,gain.mood)
	if gain.has("clean"): change.call(4,gain.clean)
	return "拆开了：%s，%s" % [item,GOODS[item][2]]
