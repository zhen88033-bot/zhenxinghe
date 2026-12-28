extends RefCounted
## 真实供货与旧零售账的终端适配。标记是旧货架中属于 canonical 的子集，不额外生成货。
const Supply := preload("res://脚本/供货链账.gd")
const MAP := {"x01":{"milk_box":"饮料","food":"零食"},"x03":{"veg":"点菜","fish":"点菜"}}
const SITE := {"x01":"f3","x03":"h"}
const VEG_RESERVE := 4 # 东篱留给后场餐饮配送的游戏份，避免零售扫空整个仓。
## 可选市场脚本由总集成提供；旧独立工程/旧账仍可运行。
static func market(life):
	if life==null or not ResourceLoader.exists("res://脚本/奶链市场.gd"): return null
	var m = load("res://脚本/奶链市场.gd")
	return m if m.active(life) else null

static func ordinary(r:Dictionary,life) -> int:
	return maxi(0,int(r.stock.get("饮料",0))-int(r.get("chain_stock",{}).get("milk_box",0))) if market(life) else int(r.stock.get("饮料",0))

static func now(day) -> int: return day.date*24+floori(day.hour)
static func event(life,site: String,sku: String,tick: int,reason: String) -> String:
	var n: int = Supply.totals(life,site,sku).used
	return "%s|%s|%s|%d|%d"%[reason,site,sku,tick,n+1]
static func valid_store(r: Dictionary,id: String) -> bool:
	var mark: Variant = r.get("chain_stock",{})
	if not mark is Dictionary: return false
	var kinds: Dictionary = MAP.get(id,{})
	var sums := {}
	for sku in mark:
		if not kinds.has(sku) or not mark[sku] is int or mark[sku]<0: return false
		var item: String=kinds[sku]
		sums[item]=sums.get(item,0)+mark[sku]
	for item in sums:
		if not r.stock.get(item,0) is int or sums[item]>r.stock.get(item,0): return false
	return true
## 整单都能落进旧货架才认领；容量不足，真实货留在已验收的收货区。
static func bridge(life,book: Dictionary,id: String,goods: Dictionary,tick:=1000000000) -> int:
	if not life or not MAP.has(id) or not book.get("stores",{}).has(id): return 0
	var r: Dictionary=book.stores[id]
	var n:=0
	for sku in MAP[id]:
		var item: String=MAP[id][sku]
		var room: int=goods[item][1]-r.stock[item]
		for q in Supply.receipts(life,SITE[id],sku):
			if q.done>tick:continue
			if room<=0:break
			var amount:=mini(room,mini(q.qty,Supply.available(life,SITE[id],sku)))
			if amount<=0:continue
			var qty := Supply.claim(life,q.id,SITE[id],amount)
			if qty<=0: continue
			var mark: Dictionary=r.get_or_add("chain_stock",{})
			mark[sku]=mark.get(sku,0)+qty
			r.stock[item]+=qty
			# 正常进货按原进价入账，绝不再叫旧物流 E.receive 加一次。
			var m=market(life) if sku=="milk_box" else null
			var price:int=3 if m else goods[item][0]
			r.supply+=qty*price
			r.cash-=qty*price
			if m:m.shelf_paid(life,qty,price)
			room-=qty;n+=qty
	return n
## sale 前计算真实物资子集，兼容旧商品库存，先核全部 canonical 数量才扣。
static func consume_sale(life,r: Dictionary,id: String,order: Dictionary,tick: int) -> bool:
	if not MAP.has(id): return true
	var mark: Dictionary=r.get("chain_stock",{})
	if mark.is_empty(): return true
	var wanted:=order.duplicate()
	if id=="x01" and market(life):
		if int(wanted.get("饮料",0))>ordinary(r,life):return false
		wanted.erase("饮料") # 旧饮料不能消耗真实牛奶
	var take: Dictionary={}
	var kinds: Array=MAP[id].keys()
	if id=="x03" and life and posmod(Supply.totals(life,"h","veg").used+Supply.totals(life,"h","fish").used,2)==1:kinds.reverse()
	for sku in kinds:
		var item: String=MAP[id][sku]
		var qty:int=mini(int(wanted.get(item,0)),int(mark.get(sku,0)))
		if qty<=0: continue
		if not life or Supply.available(life,SITE[id],sku)<qty: return false
		take[sku]=qty;wanted[item]-=qty
	if not take.is_empty():
		var events:Dictionary=Supply.data(life,false).get("events",{})
		var free:=Supply.MAX_EVENTS-events.size()
		for e in events:
			if events[e]<tick-48:free+=1
		if free<take.size():return false
	for sku in take:
		if not Supply.consume(life,SITE[id],sku,take[sku],event(life,SITE[id],sku,tick,"售出"),tick): return false
		mark[sku]-=take[sku]
	return true
## 现有现场柜台/厨房确实交给客人时消耗一件已认领的真实货，旧货架量也同步减。
static func actual_served(life,book: Dictionary,id: String,sku: String,tick: int,price: int) -> bool:
	if not MAP.get(id,{}).has(sku) or not book.get("stores",{}).has(id): return false
	var r: Dictionary=book.stores[id]
	var mark: Dictionary=r.get("chain_stock",{})
	var item:String=MAP[id][sku]
	if mark.get(sku,0)<=0 or r.stock[item]<=0: return false
	if not Supply.consume(life,SITE[id],sku,1,event(life,SITE[id],sku,tick,"实物交客"),tick):return false
	mark[sku]-=1;r.stock[item]-=1
	r.cash+=price;r.sales+=price
	return true
## f2 批发收货仓与真正摊位之间的物资交接，只消耗放上架/经营柜台的实际数量。
static func veg_retail(life,qty: int,tick: int) -> bool:
	if qty<=0 or Supply.available(life,"f2","veg")-VEG_RESERVE<qty:return false
	return Supply.consume(life,"f2","veg",qty,event(life,"f2","veg",tick,"实体摊位"),tick)
## F4 未盘下时，柜台自己直接使用 canonical 已认领的成衣，不生成一份假旧铺面。
static func clothes_public(life) -> int:
	var left:=Supply.available(life,"f4","clothes")
	for q in Supply.receipts(life,"f4","clothes"): left-=q.qty
	return maxi(0,left)
static func clothes_bridge(life,owned: Dictionary) -> int:
	var room: int=24-owned.get("stock",0) if not owned.is_empty() else 24-clothes_public(life)
	var n:=0
	if not owned.is_empty():
		# 若签了转让合同，公共柜台原已领出的剩余实物只有一份，可移入自己的账。
		var add:=mini(room,maxi(0,clothes_public(life)-int(owned.get("chain_stock",0))))
		if add>0:
			owned.stock+=add;owned.chain_stock=owned.get("chain_stock",0)+add;room-=add;n+=add
	for q in Supply.receipts(life,"f4","clothes"):
		if room<=0:break
		var amount:=mini(room,mini(q.qty,Supply.available(life,"f4","clothes")))
		if amount<=0:continue
		var qty:=Supply.claim(life,q.id,"f4",amount)
		if qty<=0:continue
		if not owned.is_empty(): owned.stock+=qty;owned.chain_stock=owned.get("chain_stock",0)+qty
		room-=qty;n+=qty
	return n
static func clothes_sale(life,owned: Dictionary,tick: int,qty:=1) -> bool:
	var count:=mini(qty,int(owned.get("chain_stock",0))) if not owned.is_empty() else mini(qty,clothes_public(life))
	if count<=0:return true
	if not Supply.consume(life,"f4","clothes",count,event(life,"f4","clothes",tick,"成衣交客"),tick):return false
	if not owned.is_empty():owned.chain_stock-=count
	return true
