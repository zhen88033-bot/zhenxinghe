extends SceneTree
## 离屏同一真实 Factory/Crew 的低成本确定性专项；不加载场景美术。
const Factory := preload("res://脚本/厂子.gd")
const Supply := preload("res://脚本/供货链账.gd")
const State := preload("res://脚本/制造供货状态.gd")
var passed := 0
var failed := 0
func check(ok: bool,msg: String) -> void:
	print("通过 " if ok else "没过 ",msg)
	if ok: passed += 1
	else: failed += 1
func _initialize() -> void:
	var p := Player.new()
	var world := Travel.new()
	world.player = p
	world.day_night = DayNight.new()
	world.day_night.hour = 10.5
	world.day_night.date = DayNight.day_of(2026,9,14)
	var now := world.day_night.date*24+10
	var unit := Factory.new("水岸乳品厂")
	unit.player = p
	unit.world = world
	unit.crew.link(unit)
	unit._load_supply()
	var c = unit.crew
	for i in 1200:
		c.background_tick(unit,0.5)
		unit._background_store(0.5)
	check(c._pending()==0 and Supply.available(p.life,"c1","milk_box")==0,"未签收原料、长时间离屏也不凭时钟造奶")
	check(Supply.deposit(p.life,"c1","milk_raw",120,"offscreen-raw",now),"真实签收夹具120公斤")
	world.day_night.running=false
	for i in 1200:
		c.background_tick(unit,0.5)
		unit._background_store(0.5)
	check(c._pending()==0 and Supply.available(p.life,"c1","milk_raw")==120,"冻结时间时离屏不加工、不入库")
	world.day_night.running=true
	unit.outage=true
	for i in 200:
		c.background_tick(unit,0.5)
		unit._background_store(0.5)
	check(c._pending()==0,"停电时离屏班组不造货")
	unit.outage=false
	for i in 10:
		c.background_tick(unit,0.5)
		unit._background_store(0.5)
	check(Supply.available(p.life,"c1","milk_box")==0,"加工尚未过完真实路径及质检不入成品")
	for i in 1800:
		c.background_tick(unit,0.5)
		unit._background_store(0.5)
	check(not unit.ready_ and Supply.available(p.life,"c1","milk_box")>=8,"远离工厂，实际加工质检装箱及叉车路线完成后才有商业库存")
	var made: int = Supply.totals(p.life,"c1","milk_box").made
	var raw_used: int = Supply.totals(p.life,"c1","milk_raw").used
	check(raw_used>=made*12 and Supply.available(p.life,"c1","milk_raw")+raw_used==120,"离屏转换仍原料守恒")
	# 同一班组到加载边缘，预留/抱箱退回，真实库存不翻倍。
	var pending: int = c._pending()
	c.setup()
	check(c._pending()==pending and Supply.available(p.life,"c1","milk_box")==made,"切回可见班组不重复生产")
	unit._save_supply()
	var saved: Dictionary = p.life.data.trade.factory_supply
	check(State.valid(saved),"离屏在制与栈板仓位存档合法")
	var bad: Dictionary = saved.duplicate(true)
	bad.c1.real.stack = 99
	check(not State.valid(bad),"实货数量超过实物的损坏存档拒绝")
	p.life.data.trade = p.life.data.trade.duplicate(true)
	var other := Factory.new("水岸乳品厂")
	other.player = p
	other.world = world
	other.crew.link(other)
	other._load_supply()
	check(other.crew._pending()==pending and other.stack==unit.stack and other.bays==unit.bays,"重新加载保留在制品、栈板和仓位")
	check(Supply.available(p.life,"c1","milk_box")==made,"读档不重复产出")
	other._hum.free()
	other.post.free()
	other.free()
	unit._hum.free()
	unit.post.free()
	unit.free()
	world.day_night.free()
	world.free()
	p.free()
	print("制造离屏供货：",passed,"项通过，",failed,"项失败")
	quit(0 if failed==0 else 1)
