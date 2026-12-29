extends "res://脚本/单位.gd"
## C10 单炉次从西向东。试工和正式班次共用实体操作台，半途交班不入库。
const Supply := preload("res://脚本/供货链账.gd")
const Yard := preload("res://脚本/冶金厂造型.gd")
const ASK := ["干过热轧吗？","行，先带一炉。","跟着亮灯的台子走。","从左边配料开始，指针对准绿区按 E。最后选一处料架交货。"]
const PITCH := "七点到二十三点，底薪四十五，按炉计件。控台在黄线外，工服在我右边。"
const NO_TRIAL := "先等这炉卸完。"
const STEPS := ["配料烧结","高炉出铁","转炉出钢","天车对位","连铸切坯","轧机定尺","圆钢验收入库","钢筋验收入库"]
const X := [-29,-18,-7,1,10,19,27,33]
const Z := -36.0
var boards: Array[Label3D] = []
var needles: Array[Node3D] = []
var spots: Array[StaticBody3D] = []
var heat: Array[Node3D] = []
var ladle: Node3D
var stock: Label3D
var ore_dock := preload("res://脚本/铁矿转运.gd").new()
var crew: Array = []
var crew_spots: Array[StaticBody3D] = []
var refresh_in := 0.0

func _init() -> void:
	name = "枕钢冶金联合厂"
	trade = "工厂"
	boss = "邵工"
	shift = Vector2(7,23)
	gate = Vector3(0,0,2)

func link(t: Travel, ui) -> void:
	link_post("冶金工",t,ui)

func build() -> void:
	get_parent().clear_site(transform*Transform3D(Basis.IDENTITY,Vector3(0,0,-44)),Vector2(39,37))
	Yard.new().build(self)
	ore_dock.build(self,false,Vector3(-10,.12,-14))
	_chief(_person(false,"工程师",51,391),Vector3(6,.12,-14),PI)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(3.8,1.46,-13.6)),"招冶金工","满十八岁　7—23 时\n底薪45＋计件\n找邵工试工")
	var locker := Spot.make(self,Vector3(8.3,.12,-13.55),Vector3(1.35,2,.6),"",post.locker)
	locker.words = post.locker_words
	for i in X.size():
		var pos := Vector3(X[i],0,Z)
		_word("%02d  %s"%[i+1,STEPS[i]],pos+Vector3(0,2.18,.12),.24)
		boards.append(_word("",pos+Vector3(0,1.63,.13),.14))
		var s := Shaper.quick()
		s.box(-.03,-.13,0,.03,.13,.04,Shaper.GLOW,Color.WHITE)
		var pointer := _done(s,"指针",55)
		pointer.position = pos+Vector3(0,1.29,.14)
		needles.append(pointer)
		var point := Spot.make(self,pos+Vector3(0,.55,.25),Vector3(2,1.95,.6),"",operate.bind(i))
		point.words = prompt.bind(i)
		spots.append(point)
	stock = _word("",Vector3(30,3.75,-39.4),.34)
	for i in 3:
		var w := Errands.Walker.new()
		w.actor = _person(i==1,"建筑工人",32+i*6,394+i)
		w.at = Vector3([-23,-2,23][i],.12,-38)
		_pose(w)
		crew.append(w)
		crew_spots.append(Spot.make(w.actor,Vector3.ZERO,Vector3(.8,1.8,.8),"问工友",hint))
	display(-1)

func geared(_on: bool) -> void: pass
func trial() -> Batch: return Batch.new()
func next_piece() -> Batch: return Batch.new()

func hint() -> void:
	post.say(post.piece.step() if post.piece else "到门口蓝棚找邵工。黄线外从左往右做，最后两架选一架。")

func prompt(i: int) -> String:
	if not post.piece: return STEPS[i]+" · 询问开工"
	if not post.piece.accepts(i): return post.piece.step()
	return "验收并发往"+("机械厂" if i==6 else "春晖新居") if i>=6 else "指针进入绿区按 E · "+STEPS[i]

func operate(i: int) -> void:
	if not post.piece or not post.piece.accepts(i):
		hint()
		return
	if player.global_position.distance_to(spots[i].global_position)>3.8 or hands_full(): return
	post.piece.confirm(i)

func display(stage: int) -> void:
	for i in X.size():
		var active := stage==i or (stage==6 and i==7)
		boards[i].text = ("验收入库" if i>=6 else "对准绿区") if active else ("完成" if stage>i else "待机")
		boards[i].modulate = Color("73ffc2") if active else STEEL
		boards[i].outline_size = 5
		needles[i].visible = active and i<6
	for i in heat.size(): heat[i].visible = stage>=i+1 and stage<=i+2
	ladle.position.x = 8 if stage>=4 else -5

func _physics_process(dt: float) -> void:
	if not world or not stock: return
	refresh_in -= dt
	if refresh_in<=0:
		refresh_in = .4
		post.remind()
		_awake = world.in_city and player.global_position.distance_to(global_position)<AWAKE
		if _awake:
			ore_dock.refresh()
			stock.text = "成品库    圆钢 %d 捆    钢筋 %d 捆"%[Supply.available(player.life,"c10","round_bar"),Supply.available(player.life,"c10","rebar")]
	if not _awake: return
	_tick_chief(dt)
	for i in crew.size():
		var w = crew[i]
		w.actor.visible = boss_in()
		crew_spots[i].collision_layer = 2 if w.actor.visible else 0
		_pose(w)
		w.actor.reach(1,Vector3(.2,1.25+.23*sin(Time.get_ticks_msec()*.003+w.at.x),-.45))

class Batch extends "res://脚本/活计.gd":
	var stage := 0
	var elapsed := 0.0
	var value := 0.0
	func begin() -> void:
		title = "联合作业一炉"
		brief = "沿黄线到最左边 01 配料台，指针进绿区时按 E"
		minutes = 1.8
		post.unit.display(0)
	func where() -> Vector3: return post.unit.to_global(Vector3(0,0,-32))
	func step() -> String:
		return "选 07 圆钢或 08 钢筋验收入库" if stage==6 else "去 %02d %s，指针进绿区按 E"%[stage+1,STEPS[stage]]
	func accepts(i: int) -> bool: return not over and (i==stage or (i==7 and stage==6))
	func tick(dt: float) -> void:
		if stage>=6: return
		elapsed += dt
		value = pingpong(elapsed*(.45+.045*stage),1.0)
		var u = post.unit
		u.needles[stage].position.x = X[stage]+(value-.5)*1.6
		var good := absf(value-.5)<=.16
		u.boards[stage].text = "按 E" if good else "等待绿区"
		if stage==3: u.ladle.position.x = 1.5+value*13
		if stage==5: u.heat[4].position.x = value*5
	func confirm(i: int) -> void:
		if not accepts(i) or post.piece!=self or not (post.duty or post.trying): return
		if stage<6:
			if absf(value-.5)>.16:
				post.say("偏出绿区，等指针回来再按",2)
				return
			if stage==5: post.unit.heat[4].position.x = 5
			stage += 1
			elapsed = 0
			value = 0
			post.unit.display(stage)
			post.say(step(),4)
			return
		var sku := "round_bar" if i==6 else "rebar"
		var hour: int = post.today()*24+floori(post.world.day_night.hour)
		var event := "c10:heat:%d"%post.row().count
		var ore := ""
		for key in Supply.ORES:
			if Supply.available(post.player.life,"c10",key)>0:
				ore = key
				break
		var ok := Supply.deposit(post.player.life,"c10",sku,1,event,hour) if ore=="" else Supply.convert(post.player.life,"c10",ore,1,sku,1,event,hour)
		if not ok:
			post.say("入库未成功，检查库存后再试")
			return
		if ore!="": post.unit.ore_dock.refresh()
		title = STEPS[i]
		finish()
	func clear() -> void:
		post.unit.display(-1)
		post.unit.heat[4].position.x = 0
