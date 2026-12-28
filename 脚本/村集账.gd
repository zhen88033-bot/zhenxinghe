extends RefCounted
## 村口张婶的小摊是独立个人经营账，不属于工业供货链。
## 开张时只有有限零钱，没有任何凭空的菜；每份菜均由玩家交来原筐。
const FarmBook:=preload("res://脚本/农场账.gd")
const GOODS:=["大白菜","土豆","大葱","番茄","茄子"]
const CAP:=8
const CASH_START:=180
const LIMIT:=1000000000

static func weekday(day:int)->int:return posmod(day+3,7)+1
static func opened(day:int,hour:float,weather:int)->bool:
	return weekday(day)==1 and hour>=7 and hour<12 and weather not in [1,3,6]
static func fresh()->Dictionary:
	return {"cash":CASH_START,"stock":{},"acquired":0,"sold":0,"spoiled":0,"paid":0,"receipts":0,"day":-1000000}
static func valid(r:Variant)->bool:
	if not r is Dictionary:return false
	if r.is_empty():return true
	for k in ["cash","acquired","sold","spoiled","paid","receipts"]:
		if not r.get(k) is int or r[k]<0 or r[k]>LIMIT:return false
	if not r.get("day") is int or absi(r.day)>1000000:return false
	if not r.get("stock") is Dictionary or r.stock.size()>GOODS.size():return false
	var total:=0
	for k in r.stock:
		if k not in GOODS or not r.stock[k] is int or r.stock[k]<1 or r.stock[k]>CAP:return false
		total+=r.stock[k]
	return r.acquired==r.sold+r.spoiled+total and r.cash==CASH_START+r.receipts-r.paid

static func row(b:Dictionary,day:int)->Dictionary:
	var r:Dictionary=b.get_or_add("村集",fresh())
	if day>r.day:
		# 上次周集余下的生鲜由摊主处理，不能隔周永久保鲜再获利。
		for k in r.stock:r.spoiled+=r.stock[k]
		r.stock.clear()
		r.day=day
	return r

static func offer(what:String)->int:
	return FarmBook.price({"what":what,"n":1}) if what in GOODS else 0
static func retail(what:String)->int:
	return offer(what)+1 if what in GOODS else 0
# 当前一筐取一份真实货物，旧经营来源/承包记录由原 sell 核销；不发布工业供货。
static func sell(life,b:Dictionary,q:Dictionary,day:int,hour:float,weather:int)->bool:
	if not opened(day,hour,weather) or not q.get("what","") in GOODS or q.get("n",0)<1 or q.get("at","")!="手" or not b.baskets.any(func(x):return is_same(x,q)):return false
	var r:=row(b,day)
	var what:String=q.what
	var price:=offer(what)
	if r.day!=day or r.cash<price or r.stock.get(what,0)>=CAP or int(life.data.cash)>LIMIT-price:return false
	var receipt:=FarmBook.Biz.sell(life,b,q,1,price,true,day)
	if receipt.cash!=price:return false
	r.stock[what]=r.stock.get(what,0)+1
	r.acquired+=1;r.paid+=price;r.cash-=price
	life.data.cash+=price
	if q.n==0:q.what=""
	return true
# 实际买走一份进入现有家庭菜篮，不再额外加 food 或供货库存。
static func buy(life,b:Dictionary,what:String,day:int,hour:float,weather:int)->bool:
	if not opened(day,hour,weather) or what not in GOODS:return false
	var r:=row(b,day)
	var price:=retail(what)
	var more:int=FarmBook.GOODS[what][0]
	var old:Dictionary=life.data.pantry.get(what,{"liang":0,"fresh":1.0})
	if r.day!=day or r.stock.get(what,0)<=0 or int(life.data.cash)<price or int(old.liang)+more>999:return false
	r.stock[what]-=1
	if r.stock[what]==0:r.stock.erase(what)
	r.cash+=price;r.receipts+=price;r.sold+=1
	life.data.cash-=price
	life.data.pantry[what]={"liang":int(old.liang)+more,"fresh":(float(old.fresh)*int(old.liang)+more)/float(int(old.liang)+more)}
	return true
