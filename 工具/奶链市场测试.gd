extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const M:=preload("res://脚本/奶链市场.gd")
const N:=preload("res://脚本/NPC人生账.gd")
const Shops:=preload("res://脚本/店铺经营.gd")
const C:=preload("res://脚本/供货零售.gd")
const Life:=preload("res://脚本/生存.gd")
var ok:=0
var bad:=0
func _initialize()->void:run.call_deferred()
func check(v:bool,msg:String)->void:
	print("通过 " if v else "失败 ",msg)
	if v:ok+=1
	else:bad+=1
func transit(life,leg:String,n:int,now:int)->bool:
	var id:=S.reserve(life,leg,n,"market-test-"+leg+str(now),now)
	var dest:String=S.LEGS[leg][1]
	return id>0 and S.loaded(life,id) and S.depart(life,id,now,now+1) and S.arrive(life,id,dest,now+1) and S.accept(life,id,dest,now+1)
func run()->void:
	var life:=Life.new()
	life.data.cash=60
	life.data.shops=Shops.create(24)
	life.data.npc_lives=N.fresh()
	var p:=N.person(life.data.npc_lives,"resident-a",{"name":"李阿姨","age":39,"job":"店员","savings":30},1)
	var shop:Dictionary=life.data.shops.stores.x01
	shop.stock["饮料"]=4
	check(not M.active(life),"旧存档可读，不提前生成市场")
	check(M.tick(life,1).price==5,"开局没有真实牛奶，初始价格略高")
	var a:=M.purchase(life,1,32,"resident-a","visit","milk",true)
	check(a.ok and a.substituted and a.price==3 and p.savings==27 and p.spent==3,"真实居民从本人余额付替代饮品")
	check(shop.stock["饮料"]==3 and shop.sales==3 and S.available(life,"f3","milk_box")==0,"替代只扣普通饮品，绝不伪造牛奶")
	check(not M.purchase(life,1,32,"resident-a","visit","milk",true).ok and p.savings==27,"重复到访不重复扣款")
	check(not M.purchase(life,1,32,"player","visit","milk").ok and life.data.cash==60,"牛奶缺货不扣玩家钱")
	check(M.quote(life,1,"milk")==5,"同日缺货不随反复查询涨价")
	var price:=M.quote(life,2,"milk")
	check(price==6 and M.state(life).previous.missed==2,"缺货及真实未满足需求反馈第二天报价")
	check(not S.convert(life,"c1","milk_raw",10,"milk_box",5,"dry",48),"没有原料不能生产")
	check(not transit(life,"milk_out",5,48),"减产无实货不能派出运单")
	check(S.deposit(life,"farm_milk","milk_raw",60,"morning-milk",48),"牧场真实批次入源库存")
	check(transit(life,"milk_raw",60,49),"牧场至乳品厂真实收货")
	check(S.convert(life,"c1","milk_raw",60,"milk_box",5,"milk-batch",51),"乳品厂原料真实转换成品")
	check(transit(life,"milk_out",5,52) and transit(life,"milk_shop",5,54),"两段实际物流签收")
	check(M.milk_available(life)==0,"尚未上架不允许销售")
	var before_supply:int=shop.cash
	check(C.bridge(life,life.data.shops,"x01",Shops.SHOPS.x01.goods,56)==5 and M.milk_available(life)==5,"同一批真实货上架")
	check(C.bridge(life,life.data.shops,"x01",Shops.SHOPS.x01.goods,56)==0,"重复桥接不补货")
	check(M.finances(life,"farm").received==5 and M.finances(life,"factory").paid==5 and M.finances(life,"factory").received==10 and M.finances(life,"hub").paid==10,"真实上下游验收后双向货款")
	check(shop.cash==before_supply-15 and M.finances(life,"hub").received==15,"门店真实收货扣进价一次，物流企业收同额款")
	check(M.finances(life,"farm").balance+M.finances(life,"factory").balance+M.finances(life,"hub").balance==8515,"三家企业资金总量仅增加真实门店付款")
	check(M.ordinary_available(life)==3,"独立普通饮料数量")
	var old_cash:int=shop.cash
	a=M.purchase(life,2,56,"player","buy-a","milk")
	check(a.ok and not a.substituted and a.price==price and life.data.cash==60-price,"玩家按真实日价交易")
	check(shop.cash==old_cash+price and M.milk_available(life)==4 and S.totals(life,"f3","milk_box").used==1,"店铺营业额和真实链消费一件")
	check(M.purchase(life,2,56,"resident-a","buy-b","milk",true).ok and p.savings==27-price and S.available(life,"f3","milk_box")==3,"NPC真实牛奶消费")
	check(M.ordinary_available(life)==3,"牛奶交易不扣普通库存")
	var frugal:=N.person(life.data.npc_lives,"resident-b",{"name":"张伯","age":42,"job":"无业","savings":20},2)
	a=M.purchase(life,2,56,"resident-b","price-sensitive","milk",true)
	check(a.ok and a.substituted and frugal.savings==17 and M.milk_available(life)==3 and M.state(life).today.price_refused==1,"虽然买得起但价格超过饮食预算，真实选择较便宜替代")
	check(not M.purchase(life,2,56,"ghost","bad","milk").ok and M.milk_available(life)==3,"未知顾客无权支付")
	check(not M.purchase(life,1,56,"player","bad","milk").ok,"跨天重放拒绝")
	check(M.quote(life,3,"milk")==price-1 and M.state(life).delta.delivered==5 and M.state(life).delta.made==5,"供给恢复，日价逐步回落，观察量来自真实统计")
	check(Life.valid(life.data),"真实市场完整存档验证")
	var snapshot:Dictionary=life.data.duplicate(true)
	var resumed:=Life.new();resumed.data=snapshot
	check(M.milk_available(resumed)==3 and M.quote(resumed,3,"milk")==price-1,"恢复存档保存价与库存")
	var invalid:Dictionary=snapshot.duplicate(true);invalid.trade.milk_market.price=-9
	check(not Life.valid(invalid),"异常价格拒绝读档")
	p.savings=0
	var prior:=M.milk_available(life)
	check(not M.purchase(life,3,80,"resident-a","cannot-pay","milk",true).ok and M.milk_available(life)==prior,"无钱不售货也不送替代")
	for d in range(4,20):M.tick(life,d)
	check(M.quote(life,19,"milk")==M.BASE,"恢复稳定后价格回归基准")
	# 旧普通货超过陈列上限时不凭空没收；之后的旧补货留足冷柜真实空位。
	var cold:Dictionary=life.data.shops.stores.x01
	cold.stock["饮料"]=35
	var original:int=cold.stock["饮料"]
	Shops.order_goods(life.data.shops,"x01")
	check(cold.stock["饮料"]==original and not cold.get("way",{}).has("饮料"),"旧满货不没收也不继续挤占独立冷柜位")
	cold.erase("way");cold.stock["饮料"]=8 # 3件真奶+5件普通饮料
	cold.way={"饮料":35}
	Shops.receive(life.data.shops,"x01")
	check(M.ordinary_available(life)==23 and M.milk_available(life)==3 and cold.stock["饮料"]==26,"普通补货不占12个冷柜容量，原真奶仍一份")

	print("奶链市场 ",ok," 通过 ",bad," 失败")
	quit(0 if bad==0 else 1)
