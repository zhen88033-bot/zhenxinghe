extends RefCounted
## 一处住宅一份菜，原材料在领出时扣一次，离开或存档不丢。
static func row(body, key: String) -> Dictionary:
	var all: Dictionary = body.data.get("home_daily",{})
	if not body.data.has("home_daily"): body.data.home_daily=all
	if not all.has(key):
		all[key]={"stage":0,"dish":"","fresh":0.0,"dirt":3,"day":-1}
	return all[key]

static func valid(all: Variant) -> bool:
	if not all is Dictionary or all.size()>128: return false
	for key in all:
		var r: Variant=all[key]
		if not key is String or key.length()>128 or not r is Dictionary: return false
		if not r.get("stage") is int or r.stage<0 or r.stage>3: return false
		if not r.get("dish") is String or r.dish.length()>48 or (r.stage==0)!=(r.dish==""): return false
		if not r.get("fresh") is float or not is_finite(r.fresh) or r.fresh<0 or r.fresh>1: return false
		if not r.get("dirt") is int or r.dirt<0 or r.dirt>3 or not r.get("day") is int or r.day < -1: return false
	return true

static func withdraw(body,key:String,preferred := "") -> bool:
	var r:=row(body,key)
	if r.stage!=0:return false
	var dish:Array=body.dish(preferred)
	if dish.is_empty():return false
	r.fresh=body.take(dish[1])
	r.dish=dish[0]
	r.stage=1
	return true

static func prepare(body,key:String)->bool:
	var r:=row(body,key)
	if r.stage!=1:return false
	r.stage=2
	return true

static func cook(body,key:String)->bool:
	var r:=row(body,key)
	if r.stage!=2:return false
	r.stage=3
	return true

static func eat(body,key:String)->bool:
	var r:=row(body,key)
	if r.stage!=3:return false
	body.change(1,65)
	body.change(2,20)
	body.change(5,8+10*r.fresh)
	body.change(0,1+3*r.fresh)
	r.stage=0
	r.dish=""
	r.fresh=0.0
	return true

static func clean(body,key:String)->bool:
	var r:=row(body,key)
	if r.dirt==0:return false
	r.dirt-=1
	body.change(5,2)
	return true
