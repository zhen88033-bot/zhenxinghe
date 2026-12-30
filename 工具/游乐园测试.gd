extends SceneTree
## 星河乐园：从新华广场那边走进大门，六台设施都坐一遍，半道能下来，套圈、存档、关园、下雨、身高都查。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/游乐园测试.gd [-- 只跑哪几段]
const Saves := preload("res://脚本/存档.gd")
const Park := preload("res://脚本/游乐园.gd")
var failed := 0
var p: Player
var park
var travel: Travel
var ui
var got := {}   # 等的时候顺手记下的数

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok:
		failed += 1
		push_error(title)

func at() -> Vector3: return park.to_local(p.global_position)

func frames(n: int) -> void:
	for i in n: await physics_frame

func put(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = park.to_global(v)
	await frames(6)

func walk(to: Vector2, seconds := 30.0, near := 0.7) -> bool:
	for i in int(seconds*60):
		var d := to-Vector2(at().x,at().z)
		if d.length()<near:
			p.touch_keys.clear()
			return true
		p.look_to(park.global_rotation.y+atan2(-d.x,-d.y),0)
		p.touch_keys[KEY_W] = 1.0
		p.touch_keys[KEY_SHIFT] = 1.0
		await physics_frame
	p.touch_keys.clear()
	print("  卡在 ",at()," 要去 ",to)
	return false

func press(code := KEY_E) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key,true)

func aim(node: Node3D, lift := 0.3) -> void:
	var v := (node.global_position+node.global_basis.y.normalized()*lift-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if done.call(): return true
		await physics_frame
	return false

func on_ground(title: String) -> void:
	await frames(40)
	var q := at()
	check(not p.held and p.tilt==0 and q.y>Park.TOP-0.1 and q.y<2.2 and p.is_on_floor(),title+"下来站稳 %s"%q)
	check(not p.test_move(p.global_transform.translated(Vector3.UP*0.1),Vector3(0,0.05,0)),title+"下来没卡住")

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,16)
	ui.day_night.preview = 0
	ui.day_night.hour = 11
	ui.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	park = travel.city.park
	if not park or park.rides.size()<6 or not park.rides[5].cars:
		print("没过 园子没搭起来")
		quit(1)
		return
	p.life.data.cash = 500
	await put(Vector3(64,0.3,84))
	await frames(20)
	ui.day_night.climate = Vector4.ZERO
	var parts := OS.get_cmdline_user_args()
	for part in ["云台","走路","木马","摩天轮","海盗船","跳楼机","碰碰车","过山车","套圈","规矩"]:
		if parts.is_empty() or part in parts:
			print("── ",part)
			await call(part)
	print("游乐园测试 ","全过" if failed==0 else "没过 %d 项"%failed)
	quit(int(failed>0))

func 走路() -> void:
	check(ui.atlas.places.has("星河乐园"),"地图上有")
	await put(Vector3(64,0.3,79))
	check(await walk(Vector2(64,60)),"走进大门")
	for q in [Vector2(64,25),Vector2(49,12),Vector2(40,4),Vector2(20,3.5),Vector2(6,5),Vector2(6,27),Vector2(-8,31.5),Vector2(-30,31.5),Vector2(-83,31),Vector2(-84,56),Vector2(-84,79)]:
		check(await walk(q),"园路通到 %s"%q)
	await put(Vector3(-29,0.3,24))
	for i in [19,20,21,22,23,24,19]: check(await walk(Park.WALKS[i]),"花园小路 %s"%Park.WALKS[i])
	# 铺地不漏，树没种在路上
	var space := p.get_world_3d().direct_space_state
	var bad := 0
	for x in range(-86,88,6):
		for z in range(-64,46,6):
			if not Geometry2D.is_point_in_polygon(Vector2(x,z),PackedVector2Array(Park.FENCE)): continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(park.to_global(Vector3(x,0.9,z)),park.to_global(Vector3(x,-1,z)),1,[p.get_rid()]))
			if not hit or park.to_local(hit.position).y<Park.TOP-0.02:
				bad += 1
				print("  漏 ",x," ",z," ",hit.get("position")," ",hit.get("collider"))
	check(bad==0,"铺地没有漏 %d"%bad)
	check(travel.city.box_at(Vector2(park.position.x,park.position.z)).is_empty(),"原先的楼清掉了")

func _board(r: Node3D, i: int, title: String) -> bool:
	r.wait = maxf(r.wait,5)   # 别刚走到跟前就自己开了
	aim(r.seats[i].spot)
	await frames(2)
	check(p.target!=null and p.target.get("ride")==r,"%s对得准座位 %s"%[title,p.target])
	var cash: int = p.life.data.cash
	press()
	await frames(2)
	check(park.ride==r and p.held,title+"坐上了")
	check(p.life.data.cash==cash-r.price,title+"付了 ¥%d"%(cash-p.life.data.cash))
	return park.ride==r

func _free(r: Node3D) -> int:
	for i in r.seats.size(): if not r.seats[i].guest: return i
	return -1

func 木马() -> void:
	var r: Node3D = park.rides[1]
	await put(Vector3(62,0.3,20))
	check(await walk(Vector2(62,16.6),8),"走上木马台子 %s"%at())
	check(at().y>0.45,"站在台面上 %.2f"%at().y)
	await until(func(): return r.power>0.9,40)
	var a := atan2(at().x-62,at().z-10)
	await frames(60)
	check(absf(angle_difference(a,atan2(at().x-62,at().z-10)))>0.3,"站着也跟着台子转")
	# 找一匹空马，从外侧够它
	var pick := -1
	for i in 10: if not r.seats[i].guest: pick = i
	p.global_position = r.exit_at(pick)
	await frames(2)
	if not await _board(r,pick,"木马"): return
	await frames(80)
	p._mouse_look(Vector2(200,0))
	await frames(2)
	var yaw: float = park._rel.x
	await frames(30)
	check(absf(park._rel.x-yaw)<0.02 and absf(park._rel.x)>0.2,"转着也能扭头看")
	press()
	await on_ground("木马")

func 摩天轮() -> void:
	var r: Node3D = park.rides[0]
	await put(Vector3(50,0.3,-33))
	check(await walk(Vector2(50,-40.4),10,0.4),"走上摩天轮站台 %s"%at())
	got.pick = -1
	await until(func():
		for i in r.seats.size(): if not r.seats[i].guest and absf(r.turn_of(floori(i/2.0)))<0.08: got.pick = i
		return got.pick>=0,60)
	var pick: int = got.pick
	if not await _board(r,pick,"摩天轮"): return
	var start := p.eye().y
	await until(func(): return p.eye().y>30,75)
	check(p.eye().y>30,"升到半空 %.1f 米"%p.eye().y)
	check(p.held and p.tilt<0.01,"座舱是平的")
	press()
	check(await until(func(): return not p.held,40),"半空喊停，送下来了")
	await on_ground("摩天轮")

func 海盗船() -> void:
	var r: Node3D = park.rides[2]
	await put(Vector3(18,0.3,-5))
	check(await walk(Vector2(18,-10.4),10),"走上海盗船站台 %s"%at())
	await until(func(): return not r.running,70)
	var pick := -1
	for i in r.seats.size(): if not r.seats[i].guest and r.seats[i].at.origin.z>0: pick = i
	if pick<0: pick = _free(r)
	await put(Vector3(18+r.seats[pick].at.origin.x,1.6,-11.6))
	if not await _board(r,pick,"海盗船"): return
	await frames(25)
	press()
	await frames(20)
	check(not p.held,"没开就能下，票退了 ¥%d"%p.life.data.cash)
	await until(func(): return not r.running,70)
	await put(Vector3(18+r.seats[pick].at.origin.x,1.6,-11.6))
	if not await _board(r,pick,"海盗船又"): return
	var most := 0.0
	for i in 1500:
		most = maxf(most,absf(r.hull.rotation.z))
		await physics_frame
	check(most>0.9 and p.held,"荡起来 %.2f"%most)
	press()
	check(await until(func(): return not p.held,14),"喊停以后收船下来")
	await on_ground("海盗船")

func 跳楼机() -> void:
	var r: Node3D = park.rides[3]
	await until(func(): return not r.running,60)
	r.wait = 8.0
	var pick := _free(r)
	p.velocity = Vector3.ZERO
	p.global_position = r.exit_at(pick)
	await frames(6)
	if not await _board(r,pick,"跳楼机"): return
	got = {high=0.0,fast=0.0}
	await until(func():
		got.high = maxf(got.high,r.height())
		got.fast = minf(got.fast,r.speed)
		return got.fast<-5 and not r.running,40)
	var high: float = got.high
	var fast: float = got.fast
	check(high>30 and fast<-18,"升到 %.0f 米，掉得最快 %.0f 米每秒"%[high,-fast])
	press()
	await on_ground("跳楼机")
	await until(func(): return not r.running,60)
	r.wait = 8.0
	p.global_position = r.exit_at(pick)
	await frames(6)
	if not await _board(r,pick,"跳楼机又"): return
	await until(func(): return r.height()>12,20)
	press()
	check(await until(func(): return not p.held,12),"升到一半说不玩，放下来了")

func 碰碰车() -> void:
	var r: Node3D = park.rides[4]
	await put(Vector3(39,0.3,23.6))
	check(await walk(Vector2(32,23.6),8,1.2),"走进碰碰车场")
	var pick := _free(r)
	p.global_position = r.exit_at(pick)
	await frames(4)
	if not await _board(r,pick,"碰碰车"): return
	await until(func(): return r.running,12)
	var from: Vector2 = r.cars[pick].at
	var went := 0.0
	for i in 600:
		p.touch_keys[KEY_W] = 1.0
		p.touch_keys[KEY_A] = float(i%200>140)
		await physics_frame
		went = maxf(went,from.distance_to(r.cars[pick].at))
	p.touch_keys.clear()
	check(went>3 and r.bumps>0,"自己开走 %.1f 米，撞了 %d 下"%[went,r.bumps])
	check(r.cars.all(func(c): return absf(c.at.x)<r.HALF.x and absf(c.at.y)<r.HALF.y),"车都在场子里")
	press()
	await on_ground("碰碰车")

func 过山车() -> void:
	var r: Node3D = park.coaster
	print("  轨道 %.0f 米，最高 %.1f 米"%[r.length,Array(r.at).map(func(v): return v.y).max()])
	var sharp := 0.0
	for i in r.at.size(): sharp = maxf(sharp,r.along[i].angle_to(r.along[(i+1)%r.at.size()]))
	check(sharp<0.16,"轨道顺，没有折角 %.3f"%sharp)
	var twist := 0.0
	for i in r.at.size(): twist = maxf(twist,r.above[i].angle_to(r.above[(i+1)%r.at.size()]))
	check(twist<0.2,"轨道不拧 %.3f"%twist)
	# 人站的地方，车过去碰不到头
	var low := INF
	for i in Park.LINKS.size():
		for j: int in Park.LINKS[i]:
			for k in 11:
				var q: Vector2 = Park.WALKS[i].lerp(Park.WALKS[j],k/10.0)
				for v: Vector3 in r.at: if Vector2(v.x,v.z).distance_to(q)<1.6: low = minf(low,v.y)
	check(low>3.6,"园路上头净空 %.1f"%low)
	check(await _reach_station(),"从园路走上站台 %s"%at())
	await until(func(): return not r.running,120)
	var pick := -1
	for i in r.seats.size(): if not r.seats[i].guest and (pick<0 or i%2==1): pick = i
	p.global_position = r.exit_at(pick)
	await frames(6)
	if not await _board(r,pick,"过山车"): return
	check(await until(func(): return r.running,8),"发车")
	got = {fast=0.0,flipped=false,t=0}
	await until(func():
		got.t += 1
		got.fast = maxf(got.fast,r.speed)
		if p.cam.global_basis.y.y<-0.8: got.flipped = true
		return not r.running,120)
	var fast: float = got.fast
	check(not r.running and fast>17,"跑完一圈 %d 秒，最快 %.0f 米每秒"%[got.t/60,fast])
	check(got.flipped,"翻圈时人真的头朝下")
	press()
	await on_ground("过山车")
	# 半道拉停车绳
	p.global_position = r.exit_at(pick)
	await frames(6)
	if not await _board(r,pick,"过山车又"): return
	await until(func(): return r.running and r.gone>150,60)
	press()
	check(await until(func(): return not p.held,30),"半道停车，从检修梯下来 %s"%at())
	await on_ground("过山车半道")
	check(await until(func(): return not r.running,120),"空车自己开回站")

func _reach_station() -> bool:
	await put(Vector3(-8,0.3,31.5))
	return await walk(Vector2(-11.8,38.4)) and await walk(Vector2(-22,38.4)) and at().y>1.7

func 套圈() -> void:
	var t: Node3D = park.toss
	var stand: Vector3 = park.global_transform.affine_inverse()*(t.global_transform*Vector3(0,0.2,0.9))
	await put(stand)
	var spot: Node3D
	for n in t.get_children(): if n is StaticBody3D and n.has_method("use"): spot = n
	aim(spot,0.4)
	await frames(2)
	check(p.target==spot,"套圈柜台对得准 %s"%p.target)
	press()
	await frames(2)
	check(t.left==5 and p.full.contains("5"),"拿到五个圈")
	# 照着抛物线算准仰角，扔中最前排
	var hits := 0
	for n in 5:
		var goal: Vector3 = t.to_global(t.prizes[n%t.prizes.size()][1]+Vector3.UP*t.prizes[n%t.prizes.size()][2])
		var best := INF
		var set_to := Vector2.ZERO
		for k in 140:
			var pitch := -1.3+k*0.012
			var d := goal-p.eye()
			var yaw := atan2(-d.x,-d.z)
			for turn in 9:
				var b := Basis(Vector3.UP,yaw+(turn-4)*0.03)*Basis(Vector3.RIGHT,pitch)
				var o := p.eye()-b.z*0.45+b.x*0.18-Vector3.UP*0.25
				var v := -b.z*4.6+Vector3.UP*1.5
				var h := o.y-goal.y
				var time := (v.y+sqrt(maxf(0,v.y*v.y+2*9.8*h)))/9.8
				var e := o+v*time-goal
				var miss := Vector2(e.x,e.z).length()
				if miss<best:
					best = miss
					set_to = Vector2(yaw+(turn-4)*0.03,pitch)
		p.look_to(set_to.x,set_to.y)
		await frames(30)
		press()
		await frames(90)
	hits = t.won
	check(hits>=3,"瞄准了能套中 %d 个"%hits)
	check(t.left==0 and p.full=="","圈扔完了")

func 规矩() -> void:
	var r: Node3D = park.rides[3]
	ui.day_night.hour = 23
	await frames(40)
	check(not park.open and park._why(r,0).contains("9 点"),"夜里停开")
	check(not park.crowd.visible,"关园没游客")
	ui.day_night.hour = 11
	ui.day_night.climate = Vector4.ZERO
	await frames(40)
	check(park.open and park.crowd.visible,"早上又开")
	ui.day_night.climate = Vector4(0,1,0,0)
	check(park._why(r,0).contains("下雨") and not park._why(park.rides[1],0).contains("下雨"),"下雨停高的，木马照开")
	ui.day_night.climate = Vector4.ZERO
	var tall := p._cam_y
	p._cam_y = 1.0
	check(park._why(r,_free(r)).contains("身高"),"个子不够不让坐")
	p._cam_y = tall
	p.life.data.cash = 3
	check(park.pay(10,"").contains("现金不够") and p.life.data.cash==3,"钱不够不扣")
	p.life.data.cash = 100
	# 坐在半空存档，读回来在地上
	var w: Node3D = park.rides[0]
	await put(Vector3(50,1.4,-39.9))
	got.pick = -1
	await until(func():
		for i in w.seats.size(): if not w.seats[i].guest and absf(w.turn_of(floori(i/2.0)))<0.1: got.pick = i
		return got.pick>=0,60)
	var pick: int = got.pick
	park.board(w,pick)
	await frames(400)
	check(p.held,"坐着")
	check(Saves.save_game(current_scene,ui.dream,travel),"坐在半空能存档")
	await frames(60)
	Saves.restore(current_scene,ui.dream,travel)
	await frames(60)
	check(not p.held and park.ride==null and absf(at().y-Park.TOP)<0.1 and at().distance_to(Vector3(64,0.2,62))<3,"读档站在园门里 %s"%at())
	# 坐着起飞
	park.board(park.rides[1],_free(park.rides[1]))
	await frames(5)
	p.set_flying(true)
	await frames(5)
	check(not p.held and park.ride==null,"起飞就松开座位")
	p.set_flying(false)
	check(Vector2(travel.city.to_global(Vector3(-56,0,-3)).x-park.to_global(Vector3(64,0,76)).x,travel.city.to_global(Vector3(-56,0,-3)).z-park.to_global(Vector3(64,0,76)).z).length()<4,"地图落点在大门口")

func 云台() -> void:
	var deck = park.deck
	var flow = deck.visitors
	check(park.rides.size()==9 and deck.games.size()==3,"三台云台项目已接入")
	await put(Vector3(-84,0.3,79))
	for q in [Vector2(-84,56),Vector2(-84,31),Vector2(-84,13),Vector2(-54,13),Vector2(-54,8),Vector2(-54,-15),Vector2(-54,-24)]:
		check(await walk(q,9),"西门步行至 %s，实际 %s"%[q,at()])
	check(absf(at().y-4.16)<0.2,"走上云台")
	var family = flow.groups[0]
	var guest = family.members[0]
	check(guest.visible and guest.position.z<74,"家庭从街边进园")
	for r in deck.games:
		check(await walk(Vector2(r.position.x,-24),9) and await walk(Vector2(r.position.x,-31.4),5,0.33),"步行至"+r.title)
		aim(r.gate,1.2)
		await frames(4)
		check(p.target==r.gate,"准星对准售票口 "+str(p.target))
		var cash: int = p.life.data.cash
		press()
		await frames(3)
		check(park.ride==r and p.life.data.cash==cash-r.price,"现场购票上座 "+r.title)
		if park.ride!=r: return
		check(await until(func(): return r.running,6),"启动 "+r.title)
		p.touch_keys[KEY_W if r.kind==0 else KEY_D] = 1.0
		await frames(70)
		p.touch_keys.clear()
		check(r.control>0.5,"实际控制 "+r.title)
		if r.kind==2:
			await until(func(): return r.target.position.x>2.58,6)
			press(KEY_SPACE)
			p.touch_keys[KEY_SPACE] = 1.0
			await frames(3)
			p.touch_keys.clear()
			check(r.score>0,"摘中流星")
		press()
		check(await until(func(): return not p.held,8),"E 中断 "+r.title)
		await frames(25)
		check(p.is_on_floor() and absf(at().y-4.16)<0.2,"安全落地 %s"%at())
		check(await walk(Vector2(r.position.x+2.4,-24),5),"出口回到主路")
	guest.use()
	var id: String = guest.identity()
	check(p.life.data.npc_lives.people[id].links.has(family.members[1].identity()),"亲子关系写入人生账")
	var seen := {}
	var start := Time.get_ticks_usec()
	for i in 2000:
		for r in deck.games: r.tick(0.1,park.runs(r))
		flow.tick(0.1,at())
		seen[family.state] = true
		if family.state=="乘坐" and family.game.running:
			seen["同乘"] = family.game.seats[0].guest==guest and family.game.seats[1].guest==family.members[1]
		if seen.has("休息"): break
	print("实测活动 ",seen," 耗时微秒 ",Time.get_ticks_usec()-start)
	for key in ["排队","同乘","休息"]: check(seen.get(key,false),"家庭"+key)
	var weekday: int = flow.limit
	ui.day_night.date = DayNight.day_of(2026,6,20)
	flow.tick(0.3,at())
	check(flow.limit>weekday,"周末客流上限提高")
	ui.day_night.climate = Vector4(0,1,0,0)
	flow.tick(0.3,at())
	check(flow.limit<weekday and not park.runs(deck.games[0]) and park.runs(deck.games[2]),"下雨减少客流，室内继续")
	ui.day_night.climate = Vector4.ZERO
	ui.day_night.hour = 22.1
	park._hours()
	for i in 1600:
		for r in deck.games: r.tick(0.2,false)
		flow.tick(0.2,at())
	check(flow.groups.all(func(g): return g.state=="未到" and not g.members[0].visible),"闭园全部步行离场")
	ui.day_night.hour = 11
	park._hours()
	var cash: int = p.life.data.cash
	check(Saves.save_game(current_scene,ui.dream,travel),"保存云台游玩")
	p.life.data.cash = 0
	Saves.restore(current_scene,ui.dream,travel)
	await frames(50)
	check(p.life.data.cash==cash and p.life.data.get("npc_lives",{}).get("people",{}).has(id),"读回票款与游客记忆")
