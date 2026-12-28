extends RefCounted
## 牧场实际照料影响每头尚未挤奶的牛，不追加旧货；初始14公斤，疏于养护逐日回落，最低8公斤。
const FEED_COST := 24
const MIN_HEALTH := 40
const MAX_HEALTH := 100
static func status(farm: Dictionary,date: int) -> Dictionary:
	var m: Dictionary=farm.milk
	if not m.has("care"):
		m.care={"day":date,"health":100,"feed":0,"water":false,"clean":false,"paid":false,"spent":0,"produced":0}
	var r: Dictionary=m.care
	if date>r.day:
		r.health=maxi(MIN_HEALTH,r.health-15*mini(4,date-r.day))
		r.day=date
		r.feed=0;r.water=false;r.clean=false;r.paid=false
	return r

static func yield_kg(farm: Dictionary,date: int) -> int:
	return 4+roundi(float(status(farm,date).health)*0.10)

static func record(farm: Dictionary,date: int,what: String) -> bool:
	var r:=status(farm,date)
	if r.day!=date:return false
	match what:
		"feed":
			if r.feed>=2:return false
			r.feed+=1;r.health=mini(MAX_HEALTH,r.health+8)
		"water":
			if r.water:return false
			r.water=true;r.health=mini(MAX_HEALTH,r.health+6)
		"clean":
			if r.clean:return false
			r.clean=true;r.health=mini(MAX_HEALTH,r.health+5)
		_:return false
	return true

static func buy(farm: Dictionary,date: int,life) -> bool:
	var r:=status(farm,date)
	if r.day!=date or r.paid or r.feed>=2 or life.data.cash<FEED_COST:return false
	life.data.cash-=FEED_COST
	r.paid=true;r.spent=mini(100000000,r.spent+FEED_COST)
	return true

static func collect(farm: Dictionary,date: int) -> int:
	var r:=status(farm,date)
	var kg:=yield_kg(farm,date)
	r.produced=mini(100000000,r.produced+kg)
	return kg

static func valid(m: Dictionary) -> bool:
	if not m.has("care"):return true
	var r: Variant=m.care
	if not r is Dictionary:return false
	for key in ["day","health","feed","spent","produced"]:
		if not r.get(key) is int:return false
	for key in ["water","clean","paid"]:
		if not r.get(key) is bool:return false
	return r.day>=0 and r.day<=10000000 and r.health>=MIN_HEALTH and r.health<=MAX_HEALTH and r.feed>=0 and r.feed<=2 and r.spent>=0 and r.spent<=100000000 and r.produced>=0 and r.produced<=100000000
