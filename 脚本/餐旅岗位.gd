extends "res://脚本/单位.gd"
## H 行业：真实商铺/医院食堂开张时挂上操作工位，岗位账留在市区，店面收起时同事接班。
const Handles := preload("res://脚本/搬货.gd")
const Art := preload("res://脚本/沿街陈设.gd")
const Carrier := preload("res://脚本/手上动作/搬.gd")
const JobPiece := preload("res://脚本/餐旅活计.gd")
const Business := preload("res://脚本/餐旅客流.gd")
const BusinessBook := preload("res://脚本/餐旅营业账.gd")
const NO_TRIAL := "这会儿店里没活，等开门再来"
const JOBS := {5:"早点帮工",7:"餐厅帮厨",6:"饮品店员",4:"食堂帮工",14:"宾馆服务员"}
class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		if not player.life.data.enabled: return "按 I 开启生存玩法再来应聘"
		if not unit.boss_in(): return "店里收工了"
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先做完另一家的试工"
		return super()

func _init() -> void:
	post.free()
	post = Shift.new()

var ASK := []
var PITCH := ""
var kind := 5
var venue_title := ""
var room: Node3D
var stage_root: Node3D
var positions := {}
var boss_at := Vector3.ZERO
var customer_at := Vector3.ZERO
var kit := Carrier.new()
var owner_node: Node3D
var open_ := false
var badge: Label3D
var customer_spot: StaticBody3D
var service: Node3D

func employee_mode(on: bool) -> void:
	# 原本购买午饭的宽碰撞只在员工亲自打饭时让位，完工或离开立即恢复。
	if is_instance_valid(customer_spot): customer_spot.collision_layer=0 if on else 2

## 只有有后场的餐饮门店注册；食堂由医院真屋子接入。
static func for_shop(b: Dictionary) -> int:
	if b.layout in [5,6,7,14]: return b.layout
	return -1

static func _station(world_: Travel, parent: Node3D, title: String, k: int, pts: Dictionary):
	if not is_instance_valid(world_) or not is_instance_valid(parent) or not world_.is_inside_tree(): return null
	var ui = world_.get_parent().get_node_or_null("界面")
	if not is_instance_valid(ui) or not is_instance_valid(ui.atlas) or not is_instance_valid(world_.player): return null
	var city = world_.city
	var location: Vector3 = city.to_local(parent.global_position)
	# 账本键由实际门址决定，跨流送和读档保持不变。
	var id := "%s·%d_%d_%d" % [title,roundi(location.x*10),roundi(location.y*10),roundi(location.z*10)]
	var u = city.get_node_or_null(NodePath(id))
	if not is_instance_valid(u):
		u = load("res://脚本/餐旅岗位.gd").new()
		u.name = id
		u.kind = k
		u.venue_title = title
		u.boss = "店长" if k != 4 else "食堂领班"
		u.trade = "住宿餐饮"
		u.radio = "店里"
		u.PITCH = "到工作台亲手干活，底薪最多四十五，另计件，收工当面结。"
		u.ASK = ["想来帮工？以前干过没有？","好，那就试一件。","我领你认识工作台。","接手一份单，按实物提示做完，试试？"]
		city.add_child(u)
		u.global_transform = parent.global_transform
		u.gate = pts.door
		city.units.append(u)
		u.link_post(JOBS[k],world_,ui)
		u.add_child(u.kit)
		u.kit.build()
		u.kit.player = world_.player
		# 基类的收钱动画依赖专属人物，本店沿用现有店员。
		u.add_child(u._cash)
		u._cash.hide()
	u.mount(parent,pts)
	return u

static func shop(world_: Travel,s: Dictionary):
	var b: Dictionary = s.b
	var k := for_shop(b)
	if k<0 or not s.open: return null
	var pts := {
		door=Vector3(b.door,0,1.6),
		boss=Vector3(-.78,1.03,-6.62),
		lock=Vector3(.82,.92,-6.62),
		pick=Art.spot(b,true,-1.65,.89,.53),
		prep=Art.spot(b,true,-.55,.89,.53),
		cook=Art.spot(b,true,.85,.89,.53),
		serve=Art.spot(b,false,-1.15,.8,.72),
		clean=Art.spot(b,false,1.15,.8,.72),cash=Vector3(.4,1.09,-6.88)}
	if k in [5,7]:
		preload("res://脚本/餐馆内装.gd").stations(b,pts)
	elif k==6:
		pts.pick = Vector3(-.30,1.12,-6.92)
		pts.prep = Vector3(-.65,1.22,-6.92)
		pts.cook = Vector3(-.57,1.08,-6.82)
		pts.serve = Art.spot(b,false,-.85,1.09,.40)
		pts.clean = Art.spot(b,false,.85,1.09,.40)
	elif k==14 and b.has("hotel_floors"):
		pts.merge({boss=Vector3(-.78,1.1,-2.48),lock=Vector3(-1.86,1.11,-2.61),
			pick=Vector3(-1.05,1.14,-2.41),prep=Vector3(-.89,1.53,-3.52),
			cook=Vector3(-1.74,.57,-1.73),serve=Vector3(-.69,1.13,-2.32),
			clean=Vector3(1.51,.74,-2.25),bed=Vector3(1.54,.77,-3.14),
			cash=Vector3(-1.08,1.14,-2.29),queue=Vector3(-.83,.11,-1.7)},true)
	elif k==14:
		pts.pick = Art.spot(b,true,-1.80,.82,.42)
		pts.prep = Art.spot(b,true,-.80,1.45,.17)
		pts.cook = Art.spot(b,true,.0,.82,.42)
		pts.serve = Art.spot(b,false,0,.40,.46)
		pts.clean = Art.spot(b,true,1.35,.56,.42)
		pts.bed = Art.spot(b,false,1.35,.53,.55)
	return _station(world_,s.root,b.title,k,pts)

static func canteen(world_: Travel,r: Dictionary,title: String):
	var d: float = r.d
	var w: float = r.w
	var pts := {door=Vector3(0,0,.7),boss=Vector3(-w*.5+.30,1.08,-d+1.90),lock=Vector3(w*.5-.30,1.08,-d+1.90),
		pick=Vector3(-w*.27,1.10,-d+1.76),prep=Vector3(0,1.10,-d+1.76),cook=Vector3(w*.27,1.10,-d+1.76),
		serve=Vector3(-w*.25,.78,-1.0),clean=Vector3(w*.25,.78,-1.0)}
	var u = _station(world_,r.node,title,4,pts)
	if is_instance_valid(u): u.customer_spot = r.get("hospitality_food_spot")
	return u

func mount(parent: Node3D, pts: Dictionary) -> void:
	if open_ and owner_node==parent: return
	if open_: unmount()
	owner_node = parent
	global_transform = parent.global_transform
	positions = pts
	boss_at = pts.boss
	customer_at = pts.serve
	stage_root = Node3D.new()
	stage_root.name = "餐旅工作台"
	parent.add_child(stage_root)
	room = stage_root
	open_ = true
	# 实物红色招工牌和工牌盒在服务台前侧；不是全屏工作界面。
	var s := Shaper.quick()
	s.box(-.22,0,-.025,.22,.28,.025,Shaper.PAINT,Color("b33b30"))
	s.box(-.24,-.022,-.13,.24,0,.13,Shaper.WOOD,Color("70553b"))
	var sign_ := s.build("招工牌")
	sign_.layers = 1<<13 if kind==4 else 1<<11
	stage_root.add_child(sign_)
	sign_.position = boss_at
	badge = Handles.text(sign_,"招工",Vector3(0,.14,.029),.12,Color("fff0d0"))
	Handles.handle(sign_,Vector3(0,0,.045),Vector3(.44,.29,.1),func(): return job_prompt(),func(): if boss_near(): post.meet())
	var box := Shaper.quick()
	box.box(-.18,0,-.09,.18,.22,.09,Shaper.WOOD,Color("758b91"))
	box.box(-.15,.03,.092,.15,.19,.105,Shaper.METAL,Color("b5c0c5"))
	var locker := box.build("工牌盒")
	locker.layers = 1<<13 if kind==4 else 1<<11
	stage_root.add_child(locker)
	locker.position = pts.lock
	Handles.text(locker,"工牌",Vector3(0,.12,.11),.085,Color("263b42"))
	Handles.handle(locker,Vector3(0,0,.11),Vector3(.36,.24,.12),func(): return post.locker_words() if near(locker.global_position) else "",func(): if near(locker.global_position): post.locker())
	service=preload("res://脚本/餐馆出餐.gd").new() if kind==7 else Business.new()
	stage_root.add_child(service)
	service.setup(self)
	if not player.life.restored.is_connected(_restore_business):player.life.restored.connect(_restore_business)
	_changed()

func _restore_business() -> void:
	if is_instance_valid(service):service.restore()

func worker_paid(amount: int) -> void:
	if is_instance_valid(service):
		service.keep()
		BusinessBook.wage(service.ledger,amount)
		service.refresh()
	else:BusinessBook.wage(BusinessBook.row(player.life,String(name),kind,true),amount)

func job_prompt() -> String:
	if not open_ or not near(room.to_global(boss_at)): return ""
	if post.row().owed>0 and not post.duty: return "找%s领工钱 ¥%d"%[boss,post.row().owed]
	return "找%s谈上工"%boss

func near(at: Vector3) -> bool:
	return is_instance_valid(player) and not player.baby and not player.riding and not player.flying and player.eye().distance_to(at)<4.0

func boss_near() -> bool: return open_ and is_instance_valid(room) and near(room.to_global(boss_at))
func boss_in() -> bool: return open_ and is_instance_valid(room) and room.is_visible_in_tree()
func hand_over(_sum: int) -> void: pass
func geared(_on: bool) -> void: pass
func _changed() -> void:
	if is_instance_valid(badge): badge.text = "招工" if post.hiring() else "值班"

func _physics_process(dt: float) -> void:
	if not open_: return
	if not is_instance_valid(owner_node):
		unmount()
	elif not owner_node.is_visible_in_tree():
		if post.duty: post.leave("离开了服务区，同事接班。")
		elif post.trying: post._abandon()
	elif is_instance_valid(service):service.tick(dt)

func unmount() -> void:
	if not open_: return
	if post.duty: post.leave("离开店里了，同事接班，已经干完的工钱还记着。")
	elif post.trying: post._abandon()
	if is_instance_valid(service):service.closing()
	service=null
	if is_instance_valid(room): room.queue_free()
	open_ = false
	room = null
	owner_node = null
	badge = null
	_retire_if_idle.call_deferred()

func _retire_if_idle() -> void:
	if open_ or not is_instance_valid(player) or not is_instance_valid(world): return
	var r := post.row()
	if r.on or r.owed>0 or r.tries>0 or r.count>0: return
	world.city.units.erase(self)
	if is_instance_valid(hud): hud.atlas.remove_place(String(name))
	queue_free()

func trial():
	if not boss_in(): return null
	return next_piece()
func next_piece():
	if not boss_in() or not is_instance_valid(service) or not service.can_player(): return null
	return JobPiece.new()
