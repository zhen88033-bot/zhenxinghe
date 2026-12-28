extends SceneTree
const B := preload("res://脚本/居民服务订单账.gd")
class Life:
	var data: Dictionary = {"cash":500}
var passed := 0
var bad := 0
func check(ok:bool,label:String)->void:
	print("通过 " if ok else "失败 ",label)
	if ok: passed+=1
	else: bad+=1
func _initialize()->void:
	var life:=Life.new()
	check(B.read(life,"美发").gross==0 and B.valid({}),"老档无新字段兼容")
	for k in [9,13,3,11,0,1,2]:
		var name_:=str(k)
		var order:=B.reserve(life,name_,k,12,false)
		check(not order.is_empty() and B.read(life,name_).gross==0,"预约未营业收入 "+name_)
		check(B.settle(life,name_,order,"完成"),"真实交付 "+name_)
		check(not B.settle(life,name_,order,"完成"),"重复拒绝 "+name_)
		check(B.read(life,name_).gross==B.PRICE[k][0] and B.read(life,name_).materials==B.PRICE[k][1],"营业额耗材分账 "+name_)
	var npc:=B.reserve(life,"美发",9,12,true)
	var copied:=npc.duplicate(true)
	check(B.settle(life,"美发",npc,"完成"),"NPC成单")
	check(B.reserve(life,"美发",9,12,true).is_empty(),"当天NPC有限订单")
	check(not B.settle(life,"美发",copied,"完成"),"同号重放也拒绝")
	var pending:=B.reserve(life,"美发",9,13,true)
	check(B.settle(life,"美发",pending,"取消") and B.read(life,"美发").gross==48,"次日取消零收入")
	check(life.data.cash==500 and not life.data.trade.has("work"),"不占就业账、不误加玩家现金")
	B.wage(life,"美发",12)
	check(B.read(life,"美发").paid_wages==12 and B.read(life,"美发").gross==48,"已经支付工资与营业额分开")
	check(B.valid(life.data.trade.service_orders),"完整存档字段验证")
	var tampered: Dictionary =life.data.trade.service_orders.duplicate(true)
	tampered["美发"].gross=-1
	check(not B.valid(tampered),"拒绝负营业额")
	print("居民订单专项 %d 通过，%d 失败"%[passed,bad])
	quit(bad)
