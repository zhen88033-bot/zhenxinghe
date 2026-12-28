extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
class Life:
	var data:Dictionary={}
var errors:=0
var passed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("通过 " if ok else "没过 ",msg)
	if ok:passed+=1
	else: errors+=1
func run()->void:
	var life:=Life.new()
	check(S.valid({}) and not life.data.has("trade"),"旧档兼容，未用供应链不写字段")
	check(S.available(life,"farm_milk","milk_raw")==0 and not life.data.has("trade"),"查询不生成库存")
	check(S.CHAINS.size()==10,"恰好十条有定义的跨行业链")
	check(S.reserve(life,"milk_raw",14,"empty",0)<0,"无实物库存不能领运单")
	check(not S.deposit(life,"fake","milk_raw",14,"badsite",0),"拒绝无效源地点")
	check(S.deposit(life,"farm_milk","milk_raw",84,"milk.actual.1",0),"真实挤奶批次实物来源入库")
	check(not S.deposit(life,"farm_milk","milk_raw",84,"milk.actual.1",0),"重复来源事件不产生货物")
	var id:=S.reserve(life,"milk_raw",84,"tank.1",1)
	check(id>0 and S.available(life,"farm_milk","milk_raw")==0 and S.available(life,"c1","milk_raw")==0,"源库存预留扣除且未进目的仓")
	check(not S.depart(life,id,1,3),"未实际装货不能发运")
	check(S.loaded(life,id) and not S.loaded(life,id),"装载唯一状态转换")
	check(S.depart(life,id,1,3),"装载后发车")
	check(not S.accept(life,id,"c1",1) and not S.arrive(life,id,"c3",3,true),"尚未到站及错误站点拒收")
	check(not S.arrive(life,id,"c1",2),"未到已验证时刻不虚报运输成功")
	check(S.arrive(life,id,"c1",3) and S.available(life,"c1","milk_raw")==0,"到站尚未卸货不能使用")
	check(S.accept(life,id,"c1",3) and S.available(life,"c1","milk_raw")==84,"一次签收才入库")
	check(not S.accept(life,id,"c1",3) and not S.cancel(life,id,3) and S.available(life,"c1","milk_raw")==84,"不能重复领货或撤退已签收单")
	check(not S.convert(life,"c1","milk_raw",85,"milk_box",12,"pack.bad",3),"原料不足不能生成成品")
	check(S.convert(life,"c1","milk_raw",84,"milk_box",12,"pack.good",3) and S.available(life,"c1","milk_raw")==0 and S.available(life,"c1","milk_box")==12,"真实工厂转化原料与产出")
	var second:=S.reserve(life,"milk_out",12,"factory.depart",3)
	check(second>0 and S.loaded(life,second) and S.depart(life,second,3,4),"工厂成品配送物流园")
	check(S.arrive(life,second,"hub",3,true) and S.accept(life,second,"hub",3),"实际车辆到站可立即验收")
	var third:=S.reserve(life,"milk_shop",12,"hub.depart",4)
	check(third>0 and S.loaded(life,third) and S.depart(life,third,4,5) and S.arrive(life,third,"f3",5) and S.accept(life,third,"f3",5),"物流园二次装运到真实店铺")
	check(S.receipts(life,"f3","milk_box").size()==1 and S.claim(life,third,"f3")==12 and S.claim(life,third,"f3")==0,"旧库存接口只能认领同一收货单一次")
	check(S.consume(life,"f3","milk_box",2,"sale.1",5) and S.available(life,"f3","milk_box")==10,"消费扣除真实已到货库存")
	check(not S.consume(life,"f3","milk_box",2,"sale.1",5),"同一销售不重复扣")
	check(S.deposit(life,"farm_veg","veg",16,"veg.real",6),"蔬菜真实批次")
	var cancel:=S.reserve(life,"veg_farm",16,"veg.reserve",6)
	check(cancel>0 and S.cancel(life,cancel,6) and S.available(life,"farm_veg","veg")==16 and not S.cancel(life,cancel,6),"未发货取消库存唯一归还")
	check(S.deposit(life,"farm_fish","fish",4,"fish.real",7),"真实鱼批次")
	var fish:=S.reserve(life,"fish_meal",4,"fish.ship",7)
	check(fish>0 and S.loaded(life,fish) and S.depart(life,fish,7,8) and S.arrive(life,fish,"h",8) and S.accept(life,fish,"h",8),"四条鲜鱼签收")
	check(S.claim(life,fish,"h",2)==2 and S.receipts(life,"h","fish")[0].qty==2 and not S.get_shipment(life,fish).claimed,"部分货架空间仅认领2，剩2待分批")
	check(S.get_shipment(life,fish).qty==4 and S.available(life,"h","fish")==4,"部分领货不改变运单总量或统一库存")
	check(S.claim(life,fish,"h",3)==0 and S.claim(life,fish,"f3",1)==0,"超额和错店领货被拒")
	check(S.claim(life,fish,"h")==2 and S.claim(life,fish,"h")==0 and S.receipts(life,"h","fish").is_empty(),"领取剩余且幂等，旧三参API仍有效")
	check(S.valid(S.data(life,false)),"正常业务状态存档合法")
	var copy:=S.data(life,false).duplicate(true)
	copy.ships[third].qty=-1
	check(not S.valid(copy),"拒绝负数货量存档")
	copy=S.data(life,false).duplicate(true);copy.ships[fish].claimed_qty=5
	check(not S.valid(copy),"拒绝超过批次总量的领货计数")
	copy=S.data(life,false).duplicate(true);copy.stock["fake|milk_box"]=12
	check(not S.valid(copy),"拒绝未知终端")
	copy=S.data(life,false).duplicate(true);copy.ships[id].leg="bad"
	check(not S.valid(copy),"拒绝虚构路线")
	check(S.valid(S.data(life,false).duplicate(true)),"读档完整保留来源/运输/签收/消费")
	print("供货链账专项通过 ",passed,"，失败 ",errors)
	quit(0 if errors==0 else 1)
