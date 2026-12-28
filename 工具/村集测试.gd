extends SceneTree
const Npc:=preload("res://脚本/NPC人生接入.gd")
const NPCBook:=preload("res://脚本/NPC人生账.gd")
const Market:=preload("res://脚本/村集账.gd")
const Stall:=preload("res://脚本/村集.gd")
const FarmBook:=preload("res://脚本/农场账.gd")
const Supply:=preload("res://脚本/供货链账.gd")
var p:Player
var n:=0
var fails:=0
var monday:=20000
class Farm:
	var player:Player
	var day:DayNight
	var world={"in_city":false}
	var hand:Dictionary={}
	func ready_hands()->bool:return true
	func empty()->bool:return hand.is_empty()
	func book()->Dictionary:return FarmBook.book(player.life)
	func reload(_q:Dictionary)->void:pass
	func say(_s:String,_sec:float=3.5)->void:pass
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1
	print("通过 " if ok else "失败 ",msg)
	if not ok:fails+=1
func hit(sp:Node3D)->bool:
	var at:Vector3=sp.get_child(0).global_position
	p.global_position=at+Vector3(0,-1.0,1.1)
	for i in 3:await physics_frame
	var d:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 3:await physics_frame
	p._find_target()
	if p.target!=sp:
		print("准星实际命中 ",p.target," 目标 ",sp)
		return false
	p.target.use()
	return true
func run()->void:
	while Market.weekday(monday)!=1:monday+=1
	p=preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p);p.set_physics_process(false)
	p.life.data.enabled=true;p.life.data.cash=50;p.life.data.pantry={}
	var f:=Farm.new()
	f.player=p;f.day=DayNight.new();f.day.date=monday;f.day.hour=9;f.day.weather_mode=2
	var market:=Stall.new()
	root.add_child(market);market.setup(f);market.set_process(false)
	check(market.active and market.scale_spot.collision_layer==2,"周一上午开集")
	check(Market.row(f.book(),monday).stock.is_empty(),"开张无凭空的菜")
	var q:Dictionary={"what":"番茄","n":3,"at":"手","pos":Vector3.ZERO}
	f.book().baskets.append(q);f.hand={"q":q}
	var before:int=p.life.data.cash
	check(await hit(market.scale_spot),"实际准星称货")
	check(q.n==3 and p.life.data.cash==before,"称货未确认不扣")
	check(await hit(market.cancel),"实际准星取消")
	check(q.n==3 and p.life.data.cash==before,"取消不扣库存现金")
	check(Npc.get_(p.life,Stall.VENDOR_ID).is_empty(),"仅称重取消不造记忆")
	check(await hit(market.scale_spot) and await hit(market.confirm),"实际准星称货确认")
	var profile:=Npc.get_(p.life,Stall.VENDOR_ID)
	var player_id:=Npc.player_id(p.life)
	var impression:=NPCBook.impression(profile,player_id) if not profile.is_empty() else {}
	check(market.vendor.get_meta("npc_id")==Stall.VENDOR_ID and profile.get("name")=="张婶" and profile.get("sex")=="女" and NPCBook.age_at(profile,monday)==53,"真实演员与固定NPC身份一致")
	check(Stall.VENDOR_GROUP in profile.get("groups",[]) and profile.get("home","")=="" and profile.get("links",{}).is_empty(),"真实经营组，无虚构住所亲属")
	check(profile.get("income",-1)==0 and profile.get("savings",-1)==0,"不复制摊位款或虚构日薪")
	check(impression.get("memory",[]).size()==1 and impression.memory[0].detail.contains("卖给张婶一份番茄"),"实际成功售出才记录具体交往记忆")
	var price:=Market.offer("番茄")
	check(q.n==2 and p.life.data.cash==before+price,"原筐单份减、玩家货款一次")
	var r:=Market.row(f.book(),monday)
	check(r.stock["番茄"]==1 and r.cash==Market.CASH_START-price,"摊主单份库存增、现金减")
	market.confirm.use()
	check(q.n==2 and r.acquired==1,"重复确认拒绝")
	f.hand={}
	check(await hit(market.spots[3]),"可选真实售出的番茄")
	check(await hit(market.confirm),"实际付款台购买")
	check(p.life.data.pantry["番茄"].liang==FarmBook.GOODS["番茄"][0] and p.life.data.cash==before-1 and r.stock.is_empty(),"货钱总量和家庭菜篮一致")
	check(Market.valid(r) and FarmBook.valid(f.book()) and Supply.data(p.life,false).is_empty(),"独立账守恒、存档合法、无工业库存")
	var after:=NPCBook.impression(profile,player_id)
	check(after.memory.size()==1 and after.familiarity==impression.familiarity and after.roles.is_empty(),"同日买卖不重复刷印象或建立虚构关系")
	check(profile.savings==0 and profile.income==0 and NPCBook.validate(Npc.book(p.life,false)),"交易后NPC和摊位账独立且合法")
	f.hand={"q":q}
	check(not Market.sell(p.life,f.book(),{"what":"番茄","n":1,"at":"手"},monday,9,2),"非真实在账筐不得卖")
	q.at="地"
	check(not Market.sell(p.life,f.book(),q,monday,9,2),"在地筐不得隔空卖")
	q.at="手"
	check(await hit(market.scale_spot),"再次准备交易")
	q.what="土豆"
	check(await hit(market.confirm) and q.n==2 and r.acquired==1,"称后换菜不能结旧单")
	q.what="番茄"
	check(await hit(market.scale_spot),"重新称同一筐")
	p.global_position=Vector3(100,0,100);market._process(.1)
	check(market.selected=="" and q.n==2,"自由离开清空未确认")
	f.day.weather_mode=3;market.refresh()
	check(not market.active and market.confirm.collision_layer==0,"雷雨收摊")
	check(not Market.sell(p.life,f.book(),q,monday,9,3),"恶劣天气交易拒绝")
	f.day.weather_mode=2;f.day.hour=12;market.refresh()
	check(not market.active,"中午收摊")
	f.day.date=monday+1;f.day.hour=9;market.refresh()
	check(not market.active,"非周一不开")
	check(not Market.buy(p.life,f.book(),"番茄",monday,9,2),"无货拒绝购买")
	f.day.date=monday;market.refresh()
	check(Market.sell(p.life,f.book(),q,monday,9,2),"实际第二份入摊")
	var before_spoil:int=r.spoiled
	Market.row(f.book(),monday+7)
	check(r.stock.is_empty() and r.spoiled==before_spoil+1 and Market.valid(r),"隔周剩菜处理，不生成新库存")
	check(not Market.sell(p.life,f.book(),q,monday,9,2),"倒拨时钟不能复活旧周集")
	f.day.date=monday+7
	market.refresh()
	check(await hit(market.scale_spot) and await hit(market.confirm),"下次周集实际新交易")
	var saved:=Npc.get_(p.life,Stall.VENDOR_ID)
	check(is_same(saved,profile) and Npc.book(p.life,false).people.size()==1,"固定摊主不重复注册")
	check(NPCBook.impression(saved,player_id).memory.size()==2 and saved.savings==0 and saved.income==0,"下周真实新回忆，个人现金无变动")
	print("村集测试 ",n," 项，失败 ",fails)
	f.day.free()
	quit(1 if fails else 0)
