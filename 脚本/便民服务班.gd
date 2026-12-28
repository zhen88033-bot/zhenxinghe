extends "res://脚本/单位.gd"
## 生活服务：实体工作站，独立于运输物流。三处工位与街道相连。
const Orders := preload("res://脚本/居民服务订单账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Work := preload("res://脚本/便民服务活计.gd")
const Depot := preload("res://脚本/物流园.gd")
const NO_TRIAL := "今天没有约好的单子"
const JOBS := ["家政保洁员","废品回收员","礼仪助理"]
const SITES := ["青禾邻里家政","青禾再生资源回收站","青禾礼仪服务点"]
const HINTS := ["到签约住户收拾窗台、拖地，也可陪老人到院里坐坐","收纸板、称重、分拣，压平纸板后归位","布置婚宴花饰、整理安静纪念空间，按花架编号摆好"]
var id := 0
var ASK := []
var PITCH := ""
var _slow := 0.0
var work_area: Node3D
var service_note: Label3D

class Shift extends "res://脚本/岗位.gd":
	func reset() -> void:
		if piece and not piece.service_order.is_empty(): piece.service_order.closed = true
		super()
	func _refuse() -> String:
		if not player.life.data.enabled: return "按 I 开启生存玩法"
		for other in world.city.units:
			if other!=unit and other.post.trying: return "先完成手头的试工"
		return super()

func _init() -> void:
	post.free()
	post = Shift.new()

static func install(city,ui) -> void:
	# 物流园外另一个地块，离装卸口和运输路线分开。家政服务点靠小区，礼仪小院单列。
	for i in 3:
		var u = new()
		u.id = i
		u.name = SITES[i]
		u.boss = ["吕姐","邓师傅","陈姐"][i]
		u.trade = "居民服务"
		u.PITCH = HINTS[i]+"。当面结工钱。"
		u.ASK = [JOBS[i]+"做过吗？","那就好。","我带你看工位。",HINTS[i]+"，试一单？"]
		u.transform = Depot.SITE.translated_local(Vector3(-50 if i==0 else 46,0.12,-15 if i<2 else -43))
		city.world.city.clear_site(u.transform,Vector2(8,10))
		city.world.city.add_child(u)
		city.world.city.units.append(u)
		u.gate = Vector3(0,0,9.1)
		u.link_post(JOBS[i],city.world,ui)
		u.build()

func cub(parent: Node3D, at: Vector3, size: Vector3, tint: String, mat := Shaper.PLAIN) -> Node3D:
	var s := Shaper.quick()
	var a := size/2
	s.box(-a.x,-a.y,-a.z,a.x,a.y,a.z,mat,Color(tint))
	var n := s.build("实体")
	parent.add_child(n)
	n.position = at
	return n

func build() -> void:
	shift = Vector2(post.info().from-.5,minf(24,post.info().to+1))
	var s := Shaper.new(672+id)
	var trim: Color = [Color("477f79"),Color("457651"),Color("805f69")][id]
	s.solid_box(-7.8,-.17,-9.8,7.8,0,9.8,Shaper.PAVE,Color("b7b5a8"))
	for x in [-7.5,7.5]:
		s.solid_box(x-.13,0,-9.4,x+.13,2.9,-.25,Shaper.BRICK,Color("dedacf"))
	s.solid_box(-7.5,0,-9.5,7.5,2.9,-9.25,Shaper.PLASTER,Color("e6e2d7"))
	s.solid_box(-7.8,2.9,-9.7,7.8,3.05,0.3,Shaper.METAL,trim)
	for x in [-7.4,7.4]: s.solid_box(x-.11,0,-.08,x+.11,2.9,.12,Shaper.METAL,trim)
	s.box(-7.5,2.48,.13,7.5,2.98,.19,Shaper.PAINT,trim)
	# 左边咨询台，右面是能走动的作业区；门前留宽通道。
	s.solid_box(-6.8,0,-1.8,-4.55,.77,-.85,Shaper.WOOD,Color("8b7761"))
	s.box(-6.9,.77,-1.87,-4.45,.83,-.8,Shaper.WOOD,Color("e0d3c0"))
	s.solid_box(-6.9,0,-4.45,-5.8,1.85,-3.91,Shaper.METAL,trim)
	for j in 4: s.box(-6.8,1.62-j*.05,-3.90,-5.9,1.64-j*.05,-3.88,Shaper.METAL,DARK)
	s.box(-6.4,.83,-1.56,-5.95,.84,-1.10,Shaper.PLAIN,WHITE)
	# 招工牌实际固定在立柱上，不悬空。
	s.solid_box(-4.25,0,-.47,-4.15,1.98,-.37,Shaper.METAL,trim)
	s.box(-4.8,.91,-.36,-3.6,1.99,-.23,Shaper.WOOD,Color("9a8269"))
	_done(s,"敞门服务站",150)
	_word(name,Vector3(0,2.72,.21),.28)
	service_note = Carry.text(self,"营业账",Vector3(-5.7,1.18,-1.4),.11,Color("314e44"),0,18)
	_word("工服",Vector3(-6.35,1.32,-3.87),.15)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(-4.2,1.45,-.2)), "招"+post.job,"满十八岁\n%d点至%d点\n底薪45 + 计件"%[post.info().from,post.info().to])
	_chief(_person(id!=1,"便利店店员",44,75+id),Vector3(-5.7,0,-2.3),PI)
	Carry.handle(self,Vector3(-6.35,0,-3.8),Vector3(1.1,1.8,.16),post.locker_words,post.locker)
	work_area = Node3D.new()
	add_child(work_area)
	Work.decorate(self,work_area,id)
	_lamp(Vector3(2,2.82,-5.5),7,1.4)
	_changed()

func trial(): return next_piece()
func next_piece(): return Work.new()
func worker_paid(amount: int) -> void: Orders.wage(player.life,String(name),amount)
func geared(_on: bool) -> void: pass

func _physics_process(dt: float) -> void:
	_slow -= dt
	if _slow<=0:
		_slow = .4
		visible = world.in_city and global_position.distance_to(player.global_position)<180
		for l in _lamps: l.visible = visible and global_position.distance_to(player.global_position)<28
		post.remind()
		if service_note: service_note.text = Orders.note(player.life,String(name))
	if visible: _tick_chief(dt)
