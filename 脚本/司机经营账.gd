extends RefCounted
## 司机独立财产/承运委托。只由实际园区购车、供货调度签收或装卸事件写入。
const PRICE:=2400
const CAR_ID:="枕川-自营货车-001"
const NAME:="星河小型物流公司"
const LEGS:=["milk_shop","milk_out","food_shop","books_school","display_notice"]
const SUPPLY:=preload("res://脚本/供货链账.gd")
static func fresh()->Dictionary:
	return {"owned":false,"company":false,"serial":0,"spent":0,"revenue":0,"done":0,"orders":{}}
static func row(life,keep:=true)->Dictionary:
	if keep:
		return preload("res://脚本/物流账.gd").of(life.data).get_or_add("driver",fresh())
	return life.data.get("logistics",{}).get("driver",fresh())
static func integer(v:Variant,lo:=0,hi:=1000000000)->bool:
	return v is int and v>=lo and v<=hi
static func valid(raw:Variant)->bool:
	if not raw is Dictionary:return false
	for k in fresh():
		if not raw.has(k):return false
	if not raw.owned is bool or not raw.company is bool or raw.company and not raw.owned:return false
	for k in ["serial","spent","revenue","done"]:
		if not integer(raw[k]):return false
	if not raw.orders is Dictionary or raw.orders.size()>160:return false
	if not raw.owned and (raw.company or not raw.orders.is_empty()):return false
	for id in raw.orders:
		if not integer(id,1) or not raw.orders[id] is Dictionary:return false
		var o:Dictionary=raw.orders[id]
		if o.get("leg","") not in LEGS:return false
		if not integer(o.get("qty"),1,SUPPLY.LEGS[o.leg][4]) or not integer(o.get("fee"),1,200):return false
		if o.has("owner") and (not o.owner is String or o.owner.is_empty() or o.owner.length()>64):return false
		if o.get("stage","") not in ["承运中","已签收","已撤销"]:return false
		if not integer(o.get("earned"),0,300) or (o.stage!="已签收" and o.earned!=0):return false
	return true
