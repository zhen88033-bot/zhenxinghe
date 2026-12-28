extends SceneTree
const C:=preload("res://脚本/店员职业.gd")
const P:=preload("res://脚本/代表职业账.gd")
const E:=preload("res://脚本/店铺经营.gd")
const L:=preload("res://脚本/铺面账.gd")
const S:=preload("res://脚本/供货链账.gd")
var life:Dictionary={"data":{"cash":1000,"trade":{"retail":{}}}}
var n:=0
var f:=0
func check(ok:bool,words:String)->void:
	n+=1
	print("通过 " if ok else "失败 ",words)
	if not ok:f+=1
func shop(name_:String)->Dictionary:
	var a:=L.START.duplicate(true)
	a.site=[1.0,0.0,2.0,0.0]
	life.data.trade.retail[name_]=a
	return a
func _initialize()->void:
	var book:=E.create(24000)
	var r:Dictionary=book.stores.x01
	var cash:int=life.data.cash
	var before:int=r.sales
	var qty:int=r.stock["饮料"]
	check(E.purchase(book,"x01",1000,12,{"饮料":1,"零食":1,"洗漱包":1},{"cash":14},life)=="","真实三品篮单")
	check(r.stock["饮料"]==qty-1 and r.sales==before+14 and life.data.cash==cash,"实际公店库存-1、营业额+14、玩家现金不变")
	check(E.purchase(book,"x01",1000,3,{"饮料":1},{"cash":3},life)!="","普通购买仍遵守营业时间")
	check(E.purchase(book,"x01",1000,3,{"饮料":1},{"cash":3},life,true)=="","实体夜柜能结算实际订单")
	var old:int=r.sales
	r.stock["饮料"]=0
	check(E.purchase(book,"x01",1000,12,{"饮料":1},{"cash":3},life)!="" and r.sales==old,"真实缺货不发销售款")
	check(E.valid(book),"原公店存档仍兼容")
	check(not C.ownership(life,"假门店",{},1000),"无真实铺面不能注册职业资产")
	# 仅纯账夹具构造三天工单，真实游戏证据是在各场景成功完成才写。
	for d in range(1000,1003):
		for e in ["理货","收银","接待"]:check(P.mark(life,"店员",e,d,"真实工单夹具"+str(d)),e+"有效")
	check(P.mark(life,"店员","值班复核",1002,"现场交班") and not P.mark(life,"店员","值班复核",1002,"现场交班"),"同日同店签核幂等")
	check(not C.confirm(life,"",{},1002,false),"未经实际员工核验不升店长")
	check(C.confirm(life,"",{},1002,true) and P.rank_name(life,"店员")=="店长","实盘店长晋升")
	var a:=shop("星华便利夜柜")
	check(L.valid(life.data.trade.retail),"旧铺面字典无附加字段有效")
	check(C.ownership(life,"星华便利夜柜",a,1003) and not C.ownership(life,"星华便利夜柜",a,1003),"实际唯一门店资产证据")
	check(L.purchase(a,life.data) and a.stock==6 and life.data.cash==cash-24,"进货资金从实际现金支出")
	a.stock-=1;L.record(a,"亲售",a.price);a.personal_sales=1;a.last_personal_day=1003
	check(a.sales==9 and a.stock==5,"原亲售收入和库存守恒")
	for d in [1003,1004]:
		P.mark(life,"店员","值班复核",d,"星华便利夜柜")
		C.audit_owned(life,"星华便利夜柜",a,d)
	check(C.confirm(life,"星华便利夜柜",a,1004,true) and P.rank_name(life,"店员")=="自营店主","五天及真实店铺/亲售/交班才能升自营")
	var b:=shop("花间生活馆")
	check(C.ownership(life,"花间生活馆",b,1005),"第二处真实独立门店")
	C.audit_owned(life,"花间生活馆",b,1005)
	check(C.active_branches(life)==0,"仅开门登记未亲售不能算连锁")
	b.personal_sales=1;b.last_personal_day=1006;b.sales=9
	for d in range(1005,1010):
		P.mark(life,"店员","值班复核",d,"星华便利夜柜")
		C.audit_owned(life,"星华便利夜柜",a,d)
		C.audit_owned(life,"花间生活馆",b,d)
	check(C.active_branches(life)==2 and P.row(life,"店员").counts.get("多店运营",0)==2,"两处不同实体分店亲售加复核一次")
	check(C.confirm(life,"星华便利夜柜",a,1009,true) and P.rank_name(life,"店员")=="连锁经营者","十天与双店证据实际晋升")
	check(P.valid(life.data.career_development) and L.valid(life.data.trade.retail),"新增可选原生字段与职业记录有效")
	a.personal_sales=-1;check(not L.valid(life.data.trade.retail),"非法个人营业记录拒绝")
	print("店员职业账 ",n," 项；失败 ",f)
	quit(1 if f else 0)
