extends SceneTree
const S := preload("res://脚本/供货链账.gd")
const C := preload("res://脚本/供货零售.gd")
const E := preload("res://脚本/店铺经营.gd")
var life: Dictionary={"data":{"trade":{},"cash":500}}
var total:=0
var fail:=0
const T:=500000
func check(ok: bool, label: String):
	total+=1
	if not ok:fail+=1;print("FAIL ",label)
func receive(leg: String,qty: int) -> int:
	var r:Array=S.LEGS[leg]
	check(S.deposit(life,r[0],r[2],qty,"src"+leg+str(S.data(life,false).get("next",1)),T),"production "+leg)
	var id:=S.reserve(life,leg,qty,"ship"+leg+str(S.data(life,false).get("next",1)),T)
	check(id>0 and S.loaded(life,id) and S.depart(life,id,T,T+1) and S.arrive(life,id,r[1],T,true) and S.accept(life,id,r[1],T),"physical receipt "+leg)
	return id
func _initialize():
	var book:=E.create(T)
	var milk:=receive("milk_shop",6)
	var food:=receive("food_shop",5)
	check(C.bridge(life,book,"x01",E.SHOPS.x01.goods,T)==0 and S.receipts(life,"f3","milk_box").size()==1,"full stock does not claim")
	var r:Dictionary=book.stores.x01
	r.stock["饮料"]-=2
	check(C.bridge(life,book,"x01",E.SHOPS.x01.goods,T)==2 and S.receipts(life,"f3","milk_box")[0].qty==4,"收货架只有2个空位先领2")
	check(r.chain_stock.milk_box==2 and not S.get_shipment(life,milk).claimed,"半单认领只标2")
	check(C.bridge(life,book,"x01",E.SHOPS.x01.goods,T)==0,"满位不会重复半单")
	r.stock["饮料"]-=4;r.stock["零食"]-=5
	check(C.bridge(life,book,"x01",E.SHOPS.x01.goods,T)==9,"remaining store bridge once")
	check(r.chain_stock.milk_box==6 and r.chain_stock.food==5 and S.claim(life,milk,"f3")==0 and S.claim(life,food,"f3")==0,"double claim refused")
	check(C.bridge(life,book,"x01",E.SHOPS.x01.goods,T)==0 and C.valid_store(r,"x01"),"reloaded receipt remains valid")
	check(C.actual_served(life,book,"x01","milk_box",T,5) and S.available(life,"f3","milk_box")==5 and r.chain_stock.milk_box==5 and r.stock["饮料"]==34,"physical cashier decrements both views")
	var before:int=life.data.cash
	check(E.purchase(book,"x01",20000,12,{"零食":2},life.data,life)=="" and S.available(life,"f3","food")==3 and r.chain_stock.food==3 and life.data.cash<before,"ordinary shop actual chain purchase")
	check(C.valid_store(r,"x01"),"post-sale marker valid")
	receive("veg_meal",4);receive("fish_meal",3)
	r=book.stores.x03;r.stock["点菜"]-=7
	check(C.bridge(life,book,"x03",E.SHOPS.x03.goods,T)==7,"restaurant receipt maps meal")
	check(C.consume_sale(life,r,"x03",{"点菜":1},T),"meal consumes veg")
	r.stock["点菜"]-=1
	check(C.consume_sale(life,r,"x03",{"点菜":1},T),"second meal consumes fish")
	r.stock["点菜"]-=1
	check(S.available(life,"h","veg")==3 and S.available(life,"h","fish")==2 and C.valid_store(r,"x03"),"two ingredients conserved")
	receive("veg_market",10)
	check(C.veg_retail(life,6,T) and not C.veg_retail(life,1,T) and S.available(life,"f2","veg")==4,"market leaves real restaurant buffer")
	receive("clothes_shop",8)
	check(C.clothes_bridge(life,{})==8 and C.clothes_public(life)==8,"public garment receipt")
	check(C.clothes_sale(life,{},T) and C.clothes_public(life)==7,"public physical clothing sale")
	var shop:Dictionary={"stock":0}
	check(C.clothes_bridge(life,shop)==7 and shop.stock==7 and shop.chain_stock==7,"transfer public stock exactly once to owned")
	check(C.clothes_bridge(life,shop)==0,"owned stock no duplicate")
	check(C.clothes_sale(life,shop,T,2) and shop.chain_stock==5 and S.available(life,"f4","clothes")==5,"owned clothing sale consumes shared stock")
	check(C.clothes_sale(life,shop,T,5) and S.available(life,"f4","clothes")==0,"旧批服装全部实际卖完")
	receive("clothes_shop",8)
	var fill:Dictionary={"stock":22}
	check(C.clothes_bridge(life,fill)==2 and fill.stock==24 and S.receipts(life,"f4","clothes")[0].qty==6,"服装满柜允许少量认领")
	check(C.clothes_bridge(life,fill)==0,"满柜不会重复认领")
	check(S.valid(S.data(life,false)),"chain save")
	print("SUPPLY TERMINALS ",total," assertions, failures ",fail)
	quit(1 if fail else 0)