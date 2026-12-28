extends RefCounted
## H–S 实际职业资历：只由实体工序完工记入；不把站着、快进或 NPC 的活当作玩家的技能。
const NAMES := ["新入职", "熟练岗", "资深岗"]
const DAYS := [0,3,10]
const PIECES := [0,8,30]
const LIMIT := 1000000
const FRESH := {"days":0,"last":-1000001,"pieces":0,"rank":0,"target":0,"proof":0}

static func supports(trade: String) -> bool:
	return not trade.is_empty() and trade.substr(0,1) in ["H","I","J","K","L","M","N","O","P","Q","R","S"]

static func data(row: Dictionary, keep := false) -> Dictionary:
	if keep: return row.get_or_add("qualification",FRESH.duplicate())
	return row.get("qualification",FRESH)

static func valid(v: Variant) -> bool:
	if not v is Dictionary: return false
	if v.size()!=FRESH.size(): return false
	for k in FRESH:
		if not v.get(k) is int: return false
	if v.days<0 or v.pieces<v.days or v.pieces>LIMIT or v.last< -1000001 or v.last>LIMIT: return false
	if v.days==0 and v.last!= -1000001 or v.days>0 and v.last== -1000001: return false
	if v.rank<0 or v.rank>2 or (v.target!=0 and (v.target!=v.rank+1 or v.target>2)): return false
	if v.proof<0 or v.proof>v.target: return false
	if v.rank>0 and (v.days<DAYS[v.rank] or v.pieces<PIECES[v.rank]): return false
	if v.target>0 and (v.days<DAYS[v.target] or v.pieces<PIECES[v.target]): return false
	return true

static func eligible(row: Dictionary) -> bool:
	var q := data(row)
	var next: int = q.rank+1
	return row.get("on",false) and q.target==0 and next<3 and q.days>=DAYS[next] and q.pieces>=PIECES[next]

## 必须由实际单位管事的人接受申请，不能直接晋升。
static func request(row: Dictionary) -> bool:
	if not eligible(row): return false
	var q:=data(row,true)
	q.target=q.rank+1
	q.proof=0
	return true

static func next_assessment(row: Dictionary) -> int:
	var q:=data(row)
	return q.target if q.proof<q.target else 0

## assessment 是本件活开始时由岗位发出的考核目标。中途申请不会将已有工单变成考核。
static func completed(row: Dictionary,day: int,assessment := 0) -> void:
	var q:=data(row,true)
	if q.pieces<LIMIT:
		q.pieces+=1
		if q.days==0 or day>q.last:
			q.days+=1
			q.last=clampi(day,-LIMIT,LIMIT)
	if assessment>0 and assessment==q.target and q.proof<q.target:
		q.proof+=1

static func ready(row: Dictionary) -> bool:
	var q:=data(row)
	return row.get("on",false) and q.target>0 and q.proof==q.target

## 考核实体活完成后，仍须回现场找主管交接，非自动升级。
static func certify(row: Dictionary) -> bool:
	if not ready(row): return false
	var q:=data(row,true)
	q.rank=q.target
	q.target=0
	q.proof=0
	return true

static func name_for(row: Dictionary) -> String: return NAMES[int(data(row).rank)]
static func multiplier(row: Dictionary) -> float: return 1.0+0.10*float(data(row).rank)
static func status(row: Dictionary) -> String:
	var q:=data(row)
	var out:="%s，实际到岗 %d 天，完工 %d 件。"%[NAMES[q.rank],q.days,q.pieces]
	if q.target>0:
		return out+(" 考核已完成，找主管当面交接。" if ready(row) else " 考核工单 %d/%d。"%[q.proof,q.target])
	if q.rank<2: out+=" 下一级需 %d 天、%d 件。"%[DAYS[q.rank+1],PIECES[q.rank+1]]
	return out
