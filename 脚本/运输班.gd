extends "res://脚本/单位.gd"
## 共用现场招工和行业账。分拣、店铺签收、驿站派件、外卖柜交付由原系统报完工。
const Carry := preload("res://脚本/搬货.gd")
const Road := preload("res://脚本/客运活计.gd")
const Move := preload("res://脚本/搬家活计.gd")
const Metro := preload("res://脚本/站务活计.gd")
const NO_TRIAL := "眼下没单，等一会再来"
var ASK := []
var PITCH := ""
var town
var hint := ""
var car
var _slow := 0.0

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		var why: String = unit.blocked()
		return why if why else super()

	func _abandon() -> void:
		if duty: leave("走远了，同事接了班，已做完的回来领钱")
		else: super()

class Delivery extends "res://脚本/活计.gd":
	func where() -> Vector3:
		var u = post.unit
		var f = u.hud.freight
		match post.job:
			"外卖骑手":
				if post.player.life.data.job!="": return post.player.global_position
			"货车司机":
				if f.job: return f.delivery_van().global_position
			"快递员":
				if f.errand: return post.player.global_position
		return u.global_position

	func clear() -> void:
		if post.piece==self: return # 正常交付由原系统清单
		var f = post.unit.hud.freight
		if post.job=="货车司机": f._drop_job()
		if post.job=="快递员" and f.errand: f.ask_keeper()

func _init() -> void:
	post.free()
	post = Shift.new()

static func install(city, ui) -> void:
	var f = ui.freight
	var depot: Transform3D = f.depot.transform
	var plaza: Transform3D = city.cars["公交"].transform
	var station: Transform3D = ui.metro.gates["星华广场"].transform
	var locker = ui.daily.actions.lockers["万民会堂"]
	for q in [
		["分拣员","枕川分拣班","田姐",depot,Vector3(-21.5,.14,-18),"棚里传送带上拿一件，认面单，放对笼车"],
		["货车司机","枕川货运班","老黄",depot,Vector3(24,.14,-14),"到四号口里找调度员领单，装橙色货车，送店签收"],
		["快递员","驿站派件班","宋姐",f.post.transform,Vector3(4,.12,1.5),"进驿站找站长领件，按地址送到收件人手里"],
		["外卖骑手","万民会堂配送点","阿良",locker.transform,Vector3(-3,0,0),"从外卖柜接一单，送到指定柜子"],
		["公交司机","星华公交场站","张队",plaza,Vector3(-7.6,0,-.2),"开广场公交按站序停稳，按逗号键报站、开门、关门"],
		["出租车司机","星华出租车队","周师傅",plaza,Vector3(-7.6,0,4),"开广场出租车，在招手的乘客旁停稳，听他说去哪"],
		["地铁站务员","星华广场站务室","丁姐",station,Vector3(4.4,.06,1.7),"进任一地铁站，安检、扶老，夜里查末班车"],
		["搬家工","顺风搬家队","罗师傅",depot,Vector3(-28,.14,-7),"开蓝货车去住户家打包，下楼装车，搬到新家摆好"]]:
		var u = new()
		u.name = q[1]
		u.boss = q[2]
		u.town = city
		u.trade = "运输"
		u.hint = q[5]
		u.PITCH = q[5]+"。底薪最多四十五，另加计件，收工回来结。"
		u.ASK = [q[0]+"干过没有？","那就好。","我教你。",q[5]+"，试一趟？"]
		u.transform = q[3].translated_local(q[4])
		if q[0] in ["公交司机","出租车司机"]:
			u.basis = u.basis.rotated(Vector3.UP,PI/2)
			u.car = city.cars["公交" if q[0]=="公交司机" else "出租"]
		city.world.city.add_child(u)
		city.world.city.units.append(u)
		city.crews[q[0]] = u
		u.gate = Vector3(0,0,1.6)
		u.link_post(q[0],city.world,ui)
		u.build()
		if q[0]=="搬家工": u.truck(depot)
	f.crews = city.crews
	ui.metro.staff = city.crews["地铁站务员"]
	preload("res://脚本/交通搭手.gd").install(city,ui)

func truck(depot: Transform3D) -> void:
	car = preload("res://脚本/街车驾驶.gd").of("货车",Color("346999"),Color("346999"),47)
	car.name = "顺风搬家车"
	car.transform = depot.translated_local(Vector3(-25.5,.14,-16)).rotated_local(Vector3.UP,-PI/2)
	world.city.add_child(car)
	car.initial_transform = car.transform
	car.set_terrain(world.get_node("../村子/地面/碰撞"),world.wild.get_node("碰撞"),world.wild.get_node("公路碰撞"))
	for side in [-1,1]: Carry.text(car.get_node("车架"),"顺风搬家",Vector3(-1,2,side*1.07),.45,WHITE,0 if side>0 else PI)

func build() -> void:
	shift = Vector2(post.info().from-.5,minf(24,post.info().to+1))
	var s := Shaper.new(47)
	var ink := Color("174456")
	for x in [-1.5,1.5]: s.solid_box(x-.045,0,-.38,x+.045,2.6,-.29,Shaper.METAL,ink)
	s.box(-1.61,2.5,-.58,1.61,2.6,.86,Shaper.METAL,STEEL)
	s.box(-1.61,2.12,.73,1.61,2.53,.87,Shaper.PAINT,ink)
	s.box(-1.48,.65,-.36,-.26,1.93,-.31,Shaper.PAINT,ink)
	s.solid_box(.85,0,-.27,1.48,1.88,.29,Shaper.METAL,ink)
	s.box(.89,.08,.29,1.44,1.83,.31,Shaper.PAINT,Color("538397"))
	for i in 4: s.box(1,1.62-i*.05,.31,1.33,1.64-i*.05,.32,Shaper.PLAIN,DARK)
	s.box(.94,.85,.31,.99,1.04,.36,Shaper.METAL,STEEL)
	s.solid_box(-.52,0,.37,.77,.72,.84,Shaper.PAINT,ink)
	s.box(-.56,.72,.34,.8,.78,.87,Shaper.PAINT,WHITE)
	s.box(-.12,0,-.15,.37,.42,.28,Shaper.PAINT,DARK)
	s.box(-.28,.78,.41,.05,.79,.72,Shaper.PLAIN,WHITE)
	_done(s,"调度亭",115)
	_word(name,Vector3(0,2.32,.88),.24)
	_word("工服",Vector3(1.17,1.24,.33),.13)
	_word("值 班  ·  "+boss,Vector3(.12,.49,.85),.12)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(-.87,1.3,-.29)),"招"+post.job,"满18岁%s\n%d点至%d点\n底薪45 + 计件"%[" 有驾照" if car or post.job in ["货车司机","搬家工"] else "",post.info().from,post.info().to])
	_chief(_person(post.job in ["分拣员","快递员","地铁站务员"],"物流员",37,hash(name)%90+1),Vector3(.13,0,0),PI)
	Carry.handle(self,Vector3(1.17,0,.33),Vector3(.57,1.8,.12),post.locker_words,post.locker)
	_changed()

func blocked() -> String:
	if not player.life.data.enabled: return "按 I 开启生存玩法"
	if world.day_night.hour>=post.info().to or world.day_night.hour<post.info().from-.5: return "今天没班了，明天开工再来"
	if car and (town.a.route or player.life.data.job!=""): return "先结束出车或外卖单"
	for u in town.crews.values():
		if u.post.trying: return "先做完%s的试工，或走开交给同事"%u.name
	return ""

func active() -> bool: return post.trying or post.duty

func trial(): return next_piece()

func next_piece():
	if car and not car.rider and car.position.distance_to(car.initial_transform.origin)>20 and player.global_position.distance_to(global_position)<12:
		car.park(car.initial_transform)
	if post.job=="搬家工": return Move.new()
	if car: return Road.new()
	if post.job=="地铁站务员": return Metro.new()
	var p := Delivery.new()
	p.title = post.job
	p.brief = hint
	return p

func credit(amount: int) -> bool:
	if not active(): return false
	if not post.piece: post._start(next_piece())
	post.piece.minutes = float(amount)/(20*post.info().grade)
	post.piece.finish()
	return true

func geared(_on: bool) -> void: pass

func _physics_process(dt: float) -> void:
	_slow -= dt
	if _slow<=0:
		_slow = .5
		post.remind()
		visible = world.in_city and global_position.distance_to(player.global_position)<150
	if visible: _tick_chief(dt)
	if post.duty and not post.piece and post.job=="分拣员" and global_position.distance_to(player.global_position)>70:
		post.leave()
