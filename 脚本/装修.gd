extends "res://脚本/建筑班组.gd"
const ROOM := Vector3(28,0,-18)
const Supply := preload("res://脚本/供货链账.gd")
const FURN_RECV := Vector3(24,0,-13)
const FURN_ROOM := Vector3(-4.8,0,-3.2)
const JOBS := ["刮腻子","刷墙","贴砖","装灯"]
const PAINT := [Color("a1c6b9"),Color("e0ad7d")]
var finishes := []
var own := []
var roof := []
var helper: Node3D
var lamp: OmniLight3D
var client: Node3D
var home_spots := []
var hired_time := 0.0
var shown := -1
var supplier: Node3D
var furn_stock: Array[Node3D] = []
var furn_board: Label3D
var furn_kit_box: Node3D
var furn_model: Node3D

func _init() -> void:
	setup("春晖装修队","装修工","陶师傅",Vector3(20,0,-9))
	ASK[3] = "进东边一号楼，在客厅先做一面墙。"

func construct() -> void:
	var house := Art.house(3,3)
	add_child(house)
	house.position = ROOM
	_build_furniture(house)
	preload("res://脚本/建筑协作样板.gd").install(self,house,Vector3(4.8,.09,-3),2)
	preload("res://脚本/建筑协作样板.gd").install(self,house,Vector3(-4.7,9.06,-6),3)
	_word("春晖里  1 栋",ROOM+Vector3(0,2.64,0.25),0.26,DARK)
	access(ROOM+Vector3(7.3,0,0.78),9.04,ROOM+Vector3(7.2,9.06,-0.7))
	_word("屋面维修 ↑",ROOM+Vector3(6,0.48,0.2),0.19,DARK)
	var s := Shaper.quick()
	for i in 10:
		Art.block(s,Vector3(-3,0.16+i*0.055,-6),Vector3(1.1,0.048,1.1),Art.SLAB)
	for x in [-2,2]:
		s.tube(Vector3(x,0.09,-6),Vector3(x,0.62,-6),0.24,0.29,16,Shaper.PLAIN,Art.BLUE,true)
		s.tube(Vector3(x,0.6,-6),Vector3(x,0.65,-6),0.3,0.3,16,Shaper.PLAIN,WHITE,true)
	for x in [4,5]:
		for z in [-7,-6]: Art.block(s,Vector3(x,0.62,z),Vector3(0.1,1.14,0.1),Art.SUN)
	Art.block(s,Vector3(4.5,1.2,-6.5),Vector3(1.6,0.12,1.4),Art.BRICK,true)
	house.add_child(s.build("施工台与材料"))
	for i in 4:
		finishes.append(Art.part(house,"墙面",Vector3(i*1.5-2.25,1.48,-9.76),Vector3(1.49,2.73,0.05),Art.SLAB))
		finishes.append(Art.part(house,"釉砖",Vector3(i-1.5,0.11,-7.8),Vector3(0.98,0.045,1),Art.BLUE))
	finishes.append(Art.part(house,"吊灯",Vector3(0,2.7,-6),Vector3(1.6,0.23,0.75),Art.WHITE))
	lamp = _lamp(ROOM+Vector3(0,2.4,-6),8,2.5)
	var l := _lamp(ROOM+Vector3(0,2,-3),9,1.2)
	l.light_color = WHITE
	helper = _person(false,"电工",36,665)
	helper.position = ROOM+Vector3(4.6,9,-2.7)
	helper.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
	Spot.make(helper,Vector3.ZERO,Vector3(0.9,1.8,0.9),"问防水师傅",func(): post.say("从这边往里铺三道卷材，再到屋檐装外机。做完给你二十四。"))
	for i in 3:
		var at := ROOM+Vector3(3-i*1.35,9.04,-3)
		var mat := Art.part(self,"防水层",at,Vector3(1.33,0.06,5),DARK)
		var roll := Shaper.quick()
		roll.tube(Vector3(-0.65,0,0),Vector3(0.65,0,0),0.24,0.24,16,Shaper.PLAIN,Art.BLUE,true)
		var tube := roll.build("卷材")
		add_child(tube)
		tube.position = at+Vector3(0,0.25,2)
		roof.append([mat,tube])
		Spot.make(self,tube.position-Vector3.UP*0.25,Vector3(1.3,0.72,0.8),"铺开防水卷材",roof_work.bind(i))
	var ac := Art.part(self,"空调外机",ROOM+Vector3(-2,8.36,0.45),Vector3(1.4,0.91,0.62),WHITE)
	s = Shaper.quick()
	for i in 10: Art.block(s,Vector3(0,-0.36+i*0.08,0.33),Vector3(1.17,0.035,0.06),DARK)
	ac.add_child(s.build("风栅"))
	var bracket := Art.part(self,"外机支架",ROOM+Vector3(-2,9.16,-0.3),Vector3(1.6,0.22,0.6),Art.BLUE)
	roof.append([ac,bracket])
	Spot.make(self,bracket.position,Vector3(1.6,0.7,0.9),"安装外墙空调机",roof_work.bind(3))
	client = _person(true,"会计",40,685)
	client.position = ROOM+Vector3(2,0.1,-2)
	client.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
	Spot.make(client,Vector3.ZERO,Vector3(0.8,1.7,0.8),"向业主报价",quote)
	var counter := Art.part(self,"材料架",desk+Vector3(5,0.52,0),Vector3(3.6,1,1),Art.BLUE,true)
	for i in 2:
		var dye := Art.part(counter,"涂料",Vector3(-1.1+1.1*i,0.84,0),Vector3(0.65,0.65,0.65),PAINT[i])
		Spot.make(dye,Vector3(0,-0.3,0),Vector3(0.8,0.8,0.8),"进一套材料 ¥32",purchase.bind(i))
	_word("进料　　报价牌　　雇工",Vector3(0,0,0.52),0.18,WHITE,0,counter)
	var tag := Art.part(counter,"价牌",Vector3(1.1,0.85,0),Vector3(0.75,0.62,0.15),Art.SUN)
	Spot.make(tag,Vector3(0,-0.3,0),Vector3(0.85,0.75,0.45),"翻牌调整报价",price)
	supplier = _person(false,"建筑工人",42,987)
	supplier.position = desk+Vector3(7.6,0,0)
	supplier.pose(PI,0,0,false,false,false,false,false,Vector3.ZERO)
	Spot.make(supplier,Vector3.ZERO,Vector3(0.85,1.8,0.85),"请师傅接一道工序 ¥12",hire)

# 星月实际发来的家具板件箱在旧材料架背侧保留独立接收位；不挡雇工和入户通道。
func _build_furniture(house: Node3D) -> void:
	var s := Shaper.quick()
	s.at(FURN_RECV.x,0,FURN_RECV.z)
	Art.block(s,Vector3(0,.035,0),Vector3(3.0,.06,1.75),Color("8e8d82"))
	for x in [-1.4,1.4]: Art.block(s,Vector3(x,.073,0),Vector3(.055,.018,1.75),Art.SUN)
	for x in [-1.2,1.2]: Art.block(s,Vector3(x,1.0,-.78),Vector3(.07,1.8,.10),Art.DARK)
	Art.block(s,Vector3(0,1.57,-.78),Vector3(2.5,.64,.10),Art.DARK)
	s.pop()
	_done(s,"星月家具验收料架",130)
	furn_board = _word("",FURN_RECV+Vector3(0,1.57,-.72),.14,WHITE)
	for i in 8:
		var box := Art.part(self,"家具板件包",FURN_RECV+Vector3(-.9+.60*(i%4),.20+.30*(i/4),.04),Vector3(.56,.29,1.05),Color("b68e58"))
		for z in [-.32,.32]: Art.part(box,"束带",Vector3(0,0,z),Vector3(.58,.31,.025),Color("dcc58c"))
		furn_stock.append(box)
	Spot.make(self,FURN_RECV+Vector3(0,.80,-.65),Vector3(2.5,1.0,.23),"查阅家具到货库存",func():
		post.say("星月实际验收的家具包 %d 件；去原蓝架进料，才可签约安装。"%Supply.available(player.life,"e3","furniture"),5))
	furn_kit_box = Art.part(house,"合同待装家具板件",FURN_ROOM+Vector3(0,.20,.15),Vector3(.72,.42,1.25),Color("b68e58"))
	furn_model = Node3D.new()
	house.add_child(furn_model)
	furn_model.position = FURN_ROOM
	s = Shaper.quick()
	Art.block(s,Vector3(0,.76,0),Vector3(1.22,.10,.70),Color("a47e51"))
	for x in [-.49,.49]:
		for z in [-.25,.25]: Art.block(s,Vector3(x,.355,z),Vector3(.085,.71,.085),Color("694c34"))
	for side in [-1,1]:
		Art.block(s,Vector3(side*.91,.43,0),Vector3(.43,.14,.51),Color("bca681"))
		Art.block(s,Vector3(side*1.10,.72,0),Vector3(.12,.55,.51),Color("ab926b"))
		for x in [-.17,.17]:
			for z in [-.18,.18]: Art.block(s,Vector3(side*.91+x,.195,z),Vector3(.07,.39,.07),Color("694c34"))
	furn_model.add_child(s.build("已经安装的星月桌椅"))
	furn_model.hide()
	furn_kit_box.hide()

func _seed_furniture(r: Dictionary) -> void:
	if r.get("supply_furniture_seeded",false)==true: return
	var t := Supply.totals(player.life,"e3","furniture")
	# 原场地已有装修材料与旧合同，迁移一份已有备料，不让读旧档需要二次付款或二次扣货。
	if Supply.available(player.life,"e3","furniture")==0 and t.made==0 and t.accepted==0 and t.used==0:
		Supply.deposit(player.life,"e3","furniture",4,"migration:e3:existing-furniture",world.day_night.date*24+floori(world.day_night.hour))
	if r.get("stock",false) or r.get("contract",0): r.furniture_kit = true
	elif r.get("delivered",false): r.furniture_installed = true
	r.supply_furniture_seeded = true

func _show_furniture() -> void:
	if not is_instance_valid(furn_board): return
	var r := post.row()
	var n := Supply.available(player.life,"e3","furniture")
	for i in furn_stock.size(): furn_stock[i].visible = i<mini(n,furn_stock.size())
	furn_board.text = "星月家具 · 已验收 %d 包\n%s"%[n,"等待家具货车" if n==0 else "蓝架领料"]
	furn_kit_box.visible = r.get("furniture_kit",false) and (r.get("contract",0)>0 or r.get("stock",false))
	furn_model.visible = r.get("furniture_installed",false)

func link(t: Travel, ui) -> void:
	super(t,ui)
	var flat := world.house.get_node("家")
	var at := [Vector3(4.65,1.49,3.31),Vector3(4.65,1.49,3.29),Vector3(4.65,0.03,2.69),Vector3(4.65,2.2,3.19)]
	for i in 4:
		var m := Art.part(flat,"自装"+JOBS[i],at[i],[Vector3(1.86,1.65,0.03),Vector3(1.86,1.65,0.03),Vector3(1.86,0.035,0.84),Vector3(0.66,0.18,0.25)][i],[WHITE,PAINT[0],Art.BLUE,Art.WHITE][i])
		m.hide()
		own.append(m)
		var spot := Spot.make(flat,at[i]-Vector3(0,0.14,0.13),Vector3(1,0.47,0.45),"自己"+JOBS[i]+"　材料 ¥8",home_work.bind(i))
		spot.collision_layer = 0
		home_spots.append(spot)
	var light := OmniLight3D.new()
	own[3].add_child(light)
	light.position.z = -0.2
	light.omni_range = 2.2
	light.light_energy = 0.65

func pay(cost: int) -> bool:
	if player.life.data.cash<cost:
		post.say("现金还差 ¥%d"%(cost-player.life.data.cash))
		return false
	player.life.data.cash -= cost
	return true

func home_work(i: int) -> void:
	var r := post.row(true)
	if player.life.data.city.owned and r.get("home",0)==i and pay(8):
		r.home = i+1
		update_day()
		post.say("自家"+JOBS[i]+"完成")

func roof_work(i: int) -> void:
	var r := post.row(true)
	if not player.can_drive or player.baby or world.day_night.weather_mode in [1,3]:
		post.say("屋面作业限成人，风雨天暂停")
		return
	if i!=r.get("roof",0):
		post.say("今天收工了" if r.get("roof",0)==4 else "先从师傅手边那卷开始铺")
		return
	r.roof = i+1
	r.roof_day = post.today()
	if i==3:
		player.life.data.cash += 24
		post.say("师傅：外机稳当了，辛苦！ ¥24")
	update_day()

func proprietor() -> bool:
	if post.row().count>=4 and not post.duty and not post.trying: return true
	post.say("先跟陶师傅干满四件，下班后就能自己包活")
	return false

func purchase(i: int) -> void:
	if not proprietor(): return
	var r := post.row(true)
	_seed_furniture(r)
	if r.get("stock",false) or r.get("contract",0):
		post.say("已有一套材料或正在履约")
		return
	if Supply.available(player.life,"e3","furniture")<1:
		post.say("星月家具尚未验收入库；货到了再进料")
		return
	if player.life.data.cash<32:
		post.say("现金还差 ¥%d"%(32-player.life.data.cash))
		return
	var seq := int(r.get("furniture_serial",0))+1
	# 从真实已验收货架领一包变为合同专用实体套件；钱和货只有这一次转移。
	if not Supply.consume(player.life,"e3","furniture",1,"e3:kit:%d:%d"%[post.today(),seq],world.day_night.date*24+floori(world.day_night.hour)): return
	player.life.data.cash -= 32
	r.furniture_serial = seq
	r.stock = true
	r.furniture_kit = true
	r.color = i
	_show_furniture()
	post.say("家具包已领出备料，翻黄牌定价，找屋里业主谈")

func price() -> void:
	if not proprietor(): return
	var r := post.row(true)
	r.price = {60:80,80:100,100:60}[r.get("price",60)]
	post.say("整套报价 ¥%d"%r.price)

func quote() -> void:
	if not proprietor(): return
	var r := post.row(true)
	if r.get("contract",0): post.say("合同签好了，照黄标施工")
	elif not r.get("stock",false): post.say("先到工棚旁的蓝架进料")
	elif r.get("price",60)>60+posmod(post.today(),3)*20: post.say("超预算了，能再便宜点吗？")
	else:
		r.contract = r.get("price",60)
		r.stock = false
		r.stage = 0
		r.delivered = false
		r.furniture_installed = false
		show_room()
		_show_furniture()
		post.say("成交。亲自干或去蓝架请师傅。")
		dispatch()

func dispatch() -> void:
	if post.row().get("contract",0) and not post.row().get("hired",false) and not post.piece and not post.duty:
		var p := next_piece()
		post._start(p)

func hire() -> void:
	if not proprietor() or not post.row().get("contract",0): return
	if post.row().get("hired",false):
		post.say("这道活正在做")
		return
	if pay(12):
		if post.piece: post._put_down()
		post.row(true).hired = true
		hired_time = 0
		post.say("师傅去干了，等会儿进屋验收")

func trial() -> Task:
	if post.row().get("contract",0): return null
	return next_piece()

func next_piece() -> Task:
	var i: int = post.row().get("stage",0)
	var steps := []
	if i<3:
		for k in 4:
			var a: Vector3 = finishes[k*2+int(i==2)].position
			steps.append([JOBS[i],ROOM+a+Vector3(0,0.21,0.18),str(k)])
	else:
		steps = [["接灯座",ROOM+Vector3(0,2.45,-6),"0"],["装灯罩",ROOM+Vector3(0.56,2.45,-6),"1"]]
		if post.row().get("contract",0):
			steps.append(["将实际已备家具安置到屋内",ROOM+FURN_ROOM+Vector3(0,.68,.55),"家具"])
	return Task.new(JOBS[i],steps,1.05)

func perform(action: String) -> bool:
	if action=="家具":
		if not post.row().get("furniture_kit",false):
			post.say("合同家具还没有实际备料")
			return false
		furn_kit_box.hide()
		furn_model.show()
		return true
	var i: int = post.row().get("stage",0)
	var k := int(action)
	if i==2: finishes[2*k+1].show()
	elif i==3: finishes[8].show()
	else: finishes[k*2].material_override = paint(WHITE if i==0 else PAINT[post.row().get("color",0)])
	return true

func paint(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	return mat

func complete(_title: String) -> void:
	var r := post.row(true)
	r.stage = (r.get("stage",0)+1)%4
	if r.stage==0:
		r.delivered = true
		if r.get("contract",0):
			if not r.get("furniture_kit",false):
				r.stage = 3
				r.delivered = false
				post.say("家具没有实际备料，不能交房")
				return
			r.furniture_kit = false
			r.furniture_installed = true
			player.life.data.cash += r.contract
			post.say("交房，收到工程款 ¥%d"%r.contract)
			r.contract = 0
	else: r.delivered = false
	show_room()
	_show_furniture()

func show_room() -> void:
	var r := post.row()
	var stage: int = 4 if r.get("delivered",false) else r.get("stage",0)
	var key: int = stage*2+r.get("color",0)
	if shown==key: return
	shown = key
	for i in 4:
		finishes[2*i].material_override = paint(Art.SLAB if stage==0 else WHITE if stage==1 else PAINT[r.get("color",0)])
		finishes[2*i+1].visible = stage>=3
	finishes[8].visible = stage==4
	lamp.visible = stage==4

func update_day() -> void:
	var row_ := post.row(true)
	_seed_furniture(row_)
	var r := post.row()
	_show_furniture()
	if r.get("roof_day",-1)!=post.today() and r.get("roof",0)==4: post.row(true).roof = 0
	for i in 4:
		roof[i][0].visible = i<r.get("roof",0)
		roof[i][1].visible = i>=r.get("roof",0)
		own[i].visible = player.life.data.city.owned and i<r.get("home",0)
		home_spots[i].collision_layer = 2 if player.life.data.city.owned and i==r.get("home",0) else 0
	signboard.text = "四件后可包活 · 报价 ¥%d\n%s"%[r.get("price",60),"已备料" if r.get("stock",false) else "右侧蓝架进料"]
	if not post.piece: show_room()
	if _awake and to_local(player.global_position).distance_to(ROOM)<15: dispatch()

func cleanup() -> void:
	shown = -1

func work(dt: float) -> void:
	if post.row().get("hired",false):
		var stage: int = post.row().get("stage",0)
		var i := mini(3,floori(hired_time))
		var target := ROOM+Vector3(-2.25+i*1.5,0.1,-9) if stage<2 else ROOM+Vector3(-1.5+i,0.1,-7) if stage==2 else ROOM+FURN_ROOM+Vector3(0,0.1,.75) if i>=2 and post.row().get("contract",0) else ROOM+Vector3(0,0.1,-5.4)
		if _go(worker,target,2.0,dt):
			worker.yaw = 0
			worker.actor.reach(1,Vector3(0.2,1.2,-0.4))
			hired_time += dt
			if hired_time>=i+1: perform("家具" if stage==3 and i==3 and post.row().get("contract",0) else str(i))
			if hired_time>=4:
				post.row(true).hired = false
				complete("代工")
				dispatch()
		_pose(worker)
		worker.actor.reach(1,Vector3(0.1,1.1+sin(clock*5)*0.4,-0.45))
	else: coworker(ROOM+Vector3(-3,0.1,-8.9),0)
	helper.reach(1,Vector3(0.25,0.87+0.22*sin(clock*3),-0.36))
