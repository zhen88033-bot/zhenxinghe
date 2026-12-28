extends "res://脚本/单位.gd"
## J2/K1/K3/L3/L5/L6 独立真实场所，原地图岗位不动；J3 观察另由观察脚本。
const JknBook := preload("res://脚本/服务预约账.gd")
const JknVisit := preload("res://脚本/商务预约现场.gd")
const Art := preload("res://脚本/商务外勤造型.gd")
const Work := preload("res://脚本/商务外勤活计.gd")
const Bikes := preload("res://脚本/街边造型.gd")
const Site := preload("res://脚本/建筑班组.gd")
const Garage := Vector3(213,.18,-127)
const ASK := ["来试一下外勤？","行，先做一件。","物件上有说明，按 E 操作。","先从工作台领一件活，做成有工钱，随时能走。"]
const NO_TRIAL := "现在不营业"
const PITCH := "来试一件真实业务，完成再来结工钱，离开不锁人。"
const SITES := [
	["星华保险查勘点","保险查勘员","宋经理","3d6876","J2"],
	["星华里房屋中介","房屋中介员","冯经理","577e69","K1"],
	["春晖新居售楼处","售楼接待员","叶经理","937352","K3"],
	["月下老街导游站","旅游导游","王导","925b42","L3"],
	["振远广场公共服务岗","公共保安","刘师傅","3d526d","L5"],
	["星华共享骑行维护站","共享单车维护员","许师傅","37836f","L6"]]
const ORDERS := [
	["保险现场查勘","领取客户事故单","到停放车辆的左侧拍照","到车辆后侧拍照","向经理提交现场记录"],
	["空房实地带看","从桌上拿房屋钥匙","走到空置房开门","到采光窗展示室内","向客户出示符合预算的价格牌","交还钥匙完成带看"],
	["新房样板间带看","对照实体沙盘讲解楼栋","带客人走到样板间门口","带客人看厨房","带客人看卧室","回到柜台登记意向"],
	["老街步行导览","领取导览旗","带游客走到第一站","带游客走到第二站","带游客走到第三站","全员到齐后结束导览"],
	["公共场所便民服务","在值班台领取便民服务单","到广场入口检查通行","为等待的访客指路","到便民服务点核对访客到达","回到服务岗交班"],
	["共享骑行整备","在维护牌领取一辆待整备车","扶起倒下的共享车","取备件电池","更换电池包","推车到空车位","把车停进车架"]]
var kind := 0
var ilm_field_crew
var tint: Color
var board: Label3D
var task_spots: Array[StaticBody3D] = []
var parts := {}
var price_labels: Array[Label3D] = []
var guests := []
var guest_specs: Array[Array] = []
var time_ := 0.0
var ready_ := false
var bike_mesh: MeshInstance3D
var carrying_bike := false
var carrying_battery := false
var bike_home := Vector3(2.8,0,4.3)
var battery: Node3D
var key_item: Node3D
var flag_item: Node3D
var door_leaf: Node3D
var evidence: Array[Vector3] = []
var photographed := [false,false]
var points: Array[Vector3] = []
var photo_signal := 0
var jkn_visit := JknVisit.new()
var jkn_active := -1

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手头的试工"
		return super()
	func locker() -> void:
		if trying: return say("先完成试工")
		if not duty and not unit.boss_in(): return say("营业时间 8—19 时")
		super()

static func settle(plaza: Transform3D,mall: Transform3D) -> Array[Node3D]:
	var units: Array[Node3D] = []
	var oldtown := Transform3D(Basis(Vector3.UP,.16),Vector3(-1349,.12,2536))
	var sites: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY,Garage+Vector3(25,0,-6)),
		Transform3D(Basis.IDENTITY,Garage+Vector3(-24,0,-9)),
		Site.SITE.translated_local(Vector3(69,.12,-18)),
		oldtown.translated_local(Vector3(58,0,-5.9)),
		mall.translated_local(Vector3(12,.10,4)),
		plaza.translated_local(Vector3(-23,.18,17))]
	for i in SITES.size():
		var u = load("res://脚本/商务外勤.gd").new()
		u.kind = i
		u.name = SITES[i][0]
		u.boss = SITES[i][2]
		u.tint = Color(SITES[i][3])
		u.trade = "商务外勤"
		u.shift = Vector2(8,19)
		u.gate = Vector3(0,0,2)
		u.doorway = 1.1
		u.transform = sites[i]
		u.post.free()
		u.post = Shift.new()
		units.append(u)
	return units

func link(t: Travel,h) -> void:
	link_post(SITES[kind][1],t,h)
	if kind>=3: _ilm_link()

func build() -> void:
	var s := Shaper.quick()
	Art.booth(s,tint)
	_done(s,"外勤服务柜台")
	_word(name,Vector3(0,2.39,.901),.24)
	board = _word("请向负责人应聘",Vector3(0,1.93,.875),.11,WHITE)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.74),Vector3(-1.81,1.54,.52)),"招"+SITES[kind][1],"8—19时 · 满18岁\n底薪45＋计件")
	_chief(_person(kind in [0,1,2],"会计" if kind in [0,1,2] else "保安队长",42,773+kind),Vector3(-.65,.13,-.88),PI)
	var locker := Spot.make(self,Vector3(1.68,0,-.735),Vector3(.65,1.94,.17),"",post.locker)
	locker.words = post.locker_words
	_word("更衣柜",Vector3(1.68,1.34,-.748),.12)
	_lamp(Vector3(0,2.43,-.4),5,.7)
	# 领单台面，结算仍找原岗位系统的管事人。
	var table := Shaper.quick()
	Art.box(table,Vector3(.26,.49,.26),Vector3(.54,.98,.55),Shaper.VENEER,Art.OAK,true)
	Art.box(table,Vector3(.26,1.01,.26),Vector3(.57,.055,.55),Shaper.QUARTZ,Art.IVORY)
	Art.box(table,Vector3(.26,1.045,.26),Vector3(.36,.015,.26),Shaper.PLAIN,Art.IVORY)
	_done(table,"任务单")
	if kind!=2: _handle(Vector3(.26,1.04,.27),Vector3(.54,.20,.50),"领取工作单",0)
	match kind:
		0: _insurance()
		1,2: _housing()
		3: _guide()
		4: _public_service()
		5: _cycling()
	ready_ = true
	_changed()

func _handle(at: Vector3,extent: Vector3,words: String,n: int) -> StaticBody3D:
	var a := Spot.make(self,at,extent,"",_use.bind(n))
	a.set_meta("step",n)
	a.words = func(): return ("放下推车" if kind==5 and n==4 and carrying_bike else words) if post.piece and _allowed(n) else "查看 · "+words
	task_spots.append(a)
	return a

func _point(at: Vector3,words: String,n: int) -> void:
	var s := Shaper.quick()
	Art.signpost(s,at,tint)
	_done(s,"现场指示牌")
	_word(words,at+Vector3(0,1.57,.051),.142)
	_word(words,at+Vector3(0,1.57,-.051),.142,WHITE,PI)
	_handle(at+Vector3(0,1.25,0),Vector3(.88,.54,.48),words,n)
	points.append(at)

func _person_at(at: Vector3,index: int,job := "会计") -> void:
	var w := Errands.Walker.new()
	w.at = at
	w.yaw = PI
	guests.append(w)
	# 人工模型走近接活才建立，同一岗位后续件复用。
	guest_specs.append([index%2==0,job,31+7*index,887+kind*5+index])

func _insurance() -> void:
	var s := Shaper.quick()
	# 停车楼侧面的模拟轻微剐蹭车辆，非真实交通事故，不占车道。
	Art.van(s,Vector3(0,0,6.1),Color("727d84"),false)
	Art.van(s,Vector3(-.25,0,10.18),Color("8d655a"),false)
	# 两处可见细节是游戏虚构车漆刮痕和变形标记。
	for j in 7:
		Art.box(s,Vector3(-.895,.78+.015*j,5.80+.08*j),Vector3(.018,.014,.22),Shaper.PLAIN,Color("d9d4c6"))
	for j in 5:
		Art.box(s,Vector3(.2+.08*j,.70+.013*j,4.126),Vector3(.17,.02,.018),Shaper.PLAIN,Color("ccc3b1"))
	for x: float in [-2.1,2.1]:
		Art.box(s,Vector3(x,.018,7.5),Vector3(.05,.018,7.6),Shaper.PAINT,Color("e0d6bd"))
	_done(s,"虚构事故现场停放车辆与可见剐蹭")
	evidence = [Vector3(-.92,.86,6.1),Vector3(.35,.78,4.08)]
	_point(Vector3(-2.75,0,6.1),"左侧查勘",8)
	_point(Vector3(2.43,0,3.5),"后侧查勘",8)
	var report := Shaper.quick()
	for i in 2:
		var x := -.99+float(i)*.68
		Art.box(report,Vector3(x,.91,.13),Vector3(.58,.025,.34),Shaper.PLAIN,Art.IVORY)
		Art.box(report,Vector3(x,.93,.25),Vector3(.54,.20,.035),Shaper.PAINT,tint)
	_done(report,"虚构定损记录分类")
	_word("外观擦伤",Vector3(-.99,1.02,.275),.092)
	_word("轮胎故障",Vector3(-.31,1.02,.275),.092)
	_handle(Vector3(-.99,.93,.25),Vector3(.58,.20,.35),"登记外观擦伤",3)
	_handle(Vector3(-.31,.93,.25),Vector3(.58,.20,.35),"登记轮胎故障",4)
	_person_at(Vector3(2.65,0,7.2),0)

func _housing() -> void:
	var s := Shaper.quick()
	Art.suite(s,Vector3(0,0,11.5),tint,kind==2)
	if kind==1:
		# 停车楼侧的真实地面比套间地板低18cm；铺设连续缓坡，保持自由步入。
		# 坡面从室外局部 y=-.11 接到门槛 y=.08，并略微搭接室内地板。
		var length := Vector2(2.18,.19).length()
		var tilt := -atan2(.19,2.18)
		s.push(Transform3D(Basis(Vector3.RIGHT,tilt),Vector3(0,-.015,7.39)))
		Art.box(s,Vector3(0,-.14,0),Vector3(2.10,.28,length),Shaper.CONCRETE,Color("b5b4aa"),true)
		s.pop()
	if kind==2: Art.sand(s)
	_done(s,"可步入的空房或样板间")
	_word("样板间" if kind==2 else "空置房 · 试租带看",Vector3(0,2.50,8.32),.22,WHITE,PI)
	door_leaf = Node3D.new()
	door_leaf.position = Vector3(-.76,.09,8.45)
	add_child(door_leaf)
	var leaf := Shaper.quick()
	Art.box(leaf,Vector3(.76,1.08,0),Vector3(1.51,2.16,.12),Shaper.VENEER,Art.OAK,true)
	Art.box(leaf,Vector3(1.34,1.05,-.083),Vector3(.15,.05,.075),Shaper.SATIN_STEEL,Art.GOLD)
	door_leaf.add_child(leaf.build("带看房门"))
	door_leaf.rotation.y=PI/2
	_handle(Vector3(0,.1,8.30),Vector3(1.55,2.0,.26),"带客户打开房门",1)
	if kind==1:
		_point(Vector3(0,0,13.55),"采光窗",2)
		# 两张真正立在室内的预算价格牌，不读菜单。
		for i in 2:
			var x := -.54+float(i)*1.08
			var ps := Shaper.quick()
			Art.signpost(ps,Vector3(x,0,10.8),tint)
			_done(ps,"房租报价牌")
			price_labels.append(_word("",Vector3(x,1.58,10.86),.12,WHITE,0))
			_handle(Vector3(x,1.29,10.8),Vector3(.8,.58,.50),"报出此牌的租金",3+i)
		_handle(Vector3(-.8,1.04,.25),Vector3(.68,.31,.44),"交还房屋钥匙",5)
	else:
		for i in 3:
			var x := -.68+float(i)*.68
			_word("%d号楼"%(i+1),Vector3(x,1.40,3.91),.085,Art.INK)
			_handle(Vector3(x,.91,3.56),Vector3(.55,.48,.82),"指给客户看%d号楼"%(i+1),[6,7,9][i])
		_point(Vector3(1.1,0,12.7),"厨房展示",2)
		_point(Vector3(-1.05,0,12.7),"卧室展示",3)
		_handle(Vector3(-.8,1.04,.25),Vector3(.68,.31,.44),"登记来访意向",4)
	key_item = MeshInstance3D.new()
	var ks := Shaper.quick()
	Art.box(ks,Vector3(0,.02,0),Vector3(.15,.035,.10),Shaper.SATIN_STEEL,Art.GOLD)
	Art.box(ks,Vector3(.09,.02,0),Vector3(.10,.025,.032),Shaper.SATIN_STEEL,Art.STEEL)
	key_item.mesh = ks.mesh()
	add_child(key_item)
	key_item.position = Vector3(.26,1.078,.27)
	_person_at(Vector3(1.8,0,2.5),0)
	if kind==2:
		_person_at(Vector3(-1.8,0,2.6),1)

func _guide() -> void:
	var stops: Array[Vector3] = [Vector3(-15,0,4.8),Vector3(-31,0,4.8),Vector3(-48,0,4.8)]
	for i in stops.size(): _point(stops[i],["老街民居","传统商铺","街巷文化"][i],i+1)
	_point(Vector3(-53,0,4.8),"游客集合",4)
	var s := Shaper.quick()
	s.tube(Vector3.ZERO,Vector3.UP*1.4,.017,.017,8,Shaper.METAL,Art.STEEL)
	s.quad(Vector3(0,1.04,0),Vector3(.53,1.11,0),Vector3(.53,1.41,0),Vector3(0,1.44,0),Vector3.BACK,Shaper.CLOTH,Art.GOLD)
	flag_item = s.build("导览小旗")
	add_child(flag_item)
	flag_item.position = Vector3(1.16,.05,.93)
	for i in 3: _person_at(Vector3(-.8+i*.82,0,2.8),i)

func _public_service() -> void:
	_point(Vector3(-5.5,0,3.6),"大厅入口 · 通行",1)
	_point(Vector3(-4,0,8),"便民指示",2)
	_point(Vector3(2.0,0,7),"旅客服务点",3)
	_handle(Vector3(-.8,1.04,.25),Vector3(.68,.31,.44),"记录本次服务",4)
	_person_at(Vector3(-4,0,6.9),0,"在家照顾你")

func _cycling() -> void:
	var s := Shaper.quick()
	Art.rack(s,Vector3(-3.2,0,5.0))
	Art.rack(s,Vector3(-3.2,0,7.1))
	Art.box(s,Vector3(2.8,.12,2.28),Vector3(1.15,.24,.82),Shaper.PAINT,Art.TEAL,true)
	_done(s,"共享车停放架与工具架")
	bike_mesh = MeshInstance3D.new()
	bike_mesh.mesh = Bikes.new().model("电动车")
	add_child(bike_mesh)
	bike_mesh.position = bike_home+Vector3.UP*.16
	bike_mesh.rotation = Vector3(1.42,0,0)
	var bs := Shaper.quick()
	Art.box(bs,Vector3.ZERO,Vector3(.28,.29,.18),Shaper.GLOSS,Art.INK)
	Art.box(bs,Vector3(0,.17,0),Vector3(.15,.045,.12),Shaper.METAL,Art.STEEL)
	battery = bs.build("备用电池包")
	add_child(battery)
	battery.position = Vector3(2.8,.48,2.28)
	_handle(bike_home+Vector3(0,.06,0),Vector3(1.80,.95,.9),"扶起倒下的车",1)
	_handle(Vector3(2.8,.33,2.28),Vector3(.40,.45,.38),"拿起备用电池",2)
	_handle(bike_home+Vector3(0,.32,0),Vector3(1.4,.58,.49),"安装电池或接住车把",3)
	parts.push = _handle(bike_home+Vector3(0,.70,0),Vector3(1.25,.62,.48),"推着车辆去空架",4)
	_handle(Vector3(-3.2,0,5.0),Vector3(1.83,1.15,.92),"停入空车架",5)

func trial(): return jkn_order(0) if boss_in() else null
func next_piece(): return jkn_order(post.row().count) if boss_in() and (kind>2 or not JknBook.peek(post.row()).is_empty()) else null
func jkn_order(n: int) -> Node:
	var w = order(n)
	if kind<=2:
		var req := JknBook.peek(post.row())
		if not req.is_empty():
			w.correct=req.kind
			w.jkn_appointment=req.id
	return w
func order(n: int) -> Node:
	if ilm_field_crew: ilm_field_crew.cancel()
	var w := Work.new()
	w.setup(ORDERS[kind],kind,n)
	return w
func geared(_on: bool) -> void: pass

func _allowed(n: int) -> bool:
	var w = post.piece
	if not w or n==8: return false
	if kind==2 and w.stage==0: return n in [6,7,9]
	if kind==1:
		if w.stage==3: return n in [3,4]
		if w.stage==4: return n==5
	if kind==5 and w.stage==5 and carrying_bike: return n in [4,5]
	if kind==0 and w.stage in [1,2]: return false
	if kind==0 and w.stage==3: return n in [3,4]
	return n==w.stage

func _changed() -> void:
	super()
	if board and not post.piece: board.text = "等候派单" if post.duty else "找"+boss+"试工"

func start_work(w) -> void:
	clear_work()
	if kind<=2:
		jkn_visit.cancel(self)
		jkn_active=w.jkn_appointment
	# 带看前关门；闲置、下班或读档始终保留敞开门洞，不能锁住玩家。
	if door_leaf:
		var here: Vector3 = to_local(player.global_position)
		if here.z<7.1 or absf(here.x)>4.0: door_leaf.rotation.y=0
	for i in guests.size():
		var a = guests[i]
		if not a.actor:
			var spec: Array = guest_specs[i]
			a.actor = _person(spec[0],spec[1],spec[2],spec[3])
		var origin := Vector3(-.8+i*.82,0,2.8) if kind==3 else Vector3(1.8-i*3.6,0,2.6)
		if kind==0: origin=Vector3(2.65,0,7.2)
		if kind==4: origin=Vector3(-4,0,6.9)
		a.at = origin
		a.yaw = PI
		a.speed = 0.0
		a.actor.position = origin
		a.actor.show()
		a.actor.pose(PI,0,0,false,false)
	if kind==1:
		for i in 2:
			price_labels[i].text = ["基础租 ¥950","家具配套 ¥1200"][i]
		post.say("客户需求："+["基础空房，预算1000元","需要家具配套，预算1300元"][w.correct]+"，按合适方案带看",6)
	if kind==2:
		post.say("来访者想看 %d 号楼，请在沙盘指出正确楼栋"%(w.correct+1),6)
	if kind==5:
		bike_mesh.rotation = Vector3(1.42,0,0)
		bike_mesh.position = bike_home+Vector3.UP*.16
	show_step(w)

func show_step(w) -> void:
	board.text = w.step()
	for a in task_spots:
		a.collision_layer = 2 if _allowed(int(a.get_meta("step",8))) and not (kind==5 and carrying_bike and a==parts.push) else 0

func present() -> bool:
	if not player or not world: return false
	return world.in_city and to_local(player.global_position).length()<85

func _near_guests(at: Vector3, radius := 4.2) -> bool:
	for a in guests:
		if a.at.distance_to(at)>radius: return false
	return true

func _use(n: int) -> void:
	var w = post.piece
	if not w or not boss_in(): return post.say("先到柜台问问")
	if not _allowed(n): return post.say(w.step())
	if kind==5 and n==4 and carrying_bike:
		_drop_bike(w)
		return
	match kind:
		0:
			if n==0: photographed = [false,false]
			elif n==4: return post.say("两处照片呈现的是外观擦伤，不是轮胎故障")
			elif n==3 and not photographed.all(func(v): return v): return post.say("两处查勘照片尚未齐全")
		1,2:
			if kind==2 and w.stage==0:
				if [6,7,9].find(n)!=w.correct: return post.say("不是需要看的楼栋，再核对来访者需求")
				post.say("这就是客户要看的楼栋，现在带客人进样板间")
				key_item.show()
			elif n==0:
				key_item.show()
			elif n==1:
				door_leaf.rotation.y = PI/2
			elif (kind==1 and n in [3,4]):
				if not _near_guests(to_local(player.global_position)): return post.say("等客户走进房间")
				if n-3!=w.correct: return post.say("报价不符合刚才客户的需求")
				post.say("客户点头，还钥匙后完成本次带看")
			elif (kind==1 and n==2) or (kind==2 and n in [2,3]):
				if not _near_guests(to_local(player.global_position)): return post.say("等客户跟上再介绍")
			elif (kind==1 and n==5) or (kind==2 and n==4): key_item.hide()
		3:
			if n>0 and not _near_guests(to_local(player.global_position),5): return post.say("先等游客全部到齐")
			if n==1: post.say("老街院落和沿街房屋保留了当地生活方式")
			if n==2: post.say("这一带的奶食、烧麦和传统手艺都值得逛一逛")
			if n==3: post.say("老街与旁边的大昙寺广场相连，大家慢慢走")
			if n==4: post.say("三位游客都到齐，导览完成")
		4:
			if n==1: post.say("入口的步行通道保持畅通")
			if n==2: post.say("游客：我想去服务点，麻烦带我过去")
			if n==3 and not _near_guests(points[2],3.6): return post.say("等访客实际到达服务点")
		5:
			if n==1: pass
			elif n==2:
				if hands_full(): return
				carrying_battery=true
			elif n==3:
				carrying_battery=false
				battery.hide()
			elif n==4:
				if hands_full(): return
				carrying_bike = true
				player.spare = parts.push
			elif n==5:
				if not carrying_bike: return post.say("请先把车推过来")
				if bike_mesh.position.distance_to(Vector3(-3.2,0,5.0))>2.4: return post.say("车架前停好再还车")
				carrying_bike = false
				if player.spare==parts.push: player.spare=null
				bike_mesh.position = Vector3(-3.2,0,5.0)
				bike_mesh.rotation = Vector3.ZERO
	w.advance()

## 手机拍完实际照片才调用。检查相机角度/距离，不能在办公点点击领钱。
func record_photo(xf: Transform3D) -> bool:
	var w = post.piece
	if kind!=0 or not w or not w.stage in [1,2]: return false
	var target := to_global(evidence[w.stage-1])
	var v := target-xf.origin
	if v.length()>.0 and v.length()<=5.6 and (-xf.basis.z).normalized().dot(v.normalized())>.94:
		# 相机须在相应车辆外侧，避免透过车身拍另一面。
		var local := to_local(xf.origin)
		if (w.stage==1 and local.x>-.95) or (w.stage==2 and local.z>4.1): return false
		var query := PhysicsRayQueryParameters3D.create(xf.origin,target-v.normalized()*.08,1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and (hit.position as Vector3).distance_to(target)>.23: return false
		photographed[w.stage-1] = true
		photo_signal += 1
		w.advance()
		return true
	return false

func _drop_bike(w) -> void:
	carrying_bike=false
	if player.spare==parts.push: player.spare=null
	w.stage=4
	show_step(w)
	post.say("车暂时停在这里，可以继续推")

func work_tick(w,dt: float) -> void:
	if kind in [1,2,3] and not guests.is_empty():
		var here := to_local(player.global_position)
		for i in guests.size():
			var a = guests[i]
			# 来客主动跟随，不锁玩家、不移动玩家的位置。
			var target := Vector3(here.x+(float(i)-.5)*.85,0,here.z+1.4)
			if kind in [1,2]:
				if w.stage<2: target = Vector3(1.45-i*2.9,0,7.35)
				elif absf(here.x)<3.0 and here.z>8.4:
					var passage := .25-float(i)*.5
					if a.at.z<8.0 and absf(a.at.x-passage)>.12: target=Vector3(passage,0,7.65)
					elif a.at.z<9.0: target=Vector3(passage,0,9.15)
					else: target=Vector3(.40-i*.8,0,clampf(here.z-.85,9.3,13.5))
				else: target=Vector3(1.3-i*2.4,0,7.2)
			elif w.stage==0: target = Vector3(-.8+i*.82,0,2.8)
			target.z = clampf(target.z,1.6,16.0 if kind!=3 else 6.5)
			if kind==3: target.x=clampf(target.x,-56,3)
			_go(a,target,2.05,dt)
			_pose(a)
	elif kind==4 and w.stage>=3 and not guests.is_empty():
		var a = guests[0]
		_go(a,points[2],1.35,dt)
		_pose(a)
	if kind in [1,2] and w.stage>0:
		key_item.global_position = player.global_position + player.cam.global_basis.x*.24-player.cam.global_basis.z*.52+Vector3.UP*1.12
	if kind==3 and w.stage>0:
		flag_item.global_position = player.global_position + player.cam.global_basis.x*.45-player.cam.global_basis.z*.3
	if kind==5 and bike_mesh and w.stage>=2 and not carrying_bike:
		bike_mesh.rotation.x=move_toward(bike_mesh.rotation.x,0,dt*2.8)
		bike_mesh.position.y=move_toward(bike_mesh.position.y,0,dt*.4)
	if kind==5 and carrying_battery:
		battery.global_position=player.global_position+player.cam.global_basis.x*.28-player.cam.global_basis.z*.46+Vector3.UP*.92
	if kind==5 and carrying_bike:
		var forward := -player.cam.global_basis.z
		forward.y = 0
		var pos := player.global_position+forward.normalized()*.95
		pos.y = global_position.y
		bike_mesh.global_position = pos
		bike_mesh.global_rotation.y = player.cam.global_rotation.y+PI/2
		parts.push.position = bike_mesh.position+Vector3.UP*.7

func clear_work(completed := false) -> void:
	if kind<=2:
		if completed: JknBook.finish(post.row(true),jkn_active,"player")
		jkn_active=-1
	if player and kind==5 and parts.has("push") and player.spare==parts.push: player.spare=null
	carrying_bike = false
	carrying_battery = false
	for a in guests:
		if a.actor: a.actor.hide()
	if bike_mesh and not completed:
		bike_mesh.position = bike_home+Vector3.UP*.16
		bike_mesh.rotation=Vector3(1.42,0,0)
		if parts.has("push"): parts.push.position = bike_home+Vector3.UP*.7
	if battery and not completed:
		battery.show()
		battery.position=Vector3(2.8,.48,2.28)
	if key_item:
		key_item.position = Vector3(.26,1.078,.27)
		key_item.show()
	if flag_item: flag_item.position=Vector3(1.16,.05,.93)
	if door_leaf: door_leaf.rotation.y=PI/2
	for a in task_spots: a.collision_layer=0
	if board: board.text = "等候派单" if post.duty else "找"+boss+"试工"

func _physics_process(dt: float) -> void:
	if not ready_ or not world: return
	time_ -= dt
	if time_<=0:
		time_ = .3
		var near := present()
		visible = near
		_awake = near and to_local(player.global_position).length()<30
		if not near or not boss_in():
			if post.duty: post.leave()
			elif post.trying: post._abandon()
		for a in task_spots: a.collision_layer=2 if near and _allowed(int(a.get_meta("step",8))) and not (kind==5 and carrying_bike and a==parts.push) else 0
		if kind<=2 and boss_in(): JknBook.offer(post.row(true),post.today(),world.day_night.hour,8,2,3 if kind==2 else 2 if kind==1 else 1)
		if kind<=2 and not _awake: jkn_visit.tick(self,.3)
		if near and boss_in(): post.remind()
	if kind<=2 and _awake: jkn_visit.tick(self,dt)
	if _awake: _tick_chief(dt)
	if ilm_field_crew: ilm_field_crew.tick(dt,present())

# L3/L5/L6 独立同事，不参与 J/K 的工单状态。
func _ilm_link() -> void:
	ilm_field_crew = preload("res://脚本/ILM同事.gd").new()
	ilm_field_crew.setup(self,"field")
