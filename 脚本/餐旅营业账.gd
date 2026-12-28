extends RefCounted
## 真实餐旅营业账：只在实物交付、收银、补货、客房交接事件发生时记账。
## 不代替岗位工钱，不扣玩家钱，不伪造来自远处的统一供应链物资。
const CAP := 16
const MAX_SITES := 120
const LIMIT := 1000000000
const COST := {5:3,7:7,6:2,4:4,14:8}
const PRICES := {5:[8,11,12,14],7:[16,19,22],6:[7,10,12],4:[8,10,12],14:[46,58,68]}
const TYPES := {5:"早餐份",7:"切配食材",6:"饮品原料",4:"食堂餐份",14:"洁净布草"}
static func fresh(kind:int)->Dictionary:
	return {kind=kind,stock=8,used=0,purchased=0,served=0,sales=0,supply=0,waste=0,wages=0,player_done=0,npc_done=0,room="待客" if kind==14 else "",checkout=-1,last=-1}
static func data(life,keep:=true)->Dictionary:
	if keep:return life.data.get_or_add("trade",{}).get_or_add("hospitality",{})
	return life.data.get("trade",{}).get("hospitality",{})
static func row(life,site:String,kind:int,keep:=false)->Dictionary:
	var d:=data(life,keep)
	if d.has(site):return d[site]
	if not keep or d.size()>=MAX_SITES:return fresh(kind)
	var r:=fresh(kind);d[site]=r;return r
static func valid(raw:Variant)->bool:
	if not raw is Dictionary or raw.size()>MAX_SITES:return false
	for key in raw:
		if not key is String or key.length()>100 or not raw[key] is Dictionary:return false
		var r:Dictionary=raw[key]
		if not r.get("kind") is int or not COST.has(r.kind):return false
		for k in fresh(r.kind):
			if not r.has(k) or typeof(r[k])!=typeof(fresh(r.kind)[k]):return false
		for k in ["stock","used","purchased","served","sales","supply","waste","wages","player_done","npc_done"]:
			if r[k]<0 or r[k]>LIMIT:return false
		if r.stock>CAP or r.waste>r.used or r.purchased+8-r.used!=r.stock:return false
		if r.last < -1 or r.last>LIMIT or r.checkout < -1 or r.checkout>LIMIT:return false
		if r.kind==14:
			if r.room not in ["待客","入住","待清理"] or (r.room=="入住")!=(r.checkout>=0):return false
		elif r.room!="" or r.checkout!=-1:return false
	return true
static func use(r:Dictionary)->bool:
	if r.stock<=0 or r.used>=LIMIT:return false
	r.stock-=1;r.used+=1;return true
static func buy(r:Dictionary,n:int)->int:
	n=clampi(n,0,mini(CAP-r.stock,LIMIT-r.purchased))
	if n<=0:return 0
	r.stock+=n;r.purchased+=n;r.supply=mini(LIMIT,r.supply+n*COST[r.kind]);return n
static func spoiled(r:Dictionary)->bool:
	if r.waste>=r.used:return false
	r.waste+=1;return true
static func price(kind:int,serial:int)->int:
	var vals:Array=PRICES[kind]
	return vals[posmod(serial,vals.size())]
static func paid(r:Dictionary,ticket:Dictionary)->bool:
	if ticket.get("paid",false) or ticket.get("clean",false) or not ticket.get("served",false):return false
	ticket.paid=true;r.served=mini(LIMIT,r.served+1);r.sales=mini(LIMIT,r.sales+int(ticket.price));return true
static func completed(r:Dictionary,ticket:Dictionary,as_player:bool)->bool:
	if ticket.get("done",false) or (not ticket.get("paid",false) and not ticket.get("clean",false)):return false
	ticket.done=true
	var fld:="player_done" if as_player else "npc_done"
	r[fld]=mini(LIMIT,r[fld]+1)
	return true
static func checkin(r:Dictionary,ticket:Dictionary,now:int)->bool:
	if r.kind!=14 or r.room!="待客" or not paid(r,ticket):return false
	r.room="入住";r.checkout=mini(LIMIT,now+6);return true
static func checkout(r:Dictionary,now:int)->bool:
	if r.kind!=14 or r.room!="入住" or now<r.checkout:return false
	r.room="待清理";r.checkout=-1;return true
static func cleaned(r:Dictionary)->bool:
	if r.kind!=14 or r.room!="待清理":return false
	r.room="待客";r.checkout=-1;return true
static func wage(r:Dictionary,amount:int)->void:
	r.wages=mini(LIMIT,r.wages+maxi(0,amount))
static func profit(r:Dictionary)->int:return r.sales-r.supply-r.wages
