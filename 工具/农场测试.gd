extends SceneTree
## 农、林、牧、渔：包地种菜收菜、修水泵、过秤、三轮车摆摊、大棚、奶牛、羊和鸡、栽树、拉网、冬天的活、存档。都用真的按键走一遍。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/农场测试.gd [-- 种地 水泵 过秤 摆摊 大棚 牧场 羊圈 苗圃 鱼塘 冬天 运奶 大田 菜园 存档 现场反馈 物件交接 新品]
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
	for part in [["场地",ground],["种地",planting],["水泵",pump],["过秤",scale],["摆摊",stall],["大棚",house],["牧场",dairy],["羊圈",sheep],["苗圃",trees],["鱼塘",pond],["冬天",winter],["运奶",haul],["大田",fields],["菜园",garden],["存档",saves],["现场反馈",work_feedback],["物件交接",new_work],["班组",cooperation],["新品",produce],["集货",shipping]]:
		if args.size() and not part[0] in args: continue
		print("── ",part[0])
		await drop()
		await part[1].call()
	print("农场测试失败数 ",failed)
	quit(1 if failed else 0)

func ground() -> void:
	check(f.areas.size()==9,"九片地方都在")
	for a in f.areas.values():
		if a.name=="菜园": continue
		await put(a,Vector3(0,0.1,-a.position.z if a.name!="大田" else 8.0))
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
	var supply_before := Book.Supply.available(p.life,"farm_veg","veg")
	check(await at(a,Vector3(1.8,0.1,2.4),"卖给老田"),"卖给老田")
	check(money()==cash+Book.price({"what":"番茄","n":8}) and f.book().baskets.is_empty(),"钱货两清")
	check(Book.Supply.available(p.life,"farm_veg","veg")==supply_before+8,"真实过秤仅剩余8份入企业源库，玩家自留2份不供货")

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
	check(trike.position.is_equal_approx(a.position+Vector3(9.5,0.05,4.5)),"三轮车复位停回场部，给奶罐车留出道路")
	f.book().baskets.clear()
	f.sync()

func key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e,true)
	await frames(2)

func post(which: String): return f.jobs[which].post

## 找管事的应聘，答两句，开始试工
func apply(which: String, where: Vector3) -> bool:
	var a = f.areas[which]
	var j = post(which)
	p.life.data.erase("trade")
	f.book().done.erase(j.unit.boss)
	j.changed.emit()
	await put(a,where)
	await come(a)
	if not await use("跟%s说话"%j.unit.boss): return false
	check(ui.asks.asking() and f.jobs[which]._paper.visible,"红纸贴着，%s当面问话"%j.unit.boss)
	await key(KEY_2)
	check(ui.asks.asking(),"接着问下一句")
	await key(KEY_1)
	return j.trying

func house() -> void:
	var a = f.areas["大棚"]
	f.book().owed.clear()
	travel.day_night.hour = 8.0
	var j = post("大棚")
	check(await at(a,Vector3(-12.1,0.1,-1.6),"先跟她谈") and f.duty=="","没应聘领不了工装")
	check(await apply("大棚",Vector3(8.0,0.1,-0.5)),"段姨让试一件")
	check(await at(a,Vector3(-15.6,0.1,6.6),"把草帘卷",func(): return a.today().get("卷",false),7),"摇绞盘把草帘卷起来")
	check(j.row().on and j.row().owed>0 and not j.trying and not f.jobs["大棚"]._paper.visible,"试工过了：录用，这件给钱，红纸揭了")
	await put(a,Vector3(-12.1,0.1,-1.6))
	check(await use("换上工服"),"换上工装")
	check(f.duty=="大棚" and p._avatar.duty=="农工","上岗了")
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
	var supply_before := Book.Supply.available(p.life,"farm_veg","veg")
	var sorted: int = f.hand.n
	check(await at(a,Vector3(9.6,0.1,1.0),"倒上案子"),"倒上案子")
	check(Book.Supply.available(p.life,"farm_veg","veg")==supply_before,"倒箱待分不入库")
	while not a._sort.is_empty():
		if not await use("放进%s箱"%("大" if a._sort.big else "小")): break
	check(a._sort.is_empty() and j.row().done==1,"分好大小，记了工钱")
	check(Book.Supply.available(p.life,"farm_veg","veg")==supply_before+sorted,"分拣完成才按真实果实份数入库")
	await hours(3)
	check(j.row().base>0,"底薪在攒 %d"%j.row().base)
	var cash := money()
	await put(a,Vector3(8.0,0.1,-0.5))
	check(await use("跟段姨说话"),"找段姨结账")
	await key(KEY_2)
	check(money()>cash and j.row().owed==0,"工钱到手")
	check(f.duty=="","下班")

func dairy() -> void:
	var a = f.areas["牧场"]
	# 大棚段可能已走到上午11点，不能把同一天时钟拨回9点让已挤的牛重新产奶。
	travel.day_night.date += 1
	if travel.day_night.date%4==0: travel.day_night.date += 1
	travel.day_night.hour = 9.0
	await frames(3)
	var j = post("牧场")
	check(await apply("牧场",Vector3(3.2,0.1,-6.6)),"乌兰让先挤一头")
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
	var real_kg:=Book.DairyCare.yield_kg(f.book(),travel.day_night.date)
	check(await at(a,side,"摘杯"),"摘杯")
	check(a.stalls[i].step==4 and j.row().on and j.row().owed>0,"试工过了，记了工钱")
	check(f.book().milk.tank==real_kg,"真实当前养护产量进罐")
	check(await at(a,side,"解开颈枷"),"放牛回去")
	check(await until(func(): return a.cows.any(func(c): return c.stall<0 and a._milked(a.cows.find(c)) and a.YARD.has_point(c.at)),40),"牛自己走回运动场")
	check(await at(a,Vector3(-2.8,0.1,-5.4),"换上工服") and f.duty=="牧场","换上牧场工装")
	# 接生
	while travel.day_night.date%4!=0: travel.day_night.date += 1
	travel.day_night.hour = 10
	await frames(10)
	check(a._dam.size()>0,"产房里有母牛")
	var from: int = j.row().owed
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
	check(f.book().calves==1 and j.row().owed>from and a._kids.size()==1,"小牛进了牛栏")
	f.take_off("")

func sheep() -> void:
	var a = f.areas["羊圈"]
	travel.day_night.hour = 9.0
	if travel.day_night.date%2: travel.day_night.date += 1
	await frames(5)
	check(await at(a,Vector3(10.6,0.1,-1.3),"抱一捆草"),"抱草")
	# 贴着木槽操作，免得游走的羊横在准星前
	check(await at(a,Vector3(-5.36,0.1,-0.6),"添进槽"),"添草")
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
	var wool_before := Book.Supply.available(p.life,"farm_wool","wool")
	check(await pin(a,q,func(): return q.shorn,6),"春天抓绒")
	check(Book.Supply.available(p.life,"farm_wool","wool")==wool_before+1,"公羊一把绒实际入企业源库")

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
	await until(func(): return absf(a._lean(0))>0.25,5)
	check(await use("扶直",func(): return t[0]==3,3),"歪苗可按住扶稳")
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

## 奶罐车：自己开来，接管、开阀、关阀、收管，开走，两个钟头后乳品厂接得到
func haul() -> void:
	var a = f.areas["牧场"]
	var t = a.truck
	var j = post("牧场")
	var r: Dictionary = j.row(true)
	r.on = true
	t.reset()
	f.book().milk.tank = 0.0
	f.book().milk.runs.clear()
	if travel.day_night.date%4==0: travel.day_night.date += 1
	f.today().erase("早奶")
	var round_kg:=Book.DairyCare.yield_kg(f.book(),travel.day_night.date)*6
	Book.crew_milk(p.life,travel.day_night.date,"早奶",6,[2,3,4,5]) # 两头实际有限产出。
	travel.day_night.hour = 10.1
	# 前几段跳过了几个季节，运奶从当天在岗的工人开始。
	r.last = j.today()
	f.book().milk.last = travel.day_night.date*2-1
	await put(a,Vector3(-2.8,0.1,-5.4))
	await come(a)
	check(await use("换上工服") and f.duty=="牧场","换上牧场工装")
	check(t.state=="来","十点奶罐车来了")
	var before: Dictionary = f.book().milk.duplicate(true)
	f.reset()
	await frames(4)
	check(t.state=="来" and f.book().milk==before,"进场时重载不扣奶、不造车次，车重新进场")
	var before_today: Dictionary = f.book().today.duplicate(true)
	var before_supply: Dictionary = Book.Supply.data(p.life).duplicate(true)
	t.leave()
	var sent: Array = f.book().milk.runs
	check(sent.size()==1 and sent[0][1]==round_kg and sent[0][2]==0,"车还在路上就离开，乌兰装走整罐奶")
	f.book().milk = before
	f.book().today = before_today
	p.life.data.trade.supply = before_supply
	await frames(4)
	await put(a,Vector3(14.0,0.1,-3.0))
	# 站在路当中，车停下来等
	var arrived := await until(func(): return t._car.position.x>-60,45)
	if not arrived: print("进场异常 ",t.state,t._car.position,t._stuck," 三轮 ",a.to_local(f.areas["场部"].trike.global_position)," 账 ",f.book().milk)
	check(arrived,"车顺着农场路开进来")
	var x: float = t._car.position.x+9
	p.global_position = a.to_global(Vector3(x,0.1,12))
	await frames(150)
	check(t._speed<0.05 and t._car.position.x<x-3,"人站在路上，车停住等着")
	await put(a,Vector3(14.6,0.1,-3.2))
	check(await until(func(): return t.state=="停",60),"让开后倒到奶罐边上停稳")
	check(t._car.position.distance_to(t.PARK)<0.5 and absf(angle_difference(t._car.rotation.y,0))<0.05,"停在位子上")
	await frames(20)
	check(a.driver.present(),"老胡下车站在边上")
	check(await at(a,Vector3(15.4,0.1,-4.6),"拿起奶管"),"拿管子")
	check(f.holds("奶管"),"管头在手里")
	f.put_down()
	check(f.empty() and t._end.visible and t._end.position==t.HOOK,"半路放下，管头搭回钩子")
	await at(a,Vector3(15.4,0.1,-4.6),"拿起奶管")
	check(await at(a,Vector3(17.6,0.1,-9.4),"把奶管接上"),"接上车尾")
	check(await at(a,Vector3(14.6,0.1,-4.8),"开阀"),"开阀")
	check(await until(func(): return t.full>=1.0,30),"奶满了")
	check(await use("关阀"),"关阀")
	check(await at(a,Vector3(17.6,0.1,-9.4),"拔下奶管"),"拔管")
	var was: int = j.row().owed
	check(await at(a,Vector3(15.4,0.1,-4.6),"把管头挂回去"),"挂管")
	check(j.row().owed>was and t.state=="走","记了钱，车开走")
	var runs: Array = f.book().milk.runs
	check(runs.size()==1 and runs[0][1]==round_kg and runs[0][2]==1 and f.book().milk.tank==0,"这车 %s 公斤是我装的"%[runs[0][1] if runs else 0])
	if not runs.is_empty(): check(Book.Supply.get_shipment(p.life,runs[0][3]).stage=="loaded","挂管完成是装车，不是瞬移到厂")
	check(await until(func(): return t.state=="",90),"车开出了农场")
	if not runs.is_empty(): check(Book.Supply.get_shipment(p.life,runs[0][3]).stage=="transit","驶出真实道路后才起运")
	check(Book.milk_at_gate(p.life,f.now()).is_empty(),"还在路上，厂里接不到")
	await hours(2.5)
	var at_gate := Book.milk_at_gate(p.life,f.now())
	check(at_gate.size()==4,"两个钟头后真实运单到了乳品厂")
	if not at_gate.is_empty():
		var dest := Book.Supply.available(p.life,"c1","milk_raw")
		check(Book.milk_taken(p.life,at_gate,f.now()) and Book.Supply.available(p.life,"c1","milk_raw")==dest+round_kg,"接奶一次才入厂库存")
		check(not Book.milk_taken(p.life,at_gate,f.now()),"重复接同一车失败")
	f.take_off()
	# 没人在跟前，到点自己装走
	f.book().milk.runs.clear()
	p.global_position = f.to_global(Vector3(-190,0.1,0))
	travel.day_night.hour = 17.0
	await frames(4)
	await hours(2)
	check(f.book().milk.runs.size()==1 and f.book().milk.runs[0][2]==0,"人不在，傍晚那趟乌兰自己装 %s 点 %s 日 %s 近 %s 态 %s"%[travel.day_night.hour,f.book().milk,travel.day_night.date,a.near,t.state])

## 大田：春天点种、夏天锄草、秋天收，换季换活
func fields() -> void:
	var a = f.areas["大田"]
	for part in [[0,"点播器","点种"],[1,"锄头","锄草"]]:
		await season(part[0])
		await put(a,Vector3(-3,0.1,6))
		await come(a)
		check(await use("拿"+part[1]),"拿"+part[1])
		var n: int = f.book().done.get("老田",0)
		f.today().erase("大田")
		var id: int = 60*a.lands["油葵"].n
		if part[0]==1:
			check(a.weed_transform("油葵",id).basis.y.length()>0.9,"夏天未锄的垄上有杂草")
		var got := 0
		for z in a.LOT: got += int(await plot(a,"油葵",60+z/4,z%4))
		check(got==a.LOT and f.book().done.get("老田",0)==n+1,"%s %d 片，老田记一件"%[part[2],got])
		if part[0]==1:
			check(a.weed_transform("油葵",id).basis.y.is_zero_approx() and a.weed_transform("油葵",id+4).basis.y.length()>0.9,"只锄掉动手那一片的草")
		if part[0]==0:
			check(a.field()["油葵"][id]==1,"刚点的种埋在土里")
			await hours(24)
			check(a.field()["油葵"][id]==2,"第二天出苗")
		await at(a,Vector3(-3,0.1,6),"挂回去")
		check(f.empty(),"家什挂回去")
	await season(2)
	check(Array(a.field()["油葵"]).slice(60*a.lands["油葵"].n,60*a.lands["油葵"].n+4).max()==0,"换了季，地里换一茬活")
	f.today().erase("斗")
	check(await at(a,Vector3(-5.6,0.1,5.8),"背上一个背篓"),"拿背篓")
	var c := 0
	for z in 8: c += int(await plot(a,"油葵",62+z/4,z%4))
	check(c==8 and f.hand.n==a.FULL,"拧满一背篓葵盘 %d"%f.hand.n)
	await aim_at(a,"玉米",38,11)
	check(p.target and p.target.prompt().contains("满了"),"满了不让再收")
	var owed: int = f.book().owed.get("老田",0)
	check(await at(a,a.CART+Vector3(1.7,0.1,0),"倒进拖斗"),"倒进拖斗")
	check(f.book().owed.get("老田",0)>owed and a._load.visible and f.hand.n==0,"拖斗里堆起来，记了钱")
	check(await plot(a,"玉米",38,11) and f.hand.what=="玉米","换着掰玉米")
	await drop()
	# 马婶他们自己也在往前干
	var sum := func() -> int: return (Array(a.field()["玉米"])+Array(a.field()["油葵"])).filter(func(v): return v>0).size()
	var had: int = sum.call()
	await hours(48)
	check(sum.call()>had,"过两天，马婶他们又收了几片")
	check(a.crew.all(func(q): return q.actor!=null),"马婶和小武在地里")
	await season(3)
	check(a.field()["玉米"].size()==480 and a.next_cell(a.field()).size()==2,"冬天另起一本账")
	await aim_at(a,"玉米",38,11)
	check(p.target and p.target.prompt().contains("歇着"),"冬天地歇着")

func aim_at(a, land: String, row: int, k: int) -> int:
	var i: int = row*a.lands[land].n+k
	var m: Vector3 = a.middle(land,i)
	await put(a,m+Vector3(0,0.1,1.1))
	aim(a.to_global(m+Vector3.UP*0.08))
	await frames(3)
	return i

func plot(a, land: String, row: int, k: int) -> bool:
	var i := await aim_at(a,land,row,k)
	if a.looking(land)!=i:
		print("  没对准 ",land,i,"：",a.looking(land)," ",p.target)
		return false
	return await press(func(): return a.field()[land][i]>0,3)

## 自家菜园：摘、补种、压水、浇水、长、摘
func garden() -> void:
	var a = f.areas["菜园"]
	await season(1)
	check(a.plants.size()>=40 and f.book().garden.is_empty(),"院里的菜认出 %d 棵，没动过不进存档"%a.plants.size())
	var i: int = range(a.plants.size()).filter(func(k): return a.plants[k][1]=="番茄")[1]
	var see := func() -> void:
		var v: Vector3 = a.plants[i][3]-a.HERE
		await put(a,Vector3(-1.9,0.1,v.z))
		aim(a.to_global(Vector3(v.x,0.3,v.z)))
		await frames(3)
	await see.call()
	check(f.awake and a.near and a.looking()==i,"站在菜畦边对准一棵番茄 %d/%d %s"%[a.looking(),i,p.target])
	p.ray.force_raycast_update()
	if p.target==null: print("  挡着 ",p.ray.get_collider().get_path() if p.ray.get_collider() else "空"," 人 ",a.mine()," 眼 ",a.to_local(p.eye())," 射线 ",p.ray.target_position," 满屏 ",p.full," 醒 ",f.awake," 近 ",a.near," 中心 ",f.to_local(p.global_position)," ",a.position," 话 ",a._words())
	p.life.data.pantry.erase("番茄")
	check(await press(func(): return a.cells()[i*2]<0,3),"摘下来")
	check(p.life.data.pantry.get("番茄",{}).get("liang",0)==16 and not a.plants[i][0].visible,"番茄进了菜篮子，窝空了")
	check(await press(func(): return a.cells()[i*2]==0,3),"埋上种")
	travel.day_night.preview = 2
	travel.day_night.weather_mode = 1
	await hours(4)
	check(a.cells()[i*2]==0,"没浇水不长")
	check(await at(a,a.WELL-a.HERE+Vector3(-1.3,0.1,0),"压一桶水",func(): return f.holds("水桶"),6),"压水井压一桶水")
	await see.call()
	await press()
	check(a.cells()[i*2+1]>0 and f.hand.n==a.LADLES-1,"浇一瓢")
	await drop()
	await hours(12)
	check(a.cells()[i*2]>0.2 and a.plants[i][0].visible and a.plants[i][0].scale.y<0.9,"浇了水长起来 %.2f"%a.cells()[i*2])
	check(p.life.valid(p.life.data),"菜园记进存档")

func saves() -> void:
	var d: Dictionary = p.life.data
	check(p.life.valid(d),"存档校验")
	var old := d.duplicate(true)
	old.erase("farm")
	check(p.life.valid(old),"老存档没有这一项也能读")
	for bad in [["last",NAN],["calves",-1],["baskets",[{"what":"金子","n":1,"at":"地","pos":Vector3.ZERO}]],["owed",{"路人":3}],["trees",[]],["pump",[0,9]],["milk",{"tank":-1.0,"last":0,"runs":[]}],["garden",PackedFloat32Array([2.0,0.0])],["field",{"stamp":3,"crew":0.0}]]:
		var x := d.duplicate(true)
		x.farm[bad[0]] = bad[1]
		check(not p.life.valid(x),"坏档认得出：%s"%bad[0])
	var before := d.duplicate(true)      # 上一版的农场账：没有运奶、大田、菜园
	for k in ["milk","field","garden"]: before.farm.erase(k)
	check(p.life.valid(before),"上一版的农场存档能读")
	p.life.data.farm = before.farm.duplicate(true)
	check(f.book().has("milk") and p.life.valid(p.life.data),"读进来缺的几项补上了")
	f.areas["大田"].field()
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
	var r: Dictionary = post("大棚").row(true)
	r.on = true
	r.last = -1
	travel.day_night.hour = 10.0
	f.wear("大棚")
	check(f.duty=="大棚","存档测试前上岗")
	travel.arrange(true)
	await frames(5)
	travel.arrange(false)
	p.global_position = f.to_global(Vector3(-20,0.1,0))
	await frames(5)
	check(f.is_inside_tree() and f.crates.size()==1 and f.duty=="" and p._avatar.duty=="","进城再回来，农场照旧，工装脱了")
	f.take_off("")

func work_feedback() -> void:
	var veg = f.areas["菜地"]
	await season(1)
	var patch = veg.patch
	var plot: Array = f.book().plots["地"]
	plot[0] = f.day.date+2
	var dry := PackedFloat32Array()
	dry.resize(patch.n.x*patch.n.y*4)
	plot[1] = dry
	f.book().pump = [0,0]
	var pump_at := Vector3(-9.65,0.1,-8.92)
	check(await at(veg,pump_at,"短时试转水泵"),"可站在检修面试转水泵")
	await frames(60)
	check(veg._needle.rotation.z<0 and f.book().pump==[0,0] and patch.front<0,"试转有压力且不消耗灌溉次数")
	var selector := Vector3(5.75,0.1,0.55)
	check(await at(patch,selector,"拨到西半"),"能对准实物把分水闸拨到西半")
	check(await at(patch,Vector3(-1.12,0.1,0.62),"提闸放水"),"分水后提主闸")
	check(await until(func(): return patch.front>=1.05,4),"西半水头通过第一格")
	var wet: PackedFloat32Array = plot[1]
	check(wet[3]>0 and wet[(patch.n.x-1)*4+3]==0 and not patch._furrows[patch.n.x].visible,"只滋润选中的半幅，另一半没有水")
	check(veg._channel_jet.visible,"主渠入口能见到来水")
	check(await use("落闸"),"落闸停止分水")
	check(not veg._channel_jet.visible,"落闸立即收住入渠水流")

	var sheep_area = f.areas["羊圈"]
	var tap_at := Vector3(5.5,0.1,3.64)
	check(await at(sheep_area,tap_at,"开阀给羊添饮水"),"羊圈能操作饮水阀")
	check(not sheep_area.today().get("饮水",false) and not sheep_area._trough_stream.visible,"松手立即停水")
	check(await at(sheep_area,tap_at,"开阀给羊添饮水",func(): return sheep_area.today().get("饮水",false),4),"按住到水槽添满")
	var paid: int = f.book().owed.get("石大爷",0)
	await use("饮水槽已添满")
	check(f.book().owed.get("石大爷",0)==paid and sheep_area._trough_water.position.y>0.3,"水位抬升并且当天不重复计件")

	var fish = f.areas["鱼塘"]
	var shore := Vector3(13.65,0.2,-13.0)
	check(await at(fish,shore,"启动增氧水车"),"鱼塘控制箱能开启水车")
	await frames(45)
	var rotor: float = fish._paddles.rotation.x
	check(absf(rotor)>0.1,"水车叶片转动")
	check(await use("停下增氧水车"),"控制箱能停水车")
	var stopped: float = fish._paddles.rotation.x
	await frames(25)
	check(is_equal_approx(fish._paddles.rotation.x,stopped),"关闭后叶片停下")
	check(Book.valid(f.book()),"新增日常状态符合存档校验")
	await season(3)
	check(await at(fish,shore,"塘面结冰") and not fish.today().get("增氧",false),"冬塘结冰时开关不会启动")

func new_work() -> void:
	await season(1)
	travel.day_night.hour = 14.0

	var house_area = f.areas["大棚"]
	await put(house_area,house_area.TABLE+Vector3(0,0.1,1.25))
	f.take({kind="果箱",title="果箱",mesh=house_area._crate_mesh(2),two=true,n=2,weights=[3,5]})
	check(await use("把这箱倒上案子"),"手持果箱倒进分拣台")
	check(await use("把番茄放进比径杯"),"分拣时能在比径杯实测")
	check(not house_area._sort.is_empty() and house_area._sort.checked and house_area._grade_note.text.contains("杯"),"比径杯移动果实并给出大小")
	if not house_area._sort.is_empty():
		var grade := "大" if house_area._sort.big else "小"
		await put(house_area,house_area.TABLE+Vector3(-0.7 if grade=="大" else 0.7,0.1,1.2))
		check(await use("放进%s箱"%grade),"量完后仍由玩家决定放哪边")
		check(not house_area._sort.is_empty() and house_area._sort.hits==1 and not house_area._sort.checked,"下一颗重置量径状态")
	await drop()

	var nursery = f.areas["苗圃"]
	var i := 3
	f.book().trees[i] = [5,f.now(),0.0]
	nursery.refresh()
	check(await at(nursery,nursery.MULCH+Vector3(0,0.1,1.15),"抱一捆树盘覆盖料"),"苗圃覆盖料从实体木箱取")
	var at_tree: Vector3 = nursery._pit(i)+Vector3(0.28,0.1,1.3)
	check(await at(nursery,at_tree,"给幼树铺树盘"),"中途松手能停下铺料")
	check(f.holds("覆盖料") and not nursery._mulched(i),"未铺完保留材料并且不记工")
	check(await at(nursery,at_tree,"给幼树铺树盘",func(): return nursery._mulched(i),3),"按住铺完幼苗树盘")
	check(nursery.pits[i][0].has_node("地面覆盖") and f.empty(),"材料用掉，树盘显示覆盖层")
	var saved: Dictionary = f.book().duplicate(true)
	check(Book.valid(saved),"覆盖记进存档")
	saved["树盘覆盖"] = 1<<Book.PITS
	check(not Book.valid(saved),"越界的树盘记录会被存档校验拒绝")
	saved.erase("树盘覆盖")
	check(Book.valid(saved),"旧档没有覆盖字段也能校验")

	var flock = f.areas["羊圈"]
	check(await at(flock,flock.HEN_BIN+Vector3(0.02,0.1,1.35),"取一小桶鸡食"),"鸡舍从料罐领取鸡食")
	var tray: Vector3 = flock.COOP+Vector3(1.62,0.1,3.08)
	check(await at(flock,tray,"往食盆倒鸡食",func(): return flock.today().get("鸡食",false),3),"倒料入实体食盆")
	var goal: Vector3 = flock._hens[0][2]
	check(flock._grain.visible and goal.distance_to(flock.HEN_FEED)<1.0,"食盆出现谷物，鸡去食盆啄食")
	var earned: int = f.book().owed.get("石大爷",0)
	await use("今天喂过了")
	check(f.book().owed.get("石大爷",0)==earned,"鸡食任务当天不重复给钱")

	var dairy_area = f.areas["牧场"]
	await put(dairy_area,Vector3(15.5,0.1,-4.0))
	var tank_before: float = f.book().milk.tank
	f.book().milk.tank = tank_before+Book.COW
	await frames(8)
	check(dairy_area._tank_kg==roundi(tank_before+Book.COW+Book.Supply.available(p.life,"farm_milk","milk_raw")),"待运奶量随集奶账增加")
	f.book().milk.tank = tank_before

	var fish = f.areas["鱼塘"]
	fish.today()["网"] = true
	fish.today().erase("活鱼入桶")
	var landing: Vector3 = fish.LANDING+Vector3(-0.77,0.075,0.78)
	var vat: Vector3 = fish.LIVE_TANK+Vector3(0,0.1,2.20)
	check(await at(fish,landing,"抱起活鱼筐"),"收网后能抱起岸边暂存筐")
	await put(fish,landing+Vector3(-2.45,0,-0.15))
	f.put_down()
	await frames(3)
	check(fish._catch_on_ground() and not fish._landing_basket.visible and f.empty(),"放下湿筐后落鱼台不会多出一筐")
	check(await use("拿起活鱼筐"),"从地上重新搬起刚放下的湿筐")
	var fish_before := Book.Supply.available(p.life,"farm_fish","fish")
	check(await at(fish,vat,"倒鱼进暂养桶",func(): return fish.today().get("活鱼入桶",false),4),"走到北岸蓝桶并按住倒入")
	check(Book.Supply.available(p.life,"farm_fish","fish")==fish_before+7,"倒桶后七条鱼进入企业源库")
	await frames(3)
	check(f.empty() and fish._live_fish[0].visible and not fish._landing_basket.visible,"完成后活鱼可见，落鱼台清空")
	var catch_pay: int = f.book().owed.get("于叔",0)
	await use("活鱼已经入桶")
	check(f.book().owed.get("于叔",0)==catch_pay,"暂养交接当天只记一次工")

## 六片协作与大田真实工序：真按键、真拿物、有限日账、NPC 实走及留给玩家原有工作。
func cooperation() -> void:
	await season(1)
	f.day.hour = 10.0
	var c = f.cooperation
	check(c.sites.size()==6,"农林牧渔六片公共工位各有独立协作人员")
	for key in c.sites:
		var s: Dictionary = c.sites[key]
		var a = s.area
		f.clear()
		f.take_off()
		f.day.hour = 10.0
		match key:
			"菜地": f.book().pump = [5,1]
			"大棚":
				f.day.hour = 8.0
				f.today().erase("卷")
			"羊圈": f.today()["草"] = 0
			"苗圃":
				f.book().trees[21] = [5,f.now(),0.0]
				f.book()["树盘覆盖"] = 0
				a._show(21)
			"鱼塘":
				f.today()["喂"] = 0
				a._feed_t = 0
		await put(a,s.home+Vector3(1.5,0.1,2.1))
		await come(a)
		c.pause(key)
		var r: Dictionary = c.record(key)
		r.ready = 0
		r.delivered = 0
		r.done = 0
		r.auto = 0
		check(s.worker.present(),"%s协作工友真的在场"%key)
		# 从实际工作点路径中间做碰撞射线检查，躲开其他棋子式操作点。
		var start: Vector3 = s.data.drop+Vector3(0,0.03,0.9)
		for p_: Vector3 in a.coop_path(s.data.path):
			var query := PhysicsRayQueryParameters3D.create(a.to_global(start+Vector3.UP*0.65),a.to_global(p_+Vector3.UP*0.65),1)
			var hit: Dictionary = a.get_world_3d().direct_space_state.intersect_ray(query)
			check(hit.is_empty(),"%s协作路线通畅（%s）"%[key,str(hit.get("collider","空"))])
			start = p_
		var before: int = f.book().owed.get(s.data.boss,0)
		check(await at(a,s.data.src+Vector3(0,0.1,1.45),"搬一份",func(): return f.holds("班组物资")),"%s从实体备料托盘接货"%key)
		check(f.hand.get("coop_area","")==key and c.held==key and r.delivered==0,"%s物资预留，未交付先不计件"%key)
		check(await at(a,s.data.drop+Vector3(0.85,0.1,1.45),"把物资放在交接托盘",func(): return f.empty()),"%s实际搬到交接托盘"%key)
		check(r.delivered==1 and r.ready==1 and f.book().owed.get(s.data.boss,0)>before,"%s交付后进有限库存，记工钱"%key)
		await put(a,s.home+Vector3(2.1,0.1,2.0))
		check(await until(func(): return s.carrying and s.mode=="接力",45),"%s工友从交接点实际领取玩家送来的物资"%key)
		check(s.prop!=null and s.prop.visible,"%s搬运真实手中模型可见"%key)
		check(await until(func(): return r.done==1,65),"%s到作业点才把实际农事做完"%key)
		check(r.ready==0 and r.delivered==1 and r.done==1,"%s供应与消耗守恒，没有重复计件"%key)
		match key:
			"菜地": check(f.book().pump[1]==0,"水泵共同维修后真实恢复")
			"大棚": check(f.today().get("卷",false) and a.mats>=0.95,"协作完成草帘真实卷起")
			"牧场": check(a.cows.any(func(q): return q.goal.is_finite() or q.wait>8),"饲草让运动场奶牛靠近饲喂位")
			"羊圈": check(f.today().get("草",0)==1 and a._hay[0].visible,"羊圈实际出现一捆饲草")
			"苗圃": check(a._mulched(21),"已种幼树的树盘真实铺好覆盖")
			"鱼塘": check(f.today().get("喂",0)==1,"实际投料进度增加")
		check(Book.valid(f.book()),"%s新协作账能通过存档校验"%key)
	# 玩家可随时放回未交物资，不扣日额度、不虚增工钱。
	var s: Dictionary = c.sites["羊圈"]
	var a = s.area
	await put(a,s.home+Vector3(2,0.1,2))
	var r: Dictionary = c.record("羊圈")
	check(await at(a,s.data.src+Vector3(0,0.1,1.45),"搬一份",func(): return f.holds("班组物资")),"再接一份物资")
	f.put_down()
	await frames(4)
	check(c.held=="" and f.empty() and r.delivered==1,"中途放回，剩余协作机会仍保留")
	# 傍晚仍缺草时，工友自己取料完成，不给玩家重复发工资。
	f.day.hour = 17.1
	c.pause("羊圈")
	var before: int = f.book().owed.get("石大爷",0)
	var had_auto: int = r.auto
	await put(a,s.home+Vector3(2,0.1,2))
	check(await until(func(): return r.auto>had_auto,80),"傍晚 NPC 自主取草，完成实际补给")
	check(f.book().owed.get("石大爷",0)==before,"NPC 完成不算玩家工资")
	c.pause("羊圈")
	await put(a,s.home+Vector3(2,0.1,2))
	check(await until(func(): return s.phase=="领物资",12),"工友准备继续下一趟")
	if not s.route.is_empty():
		var q = s.worker
		var to: Vector3 = s.route[0]
		var v: Vector3 = (to-q.at).normalized()
		var old_at: Vector3 = q.at
		await put(a,old_at+v*0.55)
		await frames(28)
		check(s.waiting and q.at.distance_to(old_at)<0.28,"玩家挡路，工友停等不推玩家")
		await put(a,s.home+Vector3(2,0.1,2))
		await frames(85)
		check(not s.waiting and q.at.distance_to(old_at)>0.5,"让路后继续搬运")
	var old_book: Dictionary = f.book().duplicate(true)
	old_book.erase("cooperation")
	check(Book.valid(old_book),"没有新账的旧存档仍合法")
	var bad_book: Dictionary = f.book().duplicate(true)
	bad_book.cooperation.zones["羊圈"].ready = 8
	check(not Book.valid(bad_book),"拒绝不合法的协作库存")
	# 大田工友使用真实田片和配额，秋收后实物送回拖斗。
	await season(2)
	var field = f.areas["大田"]
	f.day.hour = 10.0
	await put(field,Vector3(-3,0.1,6))
	await come(field)
	field.reset_crew()
	var ledger: Dictionary = field.field()
	ledger.crew = 1.0
	var cell_: Array = field.next_cell(ledger)
	check(cell_.size()==2,"大田有公共待收田片")
	if cell_.size()==2:
		var pos: Vector3 = field.middle(cell_[0],cell_[1])
		field.crew[0].at = pos+Vector3(0.8,0,1.0)
		field.crew[1].at = Vector3(10,0.03,5)
		check(await until(func(): return field.orders[0].stage=="干活" or field.orders[0].stage=="送拖斗",20),"工人真的到田片亲手收割")
		check(await until(func(): return ledger[cell_[0]][cell_[1]]>0,10),"现场农事完成才改变真实田片")
		var loaded: int = f.today().get("斗",0)
		check(await until(func(): return field.orders[0].stage=="送拖斗",5),"秋收后抱起实际作物背篓")
		check(ledger.get("crew_haul",0)==2,"工友在途作物已经写入存档账")
		check(await until(func(): return f.today().get("斗",0)>loaded,75),"工人亲自走回地头，作物进原有拖斗")
		check(ledger.get("crew_haul",0)==0,"送达后在途账清空，不能重复送")
		var saved_load: int = f.today().get("斗",0)
		ledger["crew_haul"] = 2
		field.reset_crew()
		field.leave()
		check(f.today().get("斗",0)==saved_load+2 and ledger.crew_haul==0,"读档重建能接续收好的在途货，不丢不重")
	check(Book.valid(f.book()),"含协作进度的存档合法")

func produce() -> void:
	await season(1)
	var h = f.harvest
	var market = f.areas["场部"]
	f.book().baskets.clear()
	check(h.sites.size()==128 and h.batches.size()==128,"四区共有128个独立采收点")
	f.today()["采收"] = [1,2,3,4,1,2,1,3]
	h.refresh()
	check(Book.valid(f.book()) and h._count(7)==3 and h._count(8)==0 and h.batches[63][0].visible,"扩建前的采收记录仍有效")
	f.today()["采收"].resize(64)
	f.today()["采收"].fill(0)
	f.today()["采收"][63] = 3
	h.refresh()
	check(Book.valid(f.book()) and not h.batches[63][-1].visible and h.batches[64][0].visible,"旧64点记录保留且新区独立")
	f.today()["采收"].resize(128)
	f.today()["采收"].fill(0)
	f.today()["采收"][127] = 4
	check(not Book.valid(f.book()),"识别末组超量记录")
	f.today().erase("采收")
	h.refresh()
	for station in [["菜地",10.5,8.45],["苗圃",-19.8,18.45],["羊圈",-19.55,18.45],["鱼塘",-11,14.3],["鱼塘",11,14.3],
			["菜地",10.5,-17.45],["苗圃",-10.8,25.45],["羊圈",-19.55,32.45],["鱼塘",-27,1],["鱼塘",27,1]]:
		await put(f.areas[station[0]],Vector3(station[1],0.1,station[2]+1.2))
		check(await use("拿个空筐") and f.hand.has("q"),station[0]+"筐架能取筐")
		check(await use("归还空筐") and f.empty(),station[0]+"筐架能还筐")
	for i in h.sites.size():
		var row: Array = h.sites[i]
		var kind: String = row[2]
		var zone = f.areas[row[0]]
		var where: Vector3 = row[1]+Vector3(0,0.1,1.12).rotated(Vector3.UP,row[5])
		await put(zone,where)
		f.new_basket()
		var q: Dictionary = f.hand.q
		check(await use(row[3]+kind) and q.n==1 and q.what==kind and not h.batches[i][0].visible,kind+"亲手采收入筐")
		if q.n==0:
			f.lose(q)
			continue
		h._pick(i^1,zone.position+row[1])
		check(h._count(i^1)==(0 if i%2==0 else h.sites[i-1][4]) and q.n==1,kind+"不能混筐")
		for k in row[4]: h._pick(i,zone.position+row[1])
		h.refresh()
		check(q.n==row[4] and not h.batches[i][-1].visible and p.life.valid(p.life.data),kind+"限量、重摆与存档")
		f.clear()
		q.at = "秤"
		f.sync()
		if Book.GOODS[kind][4]:
			var old: int = p.life.data.pantry.get(kind,{}).get("liang",0)
			market._keep()
			check(p.life.data.pantry[kind].liang==old+2*Book.GOODS[kind][0],kind+"自留入厨")
		if q.n>0:
			var cash := money()
			var price := Book.price(q)
			market._sell()
			check(money()==cash+price and market.on_scale().is_empty(),kind+"过秤结算")
	await hours(24)
	check(h.batches[0][0].visible and h._count(0)==0 and h.batches[63][0].visible,"隔日恢复采收")
	await season(3)
	check(not h.batches[0][0].visible and not h.batches[7][0].visible,"冬季休采")
	await season(1)

func shipping() -> void:
	await season(1)
	var h = f.harvest
	var yard = f.areas["场部"]
	var dock: Vector3 = h.docks[0]
	f.book().baskets.clear()
	f.today().erase("采收")
	h.refresh()
	f.sync()
	check(h.docks.size()==10,"十座集货台")
	# 车位沿支路横放，留出车斗、车把和下车所需的净空。
	var box := BoxShape3D.new()
	box.size = Vector3(4.1,1.8,1.85)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.exclude = [p.get_rid()]
	for i in h.docks.size():
		var offset := Vector3(1.56 if i==8 else -1.56,1.02,-2.95 if i==3 else (2.1 if i==2 else 2.9))
		query.transform = Transform3D(Basis.IDENTITY,f.to_global(h.docks[i]+offset))
		var hits := p.get_world_3d().direct_space_state.intersect_shape(query)
		for hit in hits: print("车位碰撞 ",i," ",hit.collider.get_path())
		check(hits.is_empty() and offset.length()<6,"装车位%d在装货范围且无障碍"%(i+1))
	for rect: Rect2 in h.APPROACHES+h.CROSSINGS:
		box.size = Vector3(rect.size.x if rect.size.x>rect.size.y else 1.85,1.8,rect.size.y if rect.size.y>rect.size.x else 1.85)
		query.transform = Transform3D(Basis.IDENTITY,f.to_global(Vector3(rect.get_center().x,1.02,rect.get_center().y)))
		var obstacles := p.get_world_3d().direct_space_state.intersect_shape(query)
		for hit in obstacles: print("支路碰撞 ",rect," ",hit.collider.get_path())
		check(obstacles.is_empty(),"装货支路可通行 "+str(rect.position))
	f.new_basket()
	var q: Dictionary = f.hand.q
	check(await at(f.areas["菜地"],h.sites[0][1]+Vector3(0,0.1,1.12),"摘黄瓜",func(): return q.n==4,3),"按住连续采完一架黄瓜")
	await put(f,dock+Vector3(0,0.1,1.35))
	check(await use("放上集货台") and h._stored(dock).size()==1,"货筐入台")
	check(await use("抱起一筐黄瓜") and f.hand.has("q"),"能从台上取回货筐")
	if f.hand.has("q"): h._dock_use(dock)
	for i in 5:
		var extra: Dictionary = f.basket("菠菜",2)
		f.book().baskets.append(extra)
		f.lift(extra)
		h._dock_use(dock)
	h._dock_use(dock)
	check(h._stored(dock).size()==6 and yard.aboard().is_empty() and Book.valid(f.book()),"车太远不能装货，六筐原地保存")
	yard.trike.global_position = f.to_global(dock+Vector3(4,0.1,2))
	f.book().baskets.append(f.basket("蜂蜜",2,"车"))
	f.sync()
	check(await use("装上三轮车") and yard.aboard().size()==6 and h._stored(dock).size()==1,"按剩余车位装五筐，余货留台")
	yard.trike.park(yard.trike.initial_transform)
	await put(yard,Vector3(3.5,0.1,3.4))
	await come(yard)
	var cash := money()
	var expected := 0
	for item in yard.aboard(): expected += Book.price(item)
	var supply := Book.Supply.available(p.life,"farm_veg","veg")
	check(await use("按住整车出售") and money()==cash and yard.aboard().size()==6,"短按不会误售")
	check(await use("按住整车出售",func(): return yard.aboard().is_empty(),3) and money()==cash+expected,"长按全车结算")
	check(Book.Supply.available(p.life,"farm_veg","veg")==supply+12 and h._stored(dock).size()==1,"仅实售蔬菜入库，台上货物保留")
