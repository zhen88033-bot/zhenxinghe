extends RefCounted
## 制造业班组：有上游、在制品、检验、成品和实际栈板的生产链。
## 只在车间搭建时活动；离开收搭保留库存，未完成动作不扣货。
const Hall := preload("res://脚本/厂房内景.gd")
const F := Hall.F
const LIMIT := 16
const Supply := preload("res://脚本/供货链账.gd")
# 游戏化每件单位：一箱乳品耗12公斤生奶、一箱成衣耗1份羊绒、一捆砌块耗24公斤石料。
const RECIPES := {"c1":["milk_raw",12,"milk_box"],"c2":["",0,"food"],"c3":["wool",1,"clothes"],"c4":["",0,"furniture"],"c5":["stone",24,"block"],"c7":["",0,"books"],"c9":["",0,"display"]}
# 演练与实际工序共用原有岗位、工资和实物；只追踪真实班组产出的合格商品。
var commercial := {"wip":0,"passed":0,"boxes":0,"reserved":0,"order":0,"npc":0,"stack":0}
var site := ""
var life
func link(unit) -> void:
	site = String(unit.info.id).to_lower()
	life = unit.player.life
func managed() -> bool: return not life==null and RECIPES.has(site)
func _recipe() -> Array: return RECIPES.get(site,[])
func _move_real(from_: String,to: String,n: int) -> int:
	var k := mini(n,int(commercial[from_]))
	commercial[from_] -= k
	commercial[to] += k
	return k
func _pending() -> int:
	var total := 0
	for n in commercial.values(): total += int(n)
	return total
func waiting() -> int:
	if not managed(): return 0
	var r := _recipe()
	var n := Supply.available(life,site,r[2])
	for ship in Supply.shipments(life):
		var leg: Array = Supply.LEGS[ship.leg]
		if leg[0]==site and leg[2]==r[2] and ship.stage in ["reserved","loaded"]: n += int(ship.qty)
	return n
func raw_ready() -> bool:
	if not managed(): return false
	var r := _recipe()
	return r[0]=="" or Supply.available(life,site,r[0]) >= (_pending()+1)*int(r[1])
# C1 的真实商业产线只按已签收原奶与冷库余量开工；预留在制品继续收尾。
func milk_line() -> bool:return managed() and site=="c1"
func milk_free() -> int:
	return maxi(0,Supply.available(life,site,"milk_raw")-12*_pending()) if milk_line() else 0
func milk_process_allowed() -> bool:
	return not milk_line() or (milk_free()>=12 and waiting()+_pending()<24)
func milk_reason() -> String:
	if not milk_line():return ""
	if waiting()+_pending()>=24:return "冷库/在制容量满 · 等发运"
	if milk_free()<12:return "缺签收原奶 · 暂停新增灌装；原批次继续"
	return "原奶与冷库余量充足 · 正常灌装"
func milk_report() -> String:
	if not milk_line():return ""
	var m:=Supply.totals(life,site,"milk_raw")
	var p:=Supply.totals(life,site,"milk_box")
	return "%s\n原奶 %dkg / 批次占用%dkg / 可投%dkg\n累计耗奶%dkg  真实成品入仓%d箱\n已封箱待交 %d / 库中待发%d"%[milk_reason(),Supply.available(life,site,"milk_raw"),_pending()*12,milk_free(),m.used,p.made,commercial.boxes,waiting()]
func can_store() -> bool:
	return not managed() or waiting()+int(commercial.stack)<=24
func _event(sku: String,field: String) -> String:
	return "manufacturing:%s:%s:%s:%d"%[site,sku,field,Supply.totals(life,site,sku)[field]]
func publish(now: int) -> bool:
	if not managed() or int(commercial.stack)==0: return true
	if not can_store(): return false
	var n: int = commercial.stack
	var r := _recipe()
	var ref := _event(r[2],"made")
	var ok := Supply.deposit(life,site,r[2],n,ref,now) if r[0]=="" else Supply.convert(life,site,r[0],int(r[1])*n,r[2],n,ref,now)
	if ok: commercial.stack = 0
	return ok
func _scrap(now: int) -> bool:
	if not managed() or commercial.wip<=0: return true
	var r := _recipe()
	if r[0]!="" and not Supply.consume(life,site,r[0],r[1],_event(r[0],"used"),now): return false
	commercial.wip -= 1
	return true
func _now(unit) -> int:
	return unit.world.day_night.date*24+floori(unit.world.day_night.hour)

const ROLES := ["备料","质检","加工","装箱"]
const SECONDS := [2.5,2.2,3.8,2.6]
var raw := 3
var wip := 0
var passed := 0
var boxes := 0
var reserved := 0
var order_reserved := 0 # 定制单同时预留合格品及一格成品容量
var npc_box := 0  # 已被同事抱起，送达或退回前不算可领库存
var inspected := 0
var rejected := 0
var delivered := 0
var player_delivered := 0
var date := -1
var crew: Array[Dictionary] = []
var opened := false
var background := false

func setup() -> void:
	boxes += npc_box
	_move_real("npc","boxes",npc_box)
	npc_box = 0
	crew.clear()
	for i in 4:
		crew.append({"phase":0,"mode":"","time":0.7+i*0.55,"route":[],"path":[],"yaw":0.0,"walk":0.0,"held":false,"chat":0.0,"wait":false,"work_first":false})
	opened = false
	background = false

func available() -> int:
	return boxes

# 一个箱只能归一份活，没交付的箱退回原来的暂存区。
func reserve(n: int) -> int:
	var count := mini(n,commercial.boxes if milk_line() else boxes)
	boxes -= count
	reserved += count
	_move_real("boxes","reserved",count)
	return count

func release(n: int) -> void:
	var count := mini(n,reserved)
	reserved -= count
	boxes += count
	_move_real("reserved","boxes",count)

func handed() -> void:
	if reserved<=0: return
	reserved -= 1
	_move_real("reserved","stack",1)
	player_delivered += 1
	delivered += 1

func can_order() -> bool:
	return (commercial.passed>0 if milk_line() else passed>0) and boxes+reserved+npc_box+order_reserved<LIMIT

func reserve_order() -> bool:
	if not can_order(): return false
	passed -= 1
	order_reserved += 1
	_move_real("passed","order",1)
	return true

func release_order() -> void:
	if order_reserved<=0: return
	order_reserved -= 1
	passed = mini(LIMIT,passed+1)
	_move_real("order","passed",1)

func accept_order() -> bool:
	if order_reserved<=0 or boxes+reserved+npc_box>=LIMIT: return false
	order_reserved -= 1
	boxes += 1
	_move_real("order","boxes",1)
	return true

func can_handoff(unit) -> bool:
	return (commercial.boxes>=2 if milk_line() else boxes>=2) and unit.stack<=unit.FULL-2 and unit.open_now() and not unit.outage

# 玩家完成的工序也进入班组库存，而不是单纯领计件工资。
func player_work(kind: String, good: int, bad: int) -> void:
	# 乳品独立样件是练习，不挤进商业待检/装箱，也不凭空变成瓶装奶。
	if milk_line() and kind!="上料":return
	match kind:
		"上料": raw = mini(LIMIT,raw+good)
		"机台","合装","刷": wip = mini(LIMIT,wip+good)
		"挑","抽检": passed = mini(LIMIT-order_reserved,passed+good)
	rejected += bad

func status() -> String:
	return "班组备料 %d　待检 %d　合格未装 %d\n成品待交接 %d　运输中 %d　已交 %d\n本班复核 %d　你的交接 %d"%[raw,wip,passed,boxes,reserved+npc_box,delivered,rejected,player_delivered]+("\n实货 待检%d 合格%d 装箱%d\n栈板实货%d　仓库待发%d"%[commercial.wip,commercial.passed,commercial.boxes,commercial.stack,waiting()] if managed() else "")

func words(i: int, unit) -> String:
	if not unit.open_now(): return "已经收工了"
	if unit.outage: return "跳闸了，先别碰正在停下的机器。去电闸箱看看"
	if not unit.running: return "线停了，等设备恢复再开工"
	var c: Dictionary = crew[i]
	if c.wait: return "我等你让开一点，抱着料不好绕"
	if c.mode=="休息": return "歇一小会儿，等下换我继续干"
	if c.mode=="入库": return "这一箱送到栈板，码满了就等叉车"
	if c.mode=="复核": return "这件不合格，先送到红色复核筐，绝不混进好货"
	match i:
		0: return "正在备料，给加工位送下一批" if raw<LIMIT else "料架够了，等加工位消耗一些"
		1: return "这批先核对%s，合格的才能装箱"%unit.info.sort[0] if wip>0 else "等加工位交来下一批样件"
		2:
			if milk_line() and not milk_process_allowed():return milk_reason()
			if managed() and not raw_ready(): return "缺真实来料，这批只能练习，不计商业发货"
			return "现在有 %d 份料，干完送检"%raw if raw>0 else "等备料工送来原料"
		3: return "等质检放行后装箱，现有 %d 箱等待交接"%boxes
	return ""

func _rest(hour: float,i: int) -> bool:
	var start := 12.0+i*0.25
	var evening := 18.0+i*0.25
	return (hour>=start and hour<start+0.18) or (hour>=evening and hour<evening+0.18)

func _transport_allowed(unit) -> bool:
	return not unit.post.duty and not unit.post.trying and unit.post.piece==null and unit.stack<unit.FULL and not unit.outage and unit.running and (not milk_line() or not unit.stageable())

func _choose(i: int,unit) -> String:
	if _rest(unit.world.day_night.hour,i): return "休息"
	match i:
		0: return "备料" if raw<=LIMIT-3 and milk_process_allowed() else ""
		1:
			if (commercial.wip<=0 if milk_line() else wip<=0) or passed+order_reserved>=LIMIT: return ""
			return "复核" if (inspected+1)%7==0 else "质检"
		2: return "加工" if raw>0 and wip<LIMIT and milk_process_allowed() else ""
		3:
			if (commercial.boxes>0 if milk_line() else boxes>0) and _transport_allowed(unit): return "入库"
			return "装箱" if (commercial.passed>0 if milk_line() else passed>0) and boxes+reserved+npc_box+order_reserved<LIMIT else ""
	return ""

# 路线都是厂房自己的坐标，绕开主机、合装台、抽检台和停着的叉车。
func path(i: int,mode: String) -> Array:
	if mode=="入库":
		return [Vector3(6.9,F,-29.7),Vector3(6.9,F,-31.9),Vector3(6.6,F,-35),Vector3(4.6,F,-40.9),Vector3(4.2,F,-42.5)]
	match i:
		0:
			if mode=="休息": return [Vector3(-16.4,F,-28.5),Vector3(-17.7,F,-28.5)]
			return [Vector3(-16.4,F,-28.5),Vector3(-20.0,F,-28.5),Vector3(-20.0,F,-32.45)]
		1:
			if mode=="复核": return [Vector3(3.1,F,-28.5),Vector3(-3.0,F,-28.5),Vector3(-3.0,F,-29.4)]
			return [Vector3(3.1,F,-28.5),Vector3(5.1 if mode!="休息" else 3.8,F,-28.5)]
		2: return [Vector3(-17,F,-44.8),Vector3(-15.1 if mode!="休息" else -16.2,F,-44.8)]
		3: return [Vector3(5.8,F,-28.5),Vector3(6.5,F,-28.5)]
	return []

func _commit(mode: String,unit,worker:=-1) -> void:
	var before:Vector4i=Vector4i(raw,commercial.wip,commercial.passed,commercial.boxes)
	var prior_stack:int=commercial.stack
	match mode:
		"备料":
			if milk_process_allowed():raw = mini(LIMIT,raw+3)
		"加工":
			if raw>0 and wip<LIMIT and milk_process_allowed():
				raw -= 1
				wip += 1
				if raw_ready(): commercial.wip += 1
		"质检","复核":
			if (commercial.wip>0 if milk_line() else wip>0) and passed+order_reserved<LIMIT:
				if mode=="复核" and not _scrap(_now(unit)): return
				wip -= 1
				inspected += 1
				# 固定复核节奏，结果可复现；坏件实物走不同路线，不进合格库存。
				if mode=="复核": rejected += 1
				else:
					passed += 1
					_move_real("wip","passed",1)
		"装箱":
			if (commercial.passed>0 if milk_line() else passed>0) and boxes+reserved+npc_box+order_reserved<LIMIT:
				passed -= 1
				boxes += 1
				_move_real("passed","boxes",1)
		"入库":
			if _transport_allowed(unit) and npc_box>0:
				npc_box -= 1
				_move_real("npc","stack",1)
				unit.stack += 1
				delivered += 1
				if unit.ready_: unit._fill(unit.pallet,unit.stack)
	if milk_line() and worker>=0:
		var actual:bool=(mode=="备料" and raw>before.x) or (mode=="加工" and commercial.wip>before.y) or (mode in ["质检","复核"] and commercial.wip<before.y) or (mode=="装箱" and commercial.boxes>before.w) or (mode=="入库" and commercial.stack>prior_stack)
		if actual:load("res://脚本/乳品工友工资.gd").worked(unit,worker,mode)
	if managed() and unit.world.day_night.running: unit._save_supply()

# 离屏时仍是同一班组的四个工位和实际路线，不增加虚拟工厂或按小时直接造货。
# 一次最多推进每人的一个阶段；车间搭起来时会退回未完成的箱、重新走可见工序。
func background_tick(unit,dt: float) -> void:
	if not managed() or not unit.world.day_night.running: return
	if not background:
		setup()
		background = true
	if not unit.open_now():
		if opened:
			setup()
			background = true
		return
	opened = true
	if unit.outage or not unit.running: return
	var day: int = unit.world.day_night.date
	if date!=day:
		date = day
		inspected = 0
		rejected = 0
		delivered = 0
		player_delivered = 0
	for i in 4:
		var c: Dictionary = crew[i]
		c.time -= dt
		if c.time>0: continue
		if c.mode!="":
			_commit(c.mode,unit,i)
			if c.mode=="入库" and npc_box>0:
				boxes += npc_box
				_move_real("npc","boxes",npc_box)
				npc_box = 0
			c.mode = ""
			c.held = false
			c.phase = 0
			c.time = 0.8
			continue
		# 没有来料也没有未入仓商业货时，后台不为凑数生产练习品。
		if not raw_ready() and _pending()==0: continue
		var mode := _choose(i,unit)
		if mode=="" or mode=="休息":
			c.time = 0.8
			continue
		_begin(c,i,mode)
		var prev: Vector3 = unit.POSTS[i][0]
		var distance := 0.0
		for q: Vector3 in c.path:
			distance += prev.distance_to(q)
			prev = q
		c.time = float(SECONDS[i])+distance*2.0/1.25
		if mode=="入库": c.time = 1.3+distance*2.0/1.25

func _begin(c: Dictionary,i: int,mode: String) -> void:
	c.mode = mode
	c.path = path(i,mode)
	c.route = c.path.duplicate()
	c.phase = 1
	c.held = mode=="入库"
	if mode=="入库":
		boxes -= 1
		npc_box += 1
		_move_real("boxes","npc",1)
	c.wait = false
	c.work_first = mode in ["质检","复核","加工","装箱"]
	if c.work_first:
		c.phase = 2
		c.time = SECONDS[i]
		c.yaw = 0.0

func _return(c: Dictionary,home: Vector3) -> void:
	c.route = c.path.duplicate()
	c.route.reverse()
	if not c.route.is_empty(): c.route.pop_front()
	c.route.append(home)
	c.phase = 3
	c.held = c.mode=="备料" or (c.mode=="入库" and npc_box>0)

func _walking(unit,w: Array,c: Dictionary,dt: float) -> bool:
	var a: Node3D = w[0]
	if c.route.is_empty(): return true
	var goal: Vector3 = c.route[0]
	var d := goal-a.position
	if d.length()<0.035:
		c.route.pop_front()
		return c.route.is_empty()
	var next := a.position.move_toward(goal,dt*1.25)
	# 工友和玩家面对面时先等着，绝不把玩家推离场景。
	var me: Vector3 = unit.to_local(unit.player.global_position)
	var delta := me-next
	c.wait = absf(delta.y)<1.5 and Vector2(delta.x,delta.z).length()<0.75 and (me-a.position).dot(d)>0
	if not c.wait:
		a.position = next
		c.yaw = lerp_angle(c.yaw,atan2(-d.x,-d.z),1.0-exp(-dt*9.0))
		c.walk += dt*7.6
	return false

func _draw(unit,w: Array,c: Dictionary,i: int,t: float,paused: bool) -> void:
	var a: Node3D = w[0]
	var carry: MeshInstance3D = w[3]
	if not a.visible or a.global_position.distance_to(unit.player.global_position)>60:
		carry.hide()
		return
	var moving: bool = (c.phase==1 or c.phase==3) and not paused and not c.wait and c.chat<=0.0
	# 玩家领了活，搬运工先把交互焦点让给操作台、栈板和货箱。
	a.get_child(-1).collision_layer = 0 if unit.post.piece and (moving or c.mode=="入库") else 2
	var hands: bool = c.held
	carry.visible = hands
	if hands:
		var mesh: Mesh = Hall.carton(unit.info.tint) if c.mode in ["装箱","入库"] else (Hall.raw(unit.info.make) if i==0 else Hall.piece(unit.info.make,1 if c.mode=="复核" else 0))
		if carry.mesh!=mesh: carry.mesh = mesh
		carry.scale = Vector3.ONE*(0.65 if c.mode in ["装箱","入库"] or i==0 else 1.2)
	var yaw: float = c.yaw if c.phase!=0 else w[2]
	if c.chat>0:
		var to: Vector3 = unit.to_local(unit.player.global_position)-a.position
		if Vector2(to.x,to.z).length()>0.1: yaw = atan2(-to.x,-to.z)
	a.pose(yaw,0,c.walk,false,false,hands,false,false,Vector3(0,0,-1.25) if moving else Vector3.ZERO)
	if hands:
		a.reach(0,Vector3(-0.24,1.05,-0.42))
		a.reach(1,Vector3(0.24,1.05,-0.42))
		return
	if c.chat>0 or paused:
		a.head.rotation.x = -0.08
		return
	if c.phase==2 and c.mode!="休息":
		var k := sin(t*(2.0+i*0.24)+i)
		a.head.rotation.x = -0.35
		a.reach(0,Vector3(-0.18+0.06*k,1.02,-0.4))
		a.reach(1,Vector3(0.18+0.1*k,1.03+0.09*absf(k),-0.4))
	elif c.phase==0:
		a.head.rotation.x = -0.1

func tick(unit,dt: float,t: float) -> void:
	if crew.size()!=4: return
	var day: int = unit.world.day_night.date
	if day!=date:
		date = day
		inspected = 0
		rejected = 0
		delivered = 0
		player_delivered = 0
	if not unit.open_now():
		if opened: setup()
		for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
		return
	opened = true
	var paused: bool = unit.outage or not unit.running
	for i in unit.workers.size():
		var w: Array = unit.workers[i]
		var c: Dictionary = crew[i]
		c.chat = maxf(0.0,c.chat-dt)
		if c.mode=="入库" and c.phase in [1,2] and (unit.post.duty or unit.post.trying):
			# 玩家开始当班时，同事把还没交付的箱抱回线尾；不抢栈板。
			if c.phase==1:
				var visited: Array = c.path.slice(0,c.path.size()-c.route.size())
				visited.reverse()
				visited.append(w[1])
				c.route = visited
				c.phase = 3
				c.held = npc_box>0
			else: _return(c,w[1])
		if not paused and c.chat<=0:
			match int(c.phase):
				0:
					c.time -= dt
					if c.time<=0:
						var mode := _choose(i,unit)
						if mode!="": _begin(c,i,mode)
						else: c.time = 0.8
				1:
					if _walking(unit,w,c,dt):
						c.phase = 2
						c.time = SECONDS[i] if c.mode!="入库" else 1.3
						c.yaw = PI/2 if c.mode in ["备料","入库"] else w[2]
				2:
					if c.mode!="休息" or not _rest(unit.world.day_night.hour,i):
						c.time -= dt
					if c.time<=0:
						if c.work_first:
							c.work_first = false
							if c.mode=="装箱":
								_commit(c.mode,unit,i)
								c.phase = 0
								c.mode = ""
								c.time = 0.8
							else:
								c.phase = 1
								c.held = true
						else:
							if c.mode in ["入库","质检","复核","加工"]: _commit(c.mode,unit,i)
							_return(c,w[1])
				3:
					if _walking(unit,w,c,dt):
						if c.mode=="备料": _commit(c.mode,unit,i)
						if c.mode=="入库" and npc_box>0:
							boxes += npc_box
							_move_real("npc","boxes",npc_box)
							npc_box = 0
						c.phase = 0
						c.mode = ""
						c.held = false
						c.wait = false
						c.time = 0.7+i*0.17
		_draw(unit,w,c,i,t,paused)
