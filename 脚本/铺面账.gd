extends RefCounted
## 只记盘下的铺面。租金按自然日，雇工只在有货时成交，没雇人不自动卖。
const Chain := preload("res://脚本/供货零售.gd")
const COST := 120
const RENT := 6
const WAGE := 10
const START := {"stock":0,"price":9,"staff":false,"day":0,"balance":0,"sales":0,"spent":0,"log":[]}

static func valid(book: Variant) -> bool:
	if not book is Dictionary or book.size()>3: return false
	for key in book:
		var r: Variant = book[key]
		if not key is String or not r is Dictionary: return false
		for field in START:
			if typeof(r.get(field))!=typeof(START[field]): return false
			if r[field] is int and absf(r[field])>1000000000: return false
		if not r.get("site") is Array or r.site.size()!=4: return false
		for v in r.site:
			if not (v is float or v is int) or not is_finite(v) or absf(v)>50000: return false
		if r.stock<0 or r.stock>24 or r.price<6 or r.price>12 or r.log.size()>8: return false
		if r.has("chain_stock") and (key!="云裳专柜" or not r.chain_stock is int or r.chain_stock<0 or r.chain_stock>r.stock):return false
		for k in ["personal_sales","last_personal_day","career_audit_day"]:
			if r.has(k) and (not r[k] is int or r[k]<0 or r[k]>1000000):return false
		if r.has("career_multi_marked") and not r.career_multi_marked is bool:return false
		if r.has("staff_live") and (not r.staff_live is int or r.staff_live<0 or r.staff_live>8): return false
		for line in r.log:
			if not line is String or line.length()>100: return false
	return true

static func record(r: Dictionary, reason: String, money: int) -> void:
	r.balance += money
	if money<0: r.spent -= money
	else: r.sales += money
	r.log.push_front("%s  %+d"%[reason,money])
	if r.log.size()>8: r.log.pop_back()

static func advance(r: Dictionary, today: int,life=null,tick:=0) -> void:
	var days: int = today-r.day
	if days<=0: return
	r.day = today
	var fees := RENT*days
	if r.staff:
		var sold := mini(r.stock,maxi(0,days*(14-r.price)-int(r.get("staff_live",0))))
		if r.get("chain_stock",0)>0 and (not life or not Chain.clothes_sale(life,r,tick,sold)):sold=0
		r.stock -= sold
		if sold: record(r,"店员售出%d件"%sold,sold*r.price)
		# 工钱从柜台支出，连续欠薪就离职
		var shifts := mini(days,1+maxi(0,r.balance)/WAGE)
		fees += WAGE*shifts
		if shifts<days or r.balance<fees: r.staff = false
	r.staff_live = 0 # 当前日现场成交已入账，日结只补未到场部分
	record(r,"%d日租金及用工"%days,-fees)

static func purchase(r: Dictionary, payer: Dictionary) -> bool:
	if r.stock>18 or payer.cash<24: return false
	payer.cash -= 24
	r.stock += 6
	record(r,"进货六件",-24)
	r.balance += 24 # 个人垫付
	return true
