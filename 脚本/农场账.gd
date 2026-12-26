extends RefCounted
## 星兜沟农场的账：种什么、一筐多重、什么价，还有存档里记哪些。只有数和校验，场面都在 农场.gd 和各片地自己的脚本里。
## 存在 life.data.farm。人、牲口今天站哪儿不存，按日子推；玩家动过的才记。

## 能种的：[名字, 一把种子多少钱, 长多少个钟头, 收成的货名, 模型, 模型几种]。一把种子种十窝
const CROPS := [
	["大白菜",4,14.0,"大白菜","白菜",4],
	["土豆",6,20.0,"土豆","土豆",2],
	["大葱",5,18.0,"大葱","葱",1],
	["番茄",9,30.0,"番茄","番茄",4],
	["茄子",9,30.0,"茄子","茄子",2],
	["辣椒",8,28.0,"辣椒","辣椒",2],
	["玉米",6,34.0,"玉米","玉米",4]]
const HANDFUL := 10
## 筐里的货：[一份几两, 收购价一斤几块, 一筐装几份, 颜色, 菜篮子里认不认]
const GOODS := {
	"大白菜":[22,0.9,10,"a9c47a",true], "土豆":[24,1.3,10,"b8935a",true], "大葱":[16,2.0,10,"8fb56a",true],
	"番茄":[16,2.6,10,"cf3a28",true], "茄子":[16,2.8,10,"4b2a5a",true], "辣椒":[12,3.6,10,"c22a20",false],
	"玉米":[18,1.8,10,"e0b040",false], "鸡蛋":[1,4.0,30,"d9b08c",true], "鲤鱼":[18,6.5,8,"9a8a5a",true], "羊绒":[4,55.0,8,"e8e0d0",false]}
const RETAIL := 1.5          ## 自己摆摊比收购价贵几成
const RENT := {"地":40,"棚":90}
const TERM := 30             ## 包一回管多少天
const SIZE := {"地":Vector2i(10,8),"棚":Vector2i(14,4)}
const PITS := 22             ## 林带上留的树坑
const LAMB := 90
const FLOCK := 4             ## 自己最多养几只
const BASKETS := 24
const PLACES := ["地","车","秤","手"]
const WAGE := 20.0           ## 一件活的工钱 = 20 元 × 现实几分钟 × 工种档 × 手艺
const BASE := 45             ## 换了工装的底薪，在岗六个钟头拿满
const BASE_HOURS := 6.0
const WORKERS := ["老田","段姨","石大爷","乌兰","林师傅","于叔"]
const WATERED := 24.0        ## 浇一回水管多少个钟头

static func fresh() -> Dictionary:
	var trees := []
	for i in PITS: trees.append([0,0.0,0.0])
	return {"last":-1.0,"plots":{"地":[-1,blank("地")],"棚":[-1,blank("棚")]},"baskets":[],"owed":{},"done":{},
		"today":{"date":-1},"trees":trees,"sheep":[],"calves":0,"pump":[0,0],"trust":0}

## 一块地的格子：每格四个数，翻过没有、种的第几样（0 没种）、长了几成、还湿几个钟头
static func blank(key: String) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(SIZE[key].x*SIZE[key].y*4)
	return a

static func book(life) -> Dictionary:
	if not life.data.get("farm",{}) is Dictionary or life.data.get("farm",{}).is_empty(): life.data.farm = fresh()
	return life.data.farm

## 今天干过的事，过了零点从头记
static func today(d: Dictionary, date: int) -> Dictionary:
	if d.today.get("date",-1)!=date: d.today = {"date":date}
	return d.today

static func pay(minutes: float, grade: float, count: int) -> int:
	return maxi(1,roundi(WAGE*minutes*grade*clampf(0.9+count*0.01,0.9,1.4)))

static func jin(q: Dictionary) -> float: return q.n*GOODS[q.what][0]/10.0 if q.what else 0.0
static func price(q: Dictionary, retail := false) -> int:
	if q.what=="": return 0
	return maxi(1,roundi(jin(q)*GOODS[q.what][1]*(RETAIL if retail else 1.0)))

static func sheep_price(s: Array) -> int: return LAMB+20*mini(s[1],8)

## 庄稼过了 hours 个钟头。露地冬天不长，旱了也不长；下雨顶一回浇水
static func grow(cells: PackedFloat32Array, hours: float, pace: float, rain := false) -> PackedFloat32Array:
	for i in range(0,cells.size(),4):
		if rain and cells[i]>0: cells[i+3] = maxf(cells[i+3],WATERED*0.5)
		if cells[i+3]<=0: continue
		var wet := minf(hours,cells[i+3])
		cells[i+3] -= wet
		var k := int(cells[i+1])
		if k>0: cells[i+2] = minf(1,cells[i+2]+wet*pace/CROPS[k-1][2])
	return cells

static func _int(v: Variant, lo: int, hi: int) -> bool: return v is int and v>=lo and v<=hi
static func _num(v: Variant, lo: float, hi: float) -> bool: return v is float and is_finite(v) and v>=lo and v<=hi

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	if d.is_empty(): return true
	if not _num(d.get("last"),-1,1e9) or not _int(d.get("calves"),0,99) or not _int(d.get("trust"),0,1000000): return false
	if not d.get("plots") is Dictionary or d.plots.size()!=SIZE.size(): return false
	for key in SIZE:
		var p: Variant = d.plots.get(key)
		if not p is Array or p.size()!=2 or not _int(p[0],-1,10000000) or not p[1] is PackedFloat32Array or p[1].size()!=SIZE[key].x*SIZE[key].y*4: return false
		for i in p[1].size():
			if not _num(float(p[1][i]),0,[1.0,float(CROPS.size()),1.0,1000.0][i%4]): return false
	if not d.get("baskets") is Array or d.baskets.size()>BASKETS: return false
	for q in d.baskets:
		if not q is Dictionary or not q.get("what") is String or not q.get("at") in PLACES or not q.get("pos") is Vector3 or not q.pos.is_finite(): return false
		if q.what!="" and not GOODS.has(q.what) or not _int(q.get("n"),0,GOODS[q.what][2] if q.what else 0): return false
	for k in ["owed","done"]:
		if not d.get(k) is Dictionary: return false
		for who in d[k]: if not who in WORKERS or not _int(d[k][who],0,1000000000): return false
	if not d.get("trees") is Array or d.trees.size()!=PITS: return false
	for t in d.trees: if not t is Array or t.size()!=3 or not _int(t[0],0,5) or not _num(t[1],0,1e9) or not _num(t[2],-1,1): return false
	if not d.get("sheep") is Array or d.sheep.size()>FLOCK: return false
	for s in d.sheep: if not s is Array or s.size()!=2 or not _num(s[0],0,1e9) or not _int(s[1],0,1000000): return false
	if not d.get("pump") is Array or d.pump.size()!=2 or not _int(d.pump[0],0,1000) or not _int(d.pump[1],0,5): return false
	var t: Variant = d.get("today")
	if not t is Dictionary or not _int(t.get("date"),-1,10000000) or t.size()>24: return false
	for k in t:
		if not k is String: return false
		var v: Variant = t[k]
		if v is int or v is bool: continue
		if not v is Array or v.size()>200 or v.any(func(x): return not x is int): return false
	return true
