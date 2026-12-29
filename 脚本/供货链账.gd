extends RefCounted
## 统一供货实际数量账。来源生产事件、装运、到站、签收和消耗必须分开，不可凭时钟造货。
## 均为游戏化数量/工艺。运输代理和原行业实体操作共同调用此接口。
const TomatoMarket:=preload("res://脚本/番茄市场账.gd")
const MAX_QTY := 1000000
const MAX_SHIPS := 160
const MAX_EVENTS := 2048
# 站点ID -> 实际地点名称（定位由供货调度实现；不是临时菜单选项）。
const SITES := {"b4":"北山铁矿样本场","c6":"枕钢机械厂","c10":"枕钢冶金联合厂","farm_milk":"星兜沟牧场","farm_veg":"星兜沟农场","farm_wool":"星兜沟羊圈","farm_fish":"星兜沟鱼塘","stone_yard":"苍岚山石料场","coal_yard":"枕钢煤场","c1":"水岸乳品厂","c2":"光明食品厂","c3":"白桦绒纺服装厂","c4":"星月家具厂","c5":"东篱水泥制品厂","c7":"马兰印刷厂","c9":"丁香电子厂","hub":"枕川物流园","f1":"光明农产品批发市场","f2":"东篱便民菜市场","f3":"星华便利夜柜","f4":"云裳专柜","h":"餐饮收货点","e1":"春晖新居工地","e3":"春晖装修队","p":"桃李实验小学","d1":"枕钢热电厂","d3":"供电营业所"}
const ORES := ["hematite","magnetite","iron_fines","iron_pellets"]
const GOODS := {"hematite":["赤铁矿","箱"],"magnetite":["磁铁矿","箱"],"iron_fines":["铁精粉","箱"],"iron_pellets":["球团矿","箱"],"round_bar":["圆钢","捆"],"rebar":["钢筋","捆"],"milk_raw":["生奶","公斤"],"veg":["新鲜蔬菜","份"],"wool":["羊绒","份"],"fish":["鲜鱼","条"],"stone":["石料","公斤"],"coal":["炼供煤","游戏煤量单位"],"milk_box":["乳品箱","箱"],"clothes":["成衣箱","箱"],"block":["砌块捆","捆"],"food":["食品箱","箱"],"furniture":["家具包","包"],"books":["图书捆","捆"],"display":["民用展示模块箱","箱"]}
# [起点,终点,货物,min_dispatch,max_dispatch,运输类型,需桥接旧账]。external 由既有实体车辆专属适配器调用，自动调度不得抢它。
const LEGS := {
	"milk_raw":["farm_milk","c1","milk_raw",1,1000,"external",false],
	"milk_out":["c1","hub","milk_box",1,24,"truck",false],
	"milk_shop":["hub","f3","milk_box",1,24,"truck",true],
	"veg_farm":["farm_veg","f1","veg",1,96,"rural",false],
	"veg_market":["f1","f2","veg",1,48,"external",false],
	"veg_meal":["f2","h","veg",1,24,"truck",true],
	"wool_raw":["farm_wool","c3","wool",1,60,"rural",false],
	"clothes_shop":["c3","f4","clothes",1,24,"truck",true],
	"fish_meal":["farm_fish","h","fish",1,24,"rural",true],
	"stone_raw":["stone_yard","c5","stone",1,60000,"external",false],
	"blocks_build":["c5","e1","block",1,24,"truck",false],
	"coal_heat":["coal_yard","d1","coal",1,100000,"external",false],
	"food_out":["c2","hub","food",1,24,"truck",false],
	"food_shop":["hub","f3","food",1,24,"truck",true],
	"furniture_decor":["c4","e3","furniture",1,24,"truck",false],
	"books_out":["c7","hub","books",1,24,"truck",false],
	"books_school":["hub","p","books",1,24,"truck",false],
	"display_out":["c9","hub","display",1,24,"truck",false],
	"steel_machine":["c10","c6","round_bar",1,12,"truck",false],
	"steel_build":["c10","e1","rebar",1,12,"truck",false],
	"display_notice":["hub","d3","display",1,24,"truck",false]}
const CHAINS := [["milk_raw","milk_out","milk_shop"],["veg_farm","veg_market","veg_meal"],["wool_raw","clothes_shop"],["fish_meal"],["stone_raw","blocks_build"],["coal_heat"],["food_out","food_shop"],["furniture_decor"],["books_out","books_school"],["display_out","display_notice"],["steel_machine"],["steel_build"]]
const LABELS := ["奶链","菜链","羊绒服装链","鲜鱼餐饮链","石料建材链","煤场热电链","食品零售链","家具装修链","印刷教育链","民用展示模块链","圆钢机械链","钢筋房建链"]

static func fresh() -> Dictionary:
	return {"version":1,"next":1,"stock":{},"ships":{},"events":{},"stats":{}}
static func data(life,keep:=true) -> Dictionary:
	if keep: return life.data.get_or_add("trade",{}).get_or_add("supply",fresh())
	return life.data.get("trade",{}).get("supply",{})
static func key(site: String,sku: String) -> String: return site+"|"+sku
static func _allows(site: String,sku: String) -> bool:
	if not SITES.has(site) or not GOODS.has(sku): return false
	if sku in ORES: return site in ["b4","c10"]
	for leg in LEGS.values(): if leg[2]==sku and site in [leg[0],leg[1]]: return true
	return false
static func _key_ok(k: Variant) -> bool:
	if not k is String: return false
	var p: PackedStringArray = k.split("|")
	return p.size()==2 and _allows(p[0],p[1])
static func _int(v: Variant,lo:=0,hi:=MAX_QTY) -> bool:return v is int and v>=lo and v<=hi
static func _event_ok(e: Variant) -> bool: return e is String and not e.is_empty() and e.length()<=100
static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	for k in fresh(): if not raw.has(k): return false
	if not raw.version is int or raw.version!=1 or not _int(raw.next,1,1000000000): return false
	for k in ["stock","ships","events","stats"]: if not raw[k] is Dictionary: return false
	if raw.stock.size()>100 or raw.ships.size()>MAX_SHIPS or raw.events.size()>MAX_EVENTS or raw.stats.size()>100: return false
	for k in raw.stock:
		if not _key_ok(k) or not _int(raw.stock[k]): return false
	for e in raw.events:
		if not _event_ok(e) or not _int(raw.events[e],0,1000000000): return false
	for k in raw.stats:
		if not _key_ok(k) or not raw.stats[k] is Dictionary: return false
		for field in ["made","used","accepted","sent"]: if not _int(raw.stats[k].get(field,0),0,1000000000): return false
	for id in raw.ships:
		if not _int(id,1,raw.next-1): return false
		var r: Variant = raw.ships[id]
		if not r is Dictionary or not LEGS.has(r.get("leg","")): return false
		var leg: Array = LEGS[r.leg]
		if not _int(r.get("qty"),1,leg[4]) or r.get("stage","") not in ["reserved","loaded","transit","arrived","accepted","cancelled"]: return false
		if not _int(r.get("created"),0,1000000000) or not _int(r.get("due"),0,1000000000) or not _int(r.get("done"),0,1000000000): return false
		if not r.get("claimed") is bool or not _event_ok(r.get("ref")): return false
		if r.claimed and r.stage!="accepted": return false
		if r.has("claimed_qty") and (not _int(r.claimed_qty,0,r.qty) or (r.claimed!=(r.claimed_qty==r.qty)) or (r.claimed_qty>0 and r.stage!="accepted")): return false
		if r.stage in ["transit","arrived","accepted"] and r.due<r.created: return false
	if raw.has("tomato_market") and not TomatoMarket.valid(raw.tomato_market):return false
	# 来源账是可选的旧档兼容字段，只覆盖番茄试点。库存与尚在途运单的每份身份唯一。
	var tags: Variant = raw.get("tomatoes",{})
	if not tags is Dictionary: return false
	var seen := {}
	for site in tags:
		if site not in ["farm_veg","f1","f2"] or not _valid_tomatoes(tags[site],int(raw.stock.get(key(site,"veg"),0)),seen): return false
	for r in raw.ships.values():
		if not r.has("tomatoes"): continue
		if r.leg not in ["veg_farm","veg_market"] or r.stage in ["accepted","cancelled"] or not _valid_tomatoes(r.tomatoes,r.qty,seen): return false
	return true
static func _valid_tomatoes(rows: Variant,cap: int,seen: Dictionary) -> bool:
	if not rows is Array or rows.size()>cap: return false
	for r in rows:
		if not r is Dictionary or not _event_ok(r.get("id")) or seen.has(r.id): return false
		if r.get("source") not in ["棚","私田"] or not _int(r.get("liang"),2,16) or not _int(r.get("grown"),0,1000000000): return false
		if (r.source=="私田" and r.liang!=16) or (r.source=="棚" and r.liang>5): return false
		seen[r.id]=true
	return true
static func tomatoes(life,site: String) -> Array:
	return data(life,false).get("tomatoes",{}).get(site,[]).duplicate(true)
static func _tomato_weight(rows:Array) -> int:
	return rows.reduce(func(n,row):return n+row.liang,0)
static func tomato_quote(life,now:int) -> Dictionary:
	var d:=data(life,false)
	return TomatoMarket.roll(d,now,_tomato_weight(tomatoes(life,"f2")),false).duplicate(true)
static func tomato_missed(life,now:int) -> bool:
	if not _int(now,0,1000000000):return false
	return TomatoMarket.missed(_ensure(life),now,_tomato_weight(tomatoes(life,"f2")))
static func ordinary_veg(life,site: String) -> int:
	return maxi(0,available(life,site,"veg")-data(life,false).get("tomatoes",{}).get(site,[]).size())
static func dispatchable(life,leg_id: String) -> int:
	if not LEGS.has(leg_id): return 0
	var l: Array=LEGS[leg_id]
	# 餐饮旧接口不认识品种；试点专供 F2，不能被普通菜/餐饮暗中消耗。
	return ordinary_veg(life,"f2") if leg_id=="veg_meal" else available(life,l[0],l[2])
static func deposit_tomatoes(life,weights: Array,source: String,event: String,now: int) -> bool:
	if weights.is_empty() or event.length()>85 or source not in ["棚","私田"]: return false
	var rows: Array=[]
	for i in weights.size():
		rows.append({"id":event+":"+str(i),"source":source,"liang":weights[i],"grown":now})
	if not _valid_tomatoes(rows,weights.size(),{}): return false
	if not deposit(life,"farm_veg","veg",weights.size(),event,now): return false
	var d:=_ensure(life)
	d.get_or_add("tomatoes",{}).get_or_add("farm_veg",[]).append_array(rows)
	TomatoMarket.add(d,now,_tomato_weight(tomatoes(life,"f2")),"farm",_tomato_weight(rows))
	return true
static func can_buy_tomatoes(life,ids: Array,event: String,now: int) -> bool:
	if ids.is_empty() or not _event_ok(event) or not _int(now,0,1000000000):return false
	var d:=data(life,false)
	if d.is_empty() or d.events.has(event):return false
	var found: Dictionary={}
	for r in tomatoes(life,"f2"):found[r.id]=true
	for id in ids:
		if not found.erase(id):return false
	if d.events.size()>=MAX_EVENTS and not d.events.values().any(func(t):return t<now-48):return false
	return true
static func buy_tomatoes(life,ids: Array,event: String,now: int) -> bool:
	if not can_buy_tomatoes(life,ids,event,now):return false
	var d:=_ensure(life)
	if not _record(d,event,now):return false
	var rows: Array=d.tomatoes.f2
	var sold_liang:=_tomato_weight(rows.filter(func(r):return r.id in ids))
	TomatoMarket.add(d,now,_tomato_weight(rows),"sold",sold_liang)
	for i in range(rows.size()-1,-1,-1):
		if rows[i].id in ids:rows.remove_at(i)
	_stock_set(d,"f2","veg",available(life,"f2","veg")-ids.size())
	_stat(d,"f2","veg","used",ids.size())
	return true
static func _ensure(life) -> Dictionary:
	var d:=data(life)
	if d.is_empty(): d.merge(fresh(),true)
	return d
static func available(life,site: String,sku: String) -> int:
	return int(data(life,false).get("stock",{}).get(key(site,sku),0))
static func was_recorded(life,event: String) -> bool: return data(life,false).get("events",{}).has(event)
static func _record(d: Dictionary,event: String,now: int) -> bool:
	if not _event_ok(event) or not _int(now,0,1000000000) or d.events.has(event): return false
	# 旧生产事件持续标记。只在满时淘汰足够老的单；当天/前日不会被刷新操作冲掉。
	if d.events.size()>=MAX_EVENTS:
		for e in d.events.keys():
			if d.events[e]<now-48: d.events.erase(e)
			if d.events.size()<MAX_EVENTS: break
	if d.events.size()>=MAX_EVENTS: return false
	d.events[event] = now
	return true
static func _stat(d: Dictionary,site: String,sku: String,field: String,n: int) -> void:
	var r: Dictionary = d.stats.get_or_add(key(site,sku),{"made":0,"used":0,"accepted":0,"sent":0})
	r[field] = mini(1000000000,int(r.get(field,0))+n)
static func totals(life,site: String,sku: String) -> Dictionary:
	return data(life,false).get("stats",{}).get(key(site,sku),{"made":0,"used":0,"accepted":0,"sent":0}).duplicate()
static func _stock_set(d: Dictionary,site: String,sku: String,qty: int) -> void:
	var k:=key(site,sku)
	if qty==0: d.stock.erase(k)
	else: d.stock[k]=qty
## 由确实完成的原生产/过秤/卸料事件调用一次。失败不应扣走原物。
static func deposit(life,site: String,sku: String,qty: int,event: String,now: int) -> bool:
	if not _allows(site,sku) or not _int(qty,1) or available(life,site,sku)+qty>MAX_QTY: return false
	var d:=_ensure(life)
	if not _record(d,event,now): return false
	_stock_set(d,site,sku,available(life,site,sku)+qty)
	_stat(d,site,sku,"made",qty)
	return true
## 真实消耗，如工厂入料、工地建材、门店售出、学校分发。无足量不得虚扣。
static func consume(life,site: String,sku: String,qty: int,event: String,now: int) -> bool:
	if not _allows(site,sku) or not _int(qty,1) or (ordinary_veg(life,site) if sku=="veg" else available(life,site,sku))<qty: return false
	var d:=_ensure(life)
	if not _record(d,event,now): return false
	_stock_set(d,site,sku,available(life,site,sku)-qty)
	_stat(d,site,sku,"used",qty)
	return true
## 实际完成的工厂批次由原料与成品一笔原子转化。比率仅游戏抽象。
static func convert(life,site: String,input: String,n: int,output: String,m: int,event: String,now: int) -> bool:
	if input==output or not _allows(site,input) or not _allows(site,output) or not _int(n,1) or not _int(m,1): return false
	if (ordinary_veg(life,site) if input=="veg" else available(life,site,input))<n or available(life,site,output)+m>MAX_QTY: return false
	var d:=_ensure(life)
	if not _record(d,event,now): return false
	_stock_set(d,site,input,available(life,site,input)-n)
	_stock_set(d,site,output,available(life,site,output)+m)
	_stat(d,site,input,"used",n)
	_stat(d,site,output,"made",m)
	return true
# 玩家亲送。提货只预留手持模型，退回或读档仍在矿区；签收时一次性过账。
static func receive_ore(life,sku: String,now: int) -> bool:
	if sku not in ORES: return false
	var have := available(life,"b4",sku)
	var arrived := available(life,"c10",sku)
	if have<1 or arrived>=MAX_QTY: return false
	var d := _ensure(life)
	var serial: int = totals(life,"b4",sku).sent+1
	if not _record(d,"b4:accept:%s:%d"%[sku,serial],now): return false
	_stock_set(d,"b4",sku,have-1)
	_stock_set(d,"c10",sku,arrived+1)
	_stat(d,"b4",sku,"sent",1)
	_stat(d,"c10",sku,"accepted",1)
	return true

static func get_shipment(life,id: int) -> Dictionary:
	return data(life,false).get("ships",{}).get(id,{}).duplicate(true)
static func shipments(life) -> Array:
	var list: Array = []
	for id in data(life,false).get("ships",{}):
		var r:=get_shipment(life,id);r.id=id;list.append(r)
	return list
static func _prune(d: Dictionary,now: int) -> void:
	for id in d.ships.keys():
		if d.ships.size()<MAX_SHIPS: break
		var r: Dictionary=d.ships[id]
		if r.stage=="cancelled" or (r.stage=="accepted" and (r.claimed or not LEGS[r.leg][6]) and r.done<now-24): d.ships.erase(id)
## 先预留源库存，真实路线/车/玩家装货都可操作相同批次；没有货绝不能领单。
static func reserve(life,leg_id: String,qty: int,event: String,now: int) -> int:
	if not LEGS.has(leg_id): return -1
	var leg: Array=LEGS[leg_id]
	if not _int(qty,leg[3],leg[4]) or dispatchable(life,leg_id)<qty: return -1
	var d:=_ensure(life)
	_prune(d,now)
	if d.ships.size()>=MAX_SHIPS or d.next>=1000000000 or not _record(d,event,now): return -1
	var id: int=d.next;d.next+=1
	_stock_set(d,leg[0],leg[2],available(life,leg[0],leg[2])-qty)
	d.ships[id]={"leg":leg_id,"qty":qty,"stage":"reserved","created":now,"due":0,"done":0,"claimed":false,"ref":event}
	if leg_id in ["veg_farm","veg_market"]:
		var rows: Array=d.get("tomatoes",{}).get(leg[0],[])
		var take:=mini(qty,rows.size())
		if take>0:
			d.ships[id].tomatoes=rows.slice(0,take)
			for i in take: rows.pop_front()
	return id
static func loaded(life,id: int) -> bool:
	var r: Dictionary=data(life,false).get("ships",{}).get(id,{})
	if r.get("stage")!="reserved": return false
	r.stage="loaded"
	return true
## 真实车辆路线建立成功、实体已装载后才调用。due=已知离屏运输的最早到站游戏时刻。
static func depart(life,id: int,now: int,due: int) -> bool:
	var d:=data(life,false)
	var r: Dictionary=d.get("ships",{}).get(id,{})
	if r.get("stage")!="loaded" or not _int(now,r.created,1000000000) or not _int(due,now,1000000000): return false
	var l: Array=LEGS[r.leg]
	r.stage="transit";r.due=due
	_stat(d,l[0],l[2],"sent",r.qty)
	return true
## 在可见场景必须是真实车到达；仅离屏且达到先前已验证路线 ETA 可 actual=false。
static func arrive(life,id: int,site: String,now: int,actual:=false) -> bool:
	var r: Dictionary=data(life,false).get("ships",{}).get(id,{})
	if r.get("stage")!="transit" or LEGS[r.leg][1]!=site or not _int(now,r.created,1000000000) or (not actual and now<r.due): return false
	r.stage="arrived"
	return true
## 真实卸货/签收/验收入口。到站而未验收仍不增可用库存，重复确认不给钱不给货。
static func accept(life,id: int,site: String,now: int) -> bool:
	var d:=data(life,false)
	var r: Dictionary=d.get("ships",{}).get(id,{})
	if r.get("stage")!="arrived" or LEGS[r.leg][1]!=site or not _int(now,r.created,1000000000): return false
	var l: Array=LEGS[r.leg];var qty: int=r.qty
	if available(life,site,l[2])+qty>MAX_QTY: return false
	r.stage="accepted";r.done=now
	_stock_set(d,site,l[2],available(life,site,l[2])+qty)
	if r.has("tomatoes"):
		if site=="f2":TomatoMarket.add(d,now,_tomato_weight(tomatoes(life,"f2")),"arrived",_tomato_weight(r.tomatoes))
		d.get_or_add("tomatoes",{}).get_or_add(site,[]).append_array(r.tomatoes)
		r.erase("tomatoes")
	_stat(d,site,l[2],"accepted",qty)
	if r.leg in ["milk_raw","milk_out"] and life.data.get("trade",{}).has("milk_market"):
		load("res://脚本/奶链市场.gd").accept_paid(life,r.leg,qty)
	return true
## 回收未出发预约，实际发车后不能凭空退回源。已出发货留在运输单，恢复后继续。
static func cancel(life,id: int,now: int) -> bool:
	var d:=data(life,false);var r: Dictionary=d.get("ships",{}).get(id,{})
	if r.get("stage","") not in ["reserved","loaded"] or not _int(now,r.created,1000000000): return false
	var l: Array=LEGS[r.leg]
	if available(life,l[0],l[2])+r.qty>MAX_QTY: return false
	_stock_set(d,l[0],l[2],available(life,l[0],l[2])+r.qty)
	if r.has("tomatoes"):
		var rows: Array=d.get_or_add("tomatoes",{}).get_or_add(l[0],[])
		rows.assign(r.tomatoes+rows)
		r.erase("tomatoes")
	r.stage="cancelled";r.done=now
	return true
## 为需要旧店铺库存接口的终端提供待桥接到货单（一单只能认领一次）。原实际出售时 consume 真实数量。
static func receipts(life,site: String,sku: String) -> Array:
	var list:Array=[]
	for r in shipments(life):
		if r.stage!="accepted" or r.claimed or LEGS[r.leg][1]!=site or LEGS[r.leg][2]!=sku or not LEGS[r.leg][6]:continue
		# 返回的是只读复制，qty 为尚未进旧货架的真实数量，而不是原运单总量。
		r.qty-=int(r.get("claimed_qty",0))
		if r.qty>0:list.append(r)
	return list
static func claim(life,id: int,site: String,qty: int=-1) -> int:
	var r: Dictionary=data(life,false).get("ships",{}).get(id,{})
	if r.get("stage")!="accepted" or r.claimed or LEGS[r.leg][1]!=site or not LEGS[r.leg][6]: return 0
	var done:int=int(r.get("claimed_qty",0))
	var remaining:int=r.qty-done
	var n:int=remaining if qty==-1 else qty
	if n<1 or n>remaining:return 0
	r.claimed_qty=done+n
	r.claimed=r.claimed_qty==r.qty
	return n
