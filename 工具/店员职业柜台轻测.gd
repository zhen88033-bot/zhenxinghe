extends SceneTree
const Unit:=preload("res://脚本/批零.gd")
const P:=preload("res://脚本/代表职业账.gd")
class UI:
	func say(_t:String,_s:float=4):pass
var p:Player
var u
var n:=0
var f:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1
	print("通过 " if ok else "失败 ",msg)
	if not ok:f+=1
func hit(sp:StaticBody3D)->bool:
	var q:Vector3=u.to_local(sp.global_position)
	p.global_position=u.to_global(Vector3(q.x,.22,q.z+1.15))
	for i in 3:await physics_frame
	var v:Vector3=(sp.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	for i in 3:await physics_frame
	p._find_target()
	if p.target!=sp:
		print("瞄准 ",sp.prompt()," 实际 ",p.target.prompt() if p.target and p.target.has_method("prompt") else "空"," 碰撞 ",p.ray.get_collider())
		return false
	sp.use()
	return true
func run()->void:
	p=preload("res://场景/玩家.tscn").instantiate();root.add_child(p);p.set_physics_process(false)
	var t:=Travel.new();t.player=p;t.in_city=true
	var clock:=DayNight.new();clock.date=DayNight.day_of(2026,10,18);clock.hour=12;t.day_night=clock
	u=Unit.new();u.id=3;u.name="星华便利夜柜";u.boss="小徐";u.shift=Vector2(0,24);root.add_child(u)
	u.world=t;u.player=p;u.hud=UI.new();u.post.link(u,"夜班店员",t,u.hud)
	u.set_physics_process(false);u.add_child(u.post);u.post.set_physics_process(false);u.build();u.chief.actor.position=u.chief.at
	u.post.row(true).on=true;u.post.row(true).last=u.post.today()
	p.life.data.cash=1000;p.global_position=Vector3(0,.25,2)
	await physics_frame
	u.career_counter.tick()
	var a=u.career_counter
	check(a.steps.size()==3 and a.steps[0].collision_layer==2,"真实柜台三处可达交班位")
	check(await hit(a.steps[2]),"未盘直接签核实体")
	check(P.row(p.life,"店员").counts.get("值班复核",0)==0,"无前序不得记账")
	check(await hit(a.steps[0]) and a.phase==1,"实际库存盘点")
	check(await hit(a.steps[1]) and a.phase==2,"实际营业流水复核")
	check(await hit(a.steps[2]) and a.document.visible,"实际交班册显形")
	check(P.row(p.life,"店员").counts.get("值班复核",0)==1,"一次日店证据")
	for sp in a.steps:check(await hit(sp),"真实重复交班操作")
	check(P.row(p.life,"店员").counts.get("值班复核",0)==1,"重复不计")
	check(await hit(a.steps[0]),"可随时发起新核对")
	p.global_position=Vector3(0,.25,12);a.tick()
	check(a.phase==0 and not p.locked,"离开取消未签核且不锁")
	p.global_position=Vector3(0,.25,2)
	a.tick()
	var b=u.business
	b.day=u.post.today();b.open_request()
	u.post._start(b.new_job(false));a.tick()
	var r:Dictionary=p.life.data.shops.stores.x01
	var sales:int=r.sales;var stock:int=r.stock["饮料"]
	for i in [0,1,2,3]:check(await hit(b.spots[i]),"公柜实际篮单操作")
	var remain:int=b.change_due()
	while remain>0:
		var i:=2 if remain>=5 else 1 if remain>=2 else 0
		check(await hit(b.spots[i]),"实物找零")
		remain-=[1,2,5][i]
	check(await hit(b.spots[3]),"公柜实际结算")
	check(r.stock["饮料"]==stock-1 and r.sales==sales+14,"公柜真实库存/营业额")
	check(P.row(p.life,"店员").counts.get("收银",0)==1 and P.row(p.life,"店员").counts.get("接待",0)==1,"本人真实服务证据")
	u._buy(0);u._manage(0)
	b.open_request()
	u.post._start(b.new_job(true));a.tick()
	for i in [0,1,2,3]:check(await hit(b.spots[i]),"店主实物扫描")
	remain=b.change_due()
	while remain>0:
		var i:=2 if remain>=5 else 1 if remain>=2 else 0
		check(await hit(b.spots[i]),"店主自营配币")
		remain-=[1,2,5][i]
	check(await hit(b.spots[3]),"店主篮单交货")
	check(u._shop.stock==3 and u._shop.sales==27 and u._shop.personal_sales==3,"真实三件亲售一次")
	print("店员实体轻测 ",n," 项；失败 ",f)
	quit(1 if f else 0)
