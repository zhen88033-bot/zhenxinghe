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
const Biz := preload("res://脚本/农场经营账.gd")
const Supply := preload("res://脚本/供货链账.gd")
const HANDFUL := 10
## 筐里的货：[一份几两, 收购价一斤几块, 一筐装几份, 颜色, 菜篮子里认不认]
const GOODS := {
	"黄瓜":[8,2.5,12,"477934",true], "菠菜":[6,2.6,12,"60943d",true],
	"香菇":[4,6.0,14,"865336",true], "红枣":[5,7.0,14,"ac3323",true],
	"蜂蜜":[5,18.0,8,"e59b23",true], "蜂蜡":[3,14.0,10,"f2ce74",false],
	"大虾":[5,22.0,10,"729897",true], "鲫鱼":[9,8.0,8,"73878a",true],
	"大白菜":[22,0.9,10,"a9c47a",true], "土豆":[24,1.3,10,"b8935a",true], "大葱":[16,2.0,10,"8fb56a",true],
	"番茄":[16,2.6,10,"cf3a28",true], "茄子":[16,2.8,10,"4b2a5a",true], "辣椒":[12,3.6,10,"c22a20",false],
	"玉米":[18,1.8,10,"e0b040",false], "鸡蛋":[1,4.0,30,"d9b08c",true], "鲤鱼":[18,6.5,8,"9a8a5a",true], "羊绒":[4,55.0,8,"e8e0d0",false]}
## 共享采收点。顺序对应当天已采份数，旧档缺项即未采。
const HARVEST := [
	["菜地",Vector3(9.25,0,6),"黄瓜","摘",4],
	["菜地",Vector3(10.85,0,6),"菠菜","拔",5],
	["苗圃",Vector3(-16.85,0,7),"红枣","摘",4],
	["苗圃",Vector3(-15.15,0,7),"香菇","采",4],
	["羊圈",Vector3(-16.75,0,7),"蜂蜜","取",2],
	["羊圈",Vector3(-15.25,0,7),"蜂蜡","收",3],
	["鱼塘",Vector3(6.25,0.72,10.32),"大虾","起笼收",2],
	["鱼塘",Vector3(7.75,0.72,10.32),"鲫鱼","抄",3]]
## 每组按同样顺序追加八个点，旧档的第一组编号不变。
const HARVEST_GROUPS := 16
const RETAIL := 1.5          ## 自己摆摊比收购价贵几成
const RENT := {"地":40,"棚":90}
const TERM := 30             ## 包一回管多少天
const SIZE := {"地":Vector2i(10,8),"棚":Vector2i(14,4)}
const PITS := 22             ## 林带上留的树坑
const LAMB := 90
const FLOCK := 4             ## 自己最多养几只
const BASKETS := 56
const PLACES := ["地","车","秤","手"]
const WAGE := 20.0           ## 一件活的工钱 = 20 元 × 现实几分钟 × 工种档 × 手艺
const BASE := 45             ## 换了工装的底薪，在岗六个钟头拿满
const BASE_HOURS := 6.0
const TRUCK := [10.0,18.0]   ## 奶罐车一天两趟，几点来
const HAUL := 2.0            ## 开到乳品厂几个钟头
const NIGHT := 320.0         ## 旧档/旧展示用参考量，不再作为实际供货来源
const DairyCare := preload("res://脚本/奶牛经营账.gd")
const COW := 14.0            ## 一头牛挤一回，公斤
const CREW := 11.0           ## 大田上马婶他们一天干几片
const WORKERS := ["老田","段姨","石大爷","乌兰","林师傅","于叔"]
const WATERED := 24.0        ## 浇一回水管多少个钟头

## 后来加的几项，老存档里没有就补上
const FIELD := {"玉米":480,"油葵":462}   ## 大田每块地分几片，见 大田.gd 的 LANDS
static func later() -> Dictionary: return {"milk":{"tank":0.0,"last":-1,"runs":[]},"field":{},"garden":PackedFloat32Array(),"树盘覆盖":0,"cooperation":{"date":-1,"zones":{}}}

static func fresh() -> Dictionary:
	var trees := []
	for i in PITS: trees.append([0,0.0,0.0])
	return {"last":-1.0,"plots":{"地":[-1,blank("地")],"棚":[-1,blank("棚")]},"baskets":[],"owed":{},"done":{},
		"today":{"date":-1},"trees":trees,"sheep":[],"calves":0,"pump":[0,0],"trust":0}.merged(later())

## 一块地的格子：每格四个数，翻过没有、种的第几样（0 没种）、长了几成、还湿几个钟头
static func blank(key: String) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(SIZE[key].x*SIZE[key].y*4)
	return a

static func book(life) -> Dictionary:
	if not life.data.get("farm",{}) is Dictionary or life.data.get("farm",{}).is_empty(): life.data.farm = fresh()
	var d: Dictionary = life.data.farm
	if not d.has_all(["milk","field","garden","树盘覆盖","cooperation"]): d.merge(later())
	return d

## 农场按实际收购批次记序号，跨日或重载不重用；私有筐未售出不能入公司账。
static func publish(life,site: String,sku: String,n: int,label: String,now: int) -> bool:
	var d := book(life)
	var seq: int = d.get("supply_seq",0)+1
	var event := "farm:%s:%d"%[label,seq]
	if not Supply.deposit(life,site,sku,n,event,now): return false
	d["supply_seq"] = seq
	return true

## 每个棚果在实际分拣时记录游戏重量，私田一份按原秤 16 两。
static func publish_tomatoes(life,weights: Array,source: String,label: String,now: int) -> bool:
	var d:=book(life)
	var seq: int=d.get("supply_seq",0)+1
	if not Supply.deposit_tomatoes(life,weights,source,"farm:%s:%d"%[label,seq],now):return false
	d["supply_seq"]=seq
	return true

## 玩家和工友公用本轮牛编号；工友最多挤这一轮未挤过的六头。
static func crew_milk(life, date: int, round_name: String, herd: int, excluded := []) -> int:
	var d := book(life)
	var t := today(d,date)
	var got: Array = t.get(round_name,[])
	var n := 0
	for i in herd:
		if i in got or i in excluded: continue
		got.append(i)
		n += 1
		d.milk.tank += DairyCare.collect(d,date)
	t[round_name] = got
	return n

## 奶的物理罐装完成后才成立出货合同。货物留在原库直至装车成功。
static func milk_load(life,trip_id: int,now: int,due: int,amount: float,own: bool) -> int:
	var m: Dictionary = book(life).milk
	if trip_id<0 or trip_id<=m.last: return -1
	var qty := roundi(maxf(0.0,minf(amount,float(m.tank))))
	if qty>0 and not Supply.deposit(life,"farm_milk","milk_raw",qty,"farm:milk:produce:%d"%trip_id,now): return -1
	m.tank = 0.0
	m.last = trip_id
	var send := mini(1000,Supply.available(life,"farm_milk","milk_raw"))
	if send<=0: return -1
	var id := Supply.reserve(life,"milk_raw",send,"farm:milk:trip:%d"%trip_id,now)
	if id<0: return -1
	if not Supply.loaded(life,id):
		Supply.cancel(life,id,now)
		return -1
	m.runs.append([float(due),float(send),int(own),id])
	return id

static func pending_milk(life) -> int:
	for run in life.data.get("farm",{}).get("milk",{}).get("runs",[]):
		if run.size()==4 and Supply.get_shipment(life,run[3]).get("stage")=="loaded": return run[3]
	return -1

## 路口已驶出或以原真实离屏路线接管，才真正起运。读档仍保留已装未发的奶。
static func milk_depart(life,id: int,now: int,due: int) -> bool:
	if not Supply.depart(life,id,now,due): return false
	for run in book(life).milk.runs:
		if run.size()==4 and run[3]==id: run[0] = float(due)
	return true

## 不在场的原奶车完成装运，直接交给既有两小时路线。
static func milk_ship(life,trip_id: int,now: int,due: int,amount: float,own: bool) -> int:
	var id := milk_load(life,trip_id,now,due,amount,own)
	if id<0 or not milk_depart(life,id,now,due): return -1
	return id

## 旧存档三元组仍可用于旧接奶工资，但不会变造真实供货。不在厂里的到站仅推进已发车的有效路线。
static func milk_arrivals(life, now: float, auto_accept := false) -> void:
	var m: Dictionary = life.data.get("farm",{}).get("milk",{})
	var runs: Array = m.get("runs",[])
	for run in runs.duplicate():
		if run.size()==3:
			if now-run[0]>=24: runs.erase(run)
			continue
		var r := Supply.get_shipment(life,run[3])
		if r.is_empty() or r.stage in ["accepted","cancelled"]:
			runs.erase(run)
			continue
		if r.stage=="transit" and now>=r.due:
			Supply.arrive(life,run[3],"c1",floori(now),false)
		if auto_accept and now>=run[0]+2:
			milk_taken(life,run,now)

## 已经到了乳品厂、还没接下来的那车奶：[几点到, 多少公斤, 是不是你装的, 供货单号(可选)]
static func milk_at_gate(life, now: float) -> Array:
	milk_arrivals(life,now)
	var runs: Array = life.data.get("farm",{}).get("milk",{}).get("runs",[])
	for i in range(runs.size()-1,-1,-1):
		var r: Array = runs[i]
		if r[0]<=now and (r.size()==3 and now-r[0]<24 or r.size()==4 and Supply.get_shipment(life,r[3]).get("stage")=="arrived"): return r
	return []
static func milk_taken(life, run: Array, now := -1.0) -> bool:
	var runs: Array = life.data.get("farm",{}).get("milk",{}).get("runs",[])
	if not run in runs: return false
	if run.size()==4 and (now<run[0] or not Supply.accept(life,run[3],"c1",floori(now))): return false
	runs.erase(run)
	return true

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

## 仅实际场部收购，不改变村集零售、其他庄稼或原工资。价格和过秤均使用原实际重量。
static func wholesale_price(life,q:Dictionary,tick:int)->int:
	if q.what!="番茄":return price(q)
	return maxi(1,roundi(jin(q)*Supply.tomato_quote(life,tick).buy/100.0))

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

static func _later(d: Dictionary) -> bool:
	if not _int(d.get("树盘覆盖",0),0,(1<<PITS)-1): return false
	var m: Variant = d.get("milk",later().milk)
	if not m is Dictionary or not _num(m.get("tank"),0,1e6) or not _int(m.get("last"),-1,100000000) or not m.get("runs") is Array or m.runs.size()>160: return false
	if not DairyCare.valid(m): return false
	for r in m.runs: if not r is Array or r.size() not in [3,4] or not _num(r[0],0,1e9) or not _num(r[1],0,1e6) or not _int(r[2],0,1) or (r.size()==4 and not _int(r[3],1,1000000000)): return false
	var g: Variant = d.get("garden",later().garden)
	if not g is PackedFloat32Array or g.size()>400 or g.size()%2: return false
	for i in g.size(): if not _num(float(g[i]),-1,1000.0 if i%2 else 1.0): return false
	var f: Variant = d.get("field",{})
	if not f is Dictionary or f.size()>8: return false
	if f.is_empty(): return true
	if not _int(f.get("stamp"),-1,10000000) or not _num(f.get("crew"),0,1000) or not _int(f.get("day",-1),-1,10000000) or not _int(f.get("crew_haul",0),0,4): return false
	for key in FIELD:
		if not f.get(key) is PackedByteArray or f[key].size()!=FIELD[key]: return false
		for v in f[key]: if v>2: return false
	return true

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
	if not _later(d) or not _int(d.get("supply_seq",0),0,1000000000) or not Biz.valid(d): return false
	if d.has("村集") and not load("res://脚本/村集账.gd").valid(d["村集"]):return false
	var c: Variant = d.get("cooperation",later().cooperation)
	if not c is Dictionary or not _int(c.get("date"),-1,10000000) or not c.get("zones") is Dictionary or c.zones.size()>6: return false
	for key in c.zones:
		if key not in ["菜地","大棚","牧场","羊圈","苗圃","鱼塘"]: return false
		var r: Variant = c.zones[key]
		if not r is Dictionary or not _int(r.get("ready"),0,2) or not _int(r.get("delivered"),0,2) or not _int(r.get("done"),0,4) or not _int(r.get("auto"),0,2): return false
		if r.ready+r.done!=r.delivered+r.auto: return false
	var t: Variant = d.get("today")
	if not t is Dictionary or not _int(t.get("date"),-1,10000000) or t.size()>28: return false
	var picked: Variant = t.get("采收",[])
	if not picked is Array or picked.size()>HARVEST_GROUPS*HARVEST.size(): return false
	for i in picked.size():
		if not _int(picked[i],0,HARVEST[i%HARVEST.size()][4]): return false
	for k in t:
		if not k is String: return false
		var v: Variant = t[k]
		if v is int or v is bool: continue
		if not v is Array or v.size()>200 or v.any(func(x): return not x is int): return false
	return true
