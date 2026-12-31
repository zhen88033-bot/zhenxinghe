extends "res://工具/沿街内景测试.gd"
## 菜市场：全城选址、走进去、挑菜过秤付钱、还回去、没付钱走人、收摊、做饭、存档。
## DREAM_TEST=1，APPDATA 隔离后 --headless --fixed-fps 60 --script res://工具/菜市场测试.gd -- 选址
## 后面写 选址、买卖、够得着、人流、做饭、家里 只测一项，几项可以同时跑；不写就全测。
const Bazaar := preload("res://脚本/菜市场.gd")
const Life := preload("res://脚本/生存.gd")
var you: Player
var said := ""
var finished := false   # 脚本半路报错会直接返回，靠它认出来
var m      # 市场摊位.gd

func run() -> void:
	var only := OS.get_cmdline_user_args()
	for q in [["选址",sites],["做饭",cooking],["买卖",trade],["够得着",reachable],["人流",crowd],["家里",home]]:
		if only and not q[0] in only: continue
		var was := fails
		finished = false
		await q[1].call()
		check(finished,"没跑到底 "+q[0])
		print(q[0]," 完" if fails==was else " 有失败")
	print("菜市场测试失败 ",fails)
	quit(int(fails>0))

func sites() -> void:
	var c: City = load("res://场景/市区.scn").instantiate()
	var t := Time.get_ticks_msec()
	var was := {}
	for p: Dictionary in c.places: if p.k=="菜市场": was[p.n+str(p.x)] = Vector2(p.gx,p.gz)
	var found := Bazaar.settle(c)
	print("选址 ",Time.get_ticks_msec()-t," 毫秒，",found.size()," 处")
	var spans := {}
	var moved := 0
	for p: Dictionary in c.places:
		if p.k!="菜市场": continue
		check(p.has("wide"),"没落到商铺里 "+p.n+str(p.x))
		if not p.has("wide"): continue
		spans[p.span] = spans.get(p.span,0)+1
		check(is_same(found[Bazaar.key(p.core)],p),"两处挤在一栋楼 "+p.n)
		check(p.first>=0 and p.span>=2 and p.wide>=8.4,"太窄 "+p.n)
		var d: float = was[p.n+str(p.x)].distance_to(Vector2(p.gx,p.gz))
		if d>12: moved += 1
		check(d<60,"挪得太远 %s %.0f 米" % [p.n,d])
	print("几间宽：",spans,"　挪动十二米以上的 ",moved)
	c.free()
	finished = true

## 搭一栋八间门脸，菜市场占其中四间

func enter(wide := 33.6,hour := 9.0) -> void:
	if you: you.free()
	if not shared:
		var floor_body := StaticBody3D.new()
		root.add_child(floor_body)
		preload("res://脚本/沿街陈设.gd").block(floor_body,0,-0.2,0,300,0.2,300)
	fixture(wide,13,7.2,Color(2,3.6,0.31,0.35))
	you = load("res://场景/玩家.tscn").instantiate()
	you.position = Vector3(0,0.1,6)
	root.add_child(you)
	you.notice.connect(func(w): said = w)
	city.places = [{k="菜市场",n="测试菜市场",x=0.0,z=0.0,gx=2.0,gz=0.0,gyaw=0.0,yaw=0.0,poly=PackedVector2Array()}]
	city.estates.markets = Bazaar.settle(city)
	check(city.estates.markets.size()==1,"选址")
	city.estates._tiles[Vector2i.ZERO] = [0]
	for n in city._details.live.values(): if n: n.free()
	city._details.live.clear()
	city._details.center = Vector2i.MAX
	stream.hour = hour
	stream.staff(city)
	stream.folk.player = you
	m = stream.sellers
	await frames(40)

func frames(n: int) -> void:
	for i in n:
		city.follow(you.global_position)
		await physics_frame

func stall(kind: String) -> Dictionary:
	for s in m.stalls: if s.kind==kind: return s
	return {}

func world_at(s: Dictionary,p: Vector3) -> Vector3: return s.node.to_global(p)

func face(from: Vector3,at: Vector3) -> void:
	you.global_position = from
	you.velocity = Vector3.ZERO
	await frames(2)
	var d := (at-you.eye()).normalized()
	you.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(2)

## 站到第 i 格跟前，看着第 j 件
func pick(s: Dictionary,i: int,j: int) -> void:
	await face(world_at(s,Vector3(Bazaar.BINS[i],0.02,0.5)),world_at(s,s.bins[i].pieces[j].xf.origin))
	check(you.target!=null and "挑这" in you.target.prompt(),"准星没对上 %s%d %s" % [s.kind,i,you.target])
	if you.target: you.target.use()

func scale_of(s: Dictionary) -> void:
	await face(world_at(s,Vector3(1.3,0.02,0.5)),world_at(s,Bazaar.SCALE+Vector3(0,0.2,0)))
	check(you.target!=null and "秤" in you.target.prompt(),"秤没对上 "+str(you.target))
	if you.target: you.target.use()

func seller(s: Dictionary) -> void:
	await face(world_at(s,Vector3(0.35,0.02,0.5)),s.clerk.node.global_position+Vector3.UP*1.45)
	check(you.target!=null and you.target.prompt()!="" and not "挑" in you.target.prompt(),"摊主没对上 "+str(you.target))
	if you.target: you.target.use()

func trade() -> void:
	await enter()
	check(not stream.bazaar.is_empty(),"走近了要搭好")
	check(stream.active.size()>0,"旁边的店照样开")
	var others := 0
	for n in city._details.live.values():
		if n and n.has_meta("bays"): for q in n.get_meta("bays"):
			if q.center!=stream.bazaar.center: continue
			others += 1
			check(not q.plan.intersects(stream.bazaar.plan.grow(-0.05)),"店和菜市场叠在一起 %d 面 %s" % [q.side,q.title])
	check(others>0,"同一栋楼还有别的店")
	check(m.stalls.size()==7 and m.stalls.all(func(s): return s.clerk.size()>0),"七个摊主都在")
	for g in m.people: g.path = []   # 顾客挡在跟前不算
	var d: Dictionary = you.life.data
	d.cash = 60
	var s := stall("蔬菜")
	# 真的从街上走进去
	you.global_position = stream.bazaar.face*Vector3(0.9,0.1,2.5)
	actor.free()
	actor = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	cs.shape.radius = 0.3
	cs.shape.height = 1.7
	cs.position.y = 0.87
	actor.add_child(cs)
	root.add_child(actor)
	actor.global_position = stream.bazaar.face*Vector3(2.0,0.1,2.5)
	for i in 200:
		actor.velocity = stream.bazaar.face.basis*Vector3(0,0,-1.6)+Vector3.DOWN*2
		actor.move_and_slide()
		await physics_frame
	var z: float = (stream.bazaar.face.inverse()*actor.global_position).z
	check(z<-2.0,"走不进门，停在 %.2f" % z)
	actor.position = Vector3(0,0,80)
	# 挑三件、称、付
	await pick(s,0,0)
	await pick(s,0,4)
	await pick(s,1,1)
	check(m.bag.items.size()==3,"袋里三件")
	var want: int = s.bins[0].pieces[0].liang+s.bins[0].pieces[4].liang
	await scale_of(s)
	check(m.bag.on and "正在过秤" in m._clerk_words(s),"放上秤")
	await frames(90)
	var cost: int = m.total()
	check("¥ %d" % cost in s.screen.text and "一共" in said,"报价 "+s.screen.text+said)
	# 普通货格也必须在付款前校验整袋上限，不能收全款只交一部分。
	d.pantry["土豆"]={liang=999,fresh=1.0}
	await seller(s)
	check(not m.bag.is_empty() and d.cash==60 and d.pantry.size()==1 and d.pantry.土豆.liang==999,"超量整袋拒付")
	d.pantry.erase("土豆")
	await seller(s)
	check(m.bag.is_empty() and d.cash==60-cost,"付钱 %d %d" % [d.cash,cost])
	check(d.pantry.get("番茄",{}).get("liang",0)==want and d.pantry.has("土豆"),"进包 "+str(d.pantry))
	check(Life.valid(d),"存档认得")
	check(not s.bins[0].pieces[0].left,"卖掉的空着")
	# 不要了，还回去
	var fruit := stall("水果")
	await pick(fruit,1,2)
	await face(world_at(s,Vector3(Bazaar.BINS[2],0.02,0.5)),world_at(s,s.bins[2].pieces[0].xf.origin))
	if you.target: you.target.use()
	check(m.bag.items.size()==1 and "先把手里" in said,"别的摊要先结账")
	await seller(fruit)
	check(m.bag.is_empty() and fruit.bins[1].pieces[2].left,"还给摊主")
	# 钱不够
	d.cash = 3
	var meat := stall("鲜肉")
	await pick(meat,3,4)
	await scale_of(meat)
	await frames(90)
	await seller(meat)
	check(not m.bag.is_empty() and d.cash==3 and "钱不够" in said,"钱不够不给拿")
	# 没付钱走人
	you.global_position = stream.bazaar.face*Vector3(0,0.1,3)
	await frames(4)
	check(m.bag.is_empty() and meat.bins[3].pieces[4].left and "没付钱" in said,"没付钱留下 "+said)
	# 走开再回来，卖掉的还空着
	you.global_position = Vector3(0,0.1,120)
	await frames(5)
	check(stream.bazaar.is_empty(),"走远了收掉")
	you.global_position = Vector3(0,0.1,8)
	await frames(30)
	s = stall("蔬菜")
	check(not s.is_empty() and not s.bins[0].pieces[0].left and s.bins[0].pieces[1].left,"回来还是空着")
	# 收摊：人在里头就等人走
	you.global_position = stream.bazaar.face*Vector3(0.9,0.2,-2.4)
	await frames(3)
	stream.hour = 20
	await frames(5)
	check(not stream.bazaar.is_empty() and not m.staffed and s.clerk.is_empty(),"收摊人散，场子还在")
	var gate: Array = []
	for n in city.estates._live.values(): if n.has_meta("shutter"): gate = n.get_meta("shutter")
	if gate: check(not gate[0].visible,"人在里头不落闸")
	you.global_position = Vector3(0,0.1,8)
	await frames(5)
	check(stream.bazaar.is_empty(),"人出来就关门")
	if gate: check(gate[0].visible and gate[0].find_children("*","StaticBody3D",true,false)[0].collision_layer==1,"卷帘门落下挡人")
	else: check(false,"没找到卷帘门")
	# 倒回白天照开
	stream.hour = 9
	await frames(20)
	check(not stream.bazaar.is_empty(),"第二天照开")
	finished = true

func reachable() -> void:
	for wide: float in [10.6,12.8,33.6]:
		await enter(wide)
		check(m.stalls.size()==(5 if wide<12 else 7),"几个摊 %.1f" % wide)
		for g in m.people: g.node.free()
		m.people.clear()
		for s in m.stalls:
			for i in 4:
				await face(world_at(s,Vector3(Bazaar.BINS[i],0.02,0.55)),world_at(s,s.bins[i].pieces[1].xf.origin))
				var words: String = you.target.prompt() if you.target else ""
				check("挑这" in words and Bazaar.GOODS[s.kind][i][0] in words,"够不着 %.1f %s %d「%s」" % [wide,s.kind,i,words])
				var here: Vector3 = s.node.to_local(you.global_position)
				check(here.z>0.2 and here.z<1.1,"站不住 %.1f %s %s" % [wide,s.kind,here])
			await scale_of(s)
			await seller(s)
	finished = true

func crowd() -> void:
	await enter()
	check(m.people.size()>=2,"有顾客")
	var bought := {}
	var out := false
	Engine.time_scale = 1.0
	for i in 60*150:
		m._physics_process(1/60.0)   # 只推人，不等画面
		for g in m.people:
			var p: Vector3 = g.node.position
			if p.z>1.0: out = true
			for s in m.stalls:
				var q: Vector3 = s.at.affine_inverse()*p
				if absf(q.x)<1.7 and q.z<0.05 and q.z>-1.6: bought["穿"] = [s.kind,p]
			if g.path and g.path[0] is Dictionary: bought[g.path[0].shop.kind] = true
	check(not bought.has("穿"),"顾客穿过柜台 "+str(bought.get("穿")))
	check(bought.size()>=4,"顾客逛了几个摊 "+str(bought.keys()))
	check(out,"买完出门")
	await frames(1)
	finished = true

func cooking() -> void:
	var life := Life.new()
	check(life.dish().is_empty(),"没菜")
	life.data.pantry = {"番茄":{liang=8,fresh=0.9},"鸡蛋":{liang=3,fresh=0.5},"苹果":{liang=4,fresh=1.0}}
	check(Life.valid(life.data),"合规")
	check(life.dish()[0]=="番茄炒鸡蛋","搭配")
	check(is_equal_approx(life.take(["番茄","鸡蛋"]),0.7) and life.data.pantry.番茄.liang==3 and not life.data.pantry.has("鸡蛋"),"用料")
	check(life.dish()[0]=="糖拌番茄","单炒")
	life.data.pantry = {"苹果":{liang=4,fresh=1.0}}
	check(life.dish().is_empty(),"水果不当菜")
	for bad in [{"番茄":3},{"番茄":{liang=-1,fresh=0.5}},{"番茄":{liang=2,fresh=2.0}},[]]:
		var d: Dictionary = life.data.duplicate(true)
		d.pantry = bad
		check(not Life.valid(d),"坏档 "+str(bad))
	var old := Life.INITIAL.duplicate(true)
	old.erase("pantry")
	check(Life.valid(old),"旧档认得")
	life.restore({"life":old})
	check(life.data.pantry=={},"旧档补上")
	for kind in Bazaar.GOODS: for g in Bazaar.GOODS[kind]: check(g[0] in Life.FRUIT or Life.SOLO.has(g[0]),"没做法 "+g[0])
	finished = true

## 人生模式：把菜带回出生的家，对准灶台做。十岁以下交给家里人

func home() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"): return check(false,"先隔离 APPDATA")
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 40: await physics_frame
	var ui = current_scene.get_node("界面")
	var life = ui.life_story
	life.start_life(21)
	for i in 120: await physics_frame
	you = ui.player
	for age: float in [7.0,30.0]:
		life.s.born = ui.day_night.date-int(age*365.25)
		ui.day_night.hour = 15.0
		life.s.last = ui.day_night.date-1
		life._restored()   # 照读档走一遍，身高、家里的位置才跟着年龄变
		for i in 200:
			if you.baby==null and not you.locked: break
			await physics_frame
		life.home_scenes.refresh()
		for i in 60: await physics_frame
		var house = ui.travel.birth_home
		var spot = life.home_scenes.stove_spot
		check(house!=null and spot.is_inside_tree() and spot.collision_layer==2,"灶台能用 %d 岁" % age)
		you.held = false
		you.locked = false
		you.global_position = house.to_global(house.spots["灶台"].at)+Vector3.UP*0.05
		you.velocity = Vector3.ZERO
		for i in 20: await physics_frame
		var at: Vector3 = house.to_global(house.spots["灶台"].look)   # 走远了世界会整体平移，站稳了再算
		var d := (at-you.eye()).normalized()
		you.look_to(atan2(-d.x,-d.z),asin(d.y))
		for i in 4: await physics_frame
		if you.target!=spot: print("  打到 ",you.ray.get_collider()," 在 ",house.to_local(you.ray.get_collision_point())," 灶台 ",house.to_local(at)," 互动盒 ",house.to_local(spot.global_position)," 眼 ",house.to_local(you.eye()))
		check(you.target==spot,"准星对上灶台 %d 岁：%s" % [age,you.target])
		var body = you.life
		body.data.pantry = {"番茄":{liang=8,fresh=0.9},"鸡蛋":{liang=6,fresh=0.9}}
		body.data.needs[1] = 40.0
		body.data.needs[5] = 40.0
		print("  ",spot.prompt())
		spot.use()
		if age<10: check(body.data.pantry.is_empty() and body.data.needs[5]>45,"交给家里人")
		else:
			for i in 420: await physics_frame
			check(body.data.needs[1]>95 and body.data.needs[5]>50 and body.data.pantry.番茄.liang==3,"做成了番茄炒鸡蛋 "+str(body.data.pantry))
	finished = true
