extends RefCounted
## 东院真实节日订单。旧每七日过年的已付款年货作为预付储存，不再发虚构红包。
const Calendar:=preload("res://脚本/社区节日历.gd")
static func window(day:int)->int:
	for delta in 8:
		if Calendar.event(day+delta)=="春节":return int(Time.get_date_dict_from_unix_time((day+delta)*86400).year)
	return -1
static func current(city:Dictionary,day:int)->Dictionary:
	var year:=window(day)
	var old:Dictionary=city.get("spring_home",{})
	# 已拆封的餐不跨年保鲜，保留实际吃过的份数，而不是重置为一桌新餐。
	if not old.is_empty() and old.stage==2:
		var start:=Calendar.day_of(old.year,Calendar.SPRING[old.year-1901])
		if day>start+2:
			old.stage=4
			city.festival=2
	if year<0:return old
	if old.is_empty() and city.festival==1:
		# 原版已支付50元，不重复下单、也不追溯奖励。
		city.spring_home={"year":year,"stage":1,"bites":0}
		return city.spring_home
	if not old.is_empty() and old.year<year and old.stage==1:
		old.year=year
	return old
static func can_order(city:Dictionary,day:int)->bool:
	var year:=window(day)
	if year<0:return false
	var r:=current(city,day)
	return r.is_empty() or (r.stage in [3,4] and r.year<year)
static func order(city:Dictionary,day:int)->bool:
	if not can_order(city,day):return false
	city.spring_home={"year":window(day),"stage":1,"bites":0}
	city.festival=1
	return true
static func active(city:Dictionary,day:int)->bool:
	var r:=current(city,day)
	return Calendar.event(day)=="春节" and not r.is_empty() and r.year==window(day) and r.stage in [1,2,3]
static func unpack(city:Dictionary,day:int)->bool:
	if not active(city,day):return false
	var r:Dictionary=city.spring_home
	if r.stage!=1:return false
	r.stage=2
	return true
static func eat(city:Dictionary,day:int)->bool:
	if not active(city,day):return false
	var r:Dictionary=city.spring_home
	if r.stage!=2 or r.bites>=3:return false
	r.bites+=1
	if r.bites==3:r.stage=3;city.festival=2;city.year=r.year
	return true
static func valid(r:Variant)->bool:
	return r is Dictionary and r.size()==3 and r.get("year") is int and r.year>=1901 and r.year<=2100 and r.get("stage") is int and r.stage in [1,2,3,4] and r.get("bites") is int and ((r.stage==1 and r.bites==0) or (r.stage==2 and r.bites>=0 and r.bites<3) or (r.stage==3 and r.bites==3) or (r.stage==4 and r.bites>=0 and r.bites<3))
