extends RefCounted
## 门店自己的业务账，不是玩家钱包。用独立可选业务账字段，
## 老档没有就按零；只有实际完成的已受理工单才记营业收入、耗材与工单结果。
const PRICE := {9:[48,9],13:[32,6],11:[180,94],3:[230,128],0:[75,12],1:[26,8],2:[120,42]}
const LABEL := {9:"洗剪吹",13:"洗衣熨平",11:"更换屏幕、复检、交付",3:"原规格换轮",0:"家政照料",1:"废品分类回收",2:"礼仪布置"}
const FRESH := {"next":1,"completed":0,"npc":0,"player":0,"gross":0,"materials":0,"paid_wages":0,"cancelled":0,"npc_day":-1,"last_order":0,"last_result":""}
static func read(life, unit: String) -> Dictionary:
	var raw: Variant = life.data.get("trade",{}).get("service_orders",{}).get(unit,{})
	var r: Dictionary = raw if raw is Dictionary else {}
	var out := FRESH.duplicate()
	for k in FRESH:
		var v: Variant = r.get(k,FRESH[k])
		if typeof(v)==typeof(FRESH[k]):
			out[k] = clampi(v,-1,1000000000) if v is int else String(v).left(60)
	return out
static func save(life,unit: String,r: Dictionary) -> bool:
	var store: Dictionary = life.data.get_or_add("trade",{}).get_or_add("service_orders",{})
	if not store.has(unit) and store.size()>=160: return false
	store[unit] = r
	return true
static func valid(raw: Variant) -> bool:
	if not raw is Dictionary or raw.size()>160: return false
	for unit in raw:
		if not unit is String or unit.length()>140 or not raw[unit] is Dictionary: return false
		var row: Dictionary = raw[unit]
		for k in FRESH:
			var v: Variant = row.get(k,FRESH[k])
			if typeof(v)!=typeof(FRESH[k]): return false
			if v is int and (v<(-1 if k=="npc_day" else 0) or v>1000000000): return false
			if v is String and v.length()>60: return false
		if row.get("next",1)<1 or row.get("last_order",0)>=row.get("next",1): return false
		if row.get("npc",0)+row.get("player",0)!=row.get("completed",0) and row.get("completed",0)<1000000000: return false
	return true
static func room(life,unit: String) -> bool:
	var rows: Dictionary = life.data.get("trade",{}).get("service_orders",{})
	return rows.has(unit) or rows.size()<160
static func wage(life,unit: String,amount: int) -> void:
	if amount<=0: return
	var r:=read(life,unit)
	r.paid_wages=mini(1000000000,r.paid_wages+amount)
	save(life,unit,r)
static func detail(kind: int,variant: int) -> String:
	match kind:
		9: return "洗剪吹 · 剪短"
		13: return "衣签%s · 洗净熨平"%["A","B","C","D"][posmod(variant,4)]
		11: return "%s口 · 换屏复检交付"%["A","B","C"][posmod(variant,3)]
		3: return "原规格换轮 · 紧固复验"
		0: return "入户清洁" if variant%2==0 else "陪老人到长椅"
		1: return "称重、压纸、分拣"
		2: return "婚礼花架交付" if variant%2==0 else "纪念花束交付"
	return ""
static func reserve(life,unit: String,kind: int,day: int,npc: bool,variant := 0) -> Dictionary:
	var r := read(life,unit)
	if not PRICE.has(kind) or npc and r.npc_day==day: return {}
	var id: int = r.next
	if id>=1000000000: return {} if npc else {"id":-1,"kind":kind,"day":day,"npc":false,"closed":false}
	r.next = id+1
	# 店铺太多时不影响原玩家工作，只暂停新NPC自动账；旧记录不被挤掉。
	if not save(life,unit,r):
		return {} if npc else {"id":-1,"kind":kind,"day":day,"npc":false,"closed":false}
	return {"id":id,"kind":kind,"day":day,"npc":npc,"closed":false,"detail":detail(kind,variant)}
static func settle(life,unit: String,order: Dictionary,outcome: String) -> bool:
	if order.is_empty() or order.get("closed",true) or not PRICE.has(order.kind): return false
	var r := read(life,unit)
	if order.id<0:
		order.closed=true
		return true
	if order.id<=r.last_order or order.id>=r.next: return false
	var price: Array = PRICE[order.kind]
	if outcome=="完成":
		r.completed = mini(1000000000,r.completed+1)
		var k := "npc" if order.npc else "player"
		r[k] = mini(1000000000,r[k]+1)
		r.gross = mini(1000000000,r.gross+price[0])
		r.materials = mini(1000000000,r.materials+price[1])
		if order.npc: r.npc_day = order.day
	else:
		r.cancelled = mini(1000000000,r.cancelled+1)
	r.last_order = order.id
	r.last_result = String(order.get("detail",LABEL[order.kind]))+" · "+outcome
	if not save(life,unit,r): return false
	order.closed = true
	return true
static func note(life,unit: String) -> String:
	var r := read(life,unit)
	return "已交付%d单 · 营收¥%d\n耗材¥%d · 已付工资¥%d\n%s"%[r.completed,r.gross,r.materials,r.paid_wages,r.last_result] if r.completed or r.cancelled or r.paid_wages else "营业账 · 等待顾客"
