extends RefCounted
## 存档里 life.data.trade 那一页：在哪家干、干了几件、还欠着多少工钱。花名册和招工空缺都是推出来的，不在这儿。
##   on 录用了没有　tries 试工砸了几回　tried 哪天砸的　count 一共干过几件　last 上回哪天来的
##   owed 没领的工钱　day、base 哪天、当天的底薪记了多少　done 当天干了几件　called 哪天打电话催过
const FRESH := {"on":false,"tries":0,"tried":-1,"count":0,"last":-1,"owed":0,"day":-1,"base":0,"done":0,"called":-1}
const BUILD_LIMITS := {"walls":1000000,"stage":3,"home":4,"roof":4,"roof_day":1000000,"color":1}

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	var site: Variant = d.get("site",{})
	if not site is Dictionary: return false
	if not site.get("days",0) is int or site.get("days",0)<0 or site.get("days",0)>270: return false
	if not site.get("date",0) is int or absi(site.get("date",0))>1000000: return false
	var crafts: Variant = d.get("crafts",{})   # 手作坊里自己留下的
	if not crafts is Dictionary or crafts.size()>20: return false
	for title in crafts: if not title is String or not (crafts[title] is int or crafts[title] is float) or crafts[title]<0 or crafts[title]>999: return false
	var patterns: Variant = d.get("craft_patterns",{})
	if not patterns is Dictionary or patterns.size()>3: return false
	for title in patterns:
		if title not in ["银镯子","皮画","奶豆腐"] or not patterns[title] is Array or patterns[title].size()>mini(6,int(crafts.get(title,0))): return false
		for style in patterns[title]:
			if not style is int or style not in [0,1]: return false
	if d.has("bulk") and not preload("res://脚本/大宗货.gd").valid(d.bulk): return false
	if d.has("mill_feed") and not preload("res://脚本/冶金原料账.gd").valid(d.mill_feed): return false
	if d.has("mine_crew") and not preload("res://脚本/矿区班组账.gd").valid(d.mine_crew): return false
	if d.has("factory_orders") and not preload("res://脚本/制造订单账.gd").valid(d.factory_orders): return false
	if d.has("railway") and not preload("res://脚本/铁路票账.gd").valid(d.railway): return false
	if d.has("airport") and not preload("res://脚本/机场票账.gd").valid(d.airport): return false
	if not preload("res://脚本/铺面账.gd").valid(d.get("retail",{})): return false
	var crates: Variant = d.get("produce",0)
	if not crates is int or crates<0 or crates>96: return false
	if d.has("milk_market") and not preload("res://脚本/奶链市场.gd").valid(d.milk_market): return false
	if d.has("supply") and not preload("res://脚本/供货链账.gd").valid(d.supply): return false
	if d.has("factory_supply") and not preload("res://脚本/制造供货状态.gd").valid(d.factory_supply): return false
	if d.has("hospitality") and not preload("res://脚本/餐旅营业账.gd").valid(d.hospitality): return false
	if d.has("service_orders") and not preload("res://脚本/居民服务订单账.gd").valid(d.service_orders): return false
	if d.has("ilm_service") and not preload("res://脚本/ILM服务账.gd").valid(d.ilm_service): return false
	var work: Variant = d.get("work",{})
	if not work is Dictionary or work.size()>200: return false
	for unit in work:
		var row: Variant = work[unit]
		if not unit is String or not row is Dictionary: return false
		if (row.has("jkn_service") or row.has("jkn_faults")) and not preload("res://脚本/服务预约账.gd").valid(row): return false
		if row.has("qualification") and not preload("res://脚本/岗位资历.gd").valid(row.qualification): return false
		if row.has("teacher_school") and not preload("res://脚本/教师教务账.gd").valid(row.teacher_school):return false
		if unit in ["春晖新居工地","春晖装修队"]:
			for field in BUILD_LIMITS:
				var value: Variant = row.get(field,0)
				if not value is int or value<0 or value>BUILD_LIMITS[field]: return false
			for field in ["license","stock","delivered","hired"]:
				if not row.get(field,false) is bool: return false
			if row.get("price",60) not in [60,80,100] or row.get("contract",0) not in [0,60,80,100]: return false
			if row.get("hired",false) and not row.get("contract",0): return false
		for key in FRESH:
			var v: Variant = row.get(key,FRESH[key])
			if typeof(v)!=typeof(FRESH[key]): return false
			if v is int and (v<-1 or v>1000000000): return false
	return true

## 某家单位那一行。读档会换掉整个 data，所以每次现取。
## 只是看一眼就别传 keep：没去过的人拿到一张空白的，不往存档里写
static func row(life, unit: String, keep := false) -> Dictionary:
	if not keep: return FRESH.merged(life.data.get("trade",{}).get("work",{}).get(unit,{}),true)
	var work: Dictionary = life.data.get_or_add("trade",{}).get_or_add("work",{})
	var r: Dictionary = work.get_or_add(unit,FRESH.duplicate())
	r.merge(FRESH)
	return r

## 老存档里手机打卡的那份工接过来：在哪儿干、没领的工钱、上过几班（一班算三件）
const OLD := {"广场店员":"星华广场便民店","剧场助理":"万民会堂剧场"}
static func adopt(data: Dictionary) -> void:
	var c: Dictionary = data.city
	var owed: int = clampi(c.wages,0,1000000) if c.get("wages") is int else 0
	var times: int = clampi(c.shifts,0,300000)*3 if c.get("shifts") is int else 0
	var unit: String = OLD.get(c.get("work"),"") if c.get("work") is String else ""
	for key in ["work","wages","shifts"]: c.erase(key)
	if unit=="":
		data.cash += owed
		return
	var r: Dictionary = data.get_or_add("trade",{}).get_or_add("work",{}).get_or_add(unit,FRESH.duplicate())
	r.on = true
	r.owed += owed
	r.count += times
