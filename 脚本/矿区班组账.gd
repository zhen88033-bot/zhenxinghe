extends RefCounted
## 采矿样件班组独立日账。只记录虚构样件与交接，不改大宗货吨数。
const SITES := ["B1","B2","B3","B4","B5","B6","B7"]
const MAX := 8
const LOTS := 2
const PACK := 3
const EXTRA := PACK*2
const BAYS := 4
const CAPACITY := 3

static func fresh(date: int) -> Dictionary:
	return {"line":[0,0,0,0],"shipped":[0,0,0,0],"day":date,"made":0,"tasks":[],"ready":[],"archive":[],"review":[],"player":0}

static func row(life,code: String,date: int) -> Dictionary:
	var all: Dictionary = life.data.get_or_add("trade",{}).get_or_add("mine_crew",{})
	if not all.has(code) or all[code].day!=date: all[code] = fresh(date)
	return all[code]

# 纯游戏中模拟样件批次的分类，不代表现实矿物、气体或水质检测标准。
static func needs_review(code: String,date: int,id: int) -> bool:
	return posmod(date+SITES.find(code)+id,3)==0

static func valid(all: Variant) -> bool:
	if not all is Dictionary or all.size()>SITES.size(): return false
	for code in all:
		if not code in SITES: return false
		var r: Variant = all[code]
		if not r is Dictionary: return false
		if not r.get("day") is int or r.day<0 or r.day>10000000: return false
		if not r.get("made") is int or r.made<0 or r.made>MAX: return false
		if not r.get("player") is int or r.player<0 or r.player>MAX: return false
		if not r.get("tasks") is Array or r.tasks.size()!=r.made: return false
		for task in r.tasks: if not task is int or task<0 or task>1: return false
		# 旧档没有成品出库账，按当日尚未出库处理。
		if r.has("shipped"):
			if not r.shipped is Array or r.shipped.size()!=BAYS: return false
			for n in r.shipped:
				if not n is int or n<0 or n>LOTS: return false
		if r.has("line"):
			if not r.line is Array or r.line.size()!=BAYS: return false
			for n in r.line:
				if not n is int or n<0 or n>EXTRA or n%PACK!=0: return false
		var seen := []
		for key in ["ready","archive","review"]:
			if not r.get(key) is Array or r[key].size()>MAX: return false
			for id in r[key]:
				if not id is int or id<0 or id>=r.made or id in seen: return false
				if key=="archive" and needs_review(code,r.day,id): return false
				if key=="review" and not needs_review(code,r.day,id): return false
				seen.append(id)
		if seen.size()!=r.made or r.ready.size()>CAPACITY or r.player>r.archive.size()+r.review.size(): return false
	return true
