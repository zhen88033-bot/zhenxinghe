extends SceneTree
const S := preload("res://脚本/供货链账.gd")
const Farm := preload("res://脚本/农场账.gd")
const Retail := preload("res://脚本/供货零售.gd")
class Life:
	var data: Dictionary={}
var n:=0
var fails:=0
func _initialize():run.call_deferred()
func check(ok:bool,words:String):
	n+=1
	print(words, " ",ok)
	if not ok:fails+=1
func run():
	var life:=Life.new()
	check(Farm.publish_tomatoes(life,[3,5,3],"棚","greenhouse_sort",10),"真实棚果三份十一两")
	check(Farm.publish_tomatoes(life,[16,16],"私田","scale",10),"私田两份三十二两")
	check(S.deposit(life,"farm_veg","veg",8,"普通菜",10),"旧无品种库存")
	check(S.tomatoes(life,"farm_veg").size()==5 and S.ordinary_veg(life,"farm_veg")==8,"同仓未知与番茄分别记")
	check(not S.deposit_tomatoes(life,[4],"私田","伪造",10),"私田游戏重量必须16两")
	var id:=S.reserve(life,"veg_farm",4,"first",11)
	check(id>0 and S.get_shipment(life,id).tomatoes.size()==4 and S.tomatoes(life,"farm_veg").size()==1,"预约真实身份进运单")
	check(S.cancel(life,id,11) and S.tomatoes(life,"farm_veg").size()==5,"撤回保留原批次")
	id=S.reserve(life,"veg_farm",13,"first2",11)
	check(S.loaded(life,id) and S.depart(life,id,11,12),"实际装车发车后身份随车")
	var copy:=S.data(life,false).duplicate(true)
	check(S.valid(copy),"在途读档可验证")
	life.data.trade.supply=copy
	check(not S.cancel(life,id,12) and S.arrive(life,id,"f1",12),"不可撤回在途货")
	check(S.tomatoes(life,"f1").is_empty() and S.accept(life,id,"f1",12),"仅实际签收才产生店内货")
	check(S.tomatoes(life,"f1").size()==5 and S.ordinary_veg(life,"f1")==8,"混载分开标记")
	var bad:=S.data(life,false).duplicate(true);bad.tomatoes.f1.append(bad.tomatoes.f1[0].duplicate())
	check(not S.valid(bad),"重复身份存档拒绝")
	id=S.reserve(life,"veg_market",13,"second",12)
	check(S.loaded(life,id) and S.depart(life,id,12,13) and S.arrive(life,id,"f2",13,true),"真实下一段到站")
	check(S.tomatoes(life,"f2").is_empty() and S.accept(life,id,"f2",13),"仅真实签收可摆架")
	var rows:=S.tomatoes(life,"f2")
	check(rows.size()==5 and rows.reduce(func(sum,r):return sum+r.liang,0)==43,"两段总43两无损")
	check(S.dispatchable(life,"veg_meal")==8 and S.reserve(life,"veg_meal",9,"badmeal",13)<0,"旧餐饮不抢有来源货")
	check(Retail.veg_retail(life,4,13) and not Retail.veg_retail(life,1,13),"普通零售仍保留餐饮4份，不消耗番茄")
	check(not S.buy_tomatoes(life,[rows[0].id,rows[0].id],"bad",13),"重复选中同一份拒绝")
	check(S.can_buy_tomatoes(life,[rows[0].id,rows[3].id],"basket",13) and S.tomatoes(life,"f2").size()==5,"拿起预检不提前扣货")
	check(S.buy_tomatoes(life,[rows[0].id,rows[3].id],"basket",13) and not S.buy_tomatoes(life,[rows[0].id],"again",13),"付款真实扣唯一身份")
	check(S.tomatoes(life,"f2").size()==3 and S.ordinary_veg(life,"f2")==4 and S.valid(S.data(life,false)),"售后库存和读档守恒")
	print("番茄试点 ",n," assertions, failures ",fails)
	quit(1 if fails else 0)
