extends RefCounted
## 绝对整点结算，last 是已处理的最后一个小时。配置和可重建的流水不写入存档。
const Chain := preload("res://脚本/供货零售.gd")
const Climate := preload("res://脚本/日历天气.gd")
const PRICE := {"零食":6,"饮料":3,"洗漱包":5,"点菜":16,"买药":8,"选便当":10,"选矿泉水":2,
	"加油":12,"补给":14,"修车":15,"喷漆":10,"改装":45,"开房":20,"购物":12,
	"美食街":18,"上网":3,"游戏":6,"存钱":10,"租房":30,"买房":300,"装修":40,"买票":8}
# 班次用交接时刻分隔，周一为 1。goods 为进价、容量，fee 为无库存业务的平均收入。
const SHOPS := {
	"x01":{title="便利店",kind="零售",shift=[6,14,23],off=[],rent=45,wage=45,goods={"零食":[3,32],"饮料":[1,35],"洗漱包":[3,27]}},
	"x02":{title="超市",kind="零售",shift=[7,15,22],off=[],rent=55,wage=45,goods={"选便当":[6,48],"选矿泉水":[1,50]}},
	"x03":{title="饭店",kind="餐饮",shift=[5,13,21],off=[],rent=70,wage=65,goods={"点菜":[10,58]}},
	"x04":{title="便民药房",kind="医药",shift=[9,17,2],off=[],rent=65,wage=55,goods={"买药":[5,65]}},
	"x05":{title="银行",kind="金融",shift=[9,17],off=[7],rent=85,wage=85,goods={},fee=6},
	"x06":{title="网吧",kind="娱乐",shift=[0,8,16,24],off=[],rent=95,wage=55,goods={},fee=4},
	"x07":{title="酒店",kind="住宿",shift=[0,8,16,24],off=[],rent=340,wage=125,goods={},fee=10},
	"m01":{title="商场",kind="商场",shift=[10,16,22],off=[],rent=110,wage=60,goods={"购物":[7,36],"美食街":[11,34]}},
	"g01":{title="加油站",kind="交通",shift=[6,14,23],off=[],rent=190,wage=90,goods={},fee=6},
	"g02":{title="汽修店",kind="维修",shift=[8,13,19],off=[1],rent=185,wage=90,goods={},fee=8}
}

## 店里 5 点按空缺下单，14 点给剩不到一半的再补一次。货由物流园的货车送，送到才上架、才付货款，见 物流.gd。
## r.way 是在路上的货：{商品: 件数}。没人看见的时候（离城、睡觉、快进）到点算送到；r.mine 是玩家领走的单子，等到第二天清早。
const ORDER := [5,14]
const ARRIVE := [9,18]
## 厂里发来的货（见 厂子.gd）只记几件、哪天做的，件数算在 stock 里头，价钱和补货都照旧：
##   r.depot 停在物流园等着搭车 {商品: [[件数, 哪天, 几点能装车], …]}　r.made 架上的 {商品: [[件数, 哪天], …]}，新的在前　r.asked 店里几点下的单
const HAUL := 2             # 从厂里拉到物流园几个钟头
const BATCHES := 6

static func ship(book: Dictionary,id: String,item: String,n: int,tick: int) -> void:
	var list: Array = book.stores[id].get_or_add("depot",{}).get_or_add(item,[])
	list.append([n,floori(tick/24.0),tick+HAUL])
	if list.size()>BATCHES: list.pop_front()

## 架上厂里来的货。货卖掉了就从最早那批去掉
static func made(r: Dictionary,item: String) -> Array:
	var list: Array = r.get("made",{}).get(item,[])
	var left: int = r.stock.get(item,0)
	for b in list:
		b[0] = mini(b[0],left)
		left -= b[0]
	while list and list.back()[0]<=0: list.pop_back()
	return list

static func count(list: Array) -> int: return list.reduce(func(n,b): return n+b[0],0)

## 卖掉 n 件厂里来的；说了哪天的就只卖那天的
static func sell_made(r: Dictionary,item: String,n: int,date := -1) -> void:
	var list: Array = r.get("made",{}).get(item,[])
	for i in range(list.size()-1,-1,-1):
		if date>=0 and list[i][1]!=date: continue
		var k := mini(n,list[i][0])
		list[i][0] -= k
		n -= k
		if list[i][0]<=0: list.remove_at(i)

static func _batches(all: Variant,id: String,wide: int) -> bool:
	if not all is Dictionary: return false
	for item in all:
		if not SHOPS[id].goods.has(item) or not all[item] is Array or all[item].size()>40: return false
		for b in all[item]:
			if not b is Array or b.size()!=wide or not b.all(func(v): return v is int and absi(v)<=2400000) or b[0]<=0 or b[0]>999: return false
	return true

## 活跃奶链的12件冷柜位从旧35件总容量划出，而不是另外发35件。
## 已有的普通货可能暂超过新上限，仍允许卖出；仅限制新的普通补货。
static func ordinary_capacity(r:Dictionary,id:String,item:String)->int:
	var cap:int=SHOPS[id].goods[item][1]
	if id=="x01" and item=="饮料" and bool(r.get("milk_shelf",false)):
		return mini(cap,23+int(r.get("chain_stock",{}).get("milk_box",0)))
	return cap

## 按空缺下单，返回下没下
static func order_goods(book: Dictionary,id: String,least := 1.0,tick := -1) -> bool:
	var r: Dictionary = book.stores[id]
	if r.has("way"): return false
	var way := {}
	for item in SHOPS[id].goods:
		var room:int=ordinary_capacity(r,id,item)
		if r.stock[item]<room and r.stock[item]<=room*least: way[item] = room-r.stock[item]
	if way.is_empty(): return false
	r.way = way
	if r.has("depot"): r.asked = tick if tick>=0 else book.last
	return true

## 货送到了：上架、付货款。返回上了几件
static func receive(book: Dictionary,id: String) -> int:
	var r: Dictionary = book.stores[id]
	var n := 0
	for item in r.get("way",{}):
		var line: Array = SHOPS[id].goods[item]
		var qty:=maxi(0,mini(int(r.way[item]),ordinary_capacity(r,id,item)-int(r.stock[item])))
		_unload(r,item,qty)
		r.stock[item] += qty
		r.supply += qty*line[0]
		r.cash -= qty*line[0]
		n += qty
	r.erase("way")
	r.erase("mine")
	r.erase("asked")
	return n

## 这趟的 qty 件里，下单那会儿已经到了物流园的厂货先上
static func _unload(r: Dictionary,item: String,qty: int) -> void:
	var shelf := made(r,item)
	var list: Array = r.get("depot",{}).get(item,[])
	while list and qty>0 and list[0][2]<=r.get("asked",-1):
		var k := mini(qty,list[0][0])
		list[0][0] -= k
		qty -= k
		if shelf and shelf[0][1]==list[0][1]: shelf[0][0] += k
		else:
			shelf.push_front([k,list[0][1]])
			r.get_or_add("made",{})[item] = shelf
		if list[0][0]<=0: list.pop_front()
	if r.has("depot") and list.is_empty():
		r.depot.erase(item)
		if r.depot.is_empty(): r.erase("depot")

static func weekday(date: int) -> int:
	return posmod(date+3,7)+1

static func opened(spec: Dictionary,date: int,h: int) -> bool:
	var start: int = spec.shift.front()
	var end: int = spec.shift.back()
	if start > end and h < end:
		date -= 1
		h += 24
	return not weekday(date) in spec.off and h >= start and h < (end+24 if end < start else end)

static func schedule(spec: Dictionary) -> String:
	var time := "%02d:00–%02d:00" % [spec.shift.front(),spec.shift.back()]
	if spec.shift.back() == 24: time = "24 小时"
	for n in spec.off: time += " 周"+"一二三四五六日"[n-1]+"休"
	return time

static func create(tick: int,preview := -1) -> Dictionary:
	var book := {last=tick,preview=preview,stores={}}
	for id in SHOPS:
		var spec: Dictionary = SHOPS[id]
		var stock := {}
		for item in spec.goods: stock[item] = spec.goods[item][1]
		book.stores[id] = {cash=5000,score=75,stock=stock,sales=0,supply=0,rent=0,wages=0}
	return book

static func valid(book: Variant) -> bool:
	if not book is Dictionary: return false
	if book.is_empty(): return true
	if not book.get("last") is int or book.last < -2400000 or book.last > 2400000: return false
	if not book.get("preview") is int or book.preview < -1 or book.preview > 7: return false
	if not book.get("stores") is Dictionary or book.stores.size()!=SHOPS.size(): return false
	for id in SHOPS:
		var r = book.stores.get(id)
		if not r is Dictionary or not r.get("stock") is Dictionary: return false
		if not r.get("incident",false) is bool or not r.get("due",false) is bool or not r.get("milk_shelf",false) is bool:return false
		for key in ["cash","score","sales","supply","rent","wages"]:
			if not r.get(key) is int or r[key] < (-1000000000 if key=="cash" else 0) or r[key]>1000000000: return false
		if not r.get("mine",false) is bool or not r.get("way",{}) is Dictionary: return false
		for item in r.get("way",{}):
			if not SHOPS[id].goods.has(item) or not r.way[item] is int or r.way[item]<=0 or r.way[item]>SHOPS[id].goods[item][1]: return false
		if not _batches(r.get("depot",{}),id,3) or not _batches(r.get("made",{}),id,2) or not r.get("asked",0) is int: return false
		if r.score > 100 or r.stock.size()!=SHOPS[id].goods.size() or not Chain.valid_store(r,id): return false
		for item in SHOPS[id].goods:
			if not r.stock.get(item) is int or r.stock[item]<0 or r.stock[item]>SHOPS[id].goods[item][1]: return false
	return true

## 全单先核价、验货；调用方先检查背包，返回空字符串才交付。
static func purchase(book: Dictionary,id: String,date: int,h: int,order: Dictionary,payer: Dictionary,life=null,night_counter:=false) -> String:
	if not SHOPS.has(id) or order.is_empty(): return "无效订单"
	var spec: Dictionary = SHOPS[id]
	if not opened(spec,date,h) and not (id=="x01" and night_counter): return "已打烊 · "+schedule(spec)
	var r: Dictionary = book.stores[id]
	if life==null and payer.get("trade") is Dictionary: life={"data":payer}
	Chain.bridge(life,book,id,spec.goods,date*24+h)
	var total := 0
	for item in order:
		if not r.stock.has(item) or not order[item] is int or order[item]<=0: return "无效商品"
		var available:int = Chain.ordinary(r,life) if id=="x01" and item=="饮料" else r.stock[item]
		if available < order[item]: return item.trim_prefix("选")+"库存不足"
		total += PRICE[item]*order[item]
	if payer.cash < total: return "现金不足，还差 ¥%d" % (total-payer.cash)
	if not Chain.consume_sale(life,r,id,order,date*24+h): return "供货批次正在核对，暂不能结算"
	for item in order: r.stock[item] -= order[item]
	payer.cash -= total
	income(r,total)
	return ""

static func income(r: Dictionary,amount: int) -> void:
	r.cash += amount
	r.sales += amount

static func demand(kind: String,h: int,weekend: bool,weather: int,rng: RandomNumberGenerator) -> int:
	var peak := h in [7,8,17,18,19]
	if kind in ["餐饮","商场"]: peak = h in [11,12,13,18,19,20]
	if kind in ["娱乐","住宿"]: peak = h >= 19 or h < 2
	if kind in ["医药","金融","维修"]: peak = h in [10,11,15,16]
	var n := (7 if peak else 1 if h<6 else 2)+rng.randi_range(0,2)
	if weekend: n += -1 if kind=="金融" else 1
	if weather in [1,3,6]: n -= 2
	return maxi(n,0)

static func settle(book: Dictionary,id: String,date: int,h: int,weather: int,rng: RandomNumberGenerator,held: Dictionary,life=null) -> int:
	var spec: Dictionary = SHOPS[id]
	var r: Dictionary = book.stores[id]
	Chain.bridge(life,book,id,spec.goods,date*24+h)
	if h==0:
		r.rent += spec.rent
		r.cash -= spec.rent
		if not weekday(date) in spec.off:
			var pay: int = spec.wage*(spec.shift.size()-1)
			r.wages += pay
			r.cash -= pay
	if h==5 and r.has("mine"): receive(book,id)
	if h in ORDER: order_goods(book,id,1.0 if h==5 else 0.5,date*24+h)
	if h in ARRIVE and not r.has("mine"): receive(book,id)
	if not opened(spec,date,h): return 0
	rng.seed = hash([id,date,h])
	var visitors := demand(spec.kind,h,weekday(date)>=6,weather,rng)
	if spec.goods.is_empty():
		income(r,visitors*spec.fee)
		return visitors
	var items: Array = spec.goods.keys()
	var had: Dictionary = r.stock.duplicate()
	var sold := 0
	for item in items:
		var count := visitors/items.size()
		if count>0:
			var qty := mini(count,(Chain.ordinary(r,life) if id=="x01" and item=="饮料" else int(r.stock[item]))-int(held.get(item,0)))
			if qty>0:
				if purchase(book,id,date,h,{item:qty},{cash=PRICE[item]*qty},life).is_empty(): sold += qty
	for i in visitors%items.size():
		var item: String = items[rng.randi_range(0,items.size()-1)]
		if (Chain.ordinary(r,life) if id=="x01" and item=="饮料" else int(r.stock[item]))>held.get(item,0) and purchase(book,id,date,h,{item:1},{cash=PRICE[item]},life).is_empty(): sold += 1
	if r.has("made"):   # 客人拿走的，一半是厂里新来的
		for item in items:
			sell_made(r,item,ceili((had[item]-r.stock[item])/2.0))
			made(r,item)
	Chain.bridge(life,book,id,spec.goods,date*24+h)
	if visitors>0: r.score = clampi(r.score+(1 if sold==visitors else -2),0,100)
	return sold

static func advance(book: Dictionary,target: int,preview := -1,report := Callable(),held := {},life=null) -> void:
	if target < book.last: return
	var rng := RandomNumberGenerator.new()
	for tick in range(book.last+1,target+1):
		var date := floori(tick/24.0)
		var h := posmod(tick,24)
		var override: int = preview if date==floori(target/24.0) else book.preview if date==floori(book.last/24.0) else -1
		var weather := Climate.forecast(date,h,override)
		for id in SHOPS:
			var sold := settle(book,id,date,h,weather,rng,held,life)
			if report.is_valid(): report.call(id,date,h,sold,book.stores[id])
	for id in Chain.MAP: Chain.bridge(life,book,id,SHOPS[id].goods,target)
	book.last = target
	book.preview = preview
