extends "res://工具/沿街内景测试.gd"
## 店里的人和事：二十五种店逐家走进去，坐、点、吃、拿、结账、半路走人。
## DREAM_TEST=1，APPDATA 隔离后 --headless --fixed-fps 60 --script res://工具/店面测试.gd [-- 段 0 3]
## 后面带「段 第几段 共几段」只跑其中一段，几段可以同时跑
const TITLES := ["烟酒茶行","水果超市","便民大药房","文具图书","鲜花礼品","清汤拉面","奶茶甜品","网红火锅","运动鞋店","美发沙龙","精品女装","手机专卖","黄金珠宝","洗衣干洗","便捷宾馆","宠物用品","教育书店","琴行舞蹈","课后托管","寿衣花圈","鲜肉铺子","茶叶专卖","五金建材","窗帘布艺","打印复印"]
var you: Player
var folk
var said := ""

func run() -> void:
	var floor_body := StaticBody3D.new()
	root.add_child(floor_body)
	preload("res://脚本/沿街陈设.gd").block(floor_body,0,-0.2,0,300,0.2,300)
	fixture(42.3,13,10.8,Color(2,3.6,0.31,0.35))
	you = load("res://场景/玩家.tscn").instantiate()
	you.position = Vector3(0,0.1,20)
	root.add_child(you)
	you.notice.connect(func(w): said = w)
	await physics_frame
	var t := Time.get_ticks_msec()
	stream.staff(city)
	folk = stream.folk
	folk.player = you
	print("十二身衣裳 ",Time.get_ticks_msec()-t," 毫秒")
	var args := OS.get_cmdline_user_args()
	var part := [int(args[1]),int(args[2])] if args.size()==3 else [0,1]
	for kind in TITLES.size(): if kind%part[1]==part[0]: await visit(kind)
	if part[0]==0: await limits()
	print("店面测试失败 ",fails)
	quit(int(fails>0))

func frames(n: int) -> void:
	for i in n:
		city.follow(you.global_position)
		await physics_frame

func enter(kind: int,v := 0) -> Dictionary:
	stream.clear()
	stream.hour = 12
	you.global_position = Vector3(0,0.1,60)
	await frames(2)
	var bays: Array = city._details.live[Vector2i(0,-1)].get_meta("bays").filter(func(q): return q.side==2)
	var b: Dictionary = bays[4]
	b.title = TITLES[kind]
	b.layout = kind
	b.variant = v
	check(stream.layout(b.title)==kind,"分类 "+b.title)
	you.global_position = b.face*Vector3(b.door,0.15,-1)
	stream.last = Vector3.INF
	await frames(45)
	check(folk.shops.has(b.key),"开张 "+b.title)
	return folk.shops.get(b.key,{})

func spots(s: Dictionary) -> Array: return s.root.find_children("*","StaticBody3D",true,false).filter(func(q): return q.has_method("use") and not q.is_queued_for_deletion())

func find(s: Dictionary,word: String):
	for q in spots(s): if word in q.prompt(): return q
	return null

## 真的站在过道上，准星对过去够不够得着
func aim(q: Node3D,from: Vector3) -> bool:
	if not folk.seat:
		you.global_position = from
		await frames(3)
	for cs in q.find_children("*","CollisionShape3D",true,false):
		var dir: Vector3 = cs.global_position-you.eye()+Vector3.DOWN*(-0.36 if you.shop_seated else 0.0)
		you.look_to(atan2(-dir.x,-dir.z),atan2(dir.y,Vector2(dir.x,dir.z).length()))
		await frames(2)
		if you.target==q: return true
	return false

func aisle(s: Dictionary,q: Node3D) -> Vector3:
	var p: Vector3 = s.root.to_local(q.global_position)
	var x := lane(s.b,signf(p.x) if absf(p.x)>0.05 else 1.0)
	if absf(p.z+6.95)<0.9: x = 0.0   # 柜台，站在正前头
	return s.root.to_global(Vector3(x,0.13,clampf(p.z,-6.0,-1.2)))

func visit(kind: int) -> void:
	for v in 2:
		var s := await enter(kind,v)
		if s.is_empty(): continue
		var tag: String = s.b.title+str(v)
		check(s.clerk.size()>0 and s.clerk.node.is_visible_in_tree(),"有店员 "+tag)
		you.life.data.cash = 500
		# 每样东西都要在过道上够得着
		for q in spots(s):
			if q.prompt()=="" or not is_instance_valid(q): continue
			var ok := await aim(q,aisle(s,q))
			if not ok and "敲" in q.prompt(): ok = await aim(q,s.root.to_global(Vector3(0,0.13,-3.95)))   # 里头的鼓被镲片挡着，站到正前头
			check(ok,"够不着 "+tag+" "+q.prompt()+" 在 "+str(s.root.to_local(q.global_position))+" 人在 "+str(s.root.to_local(you.global_position))+" 对着 "+str(you.target))
		if v==1: continue
		if folk.GOODS.has(kind): await trade(s,tag)
		if folk.SEATS.has(kind): await dine(s,tag,kind)
		if kind==13:
			var washer = find(s,"扔进去洗")
			washer.use()
			check("洗着呢" in washer.prompt() and you.life.data.cash==494,"洗衣")
			await frames(1230)
			var dirt: float = you.life.data.needs[4]
			washer.use()
			check(you.life.data.needs[4]>dirt,"洗好取出")
		if kind==17:
			var n := spots(s).filter(func(q): return "按 " in q.prompt())
			check(n.size()==14,"琴键 "+str(n.size()))
			for q in n: q.use()
			var kit := spots(s).filter(func(q): return "敲" in q.prompt())
			check(kit.size()==6,"架子鼓 "+str(kit.size()))
			for q in kit: q.use()
			check(s.beat==6,"敲得响")
		if kind==11:
			var pad = find(s,"样机")
			for i in 4: pad.use()
			check("样机" in pad.prompt(),"样机一圈")
		if kind==15:
			find(s,"摸摸猫").use()
			check("呼噜" in said,"摸猫")
		if kind==24:
			var cash: int = you.life.data.cash
			find(s,"复印").use()
			check(you.life.data.cash==cash-1,"复印")
		if kind==16: find(s,"翻翻").use()
		print("走过 ",tag," 顾客 ",s.people.size())

func trade(s: Dictionary,tag: String) -> void:
	var good = find(s,"拿起")
	check(good!=null,"有货 "+tag)
	if good==null: return
	you.life.data.needs[5] = 40.0   # 前头几家买开心了会顶到头，看不出涨没涨
	good.use()
	check(folk.carry.size()>0 and folk.hand.get_child_count()==1,"拿在手里 "+tag)
	check("放回" in good.prompt(),"能放回 "+tag)
	good.use()
	await frames(2)
	check(folk.carry.is_empty() and folk.hand.get_child_count()==0,"放回 "+tag)
	good.use()
	var price: int = folk.carry.good[1]
	var before: Dictionary = you.life.data.duplicate(true)
	var clerk = find(s,"结账")
	check(clerk!=null and await aim(clerk,s.root.to_global(Vector3(0,0.13,-6.0))),"隔着柜台结账 "+tag)
	clerk.use()
	check(you.life.data.cash==before.cash-price,"付钱 "+tag)
	if folk.carry:   # 鱼干
		find(s,"喂小鱼干").use()
		check("叼住" in said,"喂猫")
	else: check(you.life.data.food+you.life.data.water+you.life.data.medicine+you.life.data.needs[5]>before.food+before.water+before.medicine+before.needs[5],"有用处 "+tag)
	# 不付钱走出门
	await frames(2)
	good.use()
	var cash: int = you.life.data.cash
	you.global_position = s.b.face*Vector3(s.b.door,0.1,1.6)
	await frames(4)
	check(folk.carry.is_empty() and "还没付钱" in said and you.life.data.cash==cash,"没付钱收回 "+tag)
	you.global_position = s.b.face*Vector3(lane(s.b),0.13,-4)
	await frames(4)
	# 钱不够
	good.use()
	you.life.data.cash = 0
	find(s,"结账").use()
	check(folk.carry.size()>0 and "钱不够" in said,"钱不够 "+tag)
	good.use()
	you.life.data.cash = 500

func press(key: Key,down: bool) -> void:
	you.touch_keys[key] = float(down)

func dine(s: Dictionary,tag: String,kind: int) -> void:
	var chair = find(s,"坐下")
	check(chair!=null,"有空座 "+tag)
	if chair==null: return
	chair.use()
	await frames(20)
	check(folk.seat.size()>0 and you.shop_seated,"坐住了 "+tag)
	if folk.seat.is_empty(): return
	check(you.global_position.distance_to(folk.seat.at)<0.2,"坐在椅子上 "+tag)
	if kind in [8,14,16,17]:
		check("歇着" in chair.prompt(),"歇脚")
	else: check(await aim(chair,Vector3.ZERO),"坐着能对准桌面 "+tag+" 实际 "+str(you.target))
	if folk.MENU.has(kind):
		you.life.data.needs = [90.0,20.0,20.0,50.0,50.0,30.0]
		chair.use()
		check(s.orders.size()==1,"下单 "+tag)
		var cooked_in_back := false
		var waited := 0
		while waited<1500 and not "还剩" in chair.prompt():
			await frames(10)
			waited += 10
			if kind==5 and s.clerk.job.get("kind")=="做" and s.clerk.path.is_empty():
				cooked_in_back = s.clerk.node.position.z < -6.3
		if kind==5:check(cooked_in_back,"店员进后厨做饭 "+tag)
		check("还剩 4 口" in chair.prompt(),"端上来 "+tag+" "+chair.prompt())
		print("  上菜 ",waited/60.0," 秒")
		# 吃两口起身，回来接着吃
		var full: float = you.life.data.needs[1]+you.life.data.needs[2]
		chair.use()
		chair.use()
		check(you.life.data.needs[1]+you.life.data.needs[2]>full,"吃饱些 "+tag)
		await leave(s,tag)
		chair.use()
		await frames(12)
		check("还剩 2 口" in chair.prompt(),"接着吃 "+tag)
		chair.use()
		chair.use()
		check(s.orders.is_empty(),"吃完 "+tag)
		await frames(600)
		check(s.clerk.node.position.distance_to(s.clerk.get("home",folk.HOME))<0.1,"店员回柜台 "+tag+str(s.clerk.node.position))
	if kind==9:
		chair.use()
		await frames(400)
		check(s.clerk.job.get("kind","")=="剪","理发师过来了")
		await leave(s,tag)
		await frames(5)
		check(s.clerk.job.is_empty() and you.life.data.cash==500,"剪一半走人不收钱")
		chair.use()
		await frames(20)
		chair.use()
		await frames(1300)
		check(you.life.data.cash==480 and s.clerk.job.is_empty(),"剪完付钱 "+str(you.life.data.cash))
	if kind==18: for i in 16: chair.use()
	await leave(s,tag)

func leave(s: Dictionary,tag: String) -> void:
	press(KEY_S,true)
	await frames(25)
	press(KEY_S,false)
	check(folk.seat.is_empty() and not you.shop_seated,"起身 "+tag)
	var p: Vector3 = s.root.to_local(you.global_position)
	check(absf(p.x)<1.4 and p.y<0.3,"起身站在过道 "+tag+str(p))
	# 起身以后家具照旧挡人
	you.global_position = s.root.to_global(Vector3(lane(s.b,-1.0),0.13,-3.9))
	await frames(2)
	check(you.test_move(you.global_transform,Vector3(-2.5,0,0)),"家具挡人 "+tag)

func limits() -> void:
	var s := await enter(5)
	check(folk.shops.size()<=folk.FULL,"最多两家")
	var chair = find(s,"坐下")
	if chair:
		chair.use()
		await frames(5)
		stream.hour = 2   # 坐着坐着打烊了
		stream.revision += 1
		await frames(40)
		check(folk.shops[s.b.key].clerk.is_empty(),"打烊没人")
		check(not you.shop_seated,"打烊后站起来")
	stream.hour = 12
	# 老存档可能正站在后来摆了中岛的地方：得能自己出来，不能卡死
	s = await enter(0)
	you.global_position = s.root.to_global(Vector3(0,0.13,-3.7))
	await frames(20)
	press(KEY_D,true)
	await frames(60)
	press(KEY_D,false)
	check(absf(s.root.to_local(you.global_position).x)>0.4 or absf(s.root.to_local(you.global_position).z+3.7)>1.3,"从中岛里出得来 "+str(s.root.to_local(you.global_position)))
	stream.fast = true
	await frames(40)
	check(folk.shops.is_empty(),"高速经过不请人")
	stream.fast = false
	you.life.data.enabled = false
	s = await enter(0)
	you.life.data.cash = 0
	find(s,"拿起").use()
	find(s,"结账").use()
	check(you.life.data.cash==0 and folk.carry.is_empty(),"不开人生模式不花钱")
	you.global_position = Vector3(0,0.1,70)
	await frames(40)
	check(folk.shops.is_empty() and folk.get_child_count()==1,"走远回收")
	city.free()
	check(true,"")
