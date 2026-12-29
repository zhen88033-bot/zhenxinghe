extends RefCounted
## 厂子里的十样活，各家挑几样用，见 厂子表.gd 的 work。机器、人、库位都在 厂子.gd。
## 干得糙的地方记在 loss 里：漏一个、废一件，这件活的工钱就少一截，最多扣掉六成。
const Farm := preload("res://脚本/农场账.gd")
const Piece := preload("res://脚本/活计.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Spot := preload("res://脚本/人生互动.gd")
const F := Hall.F
const Progress:=preload("res://脚本/代表职业账.gd")

class Task extends Piece:
	var unit
	var kind := ""
	var loss := 0.0
	var contribution := Vector2i.ZERO
	var career_good:=0
	var props: Array[Node] = []     # 收摊时一起拿走的
	func where() -> Vector3: return unit.to_global(Vector3(0,0,-36))
	func set_up() -> void: pass
	func begin() -> void:
		set_up()
		if "crew" in unit and unit.crew.managed() and kind in ["上料","机台","刷","挑","抽检","合装"]:
			brief += "（独立计件样件；商业供货须经班组实际合格成品交接。）"
	func finish() -> void:
		if over: return
		if "crew" in unit and is_instance_valid(unit.crew): unit.crew.player_work(kind,contribution.x,contribution.y)
		if unit.info.get("id","")=="C6" and post.piece==self and (post.duty or post.trying):
			if kind=="机台" and contribution.x>0:
				preload("res://脚本/供货链账.gd").consume(unit.player.life,"c6","round_bar",1,"c6:bar:%d"%post.row().count,post.today()*24+floori(unit.world.day_night.hour))
			var event:="合格质检" if kind=="抽检" else "加工" if kind in ["机台","合装"] else ""
			if event!="":
				for i in (career_good if kind=="抽检" else contribution.x):
					Progress.mark(unit.player.life,"工人",event,post.today(),"C6:%s:%d:%d"%[kind,post.row().count,i])
		minutes *= clampf(1-loss,0.4,1)
		super()
	func clear() -> void:
		if not unit.ready_: return
		if props.has(unit.tool.thing): unit.tool.free_hands()
		for n in props: if is_instance_valid(n): n.queue_free()
		props.clear()
		unit.stuck = -1
		unit.level = 0.5
		unit.power(true)
		unit._held = null
		tidy()
	func tidy() -> void: pass
	## 能抱着走的一件东西，放在 at
	func thing(mesh: Mesh, at: Vector3, words: String, size := Vector3(0.8,0.45,0.6)) -> StaticBody3D:
		var b := Spot.make(unit._inner,at,size,words,Callable())
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		b.add_child(mi)
		b.action = lift.bind(b)
		props.append(b)
		return b
	func lift(b: StaticBody3D) -> void:
		if unit.hands_full(): return
		b.collision_layer = 0
		var t = unit.tool
		t.hold = Vector3(0,-0.66,0.62)
		t.turn = 0
		t.grip = 0.28
		t.lift = 0.12
		t.take(b,func() -> String: return "放下",put_down,put_down)
	func put_down() -> void:
		var b = unit.tool.free_hands()
		if not is_instance_valid(b): return
		var at: Vector3 = unit.to_local(unit.player.global_position+unit.tool.ahead()*0.7)
		b.transform = Transform3D(Basis(Vector3.UP,unit.player.facing()-unit.global_rotation.y),Vector3(at.x,F,at.z))
		b.collision_layer = 2
	## 手里的交出去，不要了
	func hand_in() -> void:
		var b = unit.tool.free_hands()
		props.erase(b)
		b.queue_free()
	func carrying() -> bool: return is_instance_valid(unit.tool.thing) and props.has(unit.tool.thing)

## 上料：抱三趟，倒进线头的斗
class Feed extends Task:
	const MANY := 3
	var fed := 0
	func set_up() -> void:
		var n: Array = unit.info.feed
		title = "上料"
		minutes = 0.9
		brief = "%s快空了。靠西墙码着%s，抱三趟倒进线头的%s"%[n[1],n[0],n[1]]
		for i in MANY: thing(Hall.raw(unit.info.make),Hall.RAW+Vector3(0,0,i*0.75-0.6),"抱起%s"%n[0],Vector3(1.0,0.45,0.6))
		var h := Spot.make(unit._inner,Hall.HOPPER,Vector3(2.2,1.65,1.5),"",_pour)
		h.words = func() -> String: return "倒进%s"%n[1] if carrying() else "%s　还差 %d 趟"%[n[1],MANY-fed]
		props.append(h)
	func _pour() -> void:
		if not carrying(): return
		hand_in()
		fed += 1
		if fed<MANY: post.say("哗啦一声倒进去了，还差 %d 趟"%(MANY-fed),2.5)
	func step() -> String: return "%s在西墙根，倒进线头那个斗，还差 %d 趟"%[unit.info.feed[0],MANY-fed]
	func tick(_dt: float) -> void:
		if fed>=MANY:
			contribution = Vector2i(fed,0)
			finish()

## 挑次品：站在皮带边上，看见不对的按 E 拿下来
class Sort extends Task:
	const MANY := 16
	const PACE := 0.62
	const GAP := 1.05
	var items := []         # [节点, 毛病]
	var sent := 0
	var caught := 0
	var missed := 0
	var wrong := 0
	var bad := {}           # 第几个 -> 哪种毛病
	var dark := false       # 这回会跳闸
	var _t := 0.0
	func set_up() -> void:
		title = "挑次品"
		minutes = 1.0
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([unit.name,unit.world.day_night.date,int(post.row().count)])
		while bad.size()<4: bad[rng.randi_range(1,MANY-1)] = 1+bad.size()%2
		dark = int(post.row().count)%4==3
		if dark: twist = "跳闸"
		brief = "站到检验灯底下盯着皮带，%s的拿下来，好的别动"%unit.info.sort[1]
	func step() -> String: return "皮带中间那排灯底下，对准%s的按 E 拿下来"%unit.info.sort[1]
	func _pick(q: Array) -> void:
		if not items.has(q): return
		if q[1]==0:
			wrong += 1
			loss += 0.08
			post.say("这%s是好的，又放回去了"%{"奶瓶":"瓶"}.get(unit.info.sort[0],"个"),2.0)
			return
		caught += 1
		items.erase(q)
		q[0].collision_layer = 0
		props.erase(q[0])
		var tw: Tween = q[0].create_tween()   # 扔进脚边的次品筐
		tw.tween_property(q[0],"position",Vector3(-3,F+0.5,Hall.LINE+0.9),0.35)
		tw.tween_callback(q[0].queue_free)
	func tick(dt: float) -> void:
		if unit.outage: return
		if dark and sent==8:
			dark = false
			unit.power(false)
			post.say("啪的一声，全黑了。有人喊：跳闸了！库房门洞边上那个箱子，推一下",5)
			return
		_t -= dt
		if _t<=0 and sent<MANY:
			_t = GAP/PACE
			var k: int = bad.get(sent,0)
			var b := Spot.make(unit._inner,Vector3(-9.6,F+Hall.TOP,Hall.LINE),Vector3(0.62,0.5,0.7),"拿下来",Callable())
			var mi := MeshInstance3D.new()
			mi.mesh = Hall.piece(unit.info.make,k)
			mi.scale = Vector3.ONE*1.5
			mi.rotation.y = 0.12*sin(sent*2.1)
			b.add_child(mi)
			var q := [b,k]
			b.action = _pick.bind(q)
			items.append(q)
			props.append(b)
			sent += 1
		for q in items.duplicate():
			q[0].position.x += dt*PACE
			if q[0].position.x<4.2: continue
			items.erase(q)
			props.erase(q[0])
			q[0].queue_free()
			if q[1]:
				missed += 1
				loss += 0.15
				post.say("装箱的工友举起来喊：哎，这个是坏的，看着点！",3)
		if sent>=MANY and items.is_empty():
			contribution = Vector2i(MANY-bad.size(),bad.size())
			finish()

## 盯机：表针偏了按停，找出堵的那个嘴冲通，再开
class Gauge extends Task:
	const ROUNDS := 2
	var state := "看"       # 看、偏、停、好
	var round_ := 0
	var _t := 5.0
	var _clean := 0.0
	var _rng := RandomNumberGenerator.new()
	func set_up() -> void:
		var g: Array = unit.info.gauge
		title = "盯机"
		minutes = 1.0
		_rng.seed = hash([unit.name,unit.world.day_night.date,int(post.row().count),"盯"])
		_t = _rng.randf_range(4,8)
		brief = "你看着主机的%s表。针一出绿格就按停，看哪个%s滴%s，冲通了再开"%[g[0],g[1],g[2]]
	func button_words() -> String:
		match state:
			"偏": return "按停！"
			"停": return "先把滴着的%s冲通"%unit.info.gauge[1]
			"好": return "按绿钮，重新开机"
		return "针在绿格里，先别按"
	func button() -> void:
		match state:
			"看":
				loss += 0.05
				post.say("好好的停它干啥？　工友又给开上了",2.5)
			"偏":
				state = "停"
				unit.running = false
				unit.stuck = _rng.randi_range(0,3)
				_clean = 0
				post.say("停住了。四个%s里有一个在滴，对准它按住 E 冲"%unit.info.gauge[1],4)
			"好":
				unit.running = true
				unit.level = 0.5
				round_ += 1
				state = "看"
				_t = _rng.randf_range(5,9)
				if round_>=ROUNDS: finish()
				else: post.say("又转起来了，接着盯",2.5)
	func nozzle_words(i: int) -> String:
		if state!="停": return "第 %d 个%s"%[i+1,unit.info.gauge[1]]
		return "按住，冲通它" if i==unit.stuck else "这个是通的"
	func nozzle(i: int) -> void: if state=="停" and i==unit.stuck: unit._held = unit.nozzle_spots[i]
	func step() -> String:
		return {"看":"看着表，针出了绿格马上按停","偏":"针都偏了，快按停！","停":"哪个在滴就冲哪个，对准按住","好":"通了，回控制台按绿钮开机"}[state]
	func tick(dt: float) -> void:
		match state:
			"看":
				_t -= dt
				if _t<=0:
					state = "偏"
					_t = 9.0
			"偏":
				unit.level = move_toward(unit.level,0.97,dt*0.16)
				_t -= dt
				if _t<=0:
					loss += 0.25
					post.boss_says("%s都漫出来了！我替你按了，下回眼睛别离开表"%unit.info.gauge[2])
					button()
			"停":
				if unit.stuck>=0 and unit.holding(unit.nozzle_spots[unit.stuck]):
					_clean += dt
					if _clean>=2.2:
						unit.stuck = -1
						unit._held = null
						state = "好"
						post.say("噗的一声通了。回控制台按绿钮",3)

## 上机台：三件，走到红线松手
class Bench extends Task:
	const MANY := 3
	var done_ := 0
	var spoiled := 0
	var _t := 0.0
	var _rng := RandomNumberGenerator.new()
	func set_up() -> void:
		var b: Array = unit.info.bench
		title = b[0]
		minutes = 1.0
		_rng.seed = hash([unit.name,unit.world.day_night.date,int(post.row().count),"机"])
		brief = "当中那台%s空着，三件%s。对准了按住 E，%s就松手，别过"%[b[0],b[1],b[2]]
		unit.machine.made.connect(_made)
		_next()
	func _next() -> void:
		var slow := done_==1 and int(post.row().count)%3==1   # 料有软有硬
		var line:=_rng.randf_range(0.55,0.92)
		var pace:=_rng.randf_range(0.13,0.17) if slow else _rng.randf_range(0.2,0.34)
		# C6 今日真实设备校验减少普通件的虚拟速度波动；不是现实机床参数。
		if not slow and unit.info.get("id","")=="C6" and "worker_career" in unit and unit.worker_career.calibrated():pace=lerpf(pace,.27,.5)
		unit.machine.load_piece(line,pace)
		if slow: post.say("这件料硬，走得慢，稳着点",3)
	func _made(good: bool) -> void:
		done_ += 1
		if good: post.say("正正好　%d / %d"%[done_,MANY],2)
		else:
			spoiled += 1
			loss += 0.2
			post.say(unit.info.bench[3],3)
		_t = 0.9
	func tidy() -> void:
		if unit.machine.made.is_connected(_made): unit.machine.made.disconnect(_made)
		unit.machine.stop()
	func step() -> String: return "最里头那排当中的%s，还有 %d 件。按住 E 走，%s松手"%[unit.info.bench[0],MANY-done_,unit.info.bench[2]]
	func tick(dt: float) -> void:
		if _t<=0: return
		_t -= dt
		if _t>0: return
		if done_>=MANY:
			contribution = Vector2i(done_-spoiled,spoiled)
			finish()
		else: _next()

## 刷喷熨焊：拿着家伙把台子上八件挨个弄匀
class Coat extends Task:
	const MANY := 8
	const RAW := {"毛衣":Color("d8a79c"),"木板":Color("f1dfbd"),"砌块":Color("f0efe8"),"轴":Color("3b2a22")}
	var patches := []       # [互动, 盖着的那层, 弄好几成]
	var wand: MeshInstance3D
	var dried := false
	var _rest := Transform3D.IDENTITY
	func set_up() -> void:
		var c: Array = unit.info.coat
		title = c[2]
		minutes = 0.9
		brief = "%s在台子边上，拿着它把八件%s都%s。按住 E 扫过去，别落下%s的"%[c[0],c[1],c[2],c[3]]
		var t := Hall.TABLE
		for i in MANY:
			var at := Vector3(t.position.x+0.6+(i%4)*1.2,F+0.8,t.position.y+0.4+(i/4)*0.75)
			var b := Spot.make(unit._inner,at-Vector3(0,0.05,0),Vector3(1.1,0.4,0.7),"",func() -> void: pass)
			var mi := MeshInstance3D.new()
			mi.mesh = Hall.piece(unit.info.make)
			mi.scale = Vector3.ONE*(2.2 if unit.info.make!="砌块" else 1.7)
			mi.position.y = 0.05
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 1.0
			mi.material_overlay = m
			b.add_child(mi)
			var q := [b,m,0.0]
			b.words = func() -> String: return "这件好了" if q[2]>=1 else "按住，%s（%d%%）"%[c[2],roundi(q[2]*100)]
			patches.append(q)
			props.append(b)
			_show(q)
		wand = MeshInstance3D.new()
		wand.mesh = Hall.wand(unit.info.make)
		wand.position = Vector3(t.position.x-0.1,F+0.85,t.end.y)
		_rest = wand.transform
		unit._inner.add_child(wand)
		props.append(wand)
	func _show(q: Array) -> void:
		var tone: Color = RAW[unit.info.make]
		q[1].albedo_color = Color(tone,0.72*(1-q[2]))
	func put_back() -> void:
		if unit.tool.thing!=wand: return
		unit.tool.free_hands()
		wand.transform = _rest
	func left() -> int: return patches.filter(func(q): return q[2]<1).size()
	func step() -> String: return "车间当中那张台子，还有 %d 件没弄"%left()
	func tick(dt: float) -> void:
		var p = unit.player
		var here: Vector3 = unit.to_local(p.global_position)
		if unit.tool.thing==null and not is_instance_valid(p.spare) and not p.riding and here.distance_to(Vector3(-12,F,-39.6))<6:
			unit.tool.hold = Vector3(0.24,-0.34,0.6)
			unit.tool.turn = 0
			unit.tool.grip = 0.02
			unit.tool.lift = 0.05
			unit.tool.take(wand,func() -> String: return "对准台子上的%s，按住"%unit.info.coat[1],func() -> void: pass,put_back,1.0)
		if unit.tool.thing==wand and here.distance_to(Vector3(-12,F,-39.6))>8:   # 走开就搁回台子边上，不带出车间
			put_back()
		if unit.tool.thing==wand and unit.pressing():
			for q in patches:
				if p.target!=q[0] or q[2]>=1: continue
				q[2] = minf(1,q[2]+dt/0.8)
				_show(q)
		if not dried and unit.info.make=="砌块" and left()==3:   # 门洞过风，先浇的又干了一块
			dried = true
			patches[0][2] = 0.2
			_show(patches[0])
			post.say("穿堂风一吹，头一块又发白了，补一下",3.5)
		if left()==0:
			contribution = Vector2i(MANY,0)
			finish()

## 码箱：线尾抱下来，码到栈板上
class Pack extends Task:
	const MANY := 4
	var put_ := 0
	var target_count := MANY
	var from_crew := 0
	var _box: StaticBody3D
	func set_up() -> void:
		title = "码箱"
		minutes = 1.0
		if unit.stack>=unit.FULL:   # 没人叉走的话，工友已经拉进去了
			var i: int = unit.next_bay()
			if i<0 or not unit.store(i):
				target_count = 0
				brief = "库位都满了，等发运后再码箱"
				return
		target_count = mini(MANY,unit.FULL-unit.stack)
		if "crew" in unit and unit.crew.milk_line() and post.duty:
			target_count=mini(target_count,unit.crew.commercial.boxes)
			if target_count==0:
				brief="无真实乳品成品箱可码；等待生产或接收原奶。";return
		if "crew" in unit and unit.crew.managed() and post.duty and unit.crew.available()>=target_count:
			from_crew = unit.crew.reserve(target_count)
		brief = "%s线尾下来的%s，抱到门洞跟前那块栈板上码好，%d 箱"%["成品交接，其中真实供货%d箱。"%unit.crew.commercial.reserved if from_crew>0 else "练习码箱（不计商业供货）。",unit.info.pack[0],target_count]
		unit._fill(unit.pallet,unit.stack)
		var s := Spot.make(unit._inner,Hall.PALLET,Vector3(1.3,1.3,1.3),"",_stack)
		s.words = func() -> String: return "码上去（%d / %d）"%[put_,target_count] if carrying() else "栈板　已经码了 %d 箱"%unit.stack
		props.append(s)
		_feed()
	func _feed() -> void: _box = thing(Hall.carton(unit.info.tint),Hall.OUTLET,"抱起这箱",Vector3(0.7,0.5,0.6))
	func _stack() -> void:
		if not carrying(): return
		hand_in()
		put_ += 1
		if from_crew>0: unit.crew.handed()
		unit.stack = mini(unit.FULL,unit.stack+1)
		unit._fill(unit.pallet,unit.stack)
		if put_<target_count: _feed()
	func step() -> String: return "线尾的台子上有箱子，码到门洞跟前的栈板上，还差 %d 箱"%(target_count-put_)
	func tick(_dt: float) -> void: if target_count>0 and put_>=target_count: finish()
	func tidy() -> void:
		if from_crew>put_: unit.crew.release(from_crew-put_)

## 叉车：把码满的一板送进库房，对准黄框放下
class Drive extends Task:
	var bay := 0
	var loaded := false
	func set_up() -> void:
		title = "开叉车"
		minutes = 1.3
		bay = maxi(0,unit.next_bay())
		if unit.bays[bay]:
			post.say("仓位都满了，先等货车运走。",4)
			return
		if not unit.crew.milk_line():unit.stack=unit.FULL
		unit._fill(unit.pallet,unit.stack)
		unit.pallet.transform = Transform3D(Basis.IDENTITY,Hall.PALLET)
		if not unit.fork.rider: unit.fork.park(unit.PARK)
		brief = "手熟了，叉车给你开。叉子落到底插进栈板，Q 举起来，送到库房 %d 号位，C 落下"%(bay+1)
	func tidy() -> void:
		unit.fork.load_ = null
		if unit.fork.rider: unit.fork.release()
		unit.fork.park(unit.PARK)
		unit.pallet.transform = Transform3D(Basis.IDENTITY,Hall.PALLET)
	func finish() -> void:
		var i := bay
		if not unit.store(i):
			post.say("库位或真实来料未确认，先等待。",3)
			return
		super()
	func step() -> String:
		if unit.fork.load_: return "进库房，%d 号黄框，按住 C 落到底"%(bay+1)
		return "上叉车，叉子落到底，对正栈板往前开，插到头再按住 Q" if not loaded else "栈板没放进框里，再叉起来挪一挪"
	func tick(_dt: float) -> void:
		var f = unit.fork
		if f.load_==null:
			if f.lift>0.03 and f.lift<0.2 and f.fits(unit.pallet) and f.rider and f.rider._key(KEY_Q)>0:
				f.load_ = unit.pallet
				if not loaded: post.say("叉起来了，慢点开。库房 %d 号位"%(bay+1),3)
				loaded = true
		elif f.lift<=0.01:
			f.load_ = null
			var p: Node3D = unit.pallet
			p.position.y = F
			p.rotation = Vector3(0,p.rotation.y,0)
			var d: Vector3 = p.position-Hall.BAYS[bay]
			if Vector2(d.x,d.z).length()<0.75: post.say("放稳了，把叉子退出来",3)
			else: post.say("没落在 %d 号框里，再挪一下"%(bay+1),3)
		if f.load_==null and loaded:
			var d: Vector3 = unit.pallet.position-Hall.BAYS[bay]
			if Vector2(d.x,d.z).length()<0.75 and (f.rider==null or Vector2(f.tip().x-unit.pallet.global_position.x,f.tip().z-unit.pallet.global_position.z).length()>1.0): finish()

## 接奶罐车：接管子、开阀、看着到线关阀、收管子
class Tank extends Task:
	const HOOK := Vector3(22.45,F+0.95,-33.4)
	const PORT := Vector3(25.4,F+1.0,-31.2)
	const RATE := 0.075
	var state := "接"       # 接、开、灌、拔、挂
	var full := 0.0
	var _car: MeshInstance3D
	var _end: StaticBody3D
	var _pipe := MeshInstance3D.new()
	var _milk: MeshInstance3D
	var _spilt := false
	var _run := []             # 星兜沟农场开来的那车：[几点到, 公斤, 是不是你装的]
	func set_up() -> void:
		title = "接奶"
		minutes = 1.3
		var day: DayNight = unit.world.day_night
		_run = Farm.milk_at_gate(unit.player.life,day.date*24.0+day.hour)
		brief = "牧场的奶罐车到了，停在厂房东边。墙上的管子接到车尾，开阀，看着玻璃管到红线就关"
		if not _run: brief = "没有真实奶车，本次仅练习接管，不增加商业原料。"+brief
		if _run: brief = "星兜沟农场的奶罐车到了，%d 公斤%s，停在厂房东边。墙上的管子接到车尾，开阀，看着玻璃管到红线就关"%[roundi(_run[1]),"，单子上还签着你的名" if _run[2] else ""]
		_car = Hall.tanker()
		_car.position = Vector3(25.4,F,-27.1)
		unit._inner.add_child(_car)
		var s := Shaper.quick()
		s.box(0,0,-0.9,0.12,1.5,0.9,Shaper.PAINT,Color("e4e6e3"))
		s.tube(Vector3(0.14,0.2,0.6),Vector3(0.14,1.3,0.6),0.06,0.06,14,Shaper.FROST,Color("dfe9ec"),true)
		s.box(0.13,1.15,0.5,0.215,1.17,0.7,Shaper.PLAIN,Color("e02a20"))
		s.tube(Vector3(0.1,0.7,0),Vector3(0.22,0.7,0),0.14,0.14,18,Shaper.PAINT,Color("d2261c"),true)
		var panel := s.build("接奶口")
		panel.position = Vector3(22.13,F+0.5,-33.4)
		unit._inner.add_child(panel)
		_milk = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.066
		c.bottom_radius = 0.066
		c.height = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fffdf4")
		c.material = m
		_milk.mesh = c
		unit._inner.add_child(_milk)
		s = Shaper.quick()
		s.tube(Vector3(0,0,-0.12),Vector3(0,0,0.12),0.08,0.08,14,Shaper.CHROME,Color("cfd5d7"),true)
		_end = thing(s.mesh(),HOOK+Vector3(0.15,-0.25,-0.6),"拿起管头",Vector3(0.6,0.7,0.6))
		var port := Spot.make(unit._inner,PORT-Vector3(0,0.5,0.1),Vector3(1.4,1.2,0.9),"",_port)
		port.words = func() -> String: return {"接":"把管头接到车尾" if carrying() else "车尾的出奶口","拔":"把管头拔下来"}.get(state,"接牢了")
		var valve := Spot.make(unit._inner,Vector3(22.4,F+0.95,-33.4),Vector3(0.6,0.55,0.6),"",_valve)
		valve.words = func() -> String: return {"开":"开阀","灌":"关阀（%d%%）"%roundi(full*100),"挂":"把管头挂回墙上"}.get(state,"阀门")
		unit._inner.add_child(_pipe)
		props.append_array([_car,panel,_milk,port,valve,_pipe])
	func step() -> String:
		return {"接":"墙上的管头拿下来，接到奶罐车车尾","开":"接牢了，回墙边开阀","灌":"看着玻璃管，奶到红线就关阀","拔":"去车尾把管头拔下来","挂":"管头挂回墙上，别拖地上"}[state]
	func _port() -> void:
		if state=="接" and carrying():
			unit.tool.free_hands()
			_end.transform = Transform3D(Basis.IDENTITY,PORT)
			state = "开"
			post.say("咔哒，扣上了。去墙边开阀",3)
		elif state=="拔":
			state = "挂"
			lift(_end)
	func _valve() -> void:
		if state=="开": state = "灌"
		elif state=="灌":
			if full<0.86:
				post.say("还没到红线，再等等",2)
				return
			state = "拔"
			post.say("关严了，正好" if not _spilt else "关上了",2.5)
		elif state=="挂" and carrying():
			unit.tool.free_hands()
			if _run:
				var day: DayNight = unit.world.day_night
				if _run.size()>=4 or unit._farm_supply:
					var farm_api: Variant = Farm
					if not farm_api.milk_taken(unit.player.life,_run,day.date*24.0+day.hour):
						post.say("此车已经签收或未到站，不能重复计件。",4)
						if post.piece==self: post._put_down()
						else: drop()
						return
				else:
					# 老档三元奶运记录不制造新的统一供货库存。
					Farm.milk_taken(unit.player.life,_run)
			finish()
	func tick(dt: float) -> void:
		if state=="灌":
			full = minf(1.15,full+RATE*dt)
			if full>=1.1 and not _spilt:
				_spilt = true
				loss += 0.3
				post.say("奶从顶上漫出来了，快关阀！",3)
		_milk.visible = full>0.01
		_milk.scale.y = maxf(0.01,minf(full,1.1)*1.0)
		_milk.position = Vector3(22.27,F+0.7+_milk.scale.y/2,-32.8)
		var a := Vector3(22.3,F+0.8,-33.9)   # 管子从墙上搭到管头，当中垂下去
		var b: Vector3 = unit.to_local(_end.global_position)
		var pts := []
		for i in 9: pts.append(a.lerp(b,i/8.0)-Vector3.UP*sin(i/8.0*PI)*minf(0.6,a.distance_to(b)*0.3))
		var s := Shaper.quick()
		s.path(pts,0.05,8,Shaper.GLOSS,Color("e9ecea"))
		_pipe.mesh = s.mesh()

## 抽检三件：从实物托盘抱样、在独立量检仪读数、按样件质量分流。
## 模拟数值只服务于游戏，不代表真实工艺或药品放行。
class Inspect extends Task:
	const Art := preload("res://脚本/制造业美术.gd")
	const MANY := 3
	var index := 0
	var phase := 0
	var correct := 0
	var reading := 0.0
	var flaw := 0
	var sample: StaticBody3D
	var measured: MeshInstance3D
	var screen: Label3D
	var reader: StaticBody3D
	var take_spot: StaticBody3D
	var trays := {}
	var spec: Array
	var order: Array = []
	func set_up() -> void:
		spec = Art.palette(unit.info.make)
		title = "抽样检验"
		minutes = 1.1
		brief = "后排抽检台：抱样件放到读数仪，按仪表上的批次范围判定，再将样件分进合格或待复核区。"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([unit.name,unit.world.day_night.date,post.row().count,"抽检"])
		var lo: float = spec[3]
		var hi: float = spec[4]
		var gap := hi-lo
		order = [[lerpf(lo,hi,0.35+rng.randf()*0.3),0],[hi+gap*0.3,1],[lerpf(lo,hi,0.65),0]]
		# 下限非零时可出现不足；零下限的样件只出现上限异常。
		if lo>0 and (unit.info.make=="电路板" or rng.randf()<0.5): order[1][0] = maxf(0,lo-gap*0.4)
		var swap := rng.randi_range(0,2)
		var temp = order[1]
		order[1] = order[swap]
		order[swap] = temp
		screen = unit._word("",Art.CHECK+Vector3(0,0.49,-0.19),0.065,Color("b5f6d9"),0,unit._inner)
		props.append(screen)
		reader = Spot.make(unit._inner,Art.CHECK+Vector3(0,0.06,0),Vector3(0.8,0.71,0.6),"",_measure)
		reader.words = func() -> String: return "放入样件并读取模拟检验值" if carrying() and phase==0 else "检验读数仪"
		props.append(reader)
		for q in [[Art.PASS,true],[Art.REJECT,false]]:
			var tray := Spot.make(unit._inner,q[0]+Vector3(0,0.06,0),Vector3(0.83,0.55,0.57),"",_deliver.bind(q[1]))
			var ok: bool = q[1]
			tray.words = func() -> String:
				return ("合格区" if ok else "待复核区") + ("：放下样件" if phase==2 and carrying() else "")
			props.append(tray)
			trays[ok] = tray
		_spawn_sample()
	func _spawn_sample() -> void:
		phase = 0
		reader.collision_layer = 2
		reading = order[index][0]
		flaw = order[index][1]
		sample = thing(Hall.piece(unit.info.make,flaw),Art.SAMPLE+Vector3(0,0.13,0),"拿起"+spec[0],Vector3(0.74,0.42,0.58))
		sample.get_child(1).scale = Vector3.ONE*1.65
		screen.text = "%s\n待测 %d/%d\n%.2f~%.2f %s"%[spec[1],index+1,MANY,spec[3],spec[4],spec[2]]
	func _measure() -> void:
		if phase!=0 or not carrying(): return
		hand_in()
		phase = 1
		reader.collision_layer = 0
		measured = MeshInstance3D.new()
		measured.mesh = Hall.piece(unit.info.make,flaw)
		measured.scale = Vector3.ONE*1.65
		measured.position = Art.CHECK+Vector3(0,0.15,0)
		unit._inner.add_child(measured)
		props.append(measured)
		screen.text = "%s\n%.2f %s\n%.2f~%.2f"%[spec[1],reading,spec[2],spec[3],spec[4]]
		# 读完必须再把可见的实物拿走，而不是弹一个菜单。
		take_spot = Spot.make(unit._inner,Art.CHECK+Vector3(0,0.16,0),Vector3(0.75,0.48,0.55),"取回已测样件",_take_measured)
		take_spot.name = "取回抽检样件"
		props.append(take_spot)
		post.say("读数 %.2f %s；范围 %.2f 至 %.2f。取回样件，再放进对应托盘。"%[reading,spec[2],spec[3],spec[4]],4)
	func _take_measured() -> void:
		if phase!=1 or unit.hands_full(): return
		props.erase(measured)
		measured.queue_free()
		if is_instance_valid(take_spot):
			take_spot.collision_layer = 0
			props.erase(take_spot)
			take_spot.queue_free()
		sample = thing(Hall.piece(unit.info.make,flaw),Art.CHECK+Vector3(0,0.15,0),"已测样件",Vector3(0.74,0.42,0.58))
		sample.get_child(1).scale = Vector3.ONE*1.65
		phase = 2
		lift(sample)
	func _deliver(accept: bool) -> void:
		if phase!=2 or not carrying(): return
		var good := reading>=float(spec[3]) and reading<=float(spec[4])
		hand_in()
		contribution += Vector2i(1,0) if good else Vector2i(0,1)
		if accept==good:
			correct += 1
			if accept:
				unit.qc_passed += 1
				career_good += 1
			else: unit.qc_rejected += 1
			post.say("分流正确。",2)
		else:
			loss += 0.2
			unit.qc_errors += 1
			post.say("班长复核后更正了错分样件，本件工钱会扣一点。",3)
		var result := MeshInstance3D.new()
		result.mesh = Hall.piece(unit.info.make,flaw)
		result.scale = Vector3.ONE*1.25
		result.position = (Art.PASS if good else Art.REJECT)+Vector3((index-1)*0.22,0.16,0)
		unit._inner.add_child(result)
		props.append(result)
		index += 1
		if index<MANY: _spawn_sample()
		else:
			post.say("抽检结束，%d/%d 件分流正确。"%[correct,MANY],3)
			finish()
	func where() -> Vector3: return unit.to_global(Art.QC)
	func step() -> String:
		match phase:
			0: return "待测托盘取样并放上仪表（%d/%d）"%[index+1,MANY]
			1: return "读取仪表：%.2f %s，范围 %.2f~%.2f；取回样件"%[reading,spec[2],spec[3],spec[4]]
			_: return "拿着已测样件，放进合格区或待复核区"

## 合装：看实体工单，从两种真实型号中选料，抱上夹具，三次合装。
## 工序完成后需要玩家持续按住操作并亲手送到成品格；离开、停电均停止推进。
class Assembly extends Task:
	const Cell := preload("res://脚本/制造合装.gd")
	var recipe: Dictionary
	var wanted := 0
	var stage := 0
	var phase := 0 # 0 配料，1 手动收尾，2 转运成品
	var held_time := 0.0
	var mistakes := 0
	var inputs: Array[StaticBody3D] = []
	var fitted: Array[MeshInstance3D] = []
	var fixture: StaticBody3D
	var out_spot: StaticBody3D
	var final_piece: StaticBody3D
	var signal_lamp: MeshInstance3D
	var _was_outage := false
	func set_up() -> void:
		recipe = Cell.data(unit.info.make)
		title = recipe.cell
		minutes = 1.3
		wanted = posmod(int(post.row().count)+int(unit.world.day_night.date)+hash(String(unit.name)),2)
		brief = "西侧%s：按实体工单选三件同型号配件，拿到合装台，按住完成收尾，成品送到右侧出件格。"%recipe.cell
		fixture = Spot.make(unit._inner,Cell.JIG+Vector3(0,0.055,0),Vector3(1.04,0.65,0.80),"",_at_jig)
		fixture.words = func() -> String:
			if phase==0: return "将%s放入合装台"%recipe.parts[stage] if carrying() else "合装台：缺%s"%recipe.parts[stage]
			return "按住 E %s（%d%%）"%[recipe.finish,roundi(100*held_time/float(recipe.seconds))] if phase==1 else "成品已合装"
		props.append(fixture)
		out_spot = Spot.make(unit._inner,Cell.OUT+Vector3(0,0.055,0),Vector3(1.04,0.6,0.80),"",_deliver)
		out_spot.words = func() -> String: return "将成品放入出件格" if phase==2 and carrying() else "出件格"
		props.append(out_spot)
		signal_lamp = unit._ball(Cell.JIG+Vector3(0.45,1.27,-0.46),0.07)
		props.append(signal_lamp)
		_spawn_inputs()
	func where() -> Vector3: return unit.to_global(Cell.CENTER)
	func _spawn_inputs() -> void:
		phase = 0
		for i in 2:
			var at: Vector3 = Cell.LEFT if i==0 else Cell.RIGHT
			var b := thing(Cell.mesh(unit.info.make,stage,i),at+Vector3(0,0.075,0),"拿取%s %s"%[recipe.names[i],recipe.parts[stage]],Vector3(0.99,0.56,0.76))
			b.set_meta("variant",i)
			inputs.append(b)
		_show()
	func _show() -> void:
		var words: String = ""
		match phase:
			0: words = "工单  %s\n%d/3  %s\n对型号后抱去合装"%[recipe.names[wanted],stage+1,recipe.parts[stage]]
			1: words = "配件齐全  %s\n按住 %s\n%d%%"%[recipe.names[wanted],recipe.finish,roundi(100*held_time/float(recipe.seconds))]
			2: words = "%s\n工序完成\n取成品送右侧"%recipe.product
		if is_instance_valid(unit._cell_panel): unit._cell_panel.text = words
		if is_instance_valid(signal_lamp):
			var c: Color = Color("ecc854") if phase==0 else Color("689bc9") if phase==1 else Color("72da91")
			unit._tone(signal_lamp,c,1.6 if not unit.outage else 0.0)
	func _at_jig() -> void:
		if phase==1:
			if not unit.outage and not unit.hands_full(): unit._held = fixture
			return
		if phase!=0 or not carrying() or not inputs.has(unit.tool.thing): return
		var carried: StaticBody3D = unit.tool.thing
		var variant: int = carried.get_meta("variant")
		if variant!=wanted:
			mistakes += 1
			loss = minf(0.6,loss+0.08)
			unit.cell_mistakes += 1
			unit.tool.free_hands()
			var at: Vector3 = Cell.LEFT if variant==0 else Cell.RIGHT
			carried.transform = Transform3D(Basis.IDENTITY,at+Vector3(0,0.075,0))
			carried.collision_layer = 2
			post.say("型号不符，已退回备料格。工单要求%s。"%recipe.names[wanted],3)
			return
		hand_in()
		for b in inputs:
			if b==carried or not is_instance_valid(b): continue
			b.collision_layer = 0
			props.erase(b)
			b.queue_free()
		inputs.clear()
		var installed := MeshInstance3D.new()
		installed.mesh = Cell.mesh(unit.info.make,stage,wanted,true)
		installed.position = Cell.JIG+Vector3(0,0.04,0)
		unit._inner.add_child(installed)
		props.append(installed)
		fitted.append(installed)
		stage += 1
		if stage<3:
			post.say("配件已到位，准备下一件。",2)
			_spawn_inputs()
		else:
			phase = 1
			_show()
			post.say("三个配件已经装好。按住合装台完成%s，再把成品抱到右侧托位。"%recipe.finish,4)
	func tick(dt: float) -> void:
		if _was_outage!=unit.outage:
			_was_outage = unit.outage
			_show()
		if phase!=1 or unit.outage or not unit.open_now(): return
		if not unit.holding(fixture): return
		held_time = minf(held_time+dt,float(recipe.seconds))
		_show()
		if held_time>=float(recipe.seconds): _finish_shape()
	func _finish_shape() -> void:
		if phase!=1: return
		unit._held = null
		for v in fitted:
			props.erase(v)
			v.queue_free()
		fitted.clear()
		fixture.collision_layer = 0
		final_piece = thing(Cell.mesh(unit.info.make,-1,wanted),Cell.JIG+Vector3(0,0.06,0),"抱起"+recipe.product,Vector3(1.03,0.66,0.77))
		phase = 2
		_show()
		post.say("完成%s。抱起来送到出件格。"%recipe.product,3)
	func _deliver() -> void:
		if phase!=2 or not carrying() or unit.tool.thing!=final_piece: return
		hand_in()
		unit._cell_finished(wanted)
		contribution = Vector2i(1,0)
		post.say("成品已摆上出件格，班长确认并记件。",3)
		finish()
	func tidy() -> void:
		unit._cell_idle()
	func step() -> String:
		match phase:
			0: return "到西侧合装区，取%s的%s（%d/3）"%[recipe.names[wanted],recipe.parts[stage],stage+1]
			1: return "按住 E %s，可暂停、可走开。"%recipe.finish
			_: return "抱起%s送到右侧出件格"%recipe.product

## 成品交接：实际接收班组已装好的两箱，核对批号后送上栈板。
## 预留库存不会被 NPC 抢走；中途下班未交的退回，无重复计件。
class Handoff extends Task:
	const Art := preload("res://脚本/制造业美术.gd")
	var amount := 0
	var delivered := 0
	var checked := false
	var carton: StaticBody3D
	var checker: StaticBody3D
	var target: StaticBody3D
	var label: Label3D
	var batch := ""
	func set_up() -> void:
		title = "成品交接"
		minutes = 1.1
		amount = unit.crew.reserve(2)
		batch = "%s-%04d-%02d"%[unit.info.id,posmod(unit.world.day_night.date,10000),posmod(unit.crew.delivered,100)]
		brief = "线尾接过已封箱成品，拿到后排抽检台核对批号，再抱去栈板码齐；别漏核。"
		if unit.crew.managed(): brief += " 其中真实供货%d箱。"%unit.crew.commercial.reserved
		checker = Spot.make(unit._inner,Art.CHECK+Vector3(0,0.04,0.12),Vector3(0.8,0.7,0.6),"",_check)
		checker.words = func() -> String: return "核对本箱批号" if carrying() and not checked else "交接批号核对台"
		props.append(checker)
		label = unit._word("交接批号  "+batch,Art.CHECK+Vector3(0,0.62,-0.18),0.075,Color("b5f6d9"),0,unit._inner)
		props.append(label)
		target = Spot.make(unit._inner,Hall.PALLET,Vector3(1.3,1.4,1.3),"",_deliver)
		target.words = func() -> String: return "放上已核对的箱" if carrying() and checked else "栈板 · 先核对批号"
		props.append(target)
		if amount>0: _spawn()
	func _spawn() -> void:
		checked = false
		carton = thing(Hall.carton(unit.info.tint),Hall.OUTLET,"接过成品箱 "+batch,Vector3(0.70,0.52,0.65))
	func _check() -> void:
		if unit.outage or not carrying(): return
		checked = true
		label.text = "批号 "+batch+"  已核对"
		post.say("批号一致，抱去栈板。",3)
	func _deliver() -> void:
		if not carrying(): return
		if not checked:
			post.say("这箱还没核对批号，去后排抽检台。",3)
			return
		if unit.stack>=unit.FULL:
			post.say("栈板满了，请先留给叉车工处理。",3)
			return
		hand_in()
		unit.stack += 1
		unit._fill(unit.pallet,unit.stack)
		unit.crew.handed()
		delivered += 1
		if delivered>=amount: finish()
		else: _spawn()
	func step() -> String:
		if not carrying(): return "线尾接封好的成品箱（%d/%d）"%[delivered,amount]
		return "已核对，送到栈板上" if checked else "后排抽检仪核对批号 "+batch
	func tidy() -> void:
		unit.crew.release(amount-delivered)
