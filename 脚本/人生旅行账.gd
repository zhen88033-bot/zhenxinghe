extends RefCounted
## 人生旅行记录只来自实际完成的铁路到站或观光航班到达，不从购票或快进生成。
const KINDS:=["铁路","航空观光"]
const LIMIT:=1000000
static func fresh()->Dictionary:return {"total":0,"retired":0,"day":-1,"today":[],"places":{}}
static func valid(v:Variant)->bool:
	if not v is Dictionary:return false
	for k in ["total","retired","day"]:
		if not v.get(k) is int or v[k]<(-1 if k=="day" else 0) or v[k]>LIMIT:return false
	if v.retired>v.total or not v.get("today") is Array or v.today.size()>16 or not v.get("places") is Dictionary or v.places.size()>32:return false
	var sum:=0
	for key in v.places:
		if not key is String or key.length()>100 or not v.places[key] is int or v.places[key]<1 or v.places[key]>LIMIT:return false
		sum+=v.places[key]
	if sum!=v.total:return false
	for key in v.today:
		if not key is String or not v.places.has(key) or v.today.count(key)!=1:return false
	return true
static func record(s:Dictionary,day:int,kind:String,dest:String)->bool:
	if s.is_empty() or not s.get("alive",false) or day<0 or kind not in KINDS or dest.is_empty() or dest.length()>78:return false
	var b:Dictionary=s.get_or_add("travel_life",fresh())
	var key:=kind+" · "+dest
	if day<b.day or b.total>=LIMIT:return false
	if day>b.day:b.day=day;b.today.clear()
	if key in b.today or b.today.size()>=16 or (not b.places.has(key) and b.places.size()>=32):return false
	b.today.append(key);b.places[key]=int(b.places.get(key,0))+1;b.total+=1
	var old:bool=float(day-int(s.born))/365.25>=60 and s.get("track","")=="退休"
	if old:b.retired+=1
	load("res://脚本/人生档案.gd").remember(s,day,("退休后，" if old else "")+"亲自完成"+kind+"行程，来到"+dest)
	return true
static func arrived(life,day:int,kind:String,dest:String)->bool:
	var s:Dictionary=life.data.get("story",{})
	if not record(s,day,kind,dest):return false
	if life.data.get("enabled",false):life.change(5,5.0)
	return true
