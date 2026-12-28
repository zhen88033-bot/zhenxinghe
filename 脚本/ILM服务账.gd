extends RefCounted
## NPC 独立工作单。与玩家工资/试工完全分开，序号只在真实领单时推进。
const LIMIT := 512
const MAX := 1000000
const ROLES := ["程序员","通信维护员","机房技术员","审计助理","律所助理","招聘助理","会展设计助理","测绘助理","旅游导游","公共保安","共享单车维护员","检测助理","观测助理"]
static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size()>LIMIT: return false
	for key in data:
		if not key is String or key.length()>160 or not data[key] is Dictionary: return false
		var r: Dictionary = data[key]
		if r.get("role") not in ROLES: return false
		for f in ["next","closed","done","rejected","failed","day"]:
			var v = r.get(f)
			if not v is int or v<(-1 if f=="day" else 0) or v>MAX: return false
		if r.closed>r.next or r.failed>r.next or r.done>r.closed or r.rejected>r.next: return false
	return true
static func peek(life,key: String) -> Dictionary:
	return life.data.get("trade",{}).get("ilm_service",{}).get(key,{}).duplicate()
static func begin(life,key: String,role: String) -> int:
	if role not in ROLES or key.is_empty() or key.length()>160: return -1
	var rows: Dictionary = life.data.get_or_add("trade",{}).get_or_add("ilm_service",{})
	if not rows.has(key) and rows.size()>=LIMIT: return -1
	var row: Dictionary = rows.get_or_add(key,{"role":role,"next":0,"closed":0,"done":0,"rejected":0,"failed":0,"day":-1})
	if row.role!=role or row.next>=MAX: return -1
	# 存档后未完成的旧单只关闭，不算完成。新单使用独立序号。
	row.closed=row.next
	row.next+=1
	return row.next
static func reject(life,key: String,n: int) -> bool:
	var row: Dictionary = life.data.get("trade",{}).get("ilm_service",{}).get(key,{})
	if row.is_empty() or n!=row.next or n<=row.closed or row.failed==n: return false
	row.failed=n
	row.rejected+=1
	return true
static func close(life,key: String,n: int,day: int,done: bool) -> bool:
	var row: Dictionary = life.data.get("trade",{}).get("ilm_service",{}).get(key,{})
	if row.is_empty() or n!=row.next or n<=row.closed or day<0 or day>MAX: return false
	row.closed=n
	if done:
		row.done+=1
		row.day=day
	return true
