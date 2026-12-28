extends SceneTree
## 实际 Factory/Crew 生产工序（不加载全城）、原供货链账的断供、恢复和积压。
const Factory:=preload("res://脚本/厂子.gd")
const Supply:=preload("res://脚本/供货链账.gd")
var ok_count:=0
var fail_count:=0
func check(ok:bool,msg:String)->void:
	print("通过 " if ok else "没过 ",msg)
	ok_count+=int(ok);fail_count+=int(not ok)
func _initialize()->void:
	var p:=Player.new()
	var world:=Travel.new();world.player=p;world.day_night=DayNight.new()
	world.day_night.date=DayNight.day_of(2026,10,14);world.day_night.hour=10
	var unit:=Factory.new("水岸乳品厂");unit.player=p;unit.world=world;unit.crew.link(unit)
	var c=unit.crew
	var now:int=world.day_night.date*24+10
	check(not c.milk_process_allowed() and c._choose(2,unit)=="" and "缺签收原奶" in c.milk_reason(),"断供时真实加工岗位没有商业任务")
	for i in 20:c._commit("加工",unit);c._commit("质检",unit);c._commit("装箱",unit)
	check(c.wip==0 and c.passed==0 and c.boxes==0 and c._pending()==0,"断供不制造练习存货占商业链")
	c.player_work("合装",1,0);c.player_work("抽检",2,0)
	check(c.wip==0 and c.passed==0 and c.commercial.boxes==0,"玩家样品不伪造可销售乳品")
	check(Supply.deposit(p.life,"c1","milk_raw",24,"actual-accepted-fixture",now) and c.milk_process_allowed(),"签收24kg即有真实岗位恢复")
	for i in 3:c._commit("加工",unit)
	check(c.commercial.wip==2 and c.milk_free()==0 and c._choose(2,unit)=="","实际两个加工批次锁定24kg，不能额外加工")
	for i in 2:c._commit("质检",unit);c._commit("装箱",unit)
	check(c.commercial.boxes==2 and c._choose(2,unit)=="" and c.can_handoff(unit),"短缺时原在制仍完成质检装箱，可实际交接")
	check(c.reserve(2)==2 and c.commercial.reserved==2,"实际玩家交接独占真实成品箱")
	c.release(2);check(c.commercial.boxes==2 and c.commercial.reserved==0,"取消交接不再造货")
	c.reserve(2);c.handed();c.handed();unit.stack=2
	check(unit.stageable(),"不足满板的真实尾批可进入仓位，无需补假货")
	check(unit.store(0) and Supply.available(p.life,"c1","milk_raw")==0 and Supply.available(p.life,"c1","milk_box")==2,"真实栈板转换24kg为两箱且原奶扣净")
	check(not unit.store(0) and Supply.available(p.life,"c1","milk_box")==2 and unit._bay_real[0]==2,"实际两箱尾板入仓且不可重复发布")
	check(Supply.deposit(p.life,"c1","milk_raw",300,"fresh-delivery",now) and c.milk_process_allowed(),"新一车签收后恢复加工")
	check(Supply.deposit(p.life,"c1","milk_box",22,"existing-real-boxes-fixture",now) and not c.milk_process_allowed() and "冷库" in c.milk_reason(),"满仓抑制新增加工但不删除原料")
	check(Supply.consume(p.life,"c1","milk_box",8,"real-shipment-fixture",now) and c.milk_process_allowed(),"真实出库后自动恢复")
	c._commit("加工",unit);c._commit("复核",unit)
	check(Supply.available(p.life,"c1","milk_raw")==288 and c.commercial.wip==0,"不合格真实批次消耗12kg且无成品")
	check(Supply.totals(p.life,"c1","milk_box").made==24 and Supply.totals(p.life,"c1","milk_raw").used==36 and "累计耗奶36kg" in c.milk_report(),"经营反馈使用真实累计账，不凭时钟造收入")
	unit.free();world.free();p.free()
	print("乳品厂经济：",ok_count,"通过，",fail_count,"失败");quit(int(fail_count>0))
