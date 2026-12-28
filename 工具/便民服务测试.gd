extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/gap/data" godot --headless --fixed-fps 60 --script res://工具/便民服务测试.gd -- 轻量
const Orders := preload("res://脚本/居民服务订单账.gd")
const Unit := preload("res://脚本/便民服务班.gd")
const Work := preload("res://脚本/便民服务活计.gd")
const Carry := preload("res://脚本/搬货.gd")
var fail := 0
var count := 0
var p: Player
var h
var light := false
var ui
class Fake:
	var unit
	var player
	var day := 0
	var n := 0
	func today(): return day
	func row(): return {count=n}
	func say(_s): pass
	func finished(_p): n += 1
class Flat extends Node3D:
	var entry := Marker3D.new()
	var rug := Marker3D.new()
	func _init():
		add_child(entry)
		add_child(rug)
		entry.position = Vector3(0,.06,5.5)
		rug.position = Vector3(0,.03,2.4)
func _initialize(): run.call_deferred()
func check(v: bool,s: String):
	count += 1
	print("通过 " if v else "失败 ",s)
	if not v: fail += 1
func frames(n: int):
	for i in n: await physics_frame
func run():
	if OS.get_environment("DREAM_TEST")!="1": quit(2); return
	light = "轻量" in OS.get_cmdline_user_args()
	var units := []
	if light:
		var scene := Node3D.new()
		root.add_child(scene)
		p = preload("res://场景/玩家.tscn").instantiate()
		scene.add_child(p)
		p.set_physics_process(false)
		h = Carry.new()
		scene.add_child(h)
		h.setup(p)
		for i in 3:
			var u := Unit.new()
			u.id = i
			u.hud = {freight={carry=h}}
			u.player = p
			scene.add_child(u)
			u.set_physics_process(false)
			u.position.x = i*24
			var n := Node3D.new()
			u.add_child(n)
			Work.decorate(u,n,i)
			units.append(u)
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await frames(10)
		ui = current_scene.get_node("界面")
		p = ui.travel.player
		ui.day_night.running = false
		ui.day_night.hour = 11
		ui.travel.arrange(true)
		p.life.data.enabled = true
		h = ui.freight.carry
		units = ui.travel.city.units.filter(func(u): return u is Unit)
	check(units.size()==3,"三个真实服务站")
	for u in units:
		for k in range(1 if u.id==1 else 2):
			p.global_position = u.to_global(Vector3(0,.22,4))
			p.velocity = Vector3.ZERO
			var previous := Orders.read(p.life,String(u.name))
			var w := Work.new()
			if light:
				var f := Fake.new()
				f.unit = u
				f.player = p
				f.day = k
				w.post = f
				u.add_child(w)
				w.begin()
			else:
				if u.id!=1 and (u.post.today()+u.post.row().count)%2!=k:
					u.post.row(true).count += 1
				u.post.trying = true
				u.post._start(w)
			check(w.batch.get_child_count()>1,"实体物件")
			# 玩家眼睛在实体前，不跨墙；射线必须选中第一件可操作物。
			var first: Node3D = w.handles[0]
			p.global_position = first.to_global(Vector3(0,.07,1.45))
			p.velocity = Vector3.ZERO
			await frames(3)
			var at: Vector3 = first.to_global(first.get_meta("mid"))
			var d := (at-p.eye()).normalized()
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await frames(3)
			p._find_target()
			check(p.target==first,"真实玩家射线命中第一实体")
			if u.id==0 and k==0:
				for i in 3:
					var dirt = w.handles[i+2]
					w.pickup(1 if i==0 else 0)
					check(w.tool(0)==(1 if i==0 else 0),"可拿错工具")
					w.put_back()
					w.pickup(0 if i==0 else 1)
					check(w.tool(0)==(0 if i==0 else 1),"正确工具")
					# 施加相同持续 E 输入，测试用固定物理步。
					p.target = dirt
					u._held = dirt
					w.aim_handle = dirt
					p.touch_keys[KEY_E] = 1.0
					for j in 5:
						w.tick(.5)
					p.touch_keys[KEY_E] = 0
					check(i in w.finished,"污迹实际清除")
					w.put_back()
				w.tick(.2)
			elif u.id==0:
				w.handles[0].use()
				check(w.phase==1,"老人同意陪伴")
				w.seat_elder()
				check(not w.over,"未到不结算")
				p.global_position = u.to_global(Vector3(4,0,6.5))
				w.elder.position = Vector3(3.5,0,6.5)
				w.seat_elder()
			else:
				for i in w.objects.size():
					w.pickup(i)
					check(w.tool(0)==i and not w.objects[i].visible,"实体拿起")
					w.deliver((i+1)%w.objects.size())
					check(w.tool(0)==i,"错号拒绝")
					if u.id==1:
						w.deliver(i)
						check(w.tool(0)==i,"未称拒绝")
						w.weigh()
						if i==0:
							w.deliver(i)
							check(w.tool(0)==i,"未压拒绝")
							w.compress()
					w.put_back()
					check(w.objects[i].visible and not h.held,"放回可拾")
					w.pickup(i)
					w.deliver(i)
					check(i in w.finished and w.objects[i].visible,"对应号位实物交接")
				w.tick(1.2)
			check(w.over and not h.held,"完成结算清手")
			var settled := Orders.read(p.life,String(u.name))
			check(settled.completed==previous.completed+1 and settled.gross==previous.gross+Orders.PRICE[u.id][0],"完成实体服务才有真实营业额")
			check(settled.player==previous.player+1 and settled.materials==previous.materials+Orders.PRICE[u.id][1],"该单玩家服务与实际耗材独立统计")
			check(not Orders.settle(p.life,String(u.name),w.service_order,"完成"),"同一实体工单不能重复营业结算")
			if light: w.queue_free()
			else:
				check(u.post.row().on and u.post.row().owed>0,"录用入账")
				u.post.locker()
				check(u.post.duty,"换工服上岗")
				u.post.leave()
				var cash: int = p.life.data.cash
				u.post._settle(u.post.row(true))
				check(p.life.data.cash>cash and u.post.row().owed==0,"当面结算一次")
			await frames(2)
		if not light and u.id==0:
			# Dummy 渲染器不能从 MultiMesh 恢复住户索引，使用同一真实住户装卸接口的测试房。
			var tenants = ui.travel.city.tenants
			var old: Dictionary = tenants.house
			if (u.post.today()+u.post.row().count)%2!=0: u.post.row(true).count += 1
			u.post.trying = true
			u.post._start(Work.new())
			var order = u.post.piece
			order.home = {b=Vector2(777,777),col=0,floor=1,at=Vector2(u.position.x,u.position.z)}
			var flat := Flat.new()
			ui.travel.city.add_child(flat)
			flat.position = u.position
			tenants.house = {b={at=order.home.b},col=0,floor=1,room=flat}
			check(order.enter_house() and order.batch.get_parent()==flat,"预约户入户后才摆清洁物")
			order.finished.append(0)
			order.pickup(0)
			tenants.house = {}
			check(not order.enter_house() and not h.held,"出门卸载清理工具")
			tenants.house = {b={at=order.home.b},col=0,floor=1,room=flat}
			check(order.enter_house() and not order.handles[2].get_meta("dirt").visible,"重新入户保留已清位置")
			tenants.house = old
			u.post.reset()
			flat.queue_free()
	print("便民服务测试 ",count," 项，失败 ",fail)
	quit(1 if fail else 0)
