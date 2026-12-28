extends SceneTree
const P:=preload("res://脚本/代表职业账.gd")
const E:=preload("res://脚本/店铺经营.gd")
const C:=preload("res://脚本/店员职业.gd")
var p:Player
var ui
var u
var failed:=0
var total:=0
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,title:String)->void:
	total+=1
	print("通过 " if ok else "失败 ",title)
	if not ok:failed+=1
func aim(at:Vector3)->void:
	var v:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
func hit(sp:StaticBody3D,range_:=1.15)->bool:
	var q:Vector3=u.to_local(sp.global_position)
	p.velocity=Vector3.ZERO;p.global_position=u.to_global(Vector3(q.x,.22,q.z+range_))
	await frames(5);aim(sp.get_child(0).global_position);await frames(5)
	if p.target!=sp:
		print("误命中 ",p.target.prompt() if p.target and p.target.has_method("prompt") else "空"," / ",sp.prompt())
		return false
	var k:=InputEventKey.new();k.physical_keycode=KEY_E;k.pressed=true;root.push_input(k,true)
	await frames(4)
	return true
func audit()->void:
	for sp in u.career_counter.steps:check(await hit(sp),"交班实体射线 "+sp.prompt())
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	ui=current_scene.get_node("界面");p=ui.player
	ui.day_night.running=false;ui.day_night.date=DayNight.day_of(2026,10,18);ui.day_night.hour=12
	ui.travel.arrange(true);p.life.data.enabled=false;p.life.data.cash=1000
	await frames(30)
	var shops=ui.travel.city.units.filter(func(a):return a.trade=="批零")
	u=shops.filter(func(a):return a.id==3)[0]
	p.global_position=u.to_global(Vector3(0,.3,2.5));await frames(30)
	u.post.reset();u.post.row(true).on=true;u.post.row(true).last=u.post.today()
	u.post.locker();u.post._next=0
	var b=u.business;b.day=u.post.today();b.passed=0;b.open_request()
	var r:Dictionary=p.life.data.shops.stores.x01
	var before:int=r.sales;var qty:int=r.stock["饮料"];var cash:int=p.life.data.cash
	check(await hit(b.sign),"F3实体接客牌")
	check(b.job!=null,"玩家接真实顾客篮单")
	for i in [0,1,2,3]:check(await hit(b.spots[i]),"实际逐件扫码与核销")
	var remain:int=b.change_due()
	while remain>0:
		var k:=2 if remain>=5 else 1 if remain>=2 else 0
		check(await hit(b.spots[k]),"真实配找零钱")
		remain-=[1,2,5][k]
	check(await hit(b.spots[3]),"完成实际交易")
	check(b.job==null and r.sales==before+14 and r.stock["饮料"]==qty-1 and p.life.data.cash==cash,"真实公店货/账守恒、玩家现金不凭空增")
	var rr:=P.row(p.life,"店员")
	check(rr.counts.get("收银",0)==1 and rr.counts.get("接待",0)==1,"一次本人扫码顾客证据")
	u.post.leave()
	p.global_position=u.to_global(Vector3(0,.25,2.0));await frames(32)
	# 确认同一日签核重复不新增证据。
	await audit()
	check(u.career_counter.document.visible and rr.counts.get("值班复核",0)==1,"三实体签核留下实物交班册")
	await audit()
	check(rr.counts.get("值班复核",0)==1,"重复当天不记第二次")
	# 原有实体签约不改金额；故意不升职，玩家仍按原游戏买店。
	before=p.life.data.cash
	u._buy(0)
	check(u.owned() and p.life.data.cash==before-u.Ledger.COST and rr.counts.get("开店",0)==1,"真实原产权与现金")
	u._manage(0);check(u._shop.stock==6,"原实际进货六件")
	var old:int=u._shop.sales
	b.open_request()
	await frames(4)
	check(await hit(b.sign),"店主实体接篮单")
	for i in [0,1,2,3]:check(await hit(b.spots[i]),"店主按实价扫码")
	remain=b.change_due()
	while remain>0:
		var k:=2 if remain>=5 else 1 if remain>=2 else 0
		check(await hit(b.spots[k]),"店主正确配币")
		remain-=[1,2,5][k]
	check(await hit(b.spots[3]),"店主完成真实篮单")
	check(u._shop.stock==3 and u._shop.sales==old+3*u._shop.price and u._shop.personal_sales==3,"本人实际三件库存及营业额")
	check(u._shop.get("staff_live",0)==0,"亲售不冒充NPC销量")
	await frames(28);await audit()
	check(u._shop.get("career_audit_day",-1)==u.post.today(),"现场审计真实资产")
	p.global_position=u.to_global(Vector3(0,.2,12));await frames(32)
	check(u.career_counter.phase==0 and not p.locked,"自由离开不锁定玩家")
	print("店员职业实景 ",total," 项；失败 ",failed)
	quit(1 if failed else 0)
