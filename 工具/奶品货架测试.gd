extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const E:=preload("res://脚本/店铺经营.gd")
const C:=preload("res://脚本/供货零售.gd")
const M:=preload("res://脚本/奶链市场.gd")
const Shelf:=preload("res://脚本/奶品货架.gd")
const Npc:=preload("res://脚本/NPC人生账.gd")
const Art:=preload("res://脚本/卖场造型.gd")
const DAY:=20000
const T:=DAY*24+12
var n:=0
var fails:=0
var p:Player
class Daily:
	var world={"in_city":true}
class Street:
	var clock:DayNight
	var daily:=Daily.new()
	func inside(_id:String)->bool:return true
class Shop:
	var p:Player
	var street:=Street.new()
	var layout:=Art.new()
	var elapsed:=0.0
	var room_node:Node3D
	func room(_id:String)->Node3D:return room_node
	func present(_id:String)->bool:return true
	func stock(_a:String,_b:String)->void:pass
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1
	print("通过 " if ok else "失败 ",msg)
	if not ok:fails+=1
func ray(sp:Node3D)->bool:
	var c:Vector3=sp.global_position+Vector3.UP*.45
	p.global_position=c+sp.global_basis.z*.75-Vector3.UP*1.15
	for i in 2:await physics_frame
	var direction:Vector3=(c-p.eye()).normalized()
	p.look_to(atan2(-direction.x,-direction.z),asin(direction.y))
	for i in 2:await physics_frame
	p._find_target()
	if p.target!=sp:
		print("实际命中 ",p.target," 目标 ",sp)
		return false
	p.target.use()
	return true
func run()->void:
	p=preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	p.life.data.enabled=true
	p.life.data.cash=100
	p.life.data.water=0
	p.life.data.shops=E.create(T)
	var room:=Node3D.new()
	root.add_child(room)
	var owner:=Shop.new()
	owner.p=p
	owner.room_node=room
	owner.street.clock=DayNight.new()
	owner.street.clock.date=DAY
	owner.street.clock.hour=12
	var shelf:=Shelf.new()
	room.add_child(shelf)
	shelf.setup(owner)
	shelf.set_process(false)
	check(not shelf.visible and shelf.payment.collision_layer==0,"旧档未启用没有隐形交互")
	var r:Dictionary=p.life.data.shops.stores.x01
	var life=p.life
	check(S.deposit(life,"hub","milk_box",2,"test-made",T),"真实生产箱")
	var ship:=S.reserve(life,"milk_shop",2,"test-delivery",T)
	check(ship>0 and S.loaded(life,ship) and S.depart(life,ship,T,T+1) and S.arrive(life,ship,"f3",T,true) and S.accept(life,ship,"f3",T),"真实收货")
	r.stock["饮料"]=2
	check(C.bridge(life,life.data.shops,"x01",E.SHOPS.x01.goods,T)==2,"真实上架")
	M.tick(life,DAY)
	shelf.refresh()
	check(shelf.visible and shelf.boxes[0][0].visible and not shelf.boxes[0][2].visible,"冷柜实物数量")
	check(M.milk_available(life)==2 and M.ordinary_available(life)==2,"普通饮料分离")
	check(E.purchase(life.data.shops,"x01",DAY,12,{"饮料":3},life.data,life)!="","普通订单不得吃掉牛奶")
	check(E.purchase(life.data.shops,"x01",DAY,12,{"饮料":1},life.data,life)=="" and M.milk_available(life)==2,"普通订单只扣普通")
	check(await ray(shelf.points[0]),"实际冷柜准星选奶")
	var cash:int=life.data.cash
	var price:int=M.quote(life,DAY,"milk")
	check(await ray(shelf.payment),"实际付款点准星")
	check(life.data.cash==cash-price and life.data.water==1 and M.milk_available(life)==1,"扣款出库发货各一次")
	shelf.payment.use()
	check(life.data.water==1 and life.data.cash==cash-price,"重复确认不扣钱")
	shelf.choose(0);shelf.pay()
	check(M.milk_available(life)==0,"第二份实体奶售罄")
	shelf.choose(0);shelf.pay()
	check(life.data.water==2 and M.milk_available(life)==0,"缺货不消费")
	var id:="居民:住_0_0_1_1_0"
	life.data.npc_lives=Npc.fresh()
	var npc:=Npc.person(life.data.npc_lives,id,{"name":"测试居民","age":28,"savings":100,"home":"测试小区一号楼","job":"退休"},DAY,true)
	check(not shelf.local_candidate("life:远方家人",npc,DAY),"禁止抽取远地家人")
	check(not shelf.local_candidate("居民:住_9999_9999_1_1_0",npc,DAY),"远处住户不生成")
	var busy:Dictionary=npc.duplicate()
	busy.job="程序员";busy.phase="就业"
	owner.street.clock.date=DAY
	var weekday:=DAY
	while E.weekday(weekday)>=6:weekday+=1
	check(not shelf.local_candidate(id,busy,weekday),"工作日工作时不生成")
	var savings:int=npc.savings
	cash=life.data.cash
	shelf.begin_customer(DAY)
	check(shelf.customer_id==id and is_instance_valid(shelf.customer),"具名居民实体到访")
	for i in 12:
		if is_instance_valid(shelf.customer):shelf.move_customer(10)
	check(npc.savings==savings-3 and life.data.cash==cash and M.ordinary_available(life)==0,"缺货居民自费替代")
	shelf.reset()
	shelf.begin_customer(DAY)
	check(shelf.customer_id=="","同日到访去重")
	# 第二位真实已登记住户离屏按自己的预算购买；同日实体/离屏共享唯一token。
	var resident2:=Npc.person(life.data.npc_lives,"居民:住_6_3_2_1_0",{"name":"另一处居民","age":70,"job":"退休","savings":20,"home":"附近真实住处"},DAY,true)
	r.stock["饮料"]=1
	p.global_position=Vector3(200,0,200)
	var off_before:int=resident2.savings
	check(shelf.offscreen_visit(DAY,T) and resident2.savings==off_before-3 and not is_instance_valid(shelf.customer),"离屏已登记住户实际自费，不伪造到场演员")
	check(M.state(life).today.offscreen_paid==1 and not shelf.offscreen_visit(DAY,T) and resident2.savings==off_before-3,"同小时订单不重复，离屏实付单独记录")
	check(S.valid(S.data(life,false)) and E.valid(life.data.shops) and M.valid(M.state(life)),"库存和市场账有效")
	print("奶品货架 ",n," 项，失败 ",fails)
	owner.street.clock.free()
	quit(1 if fails else 0)
