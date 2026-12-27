extends RefCounted
## 全城大宗货里跟采矿业有关的两样：电厂的煤（够烧几天）、东篱水泥厂的石子（几吨）。
## 按整点往前推，离城、睡觉、快进都照样算；存在 life.data.trade.bulk。
##   hour 推到第几个钟头　coal 够烧几天　stone 几吨　way 你过磅放行、还在路上的石子车 [几点到, 几吨]
##   last 上一车石子 [几点到, 几吨, 是不是你过的磅]　caught 你放走的超载车，路上叫人拦下几辆
##   tapped 哪趟煤车帮着验过　pushed 哪天帮着推过煤
const Climate := preload("res://脚本/日历天气.gd")
const FRESH := {"hour":-1,"coal":2.0,"stone":140.0,"way":[],"last":[],"caught":0,"tapped":-1,"pushed":-1}
const FULL := 3.0                          # 煤最多堆够烧三天
const COME := [1,9,17]                     # 运煤列车几点停稳，跟 运煤列车.gd 一致
const UNLOAD := 3                          # 分几个钟头卸完
const PIT := 260.0                         # 料仓最多堆几吨
const EAT := 9.0                           # 水泥厂一个钟头用几吨
const RESERVE := 40.0                      # 余量不足就不派常规车
const OPEN := Vector2i(7,23)
const TRUCKS := [8,10,12,14,16,18]         # 石子车几点到
const TRUCK := 24.0
const ROAD := 2                            # 从苍岚山开到东篱几个钟头
const LONGEST := 24*6                      # 隔得再久也只推这么多，再早的早就烧完了

static func valid(b: Variant) -> bool:
	if not b is Dictionary: return false
	for key in ["hour","caught","tapped","pushed"]:
		if not b.get(key,0) is int or b.get(key,0)<-1 or b.get(key,0)>1000000000: return false
	for q in [["coal",FULL],["stone",PIT]]:
		var v: Variant = b.get(q[0],0.0)
		if not v is float or not is_finite(v) or v<0 or v>q[1]: return false
	var way: Variant = b.get("way",[])
	if not way is Array or way.size()>40: return false
	for q in way: if not _trip(q,2): return false
	var last: Variant = b.get("last",[])
	return last is Array and (last.is_empty() or _trip(last,3) and last[2] is bool)

static func _trip(q: Variant, n: int) -> bool:
	return q is Array and q.size()==n and q[0] is int and q[0]>=0 and q[1] is float and is_finite(q[1]) and q[1]>=0 and q[1]<=60

## 供暖的日子烧得多
static func burn(date: int) -> float:
	if date!=_day:
		_day = date
		_rate = 1.35 if Climate.quarter(date)==3 else 1.0
	return _rate
static var _day := -1
static var _rate := 1.0
## 下雪路滑，车皮也冻底，一趟只卸得下大半
static func snowy(h: int) -> bool: return Climate.forecast(floori(h/24.0),posmod(h,24))==6

## 账推到眼下，回来的就是存档里那一页
static func now(life, day) -> Dictionary:
	var b: Dictionary = life.data.get_or_add("trade",{}).get_or_add("bulk",{})
	for key in FRESH:
		if not b.has(key): b[key] = [] if FRESH[key] is Array else FRESH[key]
	var to: int = day.date*24+floori(day.hour)
	if b.hour<0 or to<b.hour: b.hour = to   # 头一回，或者把日子往回拨了
	for h in range(maxi(b.hour,to-LONGEST)+1,to+1): _step(b,h)
	b.hour = to
	return b

static func _step(b: Dictionary, h: int) -> void:
	var o := posmod(h,24)
	var rate := burn(floori(h/24.0))
	var aim := 1.5 if rate>1 else 2.2
	for t: int in COME:
		if o<t or o>=t+UNLOAD: continue
		var load_ := clampf(rate/3+(aim-b.coal)*0.15,0.1,0.75)*(0.6 if snowy(h) else 1.0)
		b.coal = minf(FULL,b.coal+load_/UNLOAD)
	b.coal = maxf(0,b.coal-rate/24)
	if o>=OPEN.x and o<OPEN.y: b.stone = maxf(0,b.stone-EAT)
	var mine := false
	for q in b.way.duplicate() if b.way else []:
		if q[0]>h: continue
		b.way.erase(q)
		b.stone = minf(PIT,b.stone+q[1])
		b.last = [h,q[1],true]
		mine = true
	if o in TRUCKS and not mine and b.stone<PIT-RESERVE:
		b.stone = minf(PIT,b.stone+TRUCK)
		b.last = [h,TRUCK,false]

## 你在石料场放走了一车石子。超载的到不了
static func ship(life, day, tons: float, over: bool) -> void:
	var b := now(life,day)
	if over: b.caught = mini(b.caught+1,1000000)
	elif b.way.size()<40: b.way.append([b.hour+ROAD,tons])

## 下一车石子几点到
static func next_truck(b: Dictionary) -> int:
	var stone: float = b.stone
	for h in range(b.hour+1,b.hour+49):
		var o := posmod(h,24)
		if o>=OPEN.x and o<OPEN.y: stone = maxf(0,stone-EAT)
		if o in TRUCKS and stone<PIT-RESERVE: return o
		for q in b.way:
			if q[0]==h: return o
	return TRUCKS[0]
