extends SceneTree
## 实际主场景测试：走进航站楼、真实 E 键办理、走廊桥、机舱内步行、真实往返、走出、存档。
const Book:=preload("res://脚本/机场票账.gd")
const Art:=preload("res://脚本/机场建筑.gd")
var ui
var p: Player
var travel: Travel
var service
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,title:String)->void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed+=1
func frames(n:int)->void:
	for i in n: await physics_frame
func until(pred:Callable,sec:float)->bool:
	for i in int(sec*60):
		if pred.call(): return true
		await physics_frame
	return pred.call()
func put(at:Vector3)->void:
	p.velocity=Vector3.ZERO
	p.global_position=at
	await frames(8)
func aim(at:Vector3)->void:
	var d:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func use(spot:StaticBody3D)->bool:
	aim(spot.get_child(0).global_position)
	await frames(4)
	if p.target!=spot:
		print("未命中 ",spot.prompt()," 实际 ",p.target.prompt() if p.target else "空"," 人在 ",service.to_local(p.global_position).snappedf(.1))
		return false
	var k:=InputEventKey.new();k.physical_keycode=KEY_E;k.pressed=true;root.push_input(k,true)
	await frames(4)
	return true
func walk(target:Vector3,sec:=20.0,body:Node3D=null)->bool:
	if body==null: body=service
	for i in int(sec*60):
		var to:=body.to_global(target)
		var delta:=to-p.global_position
		if Vector2(delta.x,delta.z).length()<.32:
			p.touch_keys.erase(KEY_W)
			await frames(10)
			return true
		p.look_to(atan2(-delta.x,-delta.z),0.0)
		p.touch_keys[KEY_W]=1.0
		await physics_frame
	p.touch_keys.erase(KEY_W)
	await frames(6)
	print("步行未达 ",target," 实际 ",body.to_local(p.global_position).snappedf(.1))
	return false
func travel_to(target:Vector3,sec:=20.0)->void:
	if not await walk(target,sec):
		check(false,"真实步行可达 "+str(target))
		await put(service.to_global(target+Vector3.UP*.4))
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	travel=ui.travel
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,18)
	ui.day_night.hour=10.5
	ui.day_night.climate=Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled=false
	service=ui.transport.airport_service
	if not is_instance_valid(service): check(false,"场景内安装机场旅客系统");quit(1);return
	check(service.is_in_group("passenger_transit"),"共享安全存档组已登记")
	check(service.safe_saved_position()==null,"未进入机舱不替换存档位置")
	check(ui.transport.models.find_child("待引导客机",true,false)!=null,"G 旧引导客机仍在原场区")
	check(Book.valid({}) and Book.valid(Book.fresh()),"旧档无票账和空票有效")
	var bad:=Book.fresh();bad.paid=5
	check(not Book.valid(bad),"错误票额不通过校验")
	await put(service.to_global(Vector3(0,.4,5)))
	await frames(15)
	check(await walk(Vector3(0,.12,-11.5),19),"从机场外真实走进开放航站楼")
	check(not p.locked and not ui.transport.riding,"大厅不锁角色或切镜头")
	check(service.people.size()==3,"实际自主旅客已加载")
	# 未购票先去值机，必须拒绝。
	await travel_to(Vector3(-9,.12,-12.6))
	await travel_to(Vector3(-10,.12,-21.8))
	await travel_to(Vector3(-17,.12,-22.35))
	check(await use(service.check_spot),"实际对准值机台按 E")
	check(service.row(false).state==Book.NONE,"无票不能直接值机")
	await travel_to(Vector3(-10,.12,-21.7))
	await travel_to(Vector3(-10,.12,-13.8))
	await travel_to(Vector3(-17.8,.12,-13.93))
	p.life.data.cash=0
	check(await use(service.ticket_spot),"实体售票按 E")
	check(service.row(false).state==Book.NONE and p.life.data.cash==0,"余额不足不出票")
	p.life.data.cash=60
	check(await use(service.ticket_spot),"购买一张游戏同址往返票")
	check(service.row().state==Book.BOUGHT and p.life.data.cash==60-Book.FARE,"票据真实扣款一次")
	check(await use(service.ticket_spot),"重复看票不会扣钱")
	check(p.life.data.cash==60-Book.FARE,"重复购票防重")
	await travel_to(Vector3(-15.4,.12,-13.9))
	check(await use(service.refund_spot),"实体退票柜台")
	check(service.row().state==Book.NONE and p.life.data.cash==60,"未乘机全额退票")
	await travel_to(Vector3(-17.8,.12,-13.93))
	check(await use(service.ticket_spot),"退票后可重新购票")
	await travel_to(Vector3(-10,.12,-13.8))
	await travel_to(Vector3(-10,.12,-21.8))
	await travel_to(Vector3(-17,.12,-22.35))
	check(await use(service.check_spot),"真走到值机柜台领取登机牌")
	check(service.row().state==Book.CHECKED and service.row().seat>=0,"登机牌及真实编号座位")
	# 从公共候机区走向登机口，未经核验的实体门禁确实挡路。
	await travel_to(Vector3(-10,.12,-21.7))
	await travel_to(Vector3(22.7,.12,Art.WALK_Z),25)
	check(not await walk(Vector3(26.3,.12,Art.WALK_Z),3),"未核验不能直接穿实体登机门")
	await travel_to(Vector3(23.8,.12,-23.80),5)
	check(await use(service.gate_spot),"在 A01 真实核验登机牌")
	check(service.gate_passed and service.gate.collision_layer==0,"实体门禁开放")
	await travel_to(Vector3(27,.12,Art.WALK_Z),10)
	check(await walk(Vector3(72.7,.26,Art.WALK_Z),34),"实际通行廊桥、步行进实体客舱")
	await frames(10)
	check(service.aboard and service.phase=="起航准备" and service.row().state==Book.BOARDED,"进客舱才进入登机等待")
	check(service.safe_saved_position()==service.SAFE,"客舱存档落点为合法城市入口")
	check(not p.locked and not p.flying and p.cam.current,"进入客舱不切断玩家操作")
	# 可以反悔原路退出，不损失票或重复费用。
	check(await walk(Vector3(70.9,.26,Art.WALK_Z),6),"出发前从实际舱门退出廊桥")
	check(not service.aboard and service.phase=="等待登机" and service.row().state==Book.CHECKED,"自由退回候机，票仍有效")
	check(await walk(Vector3(72.7,.26,Art.WALK_Z),8),"再次真实登机")
	check(service.aboard and p.life.data.cash==60-Book.FARE,"重登机不重复付款")
	check(await walk(Vector3(0,0,0),7,service.cabin),"客舱内沿门到实际中央通道")
	var seat:int=service.row().seat
	var seat_at:Vector3=service.cabin.seats[seat]
	check(await walk(Vector3(0,0,seat_at.z-.15),11,service.cabin),"沿通道走向实际座位")
	check(await use(service.cabin.seat_spots[seat]),"实际对准自己的座位按 E")
	check(service.seat_now==seat and p.shop_seated,"座位可选且可站起")
	check(await walk(Vector3(0,0,seat_at.z-.60),5,service.cabin),"从座位自由起身进入通道")
	check(service.seat_now<0 and not p.shop_seated,"走开恢复站立")
	var waited:=await until(func():return service.phase=="观光中",30)
	check(waited,"登机倒计时后自动实际离开机坪")
	if not waited: quit(1);return
	check(service.takeoffs==1 and service.cabin.door.collision_layer==1,"航班移动中舱门闭合")
	check(service.row().state==Book.BOARDED and service.aboard,"航行中尚未计到达")
	var before:Vector3=service.cabin.position
	var inside_before:Vector3=service.cabin.to_local(p.global_position)
	var goal:=Vector3(0,0,5.5 if inside_before.z<1 else -5.5)
	check(await walk(goal,12,service.cabin),"移动中的客舱仍可实际走动")
	check(service.cabin.position.distance_to(before)>30 and service.cabin.contains(p.global_position,.3),"世界中的真实客机移动与角色相对坐标同步")
	check(not p.locked and travel.in_city and p.cam.current,"旅途中玩家保持正常镜头及开放世界")
	check(service.people.any(func(n):return n.phase in ["坐下","找座位"]),"自主旅客完成候机登机并进入实体舱内")
	check(await until(func():return service.phase=="同址到达",55),"实际观光环线回到同一机场")
	check(service.cabin.position.distance_to(Art.DOCK)<.04 and service.cabin.door.collision_layer==0,"正确回到原廊桥，舱门开放")
	check(service.row().state==Book.ARRIVED and service.row().completed==1 and service.arrivals==1,"只在真实到达时记一次旅行")
	check(p.life.data.cash==60-Book.FARE and service.aboard,"返程不另收费且不强制弹出角色")
	check(await walk(Vector3(0,0,0),12,service.cabin),"到达后自由走回舱门")
	check(await walk(Vector3(70.9,.26,Art.WALK_Z),8),"真实下机返回廊桥")
	check(not service.aboard and service.safe_saved_position()==null,"离开客舱恢复原存档策略")
	check(await walk(Vector3(29.0,.12,Art.WALK_Z),33),"沿原廊桥真走回航站楼")
	await travel_to(Vector3(29,.12,-24.42),4)
	check(await use(service.arrival_spot),"实际到达回执台")
	check(service.row().completed==1,"领取回执不多记航次")
	# 读档时未完成登机票恢复为可再次核验，不丢款或多记航次。安全位置由共享钩子实际接回。
	var r:Dictionary=service.row();r.state=Book.BOARDED;r.service=service.service_id();r.seat=5;r.paid=Book.FARE
	var paid_before:int=p.life.data.cash
	p.life.restore({"life":p.life.data.duplicate(true)})
	await frames(5)
	check(service.row().state==Book.CHECKED and service.row().completed==1,"读档保留已完成次数，未完票返回已值机")
	check(p.life.data.cash==paid_before and not service.aboard and not p.locked and Book.valid(service.row()),"读档后不重复扣款或锁玩家")
	check(service.cabin.position==Art.DOCK,"读档客机恢复到实际廊桥")
	print("机场乘客系统失败数 ",failed)
	quit(0 if failed==0 else 1)
