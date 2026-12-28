extends RefCounted
## 牛奶社会经济试点。报价按游戏日稳定；只对已经实物验收/上架的牛奶成交。
## 不生产商品、不制造运单、不发工资。所有数字来自既有供货链和真实付款。
const Supply := preload("res://脚本/供货链账.gd")
const Npc := preload("res://脚本/NPC人生账.gd")
const MAX_ATTEMPTS := 512
const MAX_VALUE := 1000000000
const BASE := 4
const DRINK_PRICE := 3
const COUNTERS := ["demand","milk","substitute","drink","missed","revenue","shortage","price_refused","offscreen_attempt","offscreen_paid"]
const OBSERVED := ["raw","made","shipped","delivered"]
const CAPITAL := {"farm":500,"factory":5000,"hub":3000}
const FIN_FIELDS := ["received","paid","wage","freight","goods_in","goods_out"]
static func active(life)->bool:
	return life!=null and life.data.get("trade",{}).has("milk_market")
static func _store(life)->Dictionary:
	return life.data.get("shops",{}).get("stores",{}).get("x01",{})
static func milk_available(life)->int:
	return maxi(0,mini(Supply.available(life,"f3","milk_box"),int(_store(life).get("chain_stock",{}).get("milk_box",0))))
static func ordinary_available(life)->int:
	var r:=_store(life)
	return maxi(0,int(r.get("stock",{}).get("饮料",0))-int(r.get("chain_stock",{}).get("milk_box",0)))
static func _counters()->Dictionary:
	return {"demand":0,"milk":0,"substitute":0,"drink":0,"missed":0,"revenue":0,"shortage":0,"price_refused":0,"offscreen_attempt":0,"offscreen_paid":0}
static func _observed(life)->Dictionary:
	return {"raw":Supply.totals(life,"farm_milk","milk_raw").made,
		"made":Supply.totals(life,"c1","milk_box").made,
		"shipped":Supply.totals(life,"c1","milk_box").sent,
		"delivered":Supply.totals(life,"f3","milk_box").accepted}
static func state(life)->Dictionary:
	return life.data.get("trade",{}).get("milk_market",{})
static func _finance(life)->Dictionary:
	if not active(life):return {}
	var r:=state(life)
	if not r.has("finance"):
		var account:Dictionary={}
		for site in CAPITAL:
			account[site]={"received":0,"paid":0,"wage":0,"freight":0,"goods_in":0,"goods_out":0}
		r.finance=account
	return r.finance
static func _fin_bump(row:Dictionary,k:String,n:int)->void:
	row[k]=mini(MAX_VALUE,int(row[k])+n)
## 真实供货验收才发生企业间货款。允许信用欠款（负余额），不会抹去已经履行的工资或货物。
## 期初企业资本是独立市场模拟资金，不能提入玩家钱包。旧档不追溯虚拟账。
static func accept_paid(life,leg:String,qty:int)->void:
	if not active(life) or qty<=0:return
	var f:=_finance(life)
	var buyer:String;var seller:String;var price:int
	match leg:
		"milk_raw":buyer="factory";seller="farm";price=ceili(qty/12.0)
		"milk_out":buyer="hub";seller="factory";price=qty*2
		_:return
	_fin_bump(f[buyer],"paid",price);_fin_bump(f[buyer],"goods_in",price)
	_fin_bump(f[seller],"received",price);_fin_bump(f[seller],"goods_out",price)
## 零售原桥接已经实际扣店铺货款；这里仅登记收货款的物流企业，绝不再扣卖场。
static func shelf_paid(life,qty:int,price:int)->void:
	if not active(life) or qty<=0 or price!=3:return
	var f:=_finance(life)
	_fin_bump(f.hub,"received",qty*price);_fin_bump(f.hub,"goods_out",qty*price)
## 仅从已经实际结算的工资/运费调用。不发玩家奖励、不修改原有工资公式。
static func external_pay(life,site:String,sum:int,kind:String)->void:
	if not active(life) or site not in CAPITAL or kind not in ["wage","freight"] or sum<=0:return
	var f:=_finance(life)
	_fin_bump(f[site],"paid",sum);_fin_bump(f[site],kind,sum)
static func finances(life,site:String)->Dictionary:
	if not active(life) or site not in CAPITAL:return {}
	var f:=_finance(life)
	var r:Dictionary=f[site].duplicate()
	r.capital=CAPITAL[site];r.balance=r.capital+r.received-r.paid
	return r
static func finance_summary(life,site:String)->String:
	var f:=finances(life,site)
	return "" if f.is_empty() else "经营 ¥%d · 收 ¥%d / 支 ¥%d"%[f.balance,f.received,f.paid]
static func tick(life,day:int)->Dictionary:
	if life==null or absi(day)>1000000 or _store(life).is_empty():return {}
	var trade:Dictionary=life.data.get_or_add("trade",{})
	# 保留原35件物理容量，普通货售出后留下12格真实奶品陈列。旧档已有普通饮品不凭空丢弃。
	_store(life).milk_shelf=true
	if not trade.has("milk_market"):
		var first:=BASE if milk_available(life)>0 else BASE+1
		trade.milk_market={"v":1,"day":day,"price":first,"today":_counters(),"previous":_counters(),"observed":_observed(life),"delta":{"raw":0,"made":0,"shipped":0,"delivered":0},"attempts":{}}
	var r:Dictionary=trade.milk_market
	for group in ["today","previous"]:
		r[group].merge(_counters())
	if day<=r.day:return r
	var yesterday:Dictionary=r.today if day==r.day+1 else _counters()
	var stock:=milk_available(life)
	# 满足实际需求才逐步回落，缺货与未满足需求会逐步上涨，但不会无界上涨。
	var target:=BASE
	if stock==0:target+=2
	elif stock<=maxi(1,yesterday.demand-yesterday.substitute):target+=1
	if yesterday.shortage>0:target+=mini(3,yesterday.shortage)
	if stock>=maxi(3,yesterday.demand) and yesterday.shortage==0:target=BASE
	if stock>0 and yesterday.price_refused>0:target=maxi(BASE,target-1)
	r.price=clampi(r.price+signi(target-r.price),BASE,9)
	r.previous=yesterday.duplicate()
	r.today=_counters()
	var measured:=_observed(life)
	for k in OBSERVED:r.delta[k]=maxi(0,int(measured[k])-int(r.observed[k]))
	r.observed=measured
	r.day=day
	r.attempts={}
	r.remote_last=-1
	return r
static func quote(life,day:int,kind:String)->int:
	if kind=="drink":return DRINK_PRICE
	if kind!="milk":return 0
	var r:=tick(life,day)
	return int(r.get("price",BASE))
static func _result(ok:bool,item:String,price:int,substituted:bool,reason:String)->Dictionary:
	return {"ok":ok,"item":item,"price":price,"substituted":substituted,"reason":reason}
static func _bump(r:Dictionary,k:String,n:=1)->void:
	r.today[k]=mini(MAX_VALUE,int(r.today[k])+n)
## token 由实体柜台操作/到访提供；同一人同一天同一次行动只结算一次。玩家手动选普通饮料不会记成牛奶需求。
static func purchase(life,day:int,tick_at:int,who:String,token:String,kind:String,allow_substitute:=false,offscreen:=false)->Dictionary:
	if life==null or tick_at<0 or tick_at>MAX_VALUE or floori(float(tick_at)/24.0)!=day or who.is_empty() or who.length()>140 or token.is_empty() or token.length()>150 or kind not in ["milk","drink"] or (offscreen and who=="player"):
		return _result(false,"",0,false,"无效交易")
	var r:=tick(life,day)
	if r.is_empty() or r.day!=day:return _result(false,"",0,false,"柜台未营业")
	var key:=str(who.length())+":"+who+token
	if r.attempts.has(key):return _result(false,"",0,false,"本次交易已处理")
	if r.attempts.size()>=MAX_ATTEMPTS:return _result(false,"",0,false,"今日收银记录已满")
	var wallet:Dictionary=life.data if who=="player" else life.data.get("npc_lives",{}).get("people",{}).get(who,{})
	if wallet.is_empty() or (who!="player" and not wallet.get("alive",false)):return _result(false,"",0,false,"顾客身份无效")
	var money_key:="cash" if who=="player" else "savings"
	var funds:=int(wallet.get(money_key,0))
	if offscreen:_bump(r,"offscreen_attempt")
	var item:=kind
	if kind=="milk":_bump(r,"demand")
	# 只有NPC或自己明确授权替代的行动才会自动换普通饮品。
	var no_milk:=milk_available(life)<=0
	# NPC 对较贵的牛奶有实际预算上限：不是只有钱包完全付不起才替代。
	var limit:=9 if who=="player" or not allow_substitute else clampi(4+funds/15+int(wallet.get("income",0))/50,4,9)
	if kind=="milk" and (no_milk or funds<r.price or r.price>limit):
		_bump(r,"missed")
		_bump(r,"shortage" if no_milk else "price_refused")
		if allow_substitute and ordinary_available(life)>0 and funds>=DRINK_PRICE:item="drink"
		else:
			r.attempts[key]=true
			return _result(false,"",0,false,"牛奶缺货" if no_milk else ("余额不足" if funds<r.price else "超过饮食预算"))
	var price:int=r.price if item=="milk" else DRINK_PRICE
	var shop:=_store(life)
	r.attempts[key]=true
	if funds<price:return _result(false,"",0,false,"余额不足")
	if int(shop.get("cash",0))+price>MAX_VALUE or int(shop.get("sales",0))+price>MAX_VALUE:return _result(false,"",0,false,"账款达到上限")
	if item=="milk":
		if not load("res://脚本/供货零售.gd").actual_served(life,life.data.shops,"x01","milk_box",tick_at,price):
			_bump(r,"missed")
			return _result(false,"",0,false,"牛奶尚未完成收货")
	else:
		if ordinary_available(life)<=0:return _result(false,"",0,false,"普通饮料缺货")
		shop.stock["饮料"]-=1
		shop.cash+=price
		shop.sales+=price
	wallet[money_key]-=price
	if who!="player":wallet.spent=mini(Npc.MAX_BALANCE,int(wallet.get("spent",0))+price)
	_bump(r,item)
	_bump(r,"revenue",price)
	if kind!=item:_bump(r,"substitute")
	if offscreen:_bump(r,"offscreen_paid")
	return _result(true,item,price,kind!=item,"已付款")
static func valid(r:Variant)->bool:
	if not r is Dictionary or r.get("v")!=1 or not r.get("day") is int or absi(r.day)>1000000 or not r.get("price") is int or r.price<BASE or r.price>9:return false
	for group in ["today","previous","observed","delta"]:
		var row:Variant=r.get(group)
		if not row is Dictionary:return false
		var fields:Array=COUNTERS if group in ["today","previous"] else OBSERVED
		if row.size()>fields.size():return false
		for field in row:
			if field not in fields:return false
		for field in fields:
			if field in ["shortage","price_refused","offscreen_attempt","offscreen_paid"] and not row.has(field):continue
			if not row.get(field) is int or row[field]<0 or row[field]>MAX_VALUE:return false
	if r.has("finance"):
		var f:Variant=r.finance
		if not f is Dictionary or f.size()!=CAPITAL.size():return false
		for site in CAPITAL:
			var row:Variant=f.get(site)
			if not row is Dictionary or row.size()!=FIN_FIELDS.size():return false
			for k in FIN_FIELDS:
				if not row.get(k) is int or row[k]<0 or row[k]>MAX_VALUE:return false
			if row.received!=row.goods_out or row.paid!=mini(MAX_VALUE,row.goods_in+row.wage+row.freight):return false
	if not r.get("remote_last",-1) is int or r.get("remote_last",-1)<-1 or r.get("remote_last",-1)>MAX_VALUE:return false
	var attempts:Variant=r.get("attempts")
	if not attempts is Dictionary or attempts.size()>MAX_ATTEMPTS:return false
	for key in attempts:
		if not key is String or key.length()>300 or attempts[key]!=true:return false
	return true
