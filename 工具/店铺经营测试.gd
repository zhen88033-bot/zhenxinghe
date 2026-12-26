extends SceneTree
const E := preload("res://脚本/店铺经营.gd")
const Life := preload("res://脚本/生存.gd")
var failures := 0
var peak := [0,0,0]

func check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func count_sales(id: String,_date: int,h: int,sold: int,_r: Dictionary) -> void:
	if id!="x01": return
	peak[0 if h in [7,8] else 1 if h in [17,18,19] else 2] += sold

func _initialize() -> void:
	var monday := DayNight.day_of(2026,12,21)
	var tick := monday*24
	var pharmacy: Dictionary = E.SHOPS.x04
	check(E.opened(pharmacy,monday,23) and E.opened(pharmacy,monday+1,1) and not E.opened(pharmacy,monday+1,2),"药房跨夜")
	check(not E.opened(E.SHOPS.g02,monday,12) and E.opened(E.SHOPS.x06,monday,0),"休息日与通宵")
	var reserved := E.create(tick+6)
	reserved.stores.x01.stock["饮料"]=1
	E.advance(reserved,tick+13,-1,Callable(),{"饮料":1})
	check(reserved.stores.x01.stock["饮料"]==1,"后台客流不能卖掉手中最后一瓶")
	reserved.stores.x01.incident=true
	reserved.stores.x03.due=true
	check(E.valid(bytes_to_var(var_to_bytes(reserved))),"离店记录和餐费存档")
	reserved.stores.x03.due=1
	check(not E.valid(reserved),"餐费标记必须是布尔值")
	var book := E.create(tick+12)
	var payer := {cash=1}
	var before := book.duplicate(true)
	check(E.purchase(book,"x01",monday,12,{"饮料":1},payer)!="" and book==before and payer.cash==1,"钱不足")
	payer.cash = 300
	check(E.purchase(book,"x02",monday,12,{"选便当":1,"选矿泉水":51},payer)!="" and book==before and payer.cash==300,"整单回滚")
	check(E.purchase(book,"x01",monday,2,{"饮料":1},payer)!="" and book==before,"停业拒售")
	check(E.purchase(book,"x01",monday,12,{"饮料":35},payer)=="" and payer.cash==195 and book.stores.x01.cash==5105,"买空")
	before = book.duplicate(true)
	check(E.purchase(book,"x01",monday,12,{"饮料":1},payer)!="" and book==before,"缺货不扣款")
	E.advance(book,tick+14)
	check(book.stores.x01.way["饮料"]==35 and book.stores.x01.stock["饮料"]==0,"卖空了，下午补一次，货还在路上")
	check(E.valid(bytes_to_var(var_to_bytes(book))),"在途的货能存档")
	var early := book.duplicate(true)
	E.receive(early,"x01")
	check(early.stores.x01.stock["饮料"]==35 and early.stores.x01.supply>=35 and not early.stores.x01.has("way"),"货车送到就上架")
	var mine := book.duplicate(true)
	mine.stores.x01.mine = true
	E.advance(mine,tick+18)
	check(mine.stores.x01.has("way"),"玩家领走的单子不会自己送到")
	E.advance(book,tick+18)
	check(not book.stores.x01.has("way") and book.stores.x01.stock["饮料"]>25 and book.stores.x01.supply>=35,"没人看见时到点送到")
	E.advance(book,tick+29)
	check(book.stores.x01.has("way"),"清早 5 点按空缺下单")
	E.advance(book,tick+33)
	check(not book.stores.x01.has("way"),"早上那趟 9 点前到齐")
	var one := E.create(tick-1)
	var daily := one.duplicate(true)
	E.advance(one,tick+720-1)
	for i in 30:
		var old: Dictionary = daily.stores.x01.duplicate(true)
		peak = [0,0,0]
		E.advance(daily,tick+(i+1)*24-1,-1,count_sales)
		var r: Dictionary = daily.stores.x01
		check(r.cash==5000+r.sales-r.supply-r.rent-r.wages,"账目平衡")
		if i<7: print("12/%d 早%d 晚%d 其余%d 收%d 补%d 租%d 薪%d 余%d" % [21+i,peak[0],peak[1],peak[2],r.sales-old.sales,r.supply-old.supply,r.rent-old.rent,r.wages-old.wages,r.cash])
	check(one==daily,"一次跳30天")
	E.advance(daily,tick)
	E.advance(daily,tick+719)
	check(one==daily,"倒拨后不重复结算")
	var life := Life.new()
	life.data.shops = daily
	var saved: Dictionary = bytes_to_var(var_to_bytes({life=life.data}))
	life.restore(saved)
	check(Life.valid(life.data) and life.data.shops==one,"保存恢复")
	life.data.shops.stores.x01.stock["饮料"] = -1
	check(not Life.valid(life.data),"坏库存")
	saved.life.erase("shops")
	life.restore(saved)
	check(Life.valid(saved.life) and life.data.shops.is_empty(),"旧档")
	print("店铺存档字节 ",var_to_bytes(one).size())
	for id in one.stores: print(E.SHOPS[id].title," 30天现金变化 ",one.stores[id].cash-5000)
	print("店铺经营测试失败数 ",failures)
	quit(int(failures>0))
