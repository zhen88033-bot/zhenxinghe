extends RefCounted
## 七处矿业公共样件班组。动作只发生在隔离交接区；不控制现实矿机、轨道、危险工序。
const Feed := preload("res://脚本/冶金原料账.gd")
var out_spot: StaticBody3D
var out_box: Node3D
var out_label: Label3D
var feed_id := -1
const Book := preload("res://脚本/矿区班组账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Art := preload("res://脚本/远郊行业陈设.gd")
const Samples := preload("res://脚本/矿用样件.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const WHITE := Color("f0e9dc")
const GREEN := Color("436f59")
const AMBER := Color("aa783d")
const TITLES := {
	"B1":["石料批样交接","小顾","石料样块"],
	"B2":["煤样接卸登记","赵工","库存煤样"],
	"B3":["隔离样签复核","阿宁","模拟封样"],
	"B4":["铁矿样块复核","小金","矿石样块"],
	"B5":["展巷样本归档","小乔","矿物样件"],
	"B6":["岩心样段归档","小杭","模拟岩心"],
	"B7":["泉水样件交接","小刘","泉水观察样件"]
}
var unit
var player: Player
var code := ""
var anchor := Vector3.ZERO
var worker := Errands.Walker.new()
var prompt: StaticBody3D
var carry := Carry.new()
var built := false
var linked := false
var awake := false
var phase := "待命"
var mode := ""
var npc_id := -1
var held_id := -1
var held_day := -1
var checked := false
var carrying := false
var waiting := false
var day := -1
var time := 1.2
var chat := 0.0
var routes: Array[Vector3] = []
var slot_spots: Array[StaticBody3D] = []
var slot_models: Array[MeshInstance3D] = []
var slot_labels: Array[Label3D] = []
var raw_model: MeshInstance3D
var cargo: MeshInstance3D
var inspected_model: MeshInstance3D
var board: Label3D
var readout: Label3D
var good_label: Label3D
var review_label: Label3D
var check_spot: StaticBody3D
var good_spot: StaticBody3D
var review_spot: StaticBody3D
var tray_models: Array[MeshInstance3D] = []
var meshes := {}
const Yard := preload("res://脚本/矿产品场.gd")
var yard_height := 0.0
var racks := []
var stock_labels: Array[Label3D] = []
var goods_spots: Array[StaticBody3D] = []
var product := -1
var bulk := false
var lines := preload("res://脚本/矿区生产线.gd").new()
const Supply := preload("res://脚本/供货链账.gd")
var ore_dock
var _slow := 0.0

func at(x: float,z: float) -> Vector3: return anchor+Vector3(x,0,z)
func home() -> Vector3: return at(-1.78,0.0)
func raw_at() -> Vector3: return at(-0.88,-1.25)
func ready_at(i: int) -> Vector3: return at(0.01+0.49*i,-1.25)
func check_at() -> Vector3: return at(-0.88,1.25)
func tray_at(review: bool) -> Vector3: return at(1.00 if review else 0.12,1.25)

func setup(owner,site: String,where_: Vector3) -> void:
	unit = owner
	code = site
	anchor = where_
	built = true
	Yard.build(self)
	lines.build(self)
	if code=="B4":
		ore_dock = preload("res://脚本/铁矿转运.gd").new()
		ore_dock.build(unit,true,Vector3(-42,yard_height,10))
	var s := Shaper.quick()
	for z in [-1.25,1.25]:
		s.at(anchor.x,anchor.y,anchor.z+z)
		Art.table(s,Color("768d86"),1.35)
		s.pop()
	# 两只分类档案盒，独立于原料斗、车道、正式工作台。
	for review in [false,true]:
		var p := tray_at(review)+Vector3.UP*0.83
		s.box(p.x-0.25,p.y,p.z-0.25,p.x+0.25,p.y+0.085,p.z+0.25,Shaper.INDUSTRIAL_PAINT,AMBER if review else GREEN)
		for x in [-0.25,0.24]: s.box(p.x+x,p.y+0.08,p.z-0.25,p.x+x+0.025,p.y+0.17,p.z+0.25,Shaper.METAL,AMBER if review else GREEN)
	# 背板和班组牌，视线朝向两桌之间，不拦开放步道。
	var b := at(0.0,1.66)
	s.box(b.x-1.35,b.y+1.08,b.z-0.065,b.x+1.35,b.y+1.85,b.z+0.025,Shaper.INDUSTRIAL_PAINT,Color("394f4b"))
	feed_id = Feed.CODES.find(code) if code in ["B1","B2"] else -1
	if feed_id>=0:
		var loading := at(-1.87,1.25)
		s.at(loading.x,loading.y,loading.z)
		for x in [-.36,.36]: s.solid_box(x-.04,0,-.32,x+.04,1.43,.32,Shaper.METAL,Color("f0ac36"))
		s.solid_box(-.4,.74,-.32,.4,.83,.32,Shaper.METAL,Color("495864"))
		s.box(-.43,1.21,-.26,.43,1.62,-.2,Shaper.METAL,Color("243844"))
		s.pop()
		out_box = Carry.carton(Feed.GOODS[feed_id])
		out_box.mesh = racks[Feed.PRODUCTS[feed_id]][0].mesh
		out_box.position = loading+Vector3.UP*.83
		unit.add_child(out_box)
		out_box.hide()
		out_label = unit._word("枕钢领运",loading+Vector3(0,1.42,-.27),.104,WHITE,PI)
		out_spot = Carry.handle(unit,loading+Vector3.UP*.75,Vector3(.82,.95,.76),_out_words,_pickup)
	unit._done(s,"公共样件复核与档案台")
	board = unit._word(TITLES[code][0],b+Vector3(0,1.48,-0.075),0.14,WHITE,PI)
	readout = unit._word("班组检查 · 等待样件",at(-0.90,1.58)+Vector3.UP*0.99,0.099,WHITE,PI)
	good_label = unit._word("合格归档 0",tray_at(false)+Vector3(0,0.95,-0.27),0.095,Color("d0eed4"),PI)
	review_label = unit._word("待复核 0",tray_at(true)+Vector3(0,0.95,-0.27),0.095,Color("ffe5ad"),PI)
	unit._word("待检样件",raw_at()+Vector3(0,1.05,0.38),0.096,WHITE)
	unit._word("已检 · 领一件去核对",at(0.64,-1.25)+Vector3(0,1.13,0.37),0.091,WHITE)
	raw_model = MeshInstance3D.new()
	raw_model.position = raw_at()+Vector3.UP*0.83
	unit.add_child(raw_model)
	inspected_model = MeshInstance3D.new()
	inspected_model.position = check_at()+Vector3(0,0.83,0.10)
	inspected_model.hide()
	unit.add_child(inspected_model)
	for i in Book.CAPACITY:
		var m := MeshInstance3D.new()
		m.position = ready_at(i)+Vector3.UP*0.83
		m.hide()
		unit.add_child(m)
		slot_models.append(m)
		var label: Label3D = unit._word("",m.position+Vector3(0,0.02,0.26),0.075,WHITE)
		label.outline_size = 4
		slot_labels.append(label)
		slot_spots.append(Carry.handle(unit,m.position,Vector3(0.46,0.54,0.46),_slot_words.bind(i),_pick.bind(i)))
	for review in [false,true]:
		var m := MeshInstance3D.new()
		m.position = tray_at(review)+Vector3.UP*0.92
		m.hide()
		unit.add_child(m)
		tray_models.append(m)
	check_spot = Carry.handle(unit,check_at()+Vector3.UP*0.83,Vector3(0.72,0.56,0.82),_check_words,_check)
	good_spot = Carry.handle(unit,tray_at(false)+Vector3.UP*0.83,Vector3(0.64,0.56,0.82),_tray_words.bind(false),_deliver.bind(false))
	review_spot = Carry.handle(unit,tray_at(true)+Vector3.UP*0.83,Vector3(0.64,0.56,0.82),_tray_words.bind(true),_deliver.bind(true))
	worker.actor = unit._person(code in ["B3","B5","B7"],"煤场工" if code=="B2" else "石料场工",32+Book.SITES.find(code)*3,9210+Book.SITES.find(code))
	worker.at = home()
	worker.actor.position = worker.at
	worker.actor.hide()
	cargo = MeshInstance3D.new()
	cargo.position = Vector3(0,0.89,-0.43)
	cargo.scale = Vector3.ONE*0.84
	worker.actor.add_child(cargo)
	cargo.hide()
	prompt = Carry.handle(worker.actor,Vector3(0,0.15,0),Vector3(0.72,1.60,0.72),_talk_words,_talk)
	prompt.collision_layer = 0
	unit.add_child(carry)
	_try_link()

func link(p: Player) -> void:
	player = p
	_try_link()

func _try_link() -> void:
	if linked or not built or not player: return
	linked = true
	carry.setup(player)
	player.life.restored.connect(reset)
	if ore_dock: ore_dock.link(player)

func row() -> Dictionary: return Book.row(player.life,code,unit.world.day_night.date)

func batch(id: int) -> String: return "%s-%02d"%[code,id+1]

func detail(id: int) -> String:
	if code in Samples.RECORDS:
		var variants: Array = Samples.RECORDS[code][_task(id)]
		return variants[posmod(day+id,variants.size())]
	return ("石料样盒" if _task(id)==0 else "放行记录") if code=="B1" else ("煤样盒" if _task(id)==0 else "验车记录")

func _task(id: int) -> int:
	var r := row()
	return r.tasks[id] if id<r.tasks.size() else id%2

func _sample(id: int) -> Mesh:
	var task := _task(id)
	var key := "%s/%d/%d/%d"%[code,id,posmod(day,3),task]
	if meshes.has(key): return meshes[key]
	var s := Shaper.quick(9250+id)
	# 公开样件是盒装或模拟标签，分类标签贴在实体托盘。
	s.box(-0.215,0,-0.17,0.215,0.11,0.17,Shaper.INDUSTRIAL_POLYMER,Color("727f7f"))
	s.box(-0.20,0.11,-0.156,0.20,0.13,0.156,Shaper.PAINT,Color("d7d1bf"))
	if code in Samples.RECORDS:
		s.at(0,0.13,0)
		Samples.model(s,code,task,posmod(day+id,3))
		s.pop()
	elif task==1:
		s.at(0,0.13,0)
		Art.sample(s,"巡检单",Color("a1b6b0"))
		s.pop()
	else:
		for i in 3:
			Art.stone(s,Vector3(-0.12+0.12*i,0.13,0),Color("333b40") if code=="B2" else Color("9b9282"),0.09,9250+id*3+i)
	s.box(-0.17,0.02,0.172,0.17,0.087,0.177,Shaper.PLAIN,Color("eee9dc"))
	meshes[key] = s.mesh()
	return meshes[key]

func _open() -> bool:
	var h: float = unit.world.day_night.hour
	return h>=7.0 and h<(18.0 if code=="B1" else 19.0)

func safe_now() -> bool:
	if code=="B1": return not unit.blasting
	if code=="B2": return not unit.train.phase in ["来","走"]
	return true

func _free_player() -> bool:
	if not player.can_drive or player.baby: return false
	# 煤场是搭手工区，原本就没有招聘岗位对象。
	if code=="B2": return not unit.help.checking and not unit.help.pushing
	return is_instance_valid(unit.post) and not unit.post.duty and not unit.post.trying and unit.post.piece==null

func _visible_ids() -> Array:
	return row().ready.filter(func(id): return id!=held_id and not (mode=="归档" and id==npc_id))

func _slot_words(slot: int) -> String:
	if not linked or not awake or not _open() or not safe_now() or not _free_player() or carry.held: return ""
	var ids: Array = row().ready
	if slot>=ids.size(): return ""
	var id: int = ids[slot]
	if id==held_id or (mode=="归档" and id==npc_id): return ""
	return "领取 %s · 帮班组复核交接"%batch(id)

func _pick(slot: int) -> void:
	var ids: Array = row().ready
	if slot>=ids.size() or _slot_words(slot).is_empty(): return
	var id: int = ids[slot]
	var why := carry.take({"title":"样件 "+batch(id),"tag":batch(id),"down_words":"放回本单样件","down":reset_held})
	if why!="":
		unit.hud.say(why)
		return
	held_id = id
	held_day = row().day
	checked = false
	carry._node.mesh = _sample(id)
	unit.hud.say("把 "+batch(id)+" 拿到复核台，核对记录后放进对应档案盒。")
	_refresh()

func goods_words(i: int,group := false) -> String:
	if not linked or not awake or not safe_now() or not _open() or not _free_player() or carry.held: return ""
	var r := row()
	if group:
		if r.get("line",[0,0,0,0])[i]>=Book.EXTRA: return ""
		return "整组领%s × %d · 送班组复核台 ¥%d"%[Yard.GOODS[code][i],Book.PACK,Book.PACK*12]
	if r.get("shipped",[0,0,0,0])[i]>=Book.LOTS: return ""
	return "领取%s · 送班组复核台 ¥12"%Yard.GOODS[code][i]

func take_goods(i: int,group := false) -> void:
	if goods_words(i,group).is_empty(): return
	var title: String = Yard.GOODS[code][i]
	var why := carry.take({"title":title,"tag":title,"down_words":"退回成品库","down":reset_held})
	if why!="":
		unit.hud.say(why)
		return
	product = i
	bulk = group
	held_day = row().day
	if bulk:
		# 三件并排捆放在同一托盘，留出第一人称视野。
		carry._node.mesh = null
		for child in carry._node.get_children(): child.hide()
		for j in Book.PACK:
			var box := Carry.carton(title)
			box.scale = Vector3(.49,.68,.92)
			box.position = Vector3((j-1)*.22,0,0)
			carry._node.add_child(box)
		title += " × %d"%Book.PACK
	else: carry._node.mesh = racks[i][0].mesh
	unit.hud.say("把%s送到%s的班组复核台，按 E 交货。"%[title,unit.name],5)
	_refresh()

func _out_words() -> String:
	if not linked or not awake or not _open() or not safe_now() or not _free_player() or is_instance_valid(player.spare): return ""
	if Feed.waiting(Feed.book(player.life),feed_id)==0: return "先将"+Feed.GOODS[feed_id]+"送到复核台"
	return "领运"+Feed.GOODS[feed_id]+"去枕钢冶金联合厂"

func _pickup() -> void:
	if _out_words().is_empty(): return
	var mill = unit.get_parent().get_node_or_null("枕钢冶金联合厂")
	if not mill: return
	if Feed.waiting(Feed.book(player.life),feed_id)==0:
		unit.hud.say(_out_words())
		return
	mill.bins.pickup(feed_id,self)
	_refresh()

func _check_words() -> String:
	if product>=0 and carry.held and awake and safe_now() and _open() and _free_player():
		return "交货 · "+Yard.GOODS[code][product]
	if not awake or held_id<0 or not carry.held or not safe_now() or not _open(): return ""
	return "复核 "+batch(held_id) if not checked else "检测记录已核对"
func _check() -> void:
	if _check_words().is_empty(): return
	if product>=0:
		var r := row()
		var shipped: Array = r.get_or_add("line" if bulk else "shipped",[0,0,0,0])
		var qty := Book.PACK if bulk else 1
		var cap := Book.EXTRA if bulk else Book.LOTS
		if held_day==r.day and shipped[product]+qty<=cap:
			if ore_dock:
				var event := ("b4:line:" if bulk else "b4:stock:")+"%d:%d:%d"%[held_day,product,shipped[product]]
				if not Supply.deposit(player.life,"b4",Supply.ORES[product],qty,event,held_day*24+floori(unit.world.day_night.hour)):
					unit.hud.say("发运库暂时无法入账，货还在手里。")
					return
			shipped[product] += qty
			if feed_id>=0 and product==Feed.PRODUCTS[feed_id]:
				for j in qty: Feed.release(player.life,feed_id)
			player.life.data.cash += 12*qty
			var tip := " 到旁边黄架可领运至冶金厂。" if feed_id>=0 and product==Feed.PRODUCTS[feed_id] else ""
			if ore_dock: tip = " 可到料仓对面提货送枕钢。"
			unit.hud.say("%s已出库 · %s今日 %d/%d 箱，搬运费 ¥%d。"%[Yard.GOODS[code][product],"生产线" if bulk else "料仓",shipped[product],cap,12*qty]+tip,5)
		reset_held()
		return
	checked = true
	var review := Book.needs_review(code,held_day,held_id)
	unit.hud.say("%s · %s。%s"%[batch(held_id),detail(held_id),"待复核，送橙色档案盒" if review else "合格，送绿色档案盒"],4)
	_refresh()

func _tray_words(review: bool) -> String:
	if not awake or not carry.held or held_id<0 or not safe_now() or not _open(): return ""
	return "放入"+("待复核盒" if review else "合格档案盒")

func _deliver(review: bool) -> void:
	if _tray_words(review).is_empty(): return
	if not checked:
		unit.hud.say("还没核对这批样件，去复核台。")
		return
	var r := row()
	if held_day!=r.day or not held_id in r.ready:
		reset_held()
		return
	if review!=Book.needs_review(code,r.day,held_id):
		unit.hud.say("分类不一致，回看本单复核结果。样件没有扣除。")
		return
	r.ready.erase(held_id)
	r["review" if review else "archive"].append(held_id)
	r.player += 1
	player.life.data.cash += 8
	reset_held()
	unit.hud.say("交接入档，班组付你 ¥8。",4)

func reset_held() -> void:
	if carry.held: carry.clear()
	product = -1
	bulk = false
	held_id = -1
	held_day = -1
	checked = false
	if linked and awake: _refresh()

func _talk_words() -> String:
	return "跟%s说话 · %s"%[TITLES[code][1],"前头有人，等一下" if waiting else phase]
func _context() -> String:
	if code=="B1": return "磅房外公共样件区；不进车辆作业面"
	if code=="B2": return "门卫旁公共样件区；不进入铁路"
	return "隔离展示样件 · 不控制实际设备"

func _talk() -> void:
	chat = 2.0
	var r := row()
	var words := "已检 %d 批，待归档 %d 批。可帮我分类归档，也能从四个料仓搬成品到复核台，每箱十二块，生产线能一次领三箱。"%[r.made,r.ready.size()]
	if not safe_now(): words = "现在暂停样件周转，等现场安全状态恢复。"
	unit.hud.say(TITLES[code][1]+"："+words+"　"+_context(),5)

func _refresh() -> void:
	if not linked: return
	var r := row()
	if out_label:
		var n := Feed.waiting(Feed.book(player.life),feed_id)
		var mill = unit.get_parent().get_node_or_null("枕钢冶金联合厂")
		if mill and mill.bins.load_index==feed_id: n -= 1
		out_label.text = "枕钢领运\n%s %d箱"%[Feed.GOODS[feed_id],maxi(0,n)]
		out_box.visible = n>0
	var ids: Array = r.ready
	if ore_dock: ore_dock.refresh()
	lines.refresh(r,product if bulk else -1)
	var shipped: Array = r.get("shipped",[0,0,0,0])
	for i in racks.size():
		var left: int = Book.LOTS-shipped[i]-int(product==i and not bulk)
		for j in Book.LOTS: racks[i][j].visible = j<left
		stock_labels[i].text = "%s · 余 %d 箱"%[Yard.GOODS[code][i],left]
	raw_model.visible = r.made<Book.MAX and not (mode=="检验" and carrying)
	if raw_model.visible: raw_model.mesh = _sample(r.made)
	for i in slot_models.size():
		var visible_: bool = i<ids.size() and ids[i]!=held_id and not (mode=="归档" and carrying and ids[i]==npc_id)
		slot_models[i].visible = visible_
		slot_labels[i].visible = visible_
		if visible_:
			slot_models[i].mesh = _sample(ids[i])
			slot_labels[i].text = batch(ids[i])
	for j in 2:
		var a: Array = r.review if j==1 else r.archive
		tray_models[j].visible = not a.is_empty()
		if not a.is_empty(): tray_models[j].mesh = _sample(a.back())
	good_label.text = "合格归档 %d"%r.archive.size()
	review_label.text = "待复核 %d"%r.review.size()
	board.text = "%s\n已检 %d/%d · 待归档 %d\n%s"%[TITLES[code][0],r.made,Book.MAX,r.ready.size(),"现场暂停" if not safe_now() else "%s · 玩家交接 %d"%[phase,r.player]]
	if product>=0:
		readout.text = "交货 · "+Yard.GOODS[code][product]
	elif held_id>=0 and checked:
		readout.text = "%s · %s"%[batch(held_id),"待复核" if Book.needs_review(code,r.day,held_id) else "合格"]
	elif phase=="核对记录" and npc_id>=0:
		readout.text = "班组复核 %s · %s"%[batch(npc_id),"待复核" if Book.needs_review(code,r.day,npc_id) else "合格"]
	else: readout.text = "复核台 · 成品交货"

func _path(goal: Vector3,stage: String) -> void:
	phase = stage
	routes.assign([goal])
	waiting = false

func _walk(dt: float) -> bool:
	if routes.is_empty(): return true
	var goal: Vector3 = routes[0]
	var d: Vector3 = goal-worker.at
	var p: Vector3 = unit.to_local(player.global_position)
	var gap := p-worker.at
	waiting = absf(gap.y)<1.5 and Vector2(gap.x,gap.z).length()<0.85 and gap.dot(d)>0
	if waiting:
		worker.speed = 0
		unit._pose(worker)
		return false
	if unit._go(worker,goal,1.05,dt):
		routes.pop_front()
		return routes.is_empty()
	return false

func _approach(p: Vector3,raw_side: bool) -> Vector3:
	return p+Vector3(0,0,0.88 if raw_side else -0.88)

func _choose(r: Dictionary) -> void:
	var ids := _visible_ids()
	if not ids.is_empty() and (r.ready.size()>=Book.CAPACITY or unit.world.day_night.hour>=16.5 or (r.made>=Book.MAX and ids.size()>1)):
		mode = "归档"
		npc_id = ids[0]
		_path(_approach(ready_at(r.ready.find(npc_id)),true),"去取已检样件")
	elif r.made<Book.MAX and r.ready.size()<Book.CAPACITY:
		mode = "检验"
		npc_id = r.made
		_path(_approach(raw_at(),true),"去取待检样件")
	else: time = 0.8

func _draw() -> void:
	var a: Node3D = worker.actor
	if not a.visible:
		cargo.hide()
		inspected_model.hide()
		prompt.collision_layer = 0
		return
	inspected_model.visible = carrying and npc_id>=0 and phase=="核对记录"
	if inspected_model.visible: inspected_model.mesh = _sample(npc_id)
	cargo.visible = carrying and npc_id>=0 and not inspected_model.visible
	if cargo.visible:
		cargo.mesh = _sample(npc_id)
		a.reach(0,Vector3(-0.19,1.03,-0.43))
		a.reach(1,Vector3(0.19,1.03,-0.43))
	elif phase=="核对记录":
		a.head.rotation.x = -0.32
		a.reach(1,Vector3(0.16,1.05,-0.46))
	prompt.collision_layer = 0 if is_instance_valid(player.spare) else 2

func tick(dt: float,near: bool) -> void:
	if not linked: return
	if not near:
		if awake or carry.held: reset()
		awake = false
		return
	awake = true
	lines.tick(dt)
	var r := row()
	if day!=r.day:
		day = r.day
		meshes.clear()
		reset_held()
		_pause()
	var on := _open()
	worker.actor.visible = on
	if not on:
		if phase!="待命" or carrying: _pause()
		if carry.held: reset_held()
		_draw()
		return
	_slow -= dt
	if _slow<=0:
		_slow = 0.35
		_refresh()
	if not safe_now():
		worker.speed = 0
		unit._pose(worker)
		_draw()
		return
	chat = maxf(0.0,chat-dt)
	if chat>0:
		var p: Vector3 = unit.to_local(player.global_position)-worker.at
		worker.yaw = atan2(-p.x,-p.z)
		worker.speed = 0
		unit._pose(worker)
		_draw()
		return
	match phase:
		"待命":
			time -= dt
			if time<=0: _choose(r)
		"去取待检样件","去取已检样件":
			if mode=="归档" and npc_id in r.ready: routes.assign([_approach(ready_at(r.ready.find(npc_id)),true)])
			if _walk(dt):
				carrying = true
				_path(_approach(check_at(),false),"送复核台")
		"送复核台":
			if _walk(dt):
				worker.yaw = PI
				worker.speed = 0
				phase = "核对记录"
				time = 2.6
		"核对记录":
			time -= dt
			if time<=0:
				if mode=="检验": _path(_approach(ready_at(mini(r.ready.size(),2)),true),"送交接架")
				else: _path(_approach(tray_at(Book.needs_review(code,day,npc_id)),false),"送档案盒")
		"送交接架","送档案盒":
			if mode=="检验": routes.assign([_approach(ready_at(mini(r.ready.size(),2)),true)])
			if _walk(dt):
				if mode=="检验" and r.made==npc_id and r.ready.size()<Book.CAPACITY:
					r.tasks.append(npc_id%2)
					r.made += 1
					r.ready.append(npc_id)
				elif mode=="归档" and npc_id in r.ready:
					r.ready.erase(npc_id)
					r["review" if Book.needs_review(code,day,npc_id) else "archive"].append(npc_id)
				carrying = false
				mode = ""
				npc_id = -1
				_path(home(),"返回")
				_refresh()
		"返回":
			if _walk(dt):
				phase = "待命"
				mode = ""
				time = 2.0
	unit._pose(worker)
	_draw()

func _pause() -> void:
	phase = "待命"
	mode = ""
	npc_id = -1
	routes.clear()
	carrying = false
	waiting = false
	time = 1.2
	worker.at = home()
	worker.speed = 0
	worker.yaw = 0.0
	cargo.hide()
	inspected_model.hide()

func reset() -> void:
	reset_held()
	_pause()
	worker.actor.hide()
	prompt.collision_layer = 0

## 原岗位完成实物工单后，空位中的样件也可进入公共档案流转；不重复派原工序。
func record_player(task: int) -> void:
	if not linked or not awake or mode=="检验": return
	var r := row()
	if r.made>=Book.MAX or r.ready.size()>=Book.CAPACITY: return
	var id: int = r.made
	r.tasks.append(clampi(task,0,1))
	r.made += 1
	r.ready.append(id)
	_refresh()
