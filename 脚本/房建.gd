extends "res://脚本/建筑班组.gd"
const Bulk := preload("res://脚本/大宗货.gd")
const Supply := preload("res://脚本/供货链账.gd")
const BLOCK_RECV := Vector3(-19,0,-5.5)
const LOT := [Vector2(-92,-1),Vector2(89,-1),Vector2(89,-116),Vector2(-92,-116)]
const CRANE := Vector3(11,0,-4)
const GROUND := Vector3(-16,0,-25)
const RANK := ["小工","大工","塔吊司机","工长"]
var yard := Node3D.new()
var arm: Node3D
var cable: Node3D
var hook: Node3D
var bucket: Node3D
var gate_bar: Node3D
var gate_body: StaticBody3D
var worker2: Node3D
var wall: Node3D
var mortar: Node3D
var lift: Node3D
var buildings := Node3D.new()
var helmet := false
var halt := ""
var signature := ""
var current := 0
var progress_days := 0
var angle := PI/2
var radius := 5.0
var down := 2.0
var loaded := false
var lifted := false
var temporary: Array[Node3D] = []
var cards: Node3D
var phone: Node3D
var signal_spot: StaticBody3D
var block_stock: Array[Node3D] = []
var block_board: Label3D

func _init() -> void:
	setup("春晖新居工地","工地小工","魏工",Vector3(-8,0,-5))
	ASK[3] = "先到棚旁领安全帽，进围挡搬一摞砖。"

func construct() -> void:
	add_child(buildings)
	add_child(yard)
	_build_block_stock()
	yard.position = GROUND
	var s := Shaper.quick()
	for x in [-14,14]: Art.block(s,Vector3(x,1.25,1),Vector3(0.16,2.5,29),Art.BLUE,true)
	Art.block(s,Vector3(0,1.25,-13.5),Vector3(28,2.5,0.2),Art.BLUE,true)
	for side in [-1,1]:
		Art.block(s,Vector3(side*8,1.25,15.5),Vector3(12,2.5,0.18),Art.BLUE,true)
		for x in range(2,15,2): Art.block(s,Vector3(side*x,1.28,15.6),Vector3(0.13,2.56,0.12),WHITE)
		for y in [0.25,2.32]: Art.block(s,Vector3(side*8,y,15.61),Vector3(12,0.12,0.12),Art.SUN)
	Art.block(s,Vector3(0,3,15.5),Vector3(5,0.85,0.28),Art.BLUE)
	_word("安 全 生 产",Vector3(0,3,15.66),0.48,WHITE,0,yard)
	_word("进 场 请 戴 安 全 帽",Vector3(7,1.25,15.68),0.45,WHITE,0,yard)
	for x in range(6):
		for y in range(7):
			for k in 3: Art.block(s,Vector3(4+x*0.41,0.09+y*0.18,10+k*0.24),Vector3(0.395,0.17,0.23),Art.BRICK.lightened(0.05*((x+y)%3)))
	s.col(3.8,0,9.8,6.3,1.26,10.6)
	s.tube(Vector3(-5,0,8),Vector3(-5,0.84,8),0.61,0.85,20,Shaper.PLAIN,DARK,true)
	for i in 5: Art.beam(s,Vector3(-5+i*0.45,0,2),Vector3(-5+i*0.45,2.4,2),0.04,DARK)
	for i in 4: Art.beam(s,Vector3(-5,0.5+i*0.5,2),Vector3(-3,0.5+i*0.5,2),0.03,DARK)
	for x in [-7,-5]: Art.beam(s,Vector3(x,0,1),Vector3(x,18,1),0.12)
	for y in range(18):
		Art.beam(s,Vector3(-7,y,1),Vector3(-5,y,1),0.05)
		Art.beam(s,Vector3(-7,y+y%2,1),Vector3(-5,y+1-y%2,1),0.045)
	yard.add_child(s.build("围挡与料场"))
	lift = Art.part(yard,"施工升降机",Vector3(-6,0.2,1),Vector3(2,0.2,1.6),Art.SUN)
	for x in [-1,1]: Art.part(lift,"护栏",Vector3(x,0.6,0),Vector3(0.08,1.2,1.6),Art.SUN)
	Art.part(lift,"顶棚",Vector3(0,2,0),Vector3(2.2,0.15,1.8),Art.SUN)
	for x in [-1,1]:
		for z in [-0.78,0.78]: Art.part(lift,"立柱",Vector3(x,1,z),Vector3(0.1,2,0.1),DARK)
	Art.part(lift,"挡板",Vector3(0,0.55,0.76),Vector3(2,0.9,0.1),Art.SUN)
	_word("施工升降机",Vector3(0,0.58,0.82),0.22,DARK,0,lift)
	mortar = Art.part(yard,"砂浆",Vector3(-5,0.87,8),Vector3(1.1,0.06,1.1),STEEL)
	wall = Node3D.new()
	yard.add_child(wall)
	gate_bar = Art.part(yard,"门禁",Vector3(0,1,15.5),Vector3(4,0.17,0.15),Art.SUN,true)
	gate_body = gate_bar.get_child(0)
	gate_body.get_child(0).shape.size.y = 3.0
	Spot.make(yard,Vector3(0,0,15.74),Vector3(4,1.8,0.2),"借安全帽进场",borrow)
	var rack := Art.part(self,"借帽处",desk+Vector3(-4,0.52,0),Vector3(1.4,1.04,0.8),Art.BLUE,true)
	s = Shaper.quick()
	for x: float in [-0.4,0,0.4]: s.ell(Vector3(x,0.53,0),Vector3(0.17,0.16,0.2),12,5,Shaper.PLAIN,Art.SUN)
	rack.add_child(s.build("安全帽"))
	_word("安全帽",Vector3(0,0,0.41),0.19,WHITE,0,rack)
	Spot.make(rack,Vector3(0,-0.5,0),Vector3(1.6,1.55,1),"借还安全帽",borrow)
	var base := Node3D.new()
	yard.add_child(base)
	base.position = CRANE
	arm = Art.tower(base)
	cable = Art.part(arm,"钢索",Vector3.ZERO,Vector3(0.05,1,0.05),DARK)
	hook = Art.part(arm,"吊钩",Vector3.ZERO,Vector3(0.55,0.5,0.48),Art.SUN)
	bucket = Art.part(yard,"试吊水箱",CRANE+Vector3(0,0.55,-6),Vector3(1,1.1,1),Art.BLUE)
	Art.part(bucket,"水面",Vector3(0,0.56,0),Vector3(0.94,0.04,0.94),Color("52b7de"))
	Art.part(yard,"落点",CRANE+Vector3(0,0.09,9),Vector3(2.2,0.08,2.2),Art.SUN)
	Art.part(yard,"操纵台",CRANE+Vector3(1,21.52,0),Vector3(0.7,1,0.6),Art.BLUE)
	for high in [false,true]:
		Spot.make(base,Vector3(0,20.65 if high else 0.4,1.56),Vector3(1,1.8,0.6),"下塔" if high else "爬塔　W/S 上下",func():
			if allowed() and not hands_full(): climb.start(yard.position+CRANE+Vector3(0,0.42,2.03),20.6,0,Vector3.UP,yard.position+CRANE+Vector3(0.85,21.03,1),high))
	worker2 = _person(true,"工程师",39,981)
	signal_spot = Spot.make(worker2,Vector3.ZERO,Vector3(0.8,1.8,0.8),"问吊装指挥",chat)
	phone = Art.part(worker.actor,"电话",Vector3(0.16,1.55,-0.12),Vector3(0.08,0.15,0.025),DARK)
	cards = Node3D.new()
	preload("res://脚本/建筑协作样板.gd").install(self,yard,Vector3(-10.0,.02,8),0)
	add_child(cards)
	for i in 6:
		var card := Art.part(cards,"牌",desk+Vector3(-0.36+i*0.14,0.78,0.71+0.1*(i%2)),Vector3(0.1,0.01,0.16),WHITE)
		card.rotation.y = i*0.41
		Art.part(card,"牌面",Vector3(0,0.01,0),Vector3(0.05,0.01,0.06),DARK if i%2 else Art.BRICK)

# 固定在现有工棚外侧、围挡门附近，三期迁场也不挪真实卸货接收地点。
func _build_block_stock() -> void:
	var s := Shaper.quick()
	s.at(BLOCK_RECV.x,0,BLOCK_RECV.z)
	Art.block(s,Vector3(0,.035,0),Vector3(3.6,.06,2.1),Color("8b8d83"))
	for x in [-1.78,1.78]: Art.block(s,Vector3(x,.072,0),Vector3(.055,.018,2.1),Art.SUN)
	Art.block(s,Vector3(0,.07,-.95),Vector3(3.6,.018,.055),Art.SUN)
	for x in [-1.48,1.48]: Art.block(s,Vector3(x,.94,-.95),Vector3(.06,1.88,.075),Art.DARK)
	Art.block(s,Vector3(0,1.58,-.95),Vector3(3.12,.60,.075),Art.DARK)
	s.pop()
	_done(s,"东篱建材收货托盘区",120)
	block_board = _word("",BLOCK_RECV+Vector3(0,1.58,-.9),.16,WHITE)
	for i in 12:
		var at := BLOCK_RECV+Vector3(-1.12+.74*(i%4),.18+.38*(i/4),-.12)
		var bundle := Node3D.new()
		add_child(bundle)
		bundle.position = at
		var m := Shaper.quick()
		for j in 3:
			for k in 2: Art.block(m,Vector3(-.24+j*.24,0,-.17+k*.34),Vector3(.23,.30,.31),Art.SLAB.darkened(.15+float((j+k)%2)*.08))
		for x: float in [-.26,.26]: Art.block(m,Vector3(x,0,0),Vector3(.035,.33,.66),Art.SUN)
		bundle.add_child(m.build("东篱砌块捆"))
		block_stock.append(bundle)
	Spot.make(self,BLOCK_RECV+Vector3(0,.9,-.8),Vector3(3.0,1.0,.25),"查阅实体砌块余量",func():
		post.say("东篱已验收砌块 %d 捆；每日施工与玩家砌墙分别用料。"%Supply.available(player.life,"e1","block"),4))

func _seed_build_stock(r: Dictionary,day) -> void:
	if r.get("supply_build_seeded",false)==true: return
	var t := Supply.totals(player.life,"e1","block")
	# 老工地本来就有砖垛/在施工。只迁移既有场地起始库存一次，后续必须真实到货。
	if Supply.available(player.life,"e1","block")==0 and t.accepted==0 and t.used==0 and t.made==0:
		Supply.deposit(player.life,"e1","block",24,"migration:e1:existing-materials",Bulk.clock(day))
	r.supply_build_seeded = true

func _show_blocks() -> void:
	var have := Supply.available(player.life,"e1","block")
	for i in block_stock.size(): block_stock[i].visible = i<mini(have,block_stock.size())
	block_board.text = "东篱砌块 · 已验收 %d 捆\n%s"%[have,"等待真实来货" if have==0 else "领入实际施工"]

func borrow() -> void:
	if post.duty: return
	if helmet and inside(): return
	if not helmet and (not player.can_drive or post._refuse()!=""):
		post.say("请满十八岁、换下其他工服再来")
		return
	helmet = not helmet
	player._avatar.uniform("车间安全帽" if helmet else "")
	post.say("戴好安全帽，走黄杆下进场" if helmet else "帽子放回架上")
	door_state()

func inside() -> bool:
	if not yard.is_inside_tree(): return false
	var p := yard.to_local(player.global_position)
	return absf(p.x)<14 and p.z<15.6 and p.z> -13.5

func door_state() -> void:
	gate_bar.visible = not (helmet or post.duty)
	gate_body.collision_layer = 1 if gate_bar.visible and not inside() else 0

func allowed() -> bool:
	if post.duty or helmet: return true
	post.say("到棚旁的蓝架上借安全帽")
	return false

func geared(_on: bool) -> void:
	helmet = false
	if made and yard.get_parent(): door_state()

func stopped() -> String: return halt
func chat() -> void:
	post.say("小工搬砖和灰，满三件跟我绑筋砌墙。六件后上塔试吊，水箱落到黄板就发证。",6)

func _exit_tree() -> void:
	if is_instance_valid(yard) and not yard.get_parent(): yard.free()

func rank_() -> int:
	var r := post.row()
	if r.get("license",false): return 3 if r.count>=12 else 2
	return 1 if r.count>=3 else 0

func update_day() -> void:
	var day := world.day_night
	# 楼龄属于这块地。玩家从没应聘也会盖楼，不给他添一份工作。
	var r: Dictionary = player.life.data.get_or_add("trade",{}).get_or_add("site",{})
	var d := Time.get_date_dict_from_unix_time(day.date*86400)
	_seed_build_stock(r,day)
	halt = ""
	if d.month<=2 or d.month>=11: halt = "冬歇，三月复工"
	elif d.month==6 and d.day in [7,8]: halt = "高考静音停工"
	elif day.weather_mode in [1,3]: halt = "大风雷雨停工"
	elif d.month in [7,8] and day.hour>=12 and day.hour<14: halt = "歇晌到两点"
	elif Supply.available(player.life,"e1","block")<1: halt = "东篱砌块缺料，停工等建材车"
	elif day.hour<7 or day.hour>=18: halt = "收工，明早七点开工"
	var last: int = r.get("date",day.date)
	var days: int = r.get("days",0)
	for date in range(maxi(last,day.date-550),day.date):
		var cal := Time.get_date_dict_from_unix_time(date*86400)
		if cal.month in [11,12,1,2] or (cal.month==6 and cal.day in [7,8]): continue
		if days>=270: break
		# 各施工日是不同业务，确实消耗仓库的一捆才推进楼龄；不是读上游石子仓。
		if Supply.consume(player.life,"e1","block",1,"e1:npc-build:%d"%date,Bulk.clock(day)):
			days += 1
			# 有本地钢筋时优先领用，旧档仍可沿用外购材料。
			Supply.consume(player.life,"e1","rebar",1,"e1:steel:%d"%date,Bulk.clock(day))
	r.date = maxi(last,day.date)
	r.days = days
	progress_days = days
	var phase := mini(2,floori(days/90.0))
	if days>=270: halt = "三期全部交付"
	elif Supply.available(player.life,"e1","block")==0 and halt=="": halt = "东篱砌块缺料，停工等建材车"
	_show_blocks()
	if phase!=current and (post.piece or climb.on or (yard.get_parent() and inside())): return
	current = phase
	yard.position = GROUND-Vector3.RIGHT*30*phase
	if days>=270 and yard.get_parent() and not inside() and not climb.on and not post.piece:
		remove_child(yard)
	elif days<270 and not yard.get_parent(): add_child(yard)
	var walls: int = post.row().get("walls",0)
	var key := "%d/%d/%d"%[floori(days/5.0),walls,phase]
	if key!=signature:
		signature = key
		rebuild(days,walls)
	if helmet and (not world.in_city or to_local(player.global_position).length()>110 or world.city.at_work()):
		helmet = false
		if not world.city.at_work(): player._avatar.uniform("")
	if yard.get_parent(): door_state()
	signboard.text = "%s · %d期 %d/90天\n%s"%[RANK[rank_()],phase+1,days-90*phase,halt if halt else "东篱建材 %d捆"%Supply.available(player.life,"e1","block")]
	worker2.visible = not (d.month in [9,10] and d.day<=7) and not halt.begins_with("冬")
	signal_spot.collision_layer = 2 if worker2.visible else 0
	worker2.position = yard.position+Vector3(2,0,5) if not halt else desk+Vector3(-5,0,0)
	worker2.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
	worker.actor.visible = not halt.begins_with("冬")
	worker_spot.collision_layer = 2 if worker.actor.visible else 0
	cards.visible = halt!="" and boss_in() and worker.actor.visible
	phone.visible = day.hour>=18

func rebuild(days: int, walls: int) -> void:
	for n in buildings.get_children(): n.queue_free()
	for n in wall.get_children(): n.queue_free()
	for i in range(current+1):
		var age := clampi(days-i*90,0,90)
		var house := Art.house(mini(6,1+floori(age/10.0)),clampi(floori((age-60)/5.0),0,6))
		buildings.add_child(house)
		house.position = GROUND-Vector3.RIGHT*30*i
		if age==90:
			var resident := _person(false,"教师",32,993+i)
			resident.reparent(house,false)
			resident.position = Vector3(-2,0.1,-3)
			resident.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
			Spot.make(resident,Vector3.ZERO,Vector3(0.8,1.7,0.8),"跟新住户说话",func(): post.say("才搬来，窗外还能看见下一栋在盖呢。"))
			Art.part(house,"沙发",Vector3(-2,0.35,-5),Vector3(3,0.6,1),Art.BLUE,true)
	var s := Shaper.quick()
	for y in range(1+mini(10,walls)):
		for x in 7: Art.block(s,Vector3(-1.5+x*0.44+0.2*(y%2),0.1+y*0.2,3),Vector3(0.43,0.19,0.23),Art.BRICK)
	wall.add_child(s.build("手砌砖墙"))

func work(dt: float) -> void:
	var off := halt!=""
	coworker(desk+Vector3(0,0,1.7) if off else yard.position+Vector3(-4,0,2.6),0)
	if off:
		worker.actor.reach(1,Vector3(0.15,1.55,-0.1) if world.day_night.hour>=18 else Vector3(0,1,-0.4))
		return
	lift.position.y = 0.2+(1+sin(clock*0.4))*minf(8.9,1.4+floorf((progress_days%90)/10.0)*1.5)
	if not driving and not loaded and down<3: angle = PI/2+0.22*sin(clock*0.36)
	rig()

func wage_factor() -> float:
	return [1.0,1.3,1.6,1.9][rank_()]

func rig() -> void:
	arm.rotation.y = angle
	cable.position = Vector3(radius,-down/2,0)
	cable.scale.y = down
	hook.position = Vector3(radius,-down,0)
	if loaded: bucket.global_position = hook.global_position-Vector3.UP*0.85

func trial() -> Task: return bricks() if not halt else null
func bricks() -> Task:
	return Task.new("递砖",[["装砖推车",yard.position+Vector3(4,1.32,10),"砖"],["递到墙边",yard.position+Vector3(1,0.7,3.3),"交"]],0.7)

func next_piece() -> Task:
	if halt: return null
	var r := post.row()
	var o := yard.position
	if r.count>=6 and (not r.get("license",false) or r.count%3==0):
		return Task.new("持证吊运" if r.get("license",false) else "塔吊实考",[["爬塔到操纵台",o+CRANE+Vector3(1,22.1,0),"开车"]],2.5)
	if r.count>=3 and r.count%3!=2:
		if r.count%3==1:
			return Task.new("绑筋支模",[["绑左筋",o+Vector3(-5,1,2),"绑"],["绑右筋",o+Vector3(-3.3,1,2),"绑"],["立模板",o+Vector3(-4,0.6,2.3),"模"]],1.3)
		var h := 0.3+mini(10,r.get("walls",0))*0.2
		return Task.new("砌墙",[["左端拉线",o+Vector3(-1.4,h,3),"线"],["抹灰",o+Vector3(0,h,3),"灰"],["摆正",o+Vector3(1,h,3),"摆"],["敲实",o+Vector3(0,h+0.1,3),"敲"]],1.4)
	if r.count%2==0: return bricks()
	return Task.new("和灰",[["添水",o+Vector3(-5.5,1,8),"水"],["搅拌",o+Vector3(-4.6,1,8),"拌"],["递灰",o+Vector3(-3,1,2.5),"交"]],0.9)

func perform(action: String) -> bool:
	var at: Vector3 = post.piece.marker.position
	if action=="敲" and post.piece.title=="砌墙":
		# 实物砌墙最后交验才扣玩家用料，不跟每日 NPC 施工日重复。中途离开不扣。
		var wall_num: int = post.row().get("walls",0)
		if not Supply.consume(player.life,"e1","block",1,"e1:player-wall:%d:%d"%[post.today(),wall_num+1],Bulk.clock(world.day_night)):
			post.say("暂时没有已验收的砌块，来货后再继续砌墙")
			return false
		_show_blocks()
	match action:
		"砖","拌":
			if hands_full(): return false
			var item := Art.part(self,"材料",at,Vector3(0.54,0.24,0.3),Art.BRICK if action=="砖" else STEEL)
			carry.hold = Vector3(0,-0.62,0.72)
			if action=="砖":
				carry.hold = Vector3(0,-0.79,1.12)
				var s := Shaper.quick()
				Art.block(s,Vector3(0,-0.15,0),Vector3(0.83,0.12,0.95),Art.BLUE)
				for x in [-1,1]:
					Art.beam(s,Vector3(x*0.34,-0.15,-0.3),Vector3(x*0.34,0.08,0.79),0.04,DARK)
					s.tube(Vector3(x*0.32,-0.48,-0.23),Vector3(x*0.42,-0.48,-0.23),0.27,0.27,16,Shaper.PLAIN,DARK,true)
				for z in [-1,1]: Art.block(s,Vector3(0,0,z*0.31),Vector3(0.54,0.24,0.28),Art.BRICK)
				item.add_child(s.build("手推车"))
			carry.take(item,func(): return "放下材料",post._abandon,post._abandon)
		"交":
			if not carry.thing: return false
			release_load()
		"水": mortar.rotation.y += 0.65
		"绑","模","线","灰","摆":
			var size: Vector3 = {"绑":Vector3(0.25,0.12,0.15),"模":Vector3(2,1.2,0.14),"线":Vector3(3,0.02,0.02),"灰":Vector3(3,0.04,0.28),"摆":Vector3(2,0.18,0.26)}[action]
			if action=="线": at.x += 1.4
			temporary.append(Art.part(self,action,at,size,Art.SUN if action in ["绑","线"] else Art.BRICK if action!="灰" else STEEL))
	return true

func complete(title: String) -> void:
	var r := post.row(true)
	if title=="砌墙": r.walls = r.get("walls",0)+1
	if title=="塔吊实考": r.license = true
	if r.count+1 in [3,7,12]: hud.say.call_deferred("魏工：下一件按%s的工价算！"%{3:"大工",7:"塔吊司机，证也发了",12:"工长"}[r.count+1],6)

func cleanup() -> void:
	for n in temporary: n.queue_free()
	temporary.clear()
	loaded = false
	lifted = false
	bucket.position = CRANE+Vector3(0,0.55,-6)
	down = 2
	radius = 5

func mount() -> void:
	super()
	if driving: player.look_to(global_rotation.y,-1.05)

func drive(dt: float) -> bool:
	if leaving(): return false
	player.carried(to_global(yard.position+CRANE+Vector3(0.9,22.6,1)),0,dt)
	if loaded and down<19: lifted = true
	if not loaded or lifted: angle += (player._key(KEY_A)-player._key(KEY_D))*dt*0.6
	if not loaded or lifted: radius = clampf(radius+(player._key(KEY_W)-player._key(KEY_S))*dt*2,3,16)
	down = clampf(down+(player._key(KEY_F)-player._key(KEY_R))*dt*5,1,22.55)
	rig()
	var dest := CRANE+(Vector3(0,0,9) if loaded else Vector3(0,0,-6))
	var delta := yard.to_local(hook.global_position)-dest
	var range_ := Vector2(delta.x,delta.z).length()
	player.hint.emit("对讲机：%s　偏差 %.1fm　钩高 %.1fm　AD 转臂 WS 变幅 RF 升降 E 离开"%["先按 R 提箱" if loaded and not lifted else "送黄板" if loaded else "取蓝箱",range_,delta.y])
	if range_<0.94 and down>22.2:
		if loaded: return lifted
		loaded = true
	return false
