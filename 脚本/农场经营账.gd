extends RefCounted
## 自有种植的凭证和经营流水。种子/租地由原现金交付扣款，原实体筐内每份可追溯到地块的一次收割。
## 不能借公共NPC生产、拣回家或无来源的旧货给自己增加职业业绩。
const Progress:=preload("res://脚本/代表职业账.gd")
const Career:=preload("res://脚本/人生职业账.gd")
const PLOTS:={"地":80,"棚":56}
const CROPS:=["大白菜","土豆","大葱","番茄","茄子","辣椒","玉米"]
const LIMIT:=1000000000
const FERT_COST:=12
const FERT_USES:=6
const FERT_STOCK:=4
static func fresh()->Dictionary:
	return {"seq":0,"cycles":{},"rent":0,"seed":0,"fertilizer":0,"fert_day":-1,"fert_left":FERT_STOCK,"fertilized":[],"wholesale":0,"retail":0,"owned_units":0,"sales":0,"last_sale":0,"reviewed":0,"review_day":-1,"contracts":0,"contract":{}}
static func view(b:Dictionary)->Dictionary: return fresh().merged(b.get("经营",{}),true)
static func state(b:Dictionary)->Dictionary:
	var r:Dictionary=b.get_or_add("经营",fresh())
	r.merge(fresh())
	return r
static func _next(r:Dictionary)->int:
	if r.seq>=LIMIT:return 0
	r.seq+=1
	return r.seq
static func _cell(key:String,i:int)->String:return key+":"+str(i)
static func active(b:Dictionary,day:int,key:="")->bool:
	for k in PLOTS:
		if (key.is_empty() or key==k) and b.get("plots",{}).get(k,[-1])[0]>=day:return true
	return false
static func mark(life,event:String,day:int,token:String)->bool:
	return Progress.mark(life,"农民",event,day,token)
static func lease(life,b:Dictionary,key:String,day:int,cost:int)->void:
	if not PLOTS.has(key) or cost<=0 or not active(b,day,key):return
	var r:=state(b)
	r.rent=mini(LIMIT,r.rent+cost)
	mark(life,"租地",day,"星兜沟农场/"+key)
static func seed_paid(b:Dictionary,cost:int)->void:
	if cost<=0:return
	var r:=state(b)
	r.seed=mini(LIMIT,r.seed+cost)
static func fertilizer_stock(b:Dictionary,day:int)->int:
	var r:=view(b)
	return FERT_STOCK if day>r.fert_day else r.fert_left if day==r.fert_day else 0
static func fertilizer_paid(b:Dictionary,day:int)->bool:
	if fertilizer_stock(b,day)<=0:return false
	var r:=state(b)
	if day>r.fert_day:
		r.fert_day=day
		r.fert_left=FERT_STOCK
	r.fert_left-=1
	r.fertilizer=mini(LIMIT,r.fertilizer+FERT_COST)
	return true
static func fertilized(b:Dictionary,key:String,i:int)->bool:
	var r:=view(b)
	return r.cycles.get(_cell(key,i),0) in r.fertilized
static func fertilize(life,b:Dictionary,key:String,i:int,day:int)->bool:
	if not active(b,day,key) or i<0 or i>=PLOTS.get(key,0):return false
	var id:=cycle(b,key,i)
	var r:=state(b)
	if id<=0 or id in r.fertilized:return false
	r.fertilized.append(id)
	mark(life,"养护",day,"fert:%d"%id)
	return true
static func plant(life,b:Dictionary,key:String,i:int,day:int)->int:
	if not active(b,day,key) or i<0 or i>=PLOTS.get(key,0):return 0
	var r:=state(b)
	var id:=_next(r)
	if id>0:
		r.fertilized.erase(r.cycles.get(_cell(key,i),0))
		r.cycles[_cell(key,i)]=id
		mark(life,"播种",day,"crop:%d"%id)
	return id
static func cycle(b:Dictionary,key:String,i:int)->int:
	var r:=state(b)
	var at:=_cell(key,i)
	if r.cycles.has(at):return r.cycles[at]
	var id:=_next(r)
	if id>0:r.cycles[at]=id
	return id
static func care(life,b:Dictionary,key:String,i:int,day:int)->void:
	if not active(b,day,key):return
	var id:=cycle(b,key,i)
	if id>0:mark(life,"养护",day,"water:%d"%id)
static func harvest(life,b:Dictionary,key:String,i:int,day:int,id:int)->void:
	var r:=state(b)
	if id<=0 or r.cycles.get(_cell(key,i),0)!=id:return
	r.cycles.erase(_cell(key,i))
	r.fertilized.erase(id)
	mark(life,"收割",day,"crop:%d"%id)
## 所有筐的来源数组与n一致。旧档无来源视作0，绝不伪造自己的田。
static func origins(q:Dictionary)->Array:
	var a:Array=q.get("origins",[]).duplicate()
	a.resize(q.n)
	for i in a.size():
		if a[i]==null:a[i]=0
	return a
static func append(q:Dictionary,id:=0)->void:
	var a:=origins(q)
	a.append(id)
	q.n+=1
	q["origins"]=a
static func discard(q:Dictionary,n:int)->Array:
	if n<1 or n>q.n:return []
	var a:=origins(q)
	var taken:=a.slice(0,n)
	q.n-=n
	q["origins"]=a.slice(n)
	return taken
static func _contract_active(c:Dictionary,day:int)->bool:
	return not c.is_empty() and c.due>=day and c.got<c.qty
static func offer(day:int)->Dictionary:
	return {"crop":CROPS[posmod(day,CROPS.size())],"qty":4+posmod(day,3),"term":4}
static func accept(life,b:Dictionary,day:int)->bool:
	if Progress.row(life,"农民").rank<2 or not active(b,day):return false
	var r:=state(b)
	if _contract_active(r.contract,day):return false
	# 同日结单后次日再发新订单；过期无货不处罚、也绝不支付。
	if not r.contract.is_empty() and r.contract.accepted==day:return false
	var id:=_next(r)
	if id<=0:return false
	var o:=offer(day)
	r.contract={"id":id,"crop":o.crop,"qty":o.qty,"got":0,"accepted":day,"due":day+o.term,"premium":0,"base_cents":0}
	return true
## 一次实际交易入口：原供货账已经成功交付后才调用。
## 批发价与零售价沿用游戏原值，合同溢价仅对实际归属本人田地且符合协议的份数发放。
static func sell(life,b:Dictionary,q:Dictionary,n:int,base:int,retail:bool,day:int)->Dictionary:
	if n<=0 or n>q.n or base<=0:return {"cash":0,"owned":0,"bonus":0}
	var taken:=discard(q,n)
	var r:=state(b)
	var own:=taken.filter(func(id):return id is int and id>0).size()
	var bonus:=0
	if own>0:
		var id:=_next(r)
		var c:Dictionary=r.contract
		if not retail and _contract_active(c,day) and q.what==c.crop:
			var got:=mini(own,c.qty-c.got)
			# 按累计符合合同的实际基础货款计算约定25%，不能拆成小笔重复四舍五入套溢价。
			c.base_cents=mini(LIMIT,c.get("base_cents",0)+roundi(float(base)*got/n*100.0))
			var promised:=roundi(c.base_cents*.0025)
			bonus=maxi(0,promised-c.premium)
			c.got+=got
			c.premium=mini(LIMIT,c.premium+bonus)
			if c.got==c.qty:r.contracts=mini(LIMIT,r.contracts+1)
		var attributable:=roundi(float(base)*own/n)+bonus
		var k:="retail" if retail else "wholesale"
		r[k]=mini(LIMIT,r[k]+attributable)
		r.owned_units=mini(LIMIT,r.owned_units+own)
		r.sales=mini(LIMIT,r.sales+1)
		if id>0:
			r.last_sale=id
			mark(life,"售出",day,"sale:%d"%id)
		# 真正选择承包经营后，把实际交易收入记录进现有人生职业账，原现金仍只在场部发一次。
		if Progress.row(life,"农民").rank>=2:
			Career.task(life,"星兜沟农场·家庭种植","农民",day,attributable,0,1)
			Career.paid(life,"星兜沟农场·家庭种植",day,attributable)
	return {"cash":base+bonus,"owned":own,"bonus":bonus}
## 实际现场交接只做核验与记账，不增加实物或现金。
## 玩家有旧档现租地时，也可核验原契约（同地终生只记一回）。
static func review(life,b:Dictionary,day:int)->String:
	if not active(b,day):return "先在地头签一份仍有效的租地契。"
	for key in PLOTS:
		if active(b,day,key):mark(life,"租地",day,"星兜沟农场/"+key)
	var r:=state(b)
	var rank:int=Progress.row(life,"农民").rank
	var reviewed:=false
	if rank>=2 and r.last_sale>r.reviewed and day>r.review_day:
		if mark(life,"经营复核",day,"sale:%d"%r.last_sale):
			r.reviewed=r.last_sale
			r.review_day=day
			reviewed=true
	if Progress.eligible(life,"农民"):
		if rank==1 and r.sales<2:return "还得拿本人田里真实收成，完成两次销售。"
		if rank==2 and (r.contracts<1 or r.seed<=0 or r.wholesale+r.retail<=r.rent+r.seed+r.fertilizer):
			return "要当农场经营人，先完成实际收购合同，并让已记录的种植收入超过租地、种子和肥料投入。"
		if Progress.advance(life,"农民",day,true):return "老田核验了实际作业和契约：现在是"+Progress.rank_name(life,"农民")+"。"
	if reviewed:return "本次真实销售已复核。下次须有新销售、另一天来。"
	return Progress.status(life,"农民")
static func note(life,b:Dictionary,day:int)->String:
	var r:=view(b)
	var c:Dictionary=r.contract
	var order:=""
	if _contract_active(c,day):order="收购 %s %d/%d份 · 余%d天"%[c.crop,c.got,c.qty,c.due-day]
	elif not c.is_empty() and c.got==c.qty:order="已交齐 %s · 额外收购价 ¥%d"%[c.crop,c.premium]
	elif Progress.row(life,"农民").rank>=2:
		var o:=offer(day);order="今日订单 %s %d份 · 4天交货"%[o.crop,o.qty]
	else:order="承包经营者可签真实收购订单"
	return "%s\n租地¥%d 种子¥%d 肥料¥%d\n批发¥%d 零售¥%d\n收支差¥%d · 自有卖出%d份\n%s"%[Progress.rank_name(life,"农民"),r.rent,r.seed,r.fertilizer,r.wholesale,r.retail,r.wholesale+r.retail-r.rent-r.seed-r.fertilizer,r.owned_units,order]
static func _num(v:Variant,lower:=0,upper:=LIMIT)->bool:return v is int and v>=lower and v<=upper
static func valid(b:Dictionary)->bool:
	var raw:Variant=b.get("经营",{})
	if not raw is Dictionary:return false
	var r:=fresh().merged(raw,true)
	for k in ["seq","rent","seed","fertilizer","wholesale","retail","owned_units","sales","last_sale","reviewed","contracts"]:
		if not _num(r[k]):return false
	if not _num(r.review_day,-1) or r.reviewed>r.last_sale or r.last_sale>r.seq or r.sales>r.owned_units or r.contracts>r.sales:return false
	if not _num(r.fert_day,-1,1000000) or not _num(r.fert_left,0,FERT_STOCK) or not r.fertilized is Array or r.fertilized.size()>136:return false
	if not r.cycles is Dictionary or r.cycles.size()>136:return false
	var seen: Array=[]
	for key in r.cycles:
		if not key is String:return false
		var a:PackedStringArray=key.split(":")
		if a.size()!=2 or a[0] not in PLOTS or not a[1].is_valid_int() or int(a[1])<0 or int(a[1])>=PLOTS[a[0]]:return false
		var id:Variant=r.cycles[key]
		if not _num(id,1,r.seq) or id in seen:return false
		seen.append(id)
	var fertilized_seen:Array=[]
	for id in r.fertilized:
		if not id is int or id not in seen or id in fertilized_seen:return false
		fertilized_seen.append(id)
	for q in b.get("baskets",[]):
		if not q.has("origins"):continue
		if not q.origins is Array or q.origins.size()!=q.n:return false
		for id in q.origins:
			if not _num(id,0,r.seq) or id>0 and (id in seen or q.what not in CROPS):return false
			if id>0:seen.append(id)
	if not r.contract is Dictionary:return false
	var c:Dictionary=r.contract
	if not c.is_empty():
		if c.get("crop","") not in CROPS or not _num(c.get("id"),1,r.seq) or not _num(c.get("qty"),4,6) or not _num(c.get("got"),0,c.qty) or not _num(c.get("premium")) or not _num(c.get("base_cents")) or c.premium!=roundi(c.base_cents*.0025):return false
		if not _num(c.get("accepted"),0,1000000) or not _num(c.get("due"),c.accepted,c.accepted+4):return false
	return true
