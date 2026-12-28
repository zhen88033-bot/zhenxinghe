extends RefCounted
## 大宗货兼容页：stone(吨) / coal(烧几天) / way 仅是统一实物账镜像。
## 矿石由实际过磅、车辆离场、东篱卸空交接。煤由已有可验证铁轨列车发运与卸空。
const Climate := preload("res://脚本/日历天气.gd")
const Supply := preload("res://脚本/供货链账.gd")
const FRESH := {"hour":-1,"coal":2.0,"stone":140.0,"way":[],"last":[],"caught":0,"tapped":-1,"pushed":-1,"supply_migrated":false,"stone_serial":0,"rail_cursor":-1,"rail_pending":{}}
const FULL := 3.0
const COME := [1,9,17]
const UNLOAD := 3
const PIT := 260.0
const RESERVE := 40.0
const OPEN := Vector2i(7,23)
const ROAD := 2
const LONGEST := 24*6
# 游戏抽象单位：普通季每天24000单位，供暖季倍率沿用原模拟。不是真实能源或重量换算。
const COAL_DAY := 24000
const COAL_CAP := 72000

static func valid(b: Variant) -> bool:
	if not b is Dictionary: return false
	for key in ["hour","caught","tapped","pushed","rail_cursor"]:
		if not b.get(key,0) is int or b.get(key,0)<-1 or b.get(key,0)>1000000000: return false
	if not b.get("supply_migrated",false) is bool: return false
	if not b.get("stone_serial",0) is int or b.get("stone_serial",0)<0 or b.get("stone_serial",0)>1000000000: return false
	var pending: Variant = b.get("rail_pending",{})
	if not pending is Dictionary or pending.size()>18: return false
	for k in pending:
		if not k is int or k<0 or k>1000000000 or not pending[k] is int or pending[k]<1 or pending[k]>100000: return false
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

static func clock(day) -> int: return day.date*24+floori(day.hour)
static func burn(date: int) -> float:
	if date!=_day:
		_day = date
		_rate = 1.35 if Climate.quarter(date)==3 else 1.0
	return _rate
static var _day := -1
static var _rate := 1.0
static func snowy(h: int) -> bool: return Climate.forecast(floori(h/24.0),posmod(h,24))==6

static func _find(life, ref: String) -> int:
	for r in Supply.shipments(life):
		if r.ref==ref: return r.id
	return -1

static func _seed_if_empty(life,site: String,sku: String,amount: int,event: String,h: int) -> void:
	var t := Supply.totals(life,site,sku)
	if amount>0 and Supply.available(life,site,sku)==0 and t.made==0 and t.accepted==0 and t.used==0:
		Supply.deposit(life,site,sku,amount,event,h)

# 老档已在仓库的实物与已出发的过磅车仅迁移一次；新旧账都不得再自动增加同一货。
static func _migrate(life,b: Dictionary,h: int) -> void:
	if b.supply_migrated: return
	_seed_if_empty(life,"c5","stone",roundi(b.stone*1000),"migration:stone-in-warehouse",h)
	_seed_if_empty(life,"d1","coal",roundi(b.coal*COAL_DAY),"migration:coal-in-warehouse",h)
	for i in b.way.size():
		var q: Array = b.way[i]
		var kg := roundi(q[1]*1000)
		if kg<=0: continue
		var ref := "stone:old-trip:%d:%d:p"%[q[0],i]
		if _find(life,ref)>=0 or Supply.was_recorded(life,ref): continue
		if not Supply.was_recorded(life,ref+":load"): Supply.deposit(life,"stone_yard","stone",kg,ref+":load",h)
		var id := Supply.reserve(life,"stone_raw",kg,ref,h)
		if id>=0:
			Supply.loaded(life,id)
			Supply.depart(life,id,h,maxi(h,int(q[0])))
	b.supply_migrated = true
	if b.rail_cursor<0: b.rail_cursor = h

static func now(life,day) -> Dictionary:
	var b: Dictionary = life.data.get_or_add("trade",{}).get_or_add("bulk",{})
	for key in FRESH:
		if not b.has(key):
			b[key] = FRESH[key].duplicate(true) if FRESH[key] is Array or FRESH[key] is Dictionary else FRESH[key]
	var h := clock(day)
	_migrate(life,b,h)
	b.hour = h
	b.coal = minf(FULL,Supply.available(life,"d1","coal")/float(COAL_DAY))
	b.stone = minf(PIT,Supply.available(life,"c5","stone")/1000.0)
	var way: Array = []
	for r in Supply.shipments(life):
		if r.leg=="stone_raw" and r.stage in ["transit","arrived"] and way.size()<40:
			way.append([r.due,r.qty/1000.0])
	way.sort_custom(func(a,b_): return a[0]<b_[0])
	b.way = way
	return b

static func stone_ref(life,day,yours: bool) -> String:
	var b := now(life,day)
	b.stone_serial += 1
	return "stone:haul:%d:%d:%s"%[b.hour,b.stone_serial,"p" if yours else "n"]

# 合法过磅后已装在真实自卸车的货。ref 在这辆车的整个生命周期中不变。
static func prepare_stone(life,day,kg: int,ref: String) -> int:
	now(life,day)
	if kg<1 or kg>60000 or ref.is_empty(): return -1
	var old := _find(life,ref)
	if old>=0:
		if Supply.get_shipment(life,old).stage=="reserved": Supply.loaded(life,old)
		return old
	var h := clock(day)
	if not Supply.was_recorded(life,ref+":load"):
		if not Supply.deposit(life,"stone_yard","stone",kg,ref+":load",h): return -1
	var id := Supply.reserve(life,"stone_raw",kg,ref,h)
	if id>=0: Supply.loaded(life,id)
	return id

static func depart_stone(life,day,id: int) -> bool:
	var h := clock(day)
	var ok := Supply.depart(life,id,h,h+ROAD)
	now(life,day)
	return ok

static func acknowledge_stone(life,day,id: int,actual: bool) -> bool:
	var h := clock(day)
	var r := Supply.get_shipment(life,id)
	if r.get("leg")!="stone_raw": return false
	if r.stage=="transit": Supply.arrive(life,id,"c5",h,actual)
	if not Supply.accept(life,id,"c5",h): return false
	var b := now(life,day)
	b.last = [h,r.qty/1000.0,String(r.ref).ends_with(":p")]
	return true

static func stone_need(life) -> bool:
	var q := Supply.available(life,"c5","stone")
	for r in Supply.shipments(life):
		if r.leg=="stone_raw" and r.stage in ["reserved","loaded","transit","arrived"]: q += r.qty
	return q < int((PIT-RESERVE)*1000)

# 只保留原超载被拦的记账接口。真实合规发货必须通过车辆 prepare_stone / depart_stone。
static func ship(life,day,_tons: float,over: bool) -> void:
	var b := now(life,day)
	if over: b.caught = mini(b.caught+1,1000000)

static func next_truck(b: Dictionary) -> int:
	if b.way.is_empty(): return -1
	return posmod(int(b.way[0][0]),24)

# ── 既有运煤列车的可验证线位与每日三趟运行时刻 ──
static func coal_ref(trip: int) -> String: return "coal:train:%d"%trip
static func coal_id(life,trip: int) -> int: return _find(life,coal_ref(trip))

static func _coal_trip(life,b: Dictionary,trip: int,h: int) -> int:
	var ref := coal_ref(trip)
	var id := _find(life,ref)
	if id>=0:
		var stage: String = Supply.get_shipment(life,id).stage
		if stage=="reserved":
			Supply.loaded(life,id)
			stage = "loaded"
		if stage=="loaded": Supply.depart(life,id,h,maxi(h,trip))
		return id
	if Supply.was_recorded(life,ref): return -1
	var pending: Dictionary = b.rail_pending
	var amount := int(pending.get(trip,0))
	if amount==0:
		var incoming := 0
		for r in Supply.shipments(life):
			if r.leg=="coal_heat" and r.stage in ["reserved","loaded","transit","arrived"]: incoming += r.qty
		var base := roundi(COAL_DAY*burn(floori(trip/24.0))/3.0*(0.6 if snowy(trip) else 1.0))
		amount = mini(base,maxi(0,COAL_CAP-Supply.available(life,"d1","coal")-incoming))
		if amount<=0 or pending.size()>=18: return -1
		if not Supply.was_recorded(life,ref+":load"):
			if not Supply.deposit(life,"coal_yard","coal",amount,ref+":load",h): return -1
		pending[trip] = amount
	id = Supply.reserve(life,"coal_heat",amount,ref,h)
	if id<0: return -1
	pending.erase(trip)
	if Supply.loaded(life,id): Supply.depart(life,id,h,maxi(h,trip))
	return id

static func _coal_accept(life,id: int,h: int,actual: bool,finish: bool) -> void:
	var r := Supply.get_shipment(life,id)
	if r.get("leg")!="coal_heat": return
	if r.stage=="transit":
		if not Supply.arrive(life,id,"d1",h,actual): return
		r.stage = "arrived"
	if finish and r.stage=="arrived": Supply.accept(life,id,"d1",h)

# 唯一燃用入口。近场由 train.tick 的卸煤状态签收；离屏只推进已验证的同一条列车路线。
# 路线有效由运煤列车节点传入，不能在没有线路/实体的情况下仅靠 Bulk.now 造煤。
static func sync_coal(life,day,route_ok: bool,near: bool,trip: int,phase: String) -> Dictionary:
	var b := now(life,day)
	if not route_ok: return b
	var h := clock(day)
	var old: int = b.rail_cursor
	for k in range(maxi(old,h-LONGEST)+1,h+1):
		# 这趟列车在停稳前三个整点已装上实际运输线路；跳过时也使用同一绝对批次。
		if posmod(k+3,24) in COME: _coal_trip(life,b,k+3,k)
		for r in Supply.shipments(life):
			if r.leg!="coal_heat" or r.stage not in ["transit","arrived"]: continue
			var a := int(String(r.ref).get_slice(":",2))
			if k<a or (near and k==h and a==trip): continue
			_coal_accept(life,r.id,k,false,k>=a+UNLOAD)
		var need := roundi(COAL_DAY*burn(floori(k/24.0))/24.0)
		var amount := mini(need,Supply.available(life,"d1","coal"))
		if amount>0: Supply.consume(life,"d1","coal",amount,"d1:burn:%d"%k,k)
	b.rail_cursor = maxi(old,h)
	# 当前列车实体：载荷先随列车发运，停稳只标到达，确实卸空才增燃料仓。
	if trip>=0 and trip>=b.rail_cursor-5 and phase in ["来","卸","走"]:
		var id := _coal_trip(life,b,trip,h)
		if id>=0 and phase!="来": _coal_accept(life,id,h,near,phase=="走")
	return now(life,day)
