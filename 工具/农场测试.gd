extends SceneTree
## 农、林、牧、渔：包地种菜收菜、修水泵、过秤、三轮车摆摊、大棚、奶牛、羊和鸡、栽树、拉网、冬天的活、存档。都用真的按键走一遍。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/农场测试.gd [-- 种地 水泵 过秤 摆摊 大棚 牧场 羊圈 苗圃 鱼塘 冬天 存档]
const Book := preload("res://脚本/农场账.gd")
var failed := 0
var p: Player
var f                  # 农场.gd
var travel: Travel
var ui

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok:
		failed += 1
		push_error(title)

func frames(n: int) -> void:
	for i in n: await physics_frame

func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if done.call(): return true
		await physics_frame
	return false

func put(n: Node3D, v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = n.to_global(v)
	await frames(6)

func aim(to: Vector3) -> void:
	var v := (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func tap() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	root.push_input(key,true)

## 按下 E 不松，一直到 done 或者超时
func press(done := Callable(), seconds := 0.05, follow := Callable()) -> bool:
	p.touch_keys[KEY_E] = 1.0
	tap()
	var ok := false
	for i in int(maxf(seconds,0.05)*60):
		await physics_frame
		if follow.is_valid(): aim(follow.call())
		if done.is_valid() and done.call():
			ok = true
			break
	p.touch_keys.erase(KEY_E)
	await frames(2)
	return ok

## 身边提示带着这几个字的，转过去对准
func face(words: String, far := 4.5) -> Node3D:
	var best: Node3D
	var gap := far
	for h in f.find_children("*","StaticBody3D",true,false):
		if not h.has_meta("mid") or h.collision_layer!=2 or not h.can_use() or h.has_meta("田") or not h.prompt().contains(words): continue
		var d: float = (h.global_transform*(h.get_meta("mid") as Vector3)).distance_to(p.eye())
		if d<gap:
			gap = d
			best = h
	if best:
		aim(best.global_transform*(best.get_meta("mid") as Vector3))
		await frames(3)
		if p.target==best: return best
	print("  够不着「",words,"」 准星 ",p.target," ",p.target.prompt() if p.target and p.target.has_method("prompt") else ""," 最近 ",best," ",gap)
	p.ray.force_raycast_update()
	var c = p.ray.get_collider()
	print("    挡着的 ",c.get_path() if c else "没有"," ",c.prompt() if c and c.has_method("prompt") else ""," 满屏 ",p.full," 锁着 ",p.locked," 停着 ",paused," 梦 ",travel.dream.state," 人在 ",f.to_local(p.global_position)," 要的 ",best.position if best else Vector3.ZERO)
	return null

func use(words: String, done := Callable(), seconds := 0.05) -> bool:
	var h := await face(words)
	if not h: return false
	var follow := func() -> Vector3: return h.global_transform*(h.get_meta("mid") as Vector3)
	var r := await press(done,seconds,follow if done.is_valid() else Callable())
	return r if done.is_valid() else true

## 走到 spot 旁边再用
func at(n: Node3D, v: Vector3, words: String, done := Callable(), seconds := 0.05) -> bool:
	await put(n,v)
	return await use(words,done,seconds)

## 认准这只羊按住，它挣就跟着挪步
func pin(a, q, done: Callable, seconds: float) -> bool:
	var follow := func() -> Vector3:
		p.global_position = a.to_global(Vector3(q.at.x+0.8,0.1,q.at.y+0.8))
		return q.handle.global_transform*(q.handle.get_meta("mid") as Vector3)
	for o in a.flock:      # 挤在一块的先拨开
		if o!=q and o.node.visible and o.at.distance_to(q.at+Vector2(0.5,0.5))<1.3: o.at = Vector2(4.5,-2.5) if q.at.x<1 else Vector2(-4,1)
	var ok := false
	for k in 3:       # 头一下没按着就再按
		aim(follow.call())
		await frames(3)
		aim(follow.call())
		await frames(2)
		ok = await press(done,seconds,follow)
		if ok: break
	if not ok: print("  没按住：准星 ",p.target," ",p.target.prompt() if p.target else ""," 是它 ",p.target==q.handle," 进度 ",f._press.get("t",-1)," 羊 ",q.at," 白大夫 ",a.vet.at," 人 ",a.mine())
	return ok

func drop() -> void:
	if f.hand: f.clear()
	await frames(1)

## 对准地里第 i 格
func cell(patch, i: int, done := Callable(), seconds := 0.05) -> bool:
	var mid: Vector3 = patch.middle(i)
	await put(patch,Vector3(mid.x,0.1,mid.z+1.0))
	aim(patch.to_global(mid+Vector3.UP*0.12))
	await frames(3)
	if patch.looking()!=i:
		print("  没对准第 ",i," 格：",patch.looking()," ",p.target)
		return false
	var r := await press(done,seconds)
	return r if done.is_valid() else true

## 站到这片跟前，等人出来
func come(a) -> bool: return await until(func(): return a.people.all(func(q): return q.actor!=null),20)

func hours(h: float) -> void:
	# 拨钟时人没吃没睡，别饿晕了
	while h>0:
		p.life.data.needs = [100.0,100.0,100.0,100.0,100.0,100.0]
		travel.day_night.advance_time(minf(h,4))
		h -= 4
	await frames(3)

func season(q: int) -> void:
	travel.day_night.set_season(q)
	travel.day_night.hour = 10.0
	f.book().last = f.now()
	await frames(4)

func money() -> int: return p.life.data.cash

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(2)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	f = current_scene.get_node("农场")
	if f==null or not f.has_method("book") or f.areas.size()<7:
		print("农场没搭起来")
		quit(1)
		return
	p.life.data.enabled = true
	p.life.data.cash = 1000
	p.global_position = f.to_global(Vector3(-20,0.1,0))
	await season(1)
	var args := OS.get_cmdline_user_args()
	for part in [["场地",ground],["种地",planting],["水泵",pump],["过秤",scale],["摆摊",stall],["大棚",house],["牧场",dairy],["羊圈",sheep],["苗圃",trees],["鱼塘",pond],["冬天",winter],["存档",saves]]:
		if args.size() and not part[0] in args: continue
		print("── ",part[0])
		await drop()
		await part[1].call()
	print("农场测试失败数 ",failed)
	quit(1 if failed else 0)

func ground() -> void:
	check(f.areas.size()==7,"七片地方都在")
	for a in f.areas.values():
		await put(a,Vector3(0,0.1,-a.position.z))
		check(await come(a),"%s的人都到了"%a.name)
	check(ui.atlas.places.has("星兜沟农场"),"地图上找得到")
	var way: PackedVector2Array = ui.atlas.network.route(ui.atlas.places["十字路口"],ui.atlas.places["农场鱼塘"])
	check(way.size()>5 and way[-1].distance_to(Vector2(374,-185.6))<3 and Array(way).any(func(v): return v.distance_to(Vector2(102,-185.6))<4),"导航从村口沿路带到鱼塘")
	check(ui.atlas.network.edges.size()==ui.atlas.network.widths.size()*2 and not Array(ui.atlas.network.points.slice(-9)).has(Vector2(438,-185.6)),"车流用的路网没被动过")
	# 从大路一直走到东头，路上没东西挡
	await put(f,Vector3(-196,0.2,0))
	p.look_to(-PI/2,0)
	p.touch_keys[KEY_W] = 1.0
	p.touch_keys[KEY_SHIFT] = 1.0
	check(await until(func(): return f.to_local(p.global_position).x>80,90),"从大路口一路走到牧场门前")
	p.touch_keys.clear()

func planting() -> void:
	var a = f.areas["菜地"]
	var patch = a.patch
	travel.day_night.weather_mode = 1
	var cash := money()
	check(not patch.mine(),"地起初不归自己")
	check(await at(patch,Vector3(-2.2,0.1,patch.n.y*0.475),"包下",func(): return patch.mine(),3),"按手印包下露地")
	check(money()==cash-Book.RENT["地"],"租子付了")
	check(await cell(patch,0) and patch.cells()[0]==0,"空手翻不动地")
	check(await at(f.areas["场部"],Vector3(-9.8,0.1,2.4),"拿锄头"),"拿锄头")
	for i in 3: check(await cell(patch,i,func(): return patch.cells()[i*4]>0,3),"翻第 %d 格"%i)
	await drop()
	check(await at(f.areas["场部"],Vector3(-9.3,0.1,0.6),"买一把土豆种"),"买土豆种")
	check(f.holds("种子") and f.hand.crop==1,"种子在手里")
	for i in 3: await cell(patch,i)
	check(f.hand.n==Book.HANDFUL-3 and patch.cells()[1]==2.0,"种下三窝")
	await drop()
	travel.day_night.preview = 2      # 晴天，雨水不算
	await hours(4)
	check(patch.cells()[2]==0,"没浇水不长 %s"%patch.cells().slice(0,4))
	check(await at(patch,Vector3(-0.66,0.1,-2.2),"提闸"),"提闸放水")
	check(await until(func(): return patch.front>=patch.n.y,30),"水淌到南头")
	check(await use("落闸"),"落闸")
	check(patch.front<0 and patch.cells()[3]>0,"地浇湿了")
	await hours(20)
	check(patch.cells()[2]>=1,"土豆长熟了 %.2f"%patch.cells()[2])
	check(await cell(patch,0) and patch.cells()[1]==2.0,"土豆空手刨不出来")
	check(await at(a,Vector3(6.6,0.1,4.6),"拿个空筐"),"地头拿空筐")
	await put(patch,Vector3(2.5,0.1,-1.6))
	f.put_down()
	await frames(2)
	check(f.crates.size()==1,"筐搁在地头")
	f.take_tool("锄头")
	for i in 3: check(await cell(patch,i,func(): return patch.cells()[i*4+1]==0,3),"刨出第 %d 窝"%i)
	check(f.book().baskets[0].what=="土豆" and f.book().baskets[0].n==3,"土豆进了筐")
	check(patch.cells()[0]==0,"收完要重新翻")

func pump() -> void:
	var a = f.areas["菜地"]
	f.book().plots["地"][0] = f.day.date+5
	f.book().pump = [4,0]
	await at(a.patch,Vector3(-0.66,0.1,-2.2),"提闸")
	check(a.patch.front<0 and a.broken(),"抽多了水泵坏了，没有水")
	check(await at(a,Vector3(-10.8,0.1,-8.4),"拿扳手"),"拿扳手")
	for i in 4: check(await at(a,Vector3(-10.2,0.1,-8.7),"拧第 %d"%(i+1),func(): return f.book().pump[1]==i+2,3),"拧下第 %d 颗螺母"%(i+1))
	await drop()
	check(await at(a,Vector3(-10.2,0.1,-8.7),"套上新皮带",func(): return not a.broken(),4),"换上皮带")
	check(f.book().owed.get("老田",0)>0,"老田记了工钱")
	check(await at(a.patch,Vector3(-0.66,0.1,-2.2),"提闸") and a.patch.front>=0,"又有水了")
	a.patch.shut()

func scale() -> void:
	var a = f.areas["场部"]
	f.book().owed.clear()
	f.book().baskets.clear()
	f.book().baskets.append(f.basket("番茄",10,"地",a.position+Vector3(3.5,0.03,4.6)))
	f.sync()
	check(await at(a,Vector3(3.5,0.1,6.2),"抱起一筐番茄"),"抱起一筐番茄")
	check(await at(a,Vector3(3.5,0.1,3.4),"放上秤"),"放上秤")
	check(a.on_scale().n==10 and a._read.text=="16.0 斤","秤上有数")
	check(await use("拣两份") and p.life.data.pantry["番茄"].liang==32,"拣两份回家")
	var cash := money()
	check(await at(a,Vector3(1.8,0.1,2.4),"卖给老田"),"卖给老田")
	check(money()==cash+Book.price({"what":"番茄","n":8}) and f.book().baskets.is_empty(),"钱货两清")

func stall() -> void:
	var a = f.areas["场部"]
	f.book().baskets.clear()
	f.new_basket()
	f.hand.q.what = "茄子"
	f.hand.q.n = 10
	f.reload(f.hand.q)
	var trike: Trike = a.trike
	await put(trike,Vector3(-0.8,0.1,2.0))
	check(await use("装上车"),"装上三轮车")
	check(a.aboard().size()==1,"筐在车斗里")
	await put(trike,Vector3(0.6,0.1,1.7))
	aim(trike.global_position+trike.global_basis*Vector3(0.7,0.7,0))
	await frames(3)
	tap()
	await frames(5)
	check(p.riding==trike,"骑上三轮车")
	p.touch_keys[KEY_W] = 1.0
	await frames(90)
	p.touch_keys.clear()
	check(trike.speed>1,"开得动")
	trike.speed = 0
	trike.leave()
	await frames(3)
	trike.global_position = Vector3(60,0.05,228)
	p.global_position = Vector3(60,0.1,231.5)
	await frames(5)
	var cash := money()
	check(await until(func(): return a._buyers.any(func(b): return b.get_meta("state","")=="等"),60),"乡亲围过来")
	var b = a._buyers.filter(func(x): return x.get_meta("state","")=="等")[0]
	p.global_position = a.to_global(b.at)+Vector3(1.4,0.1,1.0)
	await frames(4)
	check(await use("称给"),"称给乡亲")
	check(money()>cash and a.aboard()[0].n<10,"卖出去一份，收了钱")
	trike.park(trike.initial_transform)
	f.book().baskets.clear()
	f.sync()

func house() -> void:
	var a = f.areas["大棚"]
	f.book().owed.clear()
	travel.day_night.hour = 8.0
	await put(a,Vector3(-12.1,0.1,-1.6))
	check(await use("换上工装"),"换上工装")
	check(f.duty=="大棚" and p._avatar.duty=="农工","上岗了")
	check(await at(a,Vector3(-15.6,0.1,6.6),"把草帘卷",func(): return a.today().get("卷",false),7),"摇绞盘把草帘卷起来")
	check(await at(a,Vector3(10.9,0.1,3.0),"拿个果箱"),"拿果箱")
	var n := 0
	for i in a._fruits.size():
		if n>=5: break
		var q: Array = a._fruits[i]
		if not q[2] or not q[0].visible: continue
		await put(a,q[0].position*Vector3(1,0,1)+Vector3(1.0 if q[0].position.x<8 else -1.0,0.1,0.0))
		aim(q[0].global_position)
		await frames(3)
		if p.target==q[1]:
			await press()
			n += 1
	check(f.hand.get("n",0)>=4,"摘下 %d 个红番茄"%f.hand.get("n",0))
	check(await at(a,Vector3(9.6,0.1,1.0),"倒上案子"),"倒上案子")
	while not a._sort.is_empty():
		if not await use("放进%s箱"%("大" if a._sort.big else "小")): break
	check(a._sort.is_empty() and f.book().owed.get("段姨",0)>0,"分好大小，记了工钱")
	await hours(3)
	check(a.today().get("base",0)>0,"底薪在攒")
	var cash := money()
	await put(a,Vector3(8.0,0.1,-0.5))
	check(await use("领工钱"),"找段姨领钱")
	check(money()>cash and f.book().owed["段姨"]==0,"工钱到手")
	await at(a,Vector3(-12.1,0.1,-1.6),"脱下工装")
	check(f.duty=="","下班")

func dairy() -> void:
	var a = f.areas["牧场"]
	travel.day_night.date += 1 if travel.day_night.date%4==0 else 0
	travel.day_night.hour = 9.0
	await frames(3)
	check(await at(a,Vector3(-2.8,0.1,-5.4),"换上工装"),"换上牧场工装")
	check(await at(a,Vector3(0,0.1,-19.2),"打开栏门"),"开栏门")
	# 绕到牛后头赶
	var got := false
	for k in 60*70:
		var c = null
		for q in a.cows: if q.stall<0 and a.YARD.grow(1).has_point(q.at) and (c==null or q.at.y>c.at.y): c = q
		if c: p.global_position = a.to_global(Vector3(c.at.x,0.1,c.at.y-2.4))
		p.velocity = Vector3.ZERO
		await physics_frame
		if a.stalls.any(func(q): return q.step==1):
			got = true
			break
	check(got,"牛赶进奶厅，站进牛位")
	if not got: return
	var i: int = range(4).filter(func(k): return a.stalls[k].step==1)[0]
	var side := Vector3(a.STALLS[i]+1.55,0.1,a.STALL_Z+0.6)
	check(await at(a,side,"温毛巾",func(): return a.stalls[i].step==2,4),"擦洗")
	check(await at(a,side,"套上奶杯"),"套杯")
	check(await until(func(): return a.stalls[i].t>=a.FLOW,40),"奶柱涨满")
	check(await at(a,side,"摘杯"),"摘杯")
	check(a.stalls[i].step==4 and f.book().owed.get("乌兰",0)>0,"记了工钱")
	check(await at(a,side,"解开颈枷"),"放牛回去")
	check(await until(func(): return a.cows.any(func(c): return c.stall<0 and a._milked(a.cows.find(c)) and a.YARD.has_point(c.at)),40),"牛自己走回运动场")
	# 接生
	while travel.day_night.date%4!=0: travel.day_night.date += 1
	travel.day_night.hour = 10
	await frames(10)
	check(a._dam.size()>0,"产房里有母牛")
	var from: int = f.book().owed["乌兰"]
	await put(a,a.PEN+Vector3(0.2,0.2,3.2))
	aim(a.to_global(a.PEN+Vector3(0,0.6,1.2)))
	await frames(3)
	await press()
	for k in 60*60:
		if a._birth.get("stage","")!="拉": break
		if a._pushing(): p.touch_keys[KEY_E] = 1.0
		else: p.touch_keys.erase(KEY_E)
		await physics_frame
	p.touch_keys.erase(KEY_E)
	check(a._birth.get("stage","")=="擦","跟着使劲把小牛拉出来")
	check(await use("干草",func(): return a.today().get("接生",false),5),"擦干小牛")
	check(f.book().calves==1 and f.book().owed["乌兰"]>from and a._kids.size()==1,"小牛进了牛栏")
	f.take_off("")

func sheep() -> void:
	var a = f.areas["羊圈"]
	travel.day_night.hour = 9.0
	if travel.day_night.date%2: travel.day_night.date += 1
	await frames(5)
	check(await at(a,Vector3(10.6,0.1,-1.3),"抱一捆草"),"抱草")
	check(await at(a,Vector3(-4.4,0.1,-0.4),"添进槽"),"添草")
	check(a.today().get("草",0)==1 and a._hay[0].visible,"槽里有草")
	# 捡蛋
	f.book().baskets.clear()
	f.new_basket()
	var eggs: Array = range(a.NESTS).filter(func(i): return a._eggs[i][0].visible)
	for i in eggs.slice(0,3): await at(a,a._eggs[i][0].position*Vector3(1,0,1)+Vector3(0,0.1,1.2),"捡鸡蛋")
	check(f.hand.get("q",{}).get("n",0)==3,"捡了三个蛋")
	check(await at(a,Vector3(4.2,0.1,7.8),"把鸡蛋交给"),"交给石大爷")
	check(f.book().owed.get("石大爷",0)>0,"记了工钱")
	# 打针
	check(await until(func(): return a.vet.present(),20),"白大夫来了")
	var q = a.flock.filter(func(x): return a._inside(x) and x.own<0)[2]
	await put(a,Vector3(q.at.x+0.9,0.1,q.at.y+0.9))
	check(await pin(a,q,func(): return q.shot,8),"按住羊打了一针")
	# 放羊
	a.want_open = true
	var chase := func(outward: bool) -> bool:
		for k in 60*60:
			var left: Array = a.flock.filter(func(x): return x.node.visible and a._inside(x)==outward)
			if left.is_empty(): return true
			left.sort_custom(func(x,y): return (x.at.y>y.at.y)==outward)
			var s = left[0]
			p.global_position = a.to_global(Vector3(s.at.x+0.2,0.1,s.at.y+(-1.6 if outward else 1.6)))
			p.velocity = Vector3.ZERO
			await physics_frame
		for x in a.flock: if x.node.visible: print("    羊 ",x.at," 朝 ",x.goal," 快慢 ",x.speed)
		return false
	check(await chase.call(true),"羊都赶出去了")
	await put(a,Vector3(30,0.1,30))
	await until(func(): return a.has_meta("饱"),90)
	check(a.has_meta("饱"),"羊吃饱了")
	check(await chase.call(false),"羊都赶回来了")
	a.want_open = false
	await frames(10)
	check(a.today().get("放羊",false),"关上门，算一趟放羊")
	# 养自己的羊
	var cash := money()
	check(await at(a,a._lambs[0][0].position*Vector3(1,0,1)+Vector3(-1.6,0.1,0.6),"买下这只羊羔"),"买羊羔")
	check(money()==cash-Book.LAMB and a.flock[a.FLOCK].node.visible,"羊羔进了群")
	f.book().sheep[0] = [f.now()-24*7,5]
	await frames(3)
	q = a.flock[a.FLOCK]
	if not a._inside(q): q.at = Vector2(3,1.5)
	a.today()["针"] = 3
	await put(a,Vector3(q.at.x+0.9,0.1,q.at.y+0.9))
	check(await pin(a,q,func(): return f.book().sheep.is_empty(),6),"长大了卖掉")
	check(money()==cash-Book.LAMB+190,"卖的钱对得上")
	# 春天抓绒
	await season(0)
	f.take_tool("梳子")
	q = a.flock[1]
	await put(a,Vector3(q.at.x+0.9,0.1,q.at.y+0.9))
	check(await pin(a,q,func(): return q.shorn,6),"春天抓绒")

func trees() -> void:
	var a = f.areas["苗圃"]
	await season(0)
	var t: Array = f.book().trees[0]
	var by: Vector3 = a._pit(0)+Vector3(0.2,0.1,1.5)
	check(await at(a,Vector3(-17.9,0.1,-4.1),"拿铁锹"),"拿铁锹")
	check(await at(a,by,"挖树坑",func(): return t[0]==1,5),"挖坑")
	await drop()
	check(await at(a,Vector3(18,0.1,-1.2),"抱一棵"),"抱树苗")
	check(await at(a,by,"把树苗放进"),"放进坑里")
	await put(a,by)
	await until(func(): return absf(a._lean(0))>0.25,5)
	await use("扶直")
	check(t[0]==2,"歪着按不算")
	await until(func(): return absf(a._lean(0))<0.05,5)
	await use("扶直")
	check(t[0]==3,"扶直了")
	f.take_tool("铁锹")
	check(await at(a,by,"填土",func(): return t[0]==4,5),"填土")
	await drop()
	check(await at(a,Vector3(20.6,0.1,5.6),"打一桶水"),"打水")
	check(await at(a,by,"浇定根水") and t[0]==5,"浇水，栽活了")
	var small: float = a.pits[0][0].get_node("树").scale.x
	await hours(23)
	await hours(23)
	await hours(23)
	check(a.pits[0][0].get_node("树").scale.x>small,"过几天树长高了")

func pond() -> void:
	var a = f.areas["鱼塘"]
	await season(1)
	check(await at(a,Vector3(-8.3,0.1,-a.D-3.4),"提一桶鱼食"),"提鱼食")
	await put(a,Vector3(0,0.9,-a.D+1.6))
	for i in 5:
		await use("撒一把鱼食")
		await frames(70)
	check(a.today().get("喂",0)==5 and f.book().owed.get("于叔",0)>0,"喂了五把")
	check(await at(a,Vector3(a.START-0.9,1.0,a.D+1.3),"攥住网绳"),"攥住网绳")
	p.look_to(-PI/2,0)
	p.touch_keys[KEY_W] = 1.0
	check(await until(func(): return a.net=="捞",40),"沿塘埂走到东头，网收住了")
	p.touch_keys.clear()
	check(await at(a,Vector3(-6.65,0.1,-a.D-3.6),"拿抄网"),"拿抄网")
	await put(a,Vector3(a.END+1.8,1.0,a.D+1.1))
	for i in a.HAUL:
		await use("捞！")
		await frames(50)
	check(a.today().get("网",false) and a.net=="","一网鱼捞完")
	check(p.life.data.pantry.has("鲤鱼"),"带回家一条鱼")
	await drop()
	await put(a,Vector3(0,0.1,0))
	await frames(20)
	check(p.stride==0.5 and a.mine().y<0.2,"夏天下塘是蹚水")
	await put(a,Vector3(0,0.1,-a.D-8))
	await frames(4)
	check(p.stride==1.0,"上岸照常走")

func winter() -> void:
	await season(3)
	var a = f.areas["鱼塘"]
	check(f.frozen(),"冬天地冻了")
	await put(a,Vector3(-7,1.2,1))
	await frames(40)
	check(absf(a.mine().y-a.LEVEL)<0.1,"能站在冰上")
	f.take_tool("冰镩")
	check(await at(a,a._holes[1][0].position+Vector3(0.3,0.1,1.5),"凿冰眼",func(): return 1 in a.today().get("冰",[]),6),"凿开冰眼")
	await drop()
	a = f.areas["苗圃"]
	f.take_tool("刷子")
	check(await at(a,a._white[0][0].position+Vector3(-1.5,0.1,0),"刷白",func(): return 0 in a.today().get("刷",[]),6),"老树刷白")
	await drop()
	a = f.areas["菜地"]
	f.book().plots["地"][0] = f.day.date+9
	f.book().plots["棚"][0] = f.day.date+9
	f.take_tool("锄头")
	var i := 20
	f.book().plots["地"][1] = Book.blank("地")
	a.patch.refresh()
	await cell(a.patch,i,func(): return a.patch.cells()[i*4]>0,2)
	check(a.patch.cells()[i*4]==0,"露地冻得翻不动")
	var patch = f.areas["大棚"].patch
	check(await cell(patch,i,func(): return patch.cells()[i*4]>0,3),"棚里照样能翻")
	await drop()
	f.take({kind="种子",title="种子",mesh=f.Art.load_mesh("种子"),two=true,crop=3,n=1})
	await cell(patch,i)
	check(patch.cells()[i*4+1]==4.0 and f.empty(),"棚里种下番茄，种子用完")
	check(await at(patch,Vector3(-0.66,0.1,1.0),"提闸"),"棚里提闸")
	await until(func(): return patch.front>=patch.n.y,20)
	patch.shut()
	await hours(20)
	check(patch.cells()[i*4+2]>0.5,"冬天棚里长着")

func saves() -> void:
	var d: Dictionary = p.life.data
	check(p.life.valid(d),"存档校验")
	var old := d.duplicate(true)
	old.erase("farm")
	check(p.life.valid(old),"老存档没有这一项也能读")
	for bad in [["last",NAN],["calves",-1],["baskets",[{"what":"金子","n":1,"at":"地","pos":Vector3.ZERO}]],["owed",{"路人":3}],["trees",[]],["pump",[0,9]]]:
		var x := d.duplicate(true)
		x.farm[bad[0]] = bad[1]
		check(not p.life.valid(x),"坏档认得出：%s"%bad[0])
	f.book().baskets.clear()
	f.book().trees[3] = [5,f.now()-48.0,0.0]
	p.global_position = f.to_global(Vector3(-110,0.1,-4))
	await frames(3)
	f.new_basket()
	f.hand.q.what = "大葱"
	f.hand.q.n = 6
	await frames(3)
	check(ui.Saves.save_game(current_scene,travel.dream,travel),"抱着筐存档")
	f.lose(f.hand.q)
	f.book().trees[3] = [0,0.0,0.0]
	ui.Saves.restore(current_scene,travel.dream,travel)
	await frames(5)
	check(f.empty() and f.book().baskets.size()==1 and f.book().baskets[0].n==6 and f.crates.size()==1,"读档后筐在脚边，货没丢")
	check(f.book().trees[3][0]==5 and f.areas["苗圃"].pits[3][0].has_node("树"),"栽的树还在")
	f.wear("大棚")
	travel.arrange(true)
	await frames(5)
	travel.arrange(false)
	p.global_position = f.to_global(Vector3(-20,0.1,0))
	await frames(5)
	check(f.is_inside_tree() and f.crates.size()==1,"进城再回来，农场照旧")
	f.take_off("")
