extends RefCounted
## J/K/N 可保存的实际服务请求：营业时段唯一预约编号、最多四件在等。
## NPC 与玩家共用同一个等待名单，只有终点真实验收才能移除。
const FRESH := {"slot":-1,"pending":[],"npc":0,"player":0,"missed":0}
static func valid(row: Dictionary) -> bool:
	var raw = row.get("jkn_service",{})
	var faults = row.get("jkn_faults",[true,true,true])
	if not faults is Array or faults.size()!=3 or not faults.all(func(v):return v is bool): return false
	if raw=={}: return true
	if not raw is Dictionary: return false
	for k in ["slot","npc","player","missed"]:
		if not raw.get(k) is int or raw[k] < (-1 if k=="slot" else 0) or raw[k]>1000000000: return false
	var q = raw.get("pending")
	if not q is Array or q.size()>4: return false
	var ids := {}
	for r in q:
		if not r is Dictionary or not r.get("id") is int or not r.get("kind") is int: return false
		if r.id<0 or r.id>raw.slot or r.kind<0 or r.kind>5 or ids.has(r.id): return false
		ids[r.id]=true
	return true

static func get_(row: Dictionary) -> Dictionary:
	if not valid(row): row.erase("jkn_service")
	return row.get_or_add("jkn_service",FRESH.duplicate(true))

# 这里只生成已到营业时刻的请求。读旧档/调回时间不能重复派过同一个号。
static func offer(row: Dictionary,day: int,hour: float,opening: int,spacing: int,kinds: int) -> Dictionary:
	var d := get_(row)
	var slot := day*24+opening+maxi(0,floori((hour-opening)/spacing))*spacing
	if slot>d.slot:
		d.slot = slot
		if d.pending.size()<4:
			d.pending.append({"id":slot,"kind":posmod(floori(slot/float(spacing)),kinds)})
		else: d.missed = mini(1000000000,d.missed+1)
	return d

static func peek(row: Dictionary) -> Dictionary:
	var d: Dictionary = row.get("jkn_service",{})
	var q: Array = d.get("pending",[])
	return {} if q.is_empty() else q[0].duplicate()

static func finish(row: Dictionary,id: int,who: String) -> bool:
	if id<0 or who not in ["npc","player"]: return false
	var d := get_(row)
	for i in d.pending.size():
		if d.pending[i].id!=id: continue
		d.pending.remove_at(i)
		d[who] = mini(1000000000,d[who]+1)
		return true
	return false
