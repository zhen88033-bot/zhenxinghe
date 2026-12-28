extends RefCounted
## 两个有真实数量及交期的当日订单。只保存已经完成的交接，未完成的预留由现场退还。
const IDS := ["C1","C2","C3","C4","C5","C6","C7","C8","C9"]
const LIMITS := [2,3]
const DUE := [14.5,21.5]
static func fresh(day: int) -> Dictionary:
	return {"day":day,"done":[0,0],"ontime":[0,0],"player":[0,0]}
static func row(life, code: String, day: int) -> Dictionary:
	var all: Dictionary = life.data.get_or_add("trade",{}).get_or_add("factory_orders",{})
	if not all.has(code) or all[code].day!=day: all[code] = fresh(day)
	return all[code]
static func variant(code: String, day: int, i: int) -> int:
	return posmod(IDS.find(code)+day+i,2)
static func valid(all: Variant) -> bool:
	if not all is Dictionary or all.size()>IDS.size(): return false
	for k in all:
		if not k in IDS: return false
		var r: Variant = all[k]
		if not r is Dictionary or not r.get("day") is int or r.day<0 or r.day>10000000: return false
		for key in ["done","ontime","player"]:
			if not r.get(key) is Array or r[key].size()!=2: return false
			for i in 2:
				if not r[key][i] is int or r[key][i]<0 or r[key][i]>LIMITS[i]: return false
		for i in 2: if r.ontime[i]>r.done[i] or r.player[i]>r.done[i]: return false
	return true
