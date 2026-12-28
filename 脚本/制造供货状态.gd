extends RefCounted
## 可选旧档兼容字段 trade.factory_supply。仓中/在制的实货来源保留；重新进游戏时未完成的抱箱或订单归还原库存。
const SITES := ["c1","c2","c3","c4","c5","c7","c9"]
const COUNTS := ["raw","wip","passed","boxes","stack"]
const REAL := ["wip","passed","boxes","stack"]
static func count_ok(v: Variant,limit: int) -> bool: return v is int and v>=0 and v<=limit
static func valid(d: Variant) -> bool:
	if not d is Dictionary or d.size()>SITES.size(): return false
	for site in d:
		if site not in SITES or not d[site] is Dictionary: return false
		var r: Dictionary = d[site]
		for k in COUNTS:
			if not count_ok(r.get(k),8 if k=="stack" else 16): return false
		var real: Variant = r.get("real")
		if not real is Dictionary: return false
		for k in REAL:
			if not count_ok(real.get(k),r[k]): return false
		if not r.get("bays") is Array or not r.get("bay_real") is Array or r.bays.size()!=3 or r.bay_real.size()!=3: return false
		for i in 3:
			if not r.bays[i] is bool or not count_ok(r.bay_real[i],8) or (not r.bays[i] and r.bay_real[i]!=0): return false
	return true
