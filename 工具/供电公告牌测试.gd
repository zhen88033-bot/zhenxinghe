extends SceneTree
const Supply := preload("res://脚本/供货链账.gd")
var ui
var p: Player
var grid
var svc
var failed:=0
var passed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	print("通过 " if ok else "没过 ",title)
	if ok:passed+=1
	else:failed+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func aim(at:Vector3)->void:
	var d:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func walk(at:Vector3)->bool:
	for i in 60*15:
		var v:Vector3=svc.to_global(at)-p.global_position
		if Vector2(v.x,v.z).length()<.35:p.touch_keys.erase(KEY_W);await frames(5);return true
		p.look_to(atan2(-v.x,-v.z),0);p.touch_keys[KEY_W]=1.0
		await physics_frame
	p.touch_keys.erase(KEY_W)
	return false
func press(spot:StaticBody3D)->bool:
	aim(spot.get_child(0).global_position)
	await frames(5)
	if p.target!=spot:
		print("目标不符 ",spot.prompt()," / ",p.target.prompt() if p.target else "空")
		return false
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_E;e.pressed=true;root.push_input(e,true)
	await frames(5)
	return true
func prepare()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,11,20)
	ui.day_night.hour=10.0
	ui.travel.arrange(true)
	p.life.data.enabled=false
	grid=ui.travel.city.units.filter(func(u):return u.name=="城南供电所")[0]
	p.global_position=grid.to_global(Vector3(-10.5,.4,-2.5))
	await frames(20)
	grid.finish_now()
	await frames(20)
	svc=grid.display_service
func run()->void:
	await prepare()
	var cash:int=p.life.data.cash
	check(is_instance_valid(svc) and svc.damaged.visible and not svc.replaced.visible,"原始故障牌和实物备件柜存在")
	check(await walk(Vector3(0,0,1.05)),"实际步行到备件柜前")
	check(await press(svc.take_spot),"缺货时真按E查询")
	check(svc.requested and not svc.carry.held and svc.stock()==0,"缺货登记不造箱")
	var now:int=svc.now()
	check(Supply.deposit(p.life,"c9","display",2,"d3-test-production",now),"测试夹具实际源批次")
	var a:=Supply.reserve(p.life,"display_out",2,"d3-test-c9-hub",now)
	check(a>0 and Supply.loaded(p.life,a) and Supply.depart(p.life,a,now,now) and Supply.arrive(p.life,a,"hub",now,true) and Supply.accept(p.life,a,"hub",now),"测试运输中间仓验收")
	var b:=Supply.reserve(p.life,"display_notice",2,"d3-test-hub-d3",now)
	check(b>0 and Supply.loaded(p.life,b) and Supply.depart(p.life,b,now,now) and Supply.arrive(p.life,b,"d3",now,true),"测试运输到达D3未验收")
	check(svc.stock()==0,"到站未验收仍无库存")
	check(Supply.accept(p.life,b,"d3",now) and not Supply.accept(p.life,b,"d3",now),"真实签收一次")
	await frames(30)
	check(svc.stock()==2 and svc.cartons[0].visible and svc.cartons[1].visible,"已签收2箱显示实体")
	check(await press(svc.take_spot) and not svc.carry.held.is_empty(),"真E领取实物")
	check(svc.stock()==2 and not svc.cartons[1].visible,"领取预留但不提前扣除")
	svc.cancel()
	check(not svc.carry.held and svc.stock()==2,"放弃归还不销库存")
	check(await press(svc.take_spot) and not svc.carry.held.is_empty(),"重新领取")
	check(await walk(Vector3(-7.5,0,1.05)),"抱箱沿公共路步行到公告")
	check(await press(svc.install_spot),"实际E确认公告牌")
	check(svc.stock()==1 and svc.done() and svc.replaced.visible and not svc.damaged.visible,"真正更换一次、消耗一箱、实体变化")
	check(await press(svc.install_spot) and svc.stock()==1,"重复交验不扣箱")
	check(p.life.data.cash==cash,"未重复发工资")
	svc.reset()
	check(svc.done() and svc.replaced.visible and svc.stock()==1,"复位/读档恢复今日公告状态")
	ui.day_night.date+=1
	await frames(25)
	check(svc.damaged.visible and not svc.done(),"次日独立公告需求")
	check(await walk(Vector3(-4,0,4.5)),"玩家自由离开NPC通道")
	var seen_box:=false
	var walked:=false
	for i in 60*40:
		await physics_frame
		if svc.npc_held and svc.actor_carton.visible:seen_box=true
		if svc.actor.position.distance_to(svc.HOME)>2:walked=true
		if svc.done():break
	check(seen_box and walked,"NPC实际拿箱并步行")
	check(svc.done() and svc.replaced.visible and svc.stock()==0,"NPC完成验收消耗第二箱")
	check(Supply.totals(p.life,"d3","display").used==2 and Supply.totals(p.life,"d3","display").accepted==2,"签收消耗数量闭环")
	check(p.life.data.cash==cash and Supply.valid(Supply.data(p.life)),"旧现金不变、统一存档有效")
	print("D3公告供货专项通过 ",passed," 项，失败 ",failed)
	quit(mini(failed,1))
