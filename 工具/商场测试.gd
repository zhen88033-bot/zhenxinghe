extends SceneTree
## 在真的城里走进商场、挨样玩一遍。DREAM_TEST=1，APPDATA 隔离后 --headless --fixed-fps 60 --script res://工具/商场测试.gd
const PLOTS := ["振远广场","维月里购物中心","海阔广场","百族商场","万汇广场"]
var fails := 0
var checks := 0
var p: Player
var city: City
var stream
var life
var lines := []

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	create_timer(280,true,false,true).timeout.connect(func():
		print("测试超时")
		quit(1))
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("失败 ",what)

func ticks(n: int) -> void: for i in n: await physics_frame

## 按着 W 朝目标走，坐标是商场的
func go(face: Transform3D,to: Vector3,most := 900) -> bool:
	for i in most:
		var v := to-face.affine_inverse()*city.to_local(p.global_position)
		v.y = 0
		if v.length()<0.25:
			p.touch_keys.clear()
			return true
		var w := city.global_basis*face.basis*v
		p.look_to(atan2(-w.x,-w.z),0)
		p.touch_keys[KEY_W] = 1.0
		await physics_frame
	p.touch_keys.clear()
	print("  停在 ",here(face)," 目标 ",to)
	return false

func here(face: Transform3D) -> Vector3: return face.affine_inverse()*city.to_local(p.global_position)

func put(face: Transform3D,at: Vector3,look := Vector3.INF) -> void:
	p.touch_keys.clear()
	p.global_position = city.to_global(face*at)
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	city.follow(city.to_global(face*at))
	await ticks(3)
	if look!=Vector3.INF:
		aim(face,look)
		await ticks(3)

func aim(face: Transform3D,look: Vector3) -> void:
	var v := (city.to_global(face*look)-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

## 准星对着什么就按什么
func hint() -> String:
	p._find_target()
	return p.target.prompt() if p.target else ""

func use() -> void: if p.target: p.target.use()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"): return quit(2)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	p = ui.player
	city = travel.city
	ui.day_night.running = false
	ui.day_night.hour = 14
	travel.arrange(true)
	p.notice.connect(func(t: String): lines.append(t))
	stream = city._details.interiors
	life = stream.life
	await ticks(5)
	var titles: Array = stream.blocks.map(func(q): return q.title)
	for t in PLOTS: check(titles.has(t),"登记了内景 "+t)
	var part := OS.get_cmdline_user_args()   # 不给就全跑
	for q in stream.blocks if part.is_empty() or "进出" in part else []:   # 商圈五座：从门外广场一路走进大厅，再走出来
		await put(q.face,Vector3(3.75,0.3,8.5))
		for i in 60:
			await physics_frame
			if stream.current and stream.current.key==q.key: break
		check(stream.current and stream.current.key==q.key,"走近就开 "+q.title)
		check(await go(q.face,Vector3(3.75,0,5)) and await go(q.face,Vector3(4.35,0,1.5)) and await go(q.face,Vector3(4.35,0,-3)) and await go(q.face,Vector3(4.35,0,-9.6)),"走进 "+q.title)
		check(stream.inside(stream.current,city.to_local(p.global_position)),"人在里头 "+q.title)
		check(await go(q.face,Vector3(4.35,0,-3)) and await go(q.face,Vector3(4.35,0,5)),"走出 "+q.title)
	if part.is_empty() or "扶梯" in part or "玩法" in part: await play(stream.blocks[0].face,part.is_empty() or "扶梯" in part,part.is_empty() or "玩法" in part)
	print("铺设最久 %.1f ms" % (stream.peak/1000.0))
	print("商场测试 ",checks," 项，失败 ",fails)
	travel.arrange(false)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(fails>0))

func play(face: Transform3D,rides: bool,games: bool) -> void:
	await put(face,Vector3(4.35,0.1,-9.6))
	for i in 400:
		await physics_frame
		if stream.mall.jobs.is_empty() and life.todo.is_empty(): break
	check(stream.mall.jobs.is_empty() and life.todo.is_empty(),"布置完")
	var m: Dictionary = stream.mall.marks
	var d: Dictionary = p.life.data
	d.enabled = true
	d.cash = 1000
	# 扶梯：走上去站着不动
	for q in stream.mall.steps if rides else []:
		var a: Vector3 = q.low if q.up else q.high
		var z: Vector3 = q.high if q.up else q.low
		var out := Vector3(0,0,signf(a.z-z.z))
		await put(face,a+out*1.3+Vector3.UP*0.05)
		await go(face,a-out*0.4)
		for i in 1400:
			await physics_frame
			if i>300 and absf(here(face).y-z.y)<0.05: break
		check(absf(here(face).y-z.y)<0.12 and not p.locked,"扶梯送到 %d 层%s %s" % [q.floor+1,"上" if q.up else "下",here(face)])
		check(await go(face,z-out*1.3),"走下扶梯")
	if not games: return
	# 滑冰：换鞋、滑一圈、走开
	await put(face,m["冰鞋"]+Vector3(0.9,0.05,1.3),m["冰鞋"]+Vector3(0.9,0.9,0))
	check(hint().begins_with("换冰鞋"),"冰鞋柜台 "+hint())
	use()
	check(not life.skate.is_empty() and d.cash==985,"换上冰鞋")
	var ice: Rect2 = m["冰"]
	var c := ice.get_center()
	await put(face,Vector3(c.x+ice.size.x*0.3,0.1,c.y))
	check(p.grip<0.2 and p.stride>1.5,"冰上滑 %.2f %.2f" % [p.grip,p.stride])
	for k in range(1,15):
		var a := -k*TAU/12
		await go(face,Vector3(c.x+cos(a)*ice.size.x*0.3,0,c.y+sin(a)*ice.size.y*0.28),240)
	check(life.skate.lap>=1,"滑完一圈 "+str(life.skate))
	await put(face,Vector3(4.35,0.1,-9.6))
	check(p.grip==1.0 and p.stride==1.0,"下了冰恢复")
	# 抓娃娃
	var t: Transform3D = m["娃娃机"][0]
	var got := false
	for turn in 12:
		await put(face,t*Vector3(0.1,0.05,1.25),t*Vector3(0.28,0.78,0.66))
		if turn==0: check(hint().begins_with("投币"),"娃娃机 "+hint())
		p._find_target()
		use()
		var q: Dictionary = life.claws[0]
		if q.step!="玩":
			check(false,"投币没反应 "+hint())
			break
		q.goal = q.toys[0].at   # 用键一格格挪也是改它
		await ticks(200)
		use()
		for i in 900:
			await physics_frame
			if q.step=="": break
		if q.out:
			await ticks(45)
			aim(face,t*Vector3(-0.30,0.38,0.60))
			await ticks(3)
			check(hint().begins_with("拿出"),"出货口 "+hint())
			use()
			got = life.held.get("kind","")=="玩偶"
			break
	check(got,"抓到一只娃娃")
	aim(face,t*Vector3(-0.38,0.82,0.66))
	await ticks(3)
	check(hint()!="","左键够得着")
	# 投篮
	t = m["投篮"][0]
	await put(face,t*Vector3(0,0.05,3.6),t*Vector3(0,0.85,2.6))
	check(hint().begins_with("投币开球"),"投篮机 "+hint())
	use()
	for i in 12:
		aim(face,t*Vector3(0,2.55,0))
		await ticks(30)
		use()
	await ticks(100)
	check(life.hoops[0].score>=8,"对准就进 "+str(life.hoops[0].score))
	await ticks(60*40)
	check(life.hoops[0].time<0 and life.tickets>0,"到点吐奖票 "+str(life.tickets))
	# 打地鼠
	t = m["地鼠"]
	await put(face,t*Vector3(0,0.05,1.35),t*Vector3(0,0.85,0))
	check(hint().begins_with("投币开始"),"打地鼠 "+hint())
	use()
	for i in 1900:
		await physics_frame
		if life.moles.time<0: break
		for o in life.moles.list:
			if o.up>0.8 and o.want==1.0:
				aim(face,t*(o.at+Vector3.UP*0.07))
				p._find_target()
				use()
				break
	check(life.moles.time<0 and lines.any(func(s): return s.begins_with("敲中") and not s.begins_with("敲中 0")),"敲中地鼠")
	life.tickets = maxi(life.tickets,12)
	await put(face,m["奖品"]+Vector3(0,0.05,1.4),m["奖品"]+Vector3(0,0.8,0))
	check(hint().begins_with("换玩偶"),"奖品柜 "+hint())
	use()
	check(life.held.get("kind","")=="玩偶","换到玩偶")
	# 蹦床
	var r: Rect2 = m["蹦床"]
	await put(face,Vector3(r.get_center().x,5.2*2+0.6,r.get_center().y))
	var top := 0.0
	p.touch_keys[KEY_SPACE] = 1.0
	for i in 240:
		await physics_frame
		top = maxf(top,here(face).y)
	p.touch_keys.clear()
	check(top>5.2*2+1.8,"弹起来 %.2f" % (top-5.2*2))
	# 海洋球里走不快，走得出来
	r = m["球池"]
	await put(face,Vector3(r.get_center().x,5.2*2+0.4,r.get_center().y))
	check(p.stride==0.5,"海洋球")
	# 电影：买票、爆米花、坐下吃、中途起身
	var bar: Vector3 = m["影城柜台"]
	await put(face,bar+Vector3(-1.9,0.05,1.5),bar+Vector3(-1.9,1.1,0.1))
	check(hint().begins_with("买张电影票"),"售票 "+hint())
	use()
	life._drop()
	await put(face,bar+Vector3(1.0,0.05,1.5),bar+Vector3(1.0,1.2,0.1))
	check(hint().contains("爆米花"),"爆米花 "+hint())
	use()
	check(life.film and life.held.get("kind","")=="爆米花","票和爆米花")
	check(await go(face,Vector3(-7,0,-28.9)) and await go(face,Vector3(-15,0,-30.5)) and await go(face,Vector3(-15,0,-34)),"走进放映厅")
	var chair: Array = m["座"][m["座"].size()/2]
	life.sit(chair[0],chair[1],true)
	await ticks(30)
	check(life.seat and p.shop_seated and not p.locked,"坐着看")
	check(hint().begins_with("吃爆米花"),"坐着按得到 "+hint())
	use()
	check(life.held.bites==9,"吃一把")
	p.touch_keys[KEY_W] = 1.0
	await ticks(30)
	p.touch_keys.clear()
	check(not life.seat and not p.shop_seated,"看到一半起身")
	# 一楼：扭蛋、冰淇淋，走出门票作废
	check(m.has("扭蛋") or life.root!=null,"一楼有摊")
	await put(face,Vector3(4.35,0.1,-9.6))
	var stalls: Array = life.root.find_children("*","StaticBody3D",true,false).filter(func(q): return "words" in q and (q.words.call() as String).contains("甜筒"))
	check(stalls.size()==6,"六种口味 "+str(stalls.size()))
	life._drop()
	stalls[2].use()
	await ticks(100)
	check(life.held.get("kind","")=="甜筒","拿到甜筒")
	var eggs: Array = life.root.find_children("*","StaticBody3D",true,false).filter(func(q): return "words" in q and (q.words.call() as String).begins_with("扭一个"))
	check(eggs.size()==6,"六台扭蛋 "+str(eggs.size()))
	eggs[1].use()
	await ticks(90)
	check(eggs[1].prompt()=="打开扭蛋","扭出来了 "+eggs[1].prompt())
	eggs[1].use()
	check(life.held.get("kind","")=="玩偶","扭蛋里是玩偶")
	await go(face,Vector3(4.35,0,-3))
	await go(face,Vector3(4.35,0,5))
	await ticks(5)
	check(life.held.is_empty() and not life.film and life.tickets==0 and p.grip==1.0,"出了门都清了")
