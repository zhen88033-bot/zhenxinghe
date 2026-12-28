extends "res://工具/物流测试.gd"
const Review := preload("res://脚本/物流复核.gd")
func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2); return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.day_night.hour = 10.2
	travel.arrange(true)
	f = ui.freight
	f.auto = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	var d = f.depot
	var review = d.review
	review.timer = 999.0
	await frames(10)
	var i: int = 0
	var q: Dictionary = review.rack[i]
	var to: int = q.to
	var slot: Vector3 = q.node.position
	await put(d,Vector3(slot.x,.19,-38.62))
	check(await use("拿异常件"),"异常台实体包裹可按 E 领取")
	check(review.player_slot()==i and q.state=="玩家" and not q.node.visible,"玩家独占一个真实件")
	var cash: int = p.life.data.cash
	var count: int = f.book.sorted
	await put(d,d.bin_at(to)+Vector3(0,.05,1.7))
	check(await use("笼车"),"未扫码时实体笼车仍可尝试")
	check(review.player_slot()==i and f.book.sorted==count and p.life.data.cash==cash,"未经复核不允许归档，不发钱")
	await put(d,Vector3(Review.SCAN.x,.19,-38.70))
	check(await use("扫码核对"),"实景扫码台可核对应有地址")
	check(f.carry.held.get("verified",false) and f.carry.held.tag==d.BINS[to],"读数与手中实物标签变更")
	await put(d,d.bin_at((to+1)%4)+Vector3(0,.05,1.7))
	check(await use("笼车"),"可尝试错误笼车")
	check(review.player_slot()==i and p.life.data.cash==cash,"地址错误不结算")
	await put(d,d.bin_at(to)+Vector3(0,.05,1.7))
	check(await use("笼车"),"核对后送到正确实体笼车")
	check(q.state=="空" and f.carry.held.is_empty() and f.book.sorted==count+1 and p.life.data.cash==cash+d.PAY,"真实包裹唯一结算")
	var npc_before: int = review.count_npc
	review.timer = 0
	await put(d,Vector3(14.5,.2,-31.5))
	check(await until(func(): return review.npc_slot>=0,4),"无人干预工友自主领取遗漏件")
	check(review.rack[review.npc_slot].state=="工友","同一异常件不能被玩家再领")
	check(await until(func(): return review.state=="核对面单",12),"工友走向实体扫码台来核对")
	var pos: Vector3 = review.worker.position
	check(await until(func(): return review.count_npc>npc_before,35),"工友抱着复核件实际送笼车")
	check(review.worker.position.distance_to(pos)>1 and p.life.data.cash==cash+d.PAY,"工友移动，自己完成不发玩家工资")
	review.add(2)
	var j := -1
	for k in review.rack.size(): if review.rack[k].state=="待核": j=k; break
	if j>=0:
		var v: Vector3 = review.rack[j].node.position
		await put(d,Vector3(v.x,.19,-38.6))
		check(await use("拿异常件"),"再次领取复核包")
		await put(d,Vector3(0,.3,90))
		check(review.rack[j].state=="待核" and f.carry.held.is_empty(),"离园归还，不凭空销毁、不重复计件")
	else: check(false,"存在待核件")
	var a = travel.city.get_node("枕川站搭手")
	a.served = 1
	a.reset()
	await put(a,Vector3(.1,.18,1.7))
	check(await use("接过旅客车票"),"铁路实景接次日票")
	await put(a,Vector3(-1,.18,1.25))
	check(await use("刷票"),"实景刷票核查日期")
	check(a.state==4 and a.ticket_bad,"次日票拒绝放行")
	a.pick()
	check(f.carry.held.is_empty(),"未放行旅客的行李不能进入托运")
	var before: int = p.life.data.cash
	await put(a,Vector3(3.3,.18,-1.1))
	check(await use("问询台"),"走到实际问询点而非按菜单")
	check(a.state==99 and p.life.data.cash==before+7,"只发引导问询的报酬")
	var start: Vector3 = a.guest.position
	await put(a,Vector3(3.5,.18,2.0))
	check(await until(func(): return a.guest.position.distance_to(start)>1.0,5),"旅客自行走向真实问询窗口")
	check(a.guest.visible,"已交接仍看得到 NPC 行为")
	# 仓库实际库存回压不发生无限重叠；可在当前真实场景中直接检查队尾。
	while review.add(0): pass
	check(not review.add(1),"异常台固定三格，满时拒绝新件")
	var m = ui.phone.city.crews["搬家工"]
	var job = m.next_piece()
	job.homes = [{at=Vector2(-448,434),floor=2},{at=Vector2(-311,335),floor=3}]
	m.post.trying = true
	m.post._start(job)
	job.tags = ["书","餐具"]
	job.fragile = true
	var room := Flat.new()
	travel.city.add_child(room)
	job.arrange(room)
	check(is_instance_valid(job.resident) and is_instance_valid(job.packing_prop),"搬家实际住户模型及护垫实体")
	job.touch(1)
	check(not 1 in job.packed,"易碎箱未护垫不能封签")
	job.protect()
	job.touch(1)
	check(job.cushioned and 1 in job.packed,"护垫后正常封箱")
	m.post.reset()
	room.queue_free()
	print("G 差异化玩法失败数 ",failed)
	quit(0 if failed==0 else 1)

class Flat extends Node3D:
	var entry := Node3D.new()
	func _init() -> void: add_child(entry)
