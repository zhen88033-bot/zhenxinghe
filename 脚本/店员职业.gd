extends Node3D
## 店员职业证据只来自现场成功动作、真实柜台账和自营产权；不发钱、不加库存。
const Progress:=preload("res://脚本/代表职业账.gd")
const Ledger:=preload("res://脚本/铺面账.gd")
const Shop:=preload("res://脚本/店铺经营.gd")
const Retail:=preload("res://脚本/供货零售.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const ROLE:="店员"
const REAL_STORES:=["东篱菜摊","星华便利夜柜","云裳专柜","花间生活馆","星华五金油站","望山路果串摊"]
var unit
var steps:Array[StaticBody3D]=[]
var labels:Array[Label3D]=[]
var note:Label3D
var document:Node3D
var phase:=0
var snapshot:Array=[]
var audit_day:=-1

static func actual(u,event:String,token:String)->bool:
	if not u.player or not u.world:return false
	return Progress.mark(u.player.life,ROLE,event,u.post.today(),String(u.name)+":"+token)
static func job(u,event:String,suffix:="")->bool:
	return actual(u,event,"工单%d:%s"%[int(u.post.row().count)+1,suffix])
static func owned_rows(life)->Dictionary:return life.data.get("trade",{}).get("retail",{})
static func valid_store(name_:String,r:Dictionary)->bool:return name_ in REAL_STORES and not r.is_empty() and Ledger.valid({name_:r})
static func branch_ready(name_:String,r:Dictionary)->bool:
	return valid_store(name_,r) and r.get("personal_sales",0)>0 and r.sales>0 and r.get("last_personal_day",-1)>=0 and r.get("career_audit_day",-1)>=r.last_personal_day
static func active_branches(life)->int:
	var count:=0
	for n in owned_rows(life):
		var r:Dictionary=owned_rows(life)[n]
		if branch_ready(n,r) and r.get("career_multi_marked",false):count+=1
	return count
static func ownership(life,name_:String,r:Dictionary,day:int)->bool:
	if not valid_store(name_,r) or owned_rows(life).get(name_,{})!=r:return false
	return Progress.mark(life,ROLE,"开店",day,name_)
static func audit_owned(life,name_:String,r:Dictionary,day:int)->void:
	if not valid_store(name_,r) or owned_rows(life).get(name_,{})!=r:return
	r.career_audit_day=day
	ownership(life,name_,r,day)
	if owned_rows(life).size()>=2 and branch_ready(name_,r) and not r.get("career_multi_marked",false):
		if Progress.mark(life,ROLE,"多店运营",day,name_):r.career_multi_marked=true
static func confirm(life,name_:String,r:Dictionary,day:int,employee:bool)->bool:
	var rank:int=Progress.row(life,ROLE).rank
	var physical:bool=employee if rank==0 else branch_ready(name_,r) and owned_rows(life).get(name_,{})==r if rank==1 else active_branches(life)>=2 and branch_ready(name_,r)
	return Progress.advance(life,ROLE,day,physical)

func setup(u)->void:
	unit=u;name="值班交接实盘"
	unit.add_child(self)
	# 原柜台正面的三个独立签核位，保留上下两层旧经营、旧岗位交互。
	for i in 3:
		var x:float=(i-1)*.84
		var s:=Shaper.quick()
		s.box(x-.37,.627,.446,x+.37,.848,.488,Shaper.METAL,Color("315d60"))
		add_child(s.build("实盘交接位"))
		var l:Label3D=unit._word(["库存盘点","流水核对","交班签核"][i],Vector3(x,.737,.501),.091,Color("f4f3dc"),0,self)
		labels.append(l)
		var sp:=Spot.make(self,Vector3(x,.625,.514),Vector3(.70,.225,.13),"",_press.bind(i))
		sp.words=func()->String:return ["核对实际库存","核对实际营业流水","签核交班记录"][i]
		steps.append(sp)
	note=unit._word("",Vector3(0,1.50,-.42),.088,Color("e8f3cd"),0,self);note.outline_size=6
	var a:=Shaper.quick()
	a.box(-.16,0,-.20,.16,.035,.20,Shaper.WOOD,Color("6e8174"))
	for i in 4:a.box(-.12,.036,-.15+i*.07,.12,.041,-.139+i*.07,Shaper.PLAIN,Color("f1eddc"))
	document=a.build("已经核对的实体交班册");add_child(document);document.position=Vector3(1.72,.88,-.26);document.hide()
	reset()
func reset()->void:
	phase=0;snapshot.clear();audit_day=-1
	if document:document.hide()
	if note:note.text=""
func _allowed()->bool:
	if not unit.world or not unit.player or not unit.world.in_city or not unit.boss_in():return false
	if unit.player.baby or not unit.player.can_drive or unit.player.riding or unit.player.flying or unit.post.duty or unit.post.trying or unit.post.piece:return false
	if unit.global_position.distance_to(unit.player.global_position)>5:return false
	var another=unit.world.city.at_work() if unit.world.city else null
	if another and another!=unit:return false
	return unit.owned() or (unit.id==3 and unit.post.row().on)
func _read()->Array:
	if unit.owned():
		var r:Dictionary=unit._shop
		return [r.stock,r.sales,r.spent,r.balance,r.price,r.get("personal_sales",0)]
	unit.player.life.sync_shops(unit.world.day_night)
	var r:Dictionary=unit.player.life.data.shops.stores.x01
	return [Retail.ordinary(r,unit.player.life),r.stock.get("零食",0),r.stock.get("洗漱包",0),r.sales,r.supply,r.cash,int(r.get("chain_stock",{}).get("milk_box",0)) if Retail.market(unit.player.life) else 0]
func _inventory(a:Array)->String:
	return "实际余货 %d件 · ¥%d/件"%[a[0],a[4]] if unit.owned() else "饮料%d · 牛奶%d · 零食%d · 日用%d"%[a[0],a[6],a[1],a[2]]
func _cash(a:Array)->String:
	return "已售 ¥%d · 支出 ¥%d · 柜台待结 ¥%d"%[a[1],a[2],a[3]] if unit.owned() else "营业额 ¥%d · 进货 ¥%d · 店款 ¥%d"%[a[3],a[4],a[5]]
func _press(i:int)->void:
	if not _allowed():unit.post.say("请在营业时间先结束手里的工作，已录用店员或实际店主才能复核。");return
	if i==0:
		snapshot=_read();audit_day=unit.post.today();phase=1;document.hide()
		note.text=_inventory(snapshot)+" · 去流水位"
		unit.post.say(note.text)
		return
	if phase!=i or audit_day!=unit.post.today():unit.post.say("先在库存位实盘，再核对流水。");return
	var live:=_read()
	if live!=snapshot:
		reset();unit.post.say("营业流水刚有变动，重新盘点，不能签旧数字。");return
	if i==1:
		phase=2;note.text=_cash(live)+" · 去签核位";unit.post.say(note.text);return
	phase=0;document.show()
	var life=unit.player.life
	var d:int=unit.post.today()
	var changed:=actual(unit,"值班复核","当日盘点")
	if unit.owned():audit_owned(life,String(unit.name),unit._shop,d)
	var advanced:=confirm(life,String(unit.name),unit._shop,d,unit.post.row().on)
	# 店长在实际交班发现空缺才核发原物流系统补货订单，不直接上货。
	var ordered:=false
	if not unit.owned() and unit.id==3 and Progress.row(life,ROLE).rank>=1:
		ordered=Shop.order_goods(life.data.shops,"x01",.75,d*24+floori(unit.world.day_night.hour))
	note.text="真实交班已确认 · "+Progress.rank_name(life,ROLE)
	unit.post.say(note.text+(" · 晋升成功" if advanced else (" · 本日已记录" if not changed else ""))+(" · 已按实际短缺下单，等待原物流" if ordered else "")+"\n"+Progress.status(life,ROLE),7)
func tick()->void:
	if not _allowed():
		if phase>0:reset()
		for h in steps:h.collision_layer=0
		return
	for h in steps:h.collision_layer=2
	if phase==0 and not document.visible:note.text=Progress.rank_name(unit.player.life,ROLE)+" · 实际盘点 / 流水 / 签核"
