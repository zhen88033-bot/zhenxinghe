extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const Farm:=preload("res://脚本/农场账.gd")
const Market:=preload("res://脚本/番茄市场账.gd")
class Life:
	var data:Dictionary={"cash":100}
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,words:String):
	print(words," ",ok)
	if ok:passed+=1
	else:failed+=1
func ship(life,qty:int,tick:int,event:String):
	for leg in ["veg_farm","veg_market"]:
		var id:=S.reserve(life,leg,qty,event+leg,tick)
		if not (S.loaded(life,id) and S.depart(life,id,tick,tick) and S.arrive(life,id,S.LEGS[leg][1],tick,true) and S.accept(life,id,S.LEGS[leg][1],tick)):return false
	return true
func run():
	var life:=Life.new()
	var quote:=S.tomato_quote(life,0)
	check(quote.buy==260 and quote.sell==400 and not life.data.has("trade"),"旧档报价不造货，不新增状态")
	check(S.tomato_missed(life,1) and not S.tomato_missed(life,1),"缺货实际互动一小时只计一次")
	check(S.tomato_missed(life,2) and S.tomato_missed(life,3) and not S.tomato_missed(life,4),"每天缺货最多三次，不得刷价")
	check(S.tomato_quote(life,23).buy==260 and S.tomato_quote(life,23).sell==400,"同日报价稳定")
	quote=S.tomato_quote(life,24)
	check(quote.buy==286 and quote.sell==440 and quote.direction==1 and quote.previous.missed==3,"真实缺货意向次日有限涨价")
	var q:Dictionary={"what":"番茄","n":3,"origins":[1,2,3]}
	var b:=Farm.book(life)
	var quoted:=Farm.wholesale_price(life,q,24)
	check(quoted==14 and Farm.price(q)==12,"真实重量4.8斤，收购价转化为原整数价格")
	check(Farm.wholesale_price(life,{"what":"土豆","n":3},24)==Farm.price({"what":"土豆","n":3}),"普通农作物收购价原样")
	var before:int=life.data.cash
	check(Farm.publish_tomatoes(life,[16,16,16],"私田","scale-test",24),"真实过秤来源")
	var sold:=Farm.Biz.sell(life,b,q,q.n,quoted,false,1)
	life.data.cash+=sold.cash # 原实体 farm.earn 的唯一付款等价调用
	check(q.n==0 and life.data.cash==before+quoted and Farm.Biz.view(b).wholesale==quoted,"原经营账真实收入一次，不重复付款")
	check(Farm.Biz.sell(life,b,q,3,quoted,false,1).cash==0 and life.data.cash==before+quoted,"原空筐不能再发钱")
	check(ship(life,3,24,"oversupply"),"实际签收48两，供给记录")
	check(not S.tomato_missed(life,25),"实际有货时不能报缺货")
	check(S.tomato_quote(life,47).sell==440,"大量供给日内价不变")
	quote=S.tomato_quote(life,48)
	check(quote.sell==396 and quote.buy==258 and quote.direction==-1 and quote.previous.arrived==48,"实收积压次日有限降价")
	var rows:=S.tomatoes(life,"f2")
	var ids: Array=rows.map(func(r):return r.id)
	var cash:int=life.data.cash
	check(S.buy_tomatoes(life,ids,"sale",48) and S.tomato_quote(life,48).today.sold==48,"真实付款后重量销量，未重复动钱包")
	check(not S.buy_tomatoes(life,ids,"sale-again",48) and S.tomato_quote(life,48).today.sold==48 and life.data.cash==cash,"重复结算不刷销量不重复扣钱")
	quote=S.tomato_quote(life,72)
	check(quote.sell==435 and quote.buy==283,"真实需求消耗现货、次日有限回升")
	var old:int=quote.sell
	for i in 20:
		S.tomato_missed(life,(4+i)*24)
		quote=S.tomato_quote(life,(5+i)*24)
		check(quote.sell>=old and quote.sell<=600 and quote.sell-old<=floori(old*.1),"日价变化有界 %d"%i)
		old=quote.sell
	check(quote.sell==600 and quote.buy==420 and S.valid(S.data(life,false)),"游戏价格上限、保存有效")
	var gap:=S.tomato_quote(life,40*24)
	check(gap.sell==600 and gap.buy==420 and gap.direction==0,"离开多日不凭空反复涨跌")
	var bad:=S.data(life,false).duplicate(true);bad.tomato_market.sell=999999
	check(not S.valid(bad),"拒绝篡改/错误价格存档")
	bad=S.data(life,false).duplicate(true);bad.erase("tomato_market")
	check(S.valid(bad),"来源链旧档没有价格字段仍有效")
	print("番茄日价 ",passed," 项通过，失败 ",failed)
	quit(1 if failed else 0)
