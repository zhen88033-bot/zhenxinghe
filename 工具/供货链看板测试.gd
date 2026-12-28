extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const B:=preload("res://脚本/供货链看板.gd")
class Life:
	var data:Dictionary={}
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,words:String)->void:
	print("通过 " if ok else "没过 ",words)
	if not ok:fails+=1
func run()->void:
	var life:=Life.new()
	check(B.summary(life,0).phase=="待生产" and not life.data.has("trade"),"空账看板不产生货物")
	check(S.deposit(life,"farm_milk","milk_raw",84,"milk.ready",1),"供应源真实出货")
	check(B.summary(life,0).source==84 and B.summary(life,0).phase=="源库待发","源库牌显示真实84公斤")
	var id:=S.reserve(life,"milk_raw",84,"milk.ship",1)
	check(B.summary(life,0).phase=="待装" and B.summary(life,0).source==0,"待装与可用库存不重计")
	S.loaded(life,id);S.depart(life,id,1,3)
	check(B.summary(life,0).phase=="在途" and B.summary(life,0).route.contains("84公斤"),"在途真实货物及单位")
	S.arrive(life,id,"c1",3)
	check(B.summary(life,0).phase=="待验","到站未验收牌保留待验")
	S.accept(life,id,"c1",3)
	check(B.summary(life,0).phase=="中间库存" and B.summary(life,0).end==0,"原料入厂不冒充终端到货")
	S.convert(life,"c1","milk_raw",84,"milk_box",7,"milk.factory",3)
	check(B.summary(life,0).phase=="中间库存" and B.summary(life,0).route.contains("乳品箱 7箱"),"转化后的成品库存也显示中间库存")
	var b:=S.reserve(life,"milk_out",7,"milk.out",3);S.loaded(life,b);S.depart(life,b,3,4);S.arrive(life,b,"hub",4);S.accept(life,b,"hub",4)
	var c:=S.reserve(life,"milk_shop",7,"milk.shop",4);S.loaded(life,c);S.depart(life,c,4,5);S.arrive(life,c,"f3",5);S.accept(life,c,"f3",5)
	check(B.summary(life,0).phase=="终端有货" and B.summary(life,0).end==7 and B.summary(life,0).used==0,"真实终端库存不冒充消费")
	S.consume(life,"f3","milk_box",7,"sale.actual",6)
	check(B.summary(life,0).used==7 and B.summary(life,0).end==0 and B.summary(life,0).phase=="已消费 · 待新单","销售实际扣货后看板更新")
	check(B.summary(life,1).used==0 and B.summary(life,1).phase=="待生产","不同链互不串货")
	S.deposit(life,"c1","milk_raw",12,"milk.second",7)
	check(B.summary(life,0).phase=="中间库存" and B.summary(life,0).used==7,"消费历史不遮挡下一批原料")
	print("供货看板失败数 ",fails)
	quit(0 if fails==0 else 1)
