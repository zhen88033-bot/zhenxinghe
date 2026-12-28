extends SceneTree
const B:=preload("res://脚本/餐旅营业账.gd")
var failed:=0
var total:=0
func check(b:bool,s:String):
	total+=1
	if not b:failed+=1;print("FAIL ",s)
func _initialize():
	var life:Dictionary={"data":{"trade":{}}}
	for k in [5,7,6,4,14]:
		var r:=B.row(life,"venue"+str(k),k,true)
		check(B.valid(B.data(life,false)),"新账 "+str(k))
		check(B.use(r) and B.spoiled(r) and r.stock==7,"实际耗料报废")
		check(B.buy(r,6)==6 and r.stock==13 and r.supply==6*B.COST[k],"补货成本")
		check(B.buy(r,99)==3 and r.stock==16,"真实库容")
		var o:Dictionary={price=B.price(k,0),served=false,paid=false,done=false,clean=false}
		check(not B.paid(r,o) and not B.completed(r,o,true),"未交物不得收钱")
		o.served=true
		if k==14:
			check(B.checkin(r,o,100) and r.room=="入住" and r.checkout==106,"住客真实交卡登记")
			check(not B.checkout(r,105) and B.checkout(r,106) and r.room=="待清理","住满后退房")
			var c:Dictionary={clean=true,done=false}
			check(B.cleaned(r) and B.completed(r,c,false) and not B.completed(r,c,false),"实际清洁后可再次接客")
		else:check(B.paid(r,o),"实际交付收款")
		check(not B.paid(r,o) and B.completed(r,o,true) and not B.completed(r,o,true),"支付和完工幂等")
		var before:int=r.sales
		B.wage(r,12)
		check(r.sales==before and r.wages==12 and B.profit(r)==r.sales-r.supply-12,"实发工钱记支出不重复收入")
		check(B.valid(B.data(life,false)),"存档守恒")
	var invalid:Dictionary=B.data(life,false).duplicate(true)
	invalid.venue5.stock+=1
	check(not B.valid(invalid),"拒绝无来源库存")
	check(B.valid({}),"兼容旧档")
	print("H business ledger ",total," assertions failures ",failed)
	quit(1 if failed else 0)
