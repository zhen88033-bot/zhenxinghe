extends SceneTree
## 小型实物测试：用真实玩家、菜市场货架/碰撞体/装袋/秤/店员付款脚本，避免启动完整开放世界。
const S:=preload("res://脚本/供货链账.gd")
const Seller:=preload("res://脚本/市场摊位.gd")
const Folk:=preload("res://脚本/沿街店面.gd")
const Bazaar:=preload("res://脚本/菜市场.gd")
const Art:=preload("res://脚本/沿街陈设.gd")
var total:=0
var fails:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	total+=1
	print(label," ",ok)
	if not ok:fails+=1
func run():
	var city:=City.new()
	var travel:=Travel.new()
	var day:=DayNight.new();day.date=0;day.hour=1
	travel.day_night=day;city.travel=travel
	var p:Player=load("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	var folk:=Folk.new()
	var stream:Dictionary={"folk":folk,"market":Bazaar.new(),"art":Art.new()}
	root.add_child(folk);folk.set_physics_process(false)
	folk.stream=stream;folk.player=p
	var seller:=Seller.new()
	root.add_child(seller)
	seller.setup(city,stream)
	seller.player=p;seller.set_physics_process(false)
	var face:=Transform3D(Basis.IDENTITY,Vector3(7613,0,-2910))
	seller.open_dedicated(face)
	seller.root.show()
	seller.staffed=true
	var stall:Dictionary=seller.stalls[0]
	stall.clerk={"name":"试验摊主"}
	var bin:Dictionary=stall.bins[0]
	check(bin.local_tomato and not bin.pieces[0].left and bin.bundle.instance_count==18,"缺货时真实实体空，私田组果网格已建")
	seller._bin_use(stall,bin)
	seller._bin_use(stall,bin)
	check(S.tomato_quote(p.life,1).today.missed==1,"实际空货格互动缺货按小时去重")
	day.date=1;day.hour=8
	var tick:=32
	check(S.deposit_tomatoes(p.life,[3,5],"棚","fixture-greenhouse",tick) and S.deposit_tomatoes(p.life,[16],"私田","fixture-private",tick),"真实来源")
	for leg in ["veg_farm","veg_market"]:
		var id:=S.reserve(p.life,leg,3,leg,tick)
		check(S.loaded(p.life,id) and S.depart(p.life,id,tick,tick) and S.arrive(p.life,id,S.LEGS[leg][1],tick,true) and S.accept(p.life,id,S.LEGS[leg][1],tick),"实物账签收 "+leg)
	seller.refill()
	var ordinary:=Seller.new()
	root.add_child(ordinary);ordinary.setup(city,stream);ordinary.player=p;ordinary.set_physics_process(false)
	ordinary.open({"face":Transform3D.IDENTITY,"title":"普通菜市场","key":"normal","w":12.0,"seed_id":2})
	check(is_equal_approx(bin.good[1],4.4) and is_equal_approx(ordinary.stalls[0].bins[1].good[1],2.0) and not ordinary.stalls[0].bins[0].local_tomato,"试点实际日价4.4，普通菜价不变且不重复生成来源")
	ordinary.close()
	ordinary.queue_free()
	check(bin.pieces[2].liang==16 and bin.pieces[2].source=="私田" and not bin.pieces[3].left,"货架实际3份、私田份精确16两")
	check(bin.bundle.get_instance_transform(6).basis.get_scale().x>0.5,"16两视觉是果组而非一颗大果")
	p.position=stall.node.to_global(Vector3(-1.38,0,0.9))
	var toward:Vector3=(stall.node.to_global(bin.pieces[2].xf.origin)-p.eye()).normalized()
	p.look_to(atan2(-toward.x,-toward.z),asin(toward.y))
	for i in 3:await physics_frame
	p._find_target()
	var target_ok:bool=p.target!=null and p.target.has_method("prompt") and p.target.prompt().contains("星兜沟")
	check(target_ok,"实际 collision_layer=2 货格可被玩家准星选中")
	if target_ok:p.target.use()
	else:seller._bin_use(stall,bin)
	if seller.bag.is_empty():
		check(false,"实体袋子未拿货");quit(1);return
	var picked:Dictionary=seller.bag.items[0]
	check(S.tomatoes(p.life,"f2").size()==3 and not bin.pieces[picked.j].left and seller.pack.get_child_count()>0,"拿菜实体网格离架进袋但供货未扣")
	seller._refund("")
	check(S.tomatoes(p.life,"f2").size()==3 and bin.pieces[picked.j].left,"无需付款原物退回")
	seller._bin_use(stall,bin)
	seller._scale_use(stall)
	check(seller.bag.on and seller.pack.get_parent()==stall.node,"购物袋实际放到秤台")
	# _weigh 需要秤上实际等待1.1秒。
	seller._weigh(1.2)
	var weight:int=seller.weight()
	var cost:int=seller.total()
	var picked_price:float=seller.bag.items[0].good[1]
	day.date=2;day.hour=8
	seller._tomato_price(bin)
	check(is_equal_approx(bin.good[1],3.96) and is_equal_approx(picked_price,4.4) and seller.total()==cost,"跨日新货价下降，旧称重购物袋保持锁价")
	p.life.data.cash=0
	seller._clerk_use(stall)
	check(S.tomatoes(p.life,"f2").size()==3 and not seller.bag.is_empty() and p.life.data.pantry.is_empty(),"现金不足不扣库存不产菜")
	p.life.data.cash=100
	seller._clerk_use(stall)
	check(p.life.data.cash==100-cost and S.tomatoes(p.life,"f2").size()==2 and p.life.data.pantry["番茄"].liang==weight,"实际支付一次，既有家用菜篮两数准确")
	check(seller.bag.is_empty() and S.valid(S.data(p.life,false)),"袋子清除，账面保存有效")
	seller.close()
	city.travel=null
	travel.day_night=null
	day.free();travel.free();city.free()
	print("番茄日价实物轻测 ",total," assertions, failures ",fails)
	quit(1 if fails else 0)
