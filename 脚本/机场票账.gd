extends RefCounted
## 素塔机场的游戏票据。不是现实票务、航班计划或操作模型。
const NONE := 0
const BOUGHT := 1
const CHECKED := 2
const BOARDED := 3
const ARRIVED := 4
const FARE := 28
const SEATS := 16
static func fresh() -> Dictionary:
	return {"state":NONE,"service":-1,"seat":-1,"paid":0,"completed":0}
static func row(life,keep:=true) -> Dictionary:
	if keep:
		var r: Dictionary=life.data.get_or_add("trade",{}).get_or_add("airport",fresh())
		if r.is_empty(): r.merge(fresh())
		return r
	return fresh().merged(life.data.get("trade",{}).get("airport",{}),true)
static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	if value.is_empty(): return true
	if value.size()!=5: return false
	for key in fresh():
		if not value.has(key) or not value[key] is int: return false
	var r: Dictionary=value
	if r.state<NONE or r.state>ARRIVED or r.completed<0 or r.completed>1000000: return false
	if r.state==NONE: return r.paid==0 and r.service==-1 and r.seat==-1
	if r.service<0 or r.service>100000000 or r.paid!=FARE: return false
	if r.state==BOUGHT: return r.seat==-1
	return r.seat>=0 and r.seat<SEATS and (r.state!=ARRIVED or r.completed>0)
static func clear_ticket(r: Dictionary) -> void:
	var count: int=r.get("completed",0)
	r.merge(fresh(),true)
	r.completed=count
