extends RefCounted
## 仅实际星兜沟番茄；单位为每斤元的百分之一、重量两。旧普通蔬菜价格不在这里。
const BASE_BUY:=260
const BASE_SELL:=400
const MIN_BUY:=180
const MAX_BUY:=420
const MIN_SELL:=300
const MAX_SELL:=600
const MAX_COUNTER:=1000000000
static func blank() -> Dictionary:
	return {"arrived":0,"sold":0,"farm":0,"missed":0,"miss_hours":[]}
static func fresh(day:int)->Dictionary:
	return {"day":day,"buy":BASE_BUY,"sell":BASE_SELL,"today":blank(),"previous":blank(),"direction":0}
static func _int(v:Variant,lo:int,hi:int)->bool:return v is int and v>=lo and v<=hi
static func valid(r:Variant)->bool:
	if not r is Dictionary or not _int(r.get("day"),0,41666666) or not _int(r.get("buy"),MIN_BUY,MAX_BUY) or not _int(r.get("sell"),MIN_SELL,MAX_SELL) or not _int(r.get("direction"),-1,1):return false
	for field in ["today","previous"]:
		var v:Variant=r.get(field)
		if not v is Dictionary:return false
		for k in ["arrived","sold","farm"]:if not _int(v.get(k),0,MAX_COUNTER):return false
		if not _int(v.get("missed"),0,3) or not v.get("miss_hours") is Array or v.miss_hours.size()!=v.missed:return false
		var hours:Dictionary={}
		for h in v.miss_hours:
			if not _int(h,0,23) or hours.has(h):return false
			hours[h]=true
	return true
## 每天第一次真实互动或报价时结算前一观察日；长时间未玩不会反复凭空涨跌。
static func roll(d:Dictionary,tick:int,stock_liang:int,create:=true)->Dictionary:
	var day:=floori(tick/24.0)
	if not d.has("tomato_market"):
		if not create:return fresh(day)
		d.tomato_market=fresh(day)
	var r:Dictionary=d.tomato_market
	if day<=r.day:return r
	var previous:Dictionary=r.today
	var demand:int=previous.sold+8*previous.missed # 缺货点击只表示一次购物意向，不是真实销量；折算压力权重。
	var oversupply:int=previous.arrived-demand
	var direction:=0
	if demand>0 and demand>previous.arrived and stock_liang<16:direction=1
	elif previous.arrived>0 and oversupply>=16 and stock_liang>=16:direction=-1
	r.direction=direction
	# 日变幅不超过原价10%，稳定于一天内；上下界限制游戏经济。
	r.buy=clampi(r.buy+direction*floori(r.buy*.10),MIN_BUY,MAX_BUY)
	r.sell=clampi(r.sell+direction*floori(r.sell*.10),MIN_SELL,MAX_SELL)
	r.day=day;r.previous=previous;r.today=blank()
	return r
static func add(d:Dictionary,tick:int,stock_liang:int,what:String,liang:int)->void:
	if liang<=0 or what not in ["arrived","sold","farm"]:return
	var r:=roll(d,tick,stock_liang)
	r.today[what]=mini(MAX_COUNTER,int(r.today[what])+liang)
static func missed(d:Dictionary,tick:int,stock_liang:int)->bool:
	if stock_liang>0:return false
	var r:=roll(d,tick,stock_liang)
	var hour:=posmod(tick,24)
	if r.today.missed>=3 or hour in r.today.miss_hours:return false
	r.today.miss_hours.append(hour)
	r.today.missed+=1
	return true
