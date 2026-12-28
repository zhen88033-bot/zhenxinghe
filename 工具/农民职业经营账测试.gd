extends SceneTree
const B:=preload("res://脚本/农场账.gd")
const Biz:=preload("res://脚本/农场经营账.gd")
const P:=preload("res://脚本/代表职业账.gd")
const Story:=preload("res://脚本/人生档案.gd")
class Life:
	var data:Dictionary={"cash":500,"story":Story.born(112,13000)}
var n:=0
var bad:=0
func ck(v:bool,s:String)->void:
	print("通过 " if v else "失败 ",s);n+=1
	if not v:bad+=1
func crop(life,b:Dictionary,day:int,what:String,qty:int)->Dictionary:
	var q:={"what":what,"n":0,"at":"秤","pos":Vector3.ZERO}
	b.baskets.append(q)
	# 纯账测试的真实事件边界模拟：先播种/养护，再每份完成收割入筐。
	for i in qty:
		var id:=Biz.plant(life,b,"地",i,day)
		Biz.care(life,b,"地",i,day)
		Biz.append(q,id)
		Biz.harvest(life,b,"地",i,day,id)
	return q
func sell(life,b:Dictionary,q:Dictionary,n_:int,day:int,retail:=false)->Dictionary:
	var base:=B.price({"what":q.what,"n":n_},retail)
	var r:=Biz.sell(life,b,q,n_,base,retail,day)
	life.data.cash+=r.cash
	if q.n==0:b.baskets.erase(q)
	return r
func _initialize()->void:
	var life:=Life.new()
	var b:=B.book(life)
	var day:=20600
	life.data.story.track="待业"
	ck(B.valid(b) and Biz.valid(b),"旧档经营字段可缺失")
	ck(Biz.review(life,b,day).contains("租地契") and P.row(life,"农民").rank==0,"无租地不能现场确认")
	b.plots["地"][0]=day+30
	life.data.cash-=B.RENT["地"];Biz.lease(life,b,"地",day,B.RENT["地"])
	life.data.cash-=9;Biz.seed_paid(b,9)
	ck(Biz.view(b).rent==40 and Biz.view(b).seed==9 and life.data.cash==451,"实际支付记投入，不另扣一次")
	Biz.lease(life,b,"地",day,40)
	ck(P.row(life,"农民").counts["租地"]==1,"一块真实地终生只记一次资产证据")
	# 撤回只用于测试重复租地证据的额外成本，正常实景续租确有二次支付。
	Biz.state(b).rent=40
	var q:=crop(life,b,day,"番茄",3)
	var before:int=P.row(life,"农民").counts.get("售出",0)
	ck(Biz.discard(q,1).size()==1 and P.row(life,"农民").counts.get("售出",0)==before,"拣回家实际扣来源不记销售")
	var bad_q:={"what":"番茄","n":1,"at":"秤","pos":Vector3.ZERO}
	var cash:int=life.data.cash
	var old:=sell(life,b,bad_q,1,day)
	ck(old.owned==0 and life.data.cash==cash+B.price({"what":"番茄","n":1}) and P.row(life,"农民").counts.get("售出",0)==before,"旧无来源筐可照卖但非本人业绩")
	var q2:=crop(life,b,day+1,"番茄",8)
	var q3:=crop(life,b,day+2,"番茄",10)
	ck(P.eligible(life,"农民"),"三日真实播种养护收割满足熟手")
	ck(Biz.review(life,b,day+2).contains("种植熟手") and P.row(life,"农民").rank==1,"现场租地核验后晋升熟手")
	var cash2:int=life.data.cash
	var s1:=sell(life,b,q2,8,day+3)
	ck(life.data.cash==cash2+s1.cash and s1.owned==8 and Biz.view(b).sales==1,"真实批发一次现金一次销量")
	var s2:=sell(life,b,q3,10,day+4,true)
	ck(s2.owned==10 and Biz.view(b).retail==s2.cash,"真实零售收入独立分账")
	ck(P.row(life,"农民").rank==1 and Biz.review(life,b,day+4).contains("承包经营者"),"五个真实作业日及两次销售核验晋级承包")
	ck(Biz.accept(life,b,day+4) and not Biz.accept(life,b,day+4),"实际在租承包户同一订单不重复签")
	var c:Dictionary=Biz.view(b).contract
	var lot:=crop(life,b,day+5,c.crop,c.qty)
	var sale1:=sell(life,b,lot,1,day+5)
	ck(sale1.owned==1 and sale1.bonus>0 and Biz.view(b).contract.got==1 and lot.n==c.qty-1,"实际合同部分交货，按实际份数加价")
	var sale2:=sell(life,b,lot,lot.n,day+5)
	ck(sale2.bonus>0 and Biz.view(b).contracts==1 and Biz.view(b).contract.got==c.qty,"剩余真实货结齐一个合同")
	var cc:Dictionary=Biz.view(b).contract
	ck(cc.premium==roundi(cc.base_cents*.0025) and cc.premium==sale1.bonus+sale2.bonus,"分批成交溢价累计按约25%，不重复进位")
	ck(Biz.sell(life,b,lot,1,10,false,day+5).cash==0,"空筐重放拒绝现金")
	ck(Biz.review(life,b,day+5).contains("真实销售已复核"),"新售出支持第一次复核")
	var reviews:int=P.row(life,"农民").counts.get("经营复核",0)
	Biz.review(life,b,day+5);Biz.review(life,b,day+6)
	ck(P.row(life,"农民").counts.get("经营复核",0)==reviews,"同日或无新销售不能刷复核")
	var extra:=crop(life,b,day+6,"番茄",8)
	sell(life,b,extra,8,day+6);Biz.review(life,b,day+6)
	var extra2:=crop(life,b,day+7,"番茄",8)
	sell(life,b,extra2,8,day+7);Biz.review(life,b,day+7)
	ck(P.row(life,"农民").counts.get("经营复核",0)==3,"三次分日真实销售支持复核")
	crop(life,b,day+8,"番茄",3);crop(life,b,day+9,"番茄",3)
	ck(P.eligible(life,"农民"),"十个真实作业日满足经营人基础条件")
	b.plots["地"][0]=day+8
	ck(Biz.review(life,b,day+9).contains("租地契") and P.row(life,"农民").rank==2,"到期失去经营资格，不凭旧租地晋升")
	b.plots["地"][0]=day+40
	ck(Biz.review(life,b,day+9).contains("农场经营人") and P.row(life,"农民").rank==3,"真实销售、盈利、合同、在租复核才晋升经营人")
	ck(B.valid(b) and P.valid(life.data.career_development),"农场经营、职业等真实持久字段合法")
	ck(life.data.story.career.jobs["星兜沟农场·家庭种植"].received>0,"实际承包售出收入记人生职业不另发钱")
	var fert_day:=day+10
	var prior:=Biz.fertilizer_stock(b,fert_day)
	for i in Biz.FERT_STOCK:ck(Biz.fertilizer_paid(b,fert_day),"实际售出第%d袋有限库存"%[i+1])
	ck(prior==Biz.FERT_STOCK and Biz.fertilizer_stock(b,fert_day)==0 and not Biz.fertilizer_paid(b,fert_day),"同日已售完不可再买")
	ck(Biz.fertilizer_stock(b,fert_day+1)==Biz.FERT_STOCK and Biz.view(b).fertilizer==Biz.FERT_STOCK*Biz.FERT_COST,"次日补货有限，肥料投入累计")
	var id:=Biz.plant(life,b,"地",70,fert_day)
	Biz.care(life,b,"地",70,fert_day)
	var care_before:int=P.row(life,"农民").counts.get("养护",0)
	ck(Biz.fertilize(life,b,"地",70,fert_day) and P.row(life,"农民").counts["养护"]==care_before+1,"施肥与灌溉各自一次真实凭证")
	ck(not Biz.fertilize(life,b,"地",70,fert_day+1),"跨日同一株仍不可重复")
	var fert_q:={"what":"番茄","n":0,"at":"地","pos":Vector3.ZERO}
	Biz.append(fert_q,id);b.baskets.append(fert_q);Biz.harvest(life,b,"地",70,fert_day,id)
	ck(not Biz.fertilized(b,"地",70) and B.valid(b),"真实收割结束该施肥周期")
	var forged:Dictionary=b.duplicate(true)
	forged.baskets[0]["origins"]=[999999999]
	ck(not B.valid(forged),"拒绝错位或无效来源")
	print("农民经营账 %d 项，失败 %d"%[n,bad])
	quit(bad)
