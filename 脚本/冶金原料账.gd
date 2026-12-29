extends RefCounted
## 铁矿实货沿用供货链账；煤粉辅料按矿区封装箱计量，与电厂和建材吨位分开。
const Supply := preload("res://脚本/供货链账.gd")
const CODES := ["B4","B2","B1"]
const PRODUCTS := [-1,0,2]
const GOODS := ["铁矿料","洗精煤","石粉"]
const SOURCES := ["北山铁矿样本场","枕钢热电厂煤场","苍岚山石料场"]
const COLORS := [Color("a45236"),Color("323644"),Color("b9b0a2")]
const INITIAL := 6
const PER_CASE := 6
const MAX := 1000000

static func fresh() -> Dictionary:
	return {"released":[0,0],"received":[0,0],"reserve":INITIAL,"heats":0}

static func valid(d: Variant) -> bool:
	if not d is Dictionary or not d.get("heats") is int or d.heats<0 or d.heats>MAX: return false
	if not d.get("reserve") is int or d.reserve<maxi(0,INITIAL-d.heats) or d.reserve>INITIAL: return false
	for field in ["released","received"]:
		if not d.get(field) is Array or d[field].size()!=2: return false
		for q in d[field]:
			if not q is int or q<0 or q>MAX: return false
	for i in 2:
		if d.received[i]>d.released[i] or INITIAL+PER_CASE*d.received[i]<d.heats: return false
	return true

static func book(life,write:=false) -> Dictionary:
	if write: return life.data.get_or_add("trade",{}).get_or_add("mill_feed",fresh())
	return life.data.get("trade",{}).get("mill_feed",fresh())

static func left(life,i: int) -> int:
	var d := book(life)
	if i>0: return INITIAL+PER_CASE*d.received[i-1]-d.heats
	var n: int = d.reserve
	for ore in Supply.ORES: n += Supply.available(life,"c10",ore)
	return n

static func waiting(d: Dictionary,i: int) -> int:
	return d.released[i-1]-d.received[i-1]

static func release(life,i: int) -> void:
	var d := book(life,true)
	d.released[i-1] = mini(MAX,d.released[i-1]+1)

static func missing(life) -> String:
	if left(life,0)<=0: return "缺铁矿料，去北山发运棚取货，送厂门左侧对应签收位"
	for i in [1,2]:
		if left(life,i)<=0: return "缺%s，去%s成品库取货并在复核台交接，再从旁边的黄架领运"%[GOODS[i],SOURCES[i]]
	return ""

static func complete(life,sku:String,event:String,hour:int) -> bool:
	var d := book(life,true)
	if d.heats>=MAX or not missing(life).is_empty(): return false
	var ore := ""
	for key in Supply.ORES:
		if Supply.available(life,"c10",key)>0:
			ore = key
			break
	var ok := Supply.deposit(life,"c10",sku,1,event,hour) if ore=="" else Supply.convert(life,"c10",ore,1,sku,1,event,hour)
	if not ok: return false
	if ore=="": d.reserve -= 1
	d.heats += 1
	return true
