extends Node3D
## 街上突然出的事，和打了电话以后赶来的人。坐标都用村庄坐标（Travel.where() 那套），节点每步跟着原点平移。
##   晕倒：有人倒在人行道上。拍拍他，打 120，照接线员说的按压胸口；救护车来了搭把手推担架，能跟车去医院。
##   着火：只在走得进去的楼里烧——沿街店铺的货、居民楼楼道里的电动车、写字楼大堂的沙发。烟从门口冒出来，里头的人跑到门外。打 119；消防车上能拿灭火器一起扑。
##   打架：两个人吵着吵着动了手。打 110；民警来了把看见的告诉他们。
##   剐蹭、抛锚、灯坏，还有自己开车追了尾：打 122，都在 路上急事.gd。
## 没有这些事也能打：自己不舒服叫救护车、东西丢了报警。什么事都没有就把人叫来，会挨说，第三回起罚款。
## 不打电话也行，过一阵有路人替他打。电话本身在 报警电话.gd，车在 出动车.gd。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Fire := preload("res://脚本/火场.gd")
const Car := preload("res://脚本/出动车.gd")
const Ambulance := preload("res://脚本/救护车.gd")
const Care := preload("res://脚本/诊疗.gd")
const Folk := preload("res://脚本/户籍.gd")
const Story := preload("res://脚本/人生档案.gd")
const Road := preload("res://脚本/路上急事.gd")
const Post := preload("res://脚本/交警岗.gd")
const OWNER := {"晕倒":"120","着火":"119","打架":"110","剐蹭":"122","抛锚":"122","灯坏":"122","追尾":"122"}
const COMING := {"110":"民警","119":"消防车","120":"救护车","122":"交警"}
const SEEN := {"晕倒":"前面有人倒在地上，过去看看","打架":"前面有两个人打起来了",
	"剐蹭":"前面两辆车撞上了，堵了一条道","抛锚":"前面有辆车坏在路当中，车头直冒白气","灯坏":"这个路口的红绿灯坏了，只闪黄灯，车都在一点点往前蹭","追尾":""}
const NAMES := {"110":"民警","119":"消防员","120":"医生","122":"交警"}
const LOOKS := {"110甲":[0,"警察",1,38,43],"110乙":[1,"警察",3,31,41],"119甲":[0,"消防员",3,30,51],"119乙":[0,"消防员",1,27,57],"120甲":[0,"医生",3,41,61],"120乙":[1,"护士",0,29,63],"122甲":[0,"交警",1,36,45],"122乙":[1,"交警",3,29,47],"岗":[0,"交警",3,33,49],
	"货员":[0,"物流员",1,33,81],"骑手":[0,"外卖骑手",1,26,82],
	"店员":[1,"超市收银员",1,1,34,81],"住户":[1,"会计",2,57,83],"保安":[0,"保安队长",2,45,87],
	"病人":[0,"会计",2,57,71],"甲":[0,"程序员",1,29,72],"乙":[0,"开五金店的",3,46,73]}
const FINE := 100
const BYSTANDER := 150.0      # 没人打电话，多久由路人打
const AWAY := 190.0           # 走出这么远，街上的事就当过去了

class Walker:
	var actor: Node3D
	var at := Vector3.ZERO
	var yaw := 0.0
	var phase := 0.0
	var speed := 0.0
	var stuck := 0.0
	var spot: StaticBody3D

## 街上的一件事
class Event:
	var kind := ""
	var at := Vector3.ZERO
	var yaw := 0.0
	var folk := {}
	var fire: Node3D
	var place := {}          # 着火：在哪栋楼里，见 _find_fire
	var age := 0.0
	var seen := false
	var called := false
	var over := false
	var asked := false       # 晕倒：拍过、喊过了
	var good := 0            # 按得在点上的次数
	var count := 0
	var pressed := -10.0
	var dip := 0.0
	var tried := 0
	var clock := 0.0
	# 下面几样只有路上的事用，见 路上急事.gd
	var cars := []           # 停在路上的街车，[0] 是前头那辆
	var lane := {}           # e 有向边、along 第几米、side 离路中线多远
	var board := "箱里"      # 三角牌：箱里、手里、摆好、收了
	var heard := {}          # 问过哪位司机
	var j                    # 坏了灯的路口
	var props: Array[Node] = []
	var pushing := false
	var aside := 0.0         # 坏车往路边推了几成
	var passed := {}         # 你放过去的车
	var paid := false

## 派出来的一队：一辆车两个人
class Team:
	var num := ""
	var what := ""
	var car
	var crew: Array[Walker] = []
	var event: Event
	var at := Vector3.ZERO   # 报的地点
	var stage := "路上"
	var t := 0.0
	var told := false        # 把情况说清了
	var bed: Node3D
	var bed_at := Vector3.ZERO
	var bed_yaw := 0.0
	var loaded := false
	var exit := Vector3.INF  # 人进了楼里，出来先走这个门
	var path := PackedVector3Array()   # 从车走到门口拐的弯，直着能到就是空的
	var long := 0.0          # 这条路多长
	var helping := false
	var riding := false      # 玩家跟车
	var mine := false        # 送的是玩家自己
	var spots: Array[Node] = []
	var hoses: Array[Node3D] = []
	var handle: StaticBody3D
	var due := 0.0

var world: Travel
var player: Player
var hud
var flow
var event: Event
var teams := {}
var cars := {}
var talk := preload("res://脚本/报警电话.gd").new()
var pranks := 0
var road := Road.new()
var post := Post.new()
var next := 60.0
var _knelt := 0.0             # 跪下去几成
var auto := not OS.has_environment("DREAM_TEST")   ## 测试里不自己冒事
static var _made := {}
static var _sewing := -1

func setup(travel: Travel, ui) -> void:
	world = travel
	player = travel.player
	hud = ui
	name = "街头急事"
	flow = world.get_node("街上")
	process_physics_priority = 20     # 等玩家、车都动完
	world.add_child(self)
	for num in NAMES:
		var c := Car.new()
		cars[num] = c
		add_child(c)
		c.prepare(world,hud)
	hud.add_child(talk)
	talk.setup(self)
	road.setup(self)
	add_child(post)
	post.setup(self)
	player.life.restored.connect(reset)

func say(words: String, sec := 4.5) -> void: hud.say(words,sec)
func here() -> Vector3: return world.where()
func flat(p: Vector3) -> Vector2: return Vector2(p.x,p.z)
func far(a: Vector3, b: Vector3) -> float: return Vector2(a.x-b.x,a.z-b.z).length()

## 读档、换一生：路上的车和人都收走
func reset() -> void:
	talk.hang("")
	for num in teams.keys(): _dismiss(num)
	_clear_event()
	post.reset()
	next = 60.0

# ───────── 衣裳 ─────────
# 做一身两百来毫秒，先在别的线程里裁好
func _sew() -> void:
	if _sewing>=0 or not _made.is_empty(): return
	for k in LOOKS:
		var q: Array = LOOKS[k]
		_made[k] = {look=Looks.look(q[0],q[1],1,q[2],q[3],q[4])}
	_sewing = WorkerThreadPool.add_task(func() -> void: for k in _made: _made[k].data = Actor.tailor_data(_made[k].look),true,"急事衣裳")

func _sewn() -> bool:
	if _made.is_empty(): _sew()
	if _sewing<0: return true
	if not WorkerThreadPool.is_task_completed(_sewing): return false
	WorkerThreadPool.wait_for_task_completion(_sewing)
	_sewing = -1
	return true

func _exit_tree() -> void:
	if _sewing>=0:
		WorkerThreadPool.wait_for_task_completion(_sewing)
		_sewing = -1

func _person(role: String, at: Vector3, words: Callable, act: Callable) -> Walker:
	if not _sewn():
		WorkerThreadPool.wait_for_task_completion(_sewing)
		_sewing = -1
	var o: Dictionary = _made[role]
	var a := Actor.new()
	a.gear = false
	a.look = o.look
	if o.has("mesh"): Actor._wardrobe[o.look.hash()] = o.mesh
	else:
		a.prepared = o.data
		o.mesh = a._tailor()
	add_child(a)
	a.scale = Vector3.ONE*o.look.height
	var w := Walker.new()
	w.actor = a
	w.at = at
	w.spot = Spot.make(a,Vector3.ZERO,Vector3(0.85,1.9,0.85),"",act)
	w.spot.words = words
	# 互动提示会随任务关闭，实体只在上车、隐藏时撤掉。
	preload("res://脚本/沿街居民.gd").street_body(a)
	return w

# ───────── 走路 ─────────
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func _floor(p: Vector3, up := 1.1, down := 2.6) -> float:
	var from := to_global(p+Vector3.UP*up)
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*down,1))
	return to_local(hit.position).y if hit else NAN

func _step(w: Walker, dt: float) -> void:
	var y := _floor(w.at)
	if not is_nan(y): w.at.y = lerpf(w.at.y,y,1-exp(-dt*14))

## 走到了、或者让墙挡住好一会儿了，返回真
func _walk(w: Walker, to: Vector3, pace: float, dt: float, near := 0.12) -> bool:
	var d := Vector2(to.x-w.at.x,to.z-w.at.z)
	if d.length()<near:
		w.speed = 0
		return true
	var way := Vector3(d.x,0,d.y).normalized()
	# 前面有墙、有树就往边上绕一点
	var chest := to_global(w.at+Vector3.UP*0.9)
	for turn: float in [0.0,0.6,-0.6,1.2,-1.2]:
		var v := way.rotated(Vector3.UP,turn)
		if d.length()<1.0 or not _space().intersect_ray(PhysicsRayQueryParameters3D.create(chest,chest+v*0.9,1)):
			w.stuck = maxf(0,w.stuck-dt*0.5) if turn==0 else w.stuck+dt
			way = v
			break
		if turn==-1.2:
			w.stuck += dt*2
			w.speed = 0
			return w.stuck>8
	w.speed = pace
	w.at += way*minf(pace*dt,d.length())
	w.yaw = lerp_angle(w.yaw,atan2(-way.x,-way.z),1-exp(-dt*9))
	w.phase += dt*pace*2.9/w.actor.scale.y
	_step(w,dt)
	return w.stuck>12

func _face(w: Walker, to: Vector3, dt: float) -> void:
	w.speed = 0
	w.yaw = lerp_angle(w.yaw,atan2(w.at.x-to.x,w.at.z-to.z),1-exp(-dt*6))

func _show(w: Walker) -> void:
	w.actor.position = w.at
	w.actor.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-w.speed))

func _kneel(w: Walker) -> void:
	w.actor.position = Vector3.ZERO
	w.actor.squat(1.2)
	w.actor.position += w.at
	for i in 2: w.actor.reach(i,Vector3((i*2-1)*0.12,0.95,-0.5))

# ───────── 冒出一件事 ─────────
func _may() -> bool:
	if not world.in_city or event or not teams.is_empty() or talk.num!="": return false
	if player.baby or player.locked or player.held or player.flying or player.global_position.y>4: return false
	if hud.life_story and hud.life_story.active() and hud.life_story.years()<12: return false
	if world.city.station.cases.duty or world.city.firehouse.duty or world.city.at_work(): return false
	return not world.indoors(player.global_position)

## 在玩家附近的人行道上找块空地：[在哪, 朝向]，找不到是空的
func _find_place() -> Array:
	var look := player._yaw
	for k in 14:
		var turn := look+(k%7-3)*0.45+(PI if k>6 else 0.0)
		var p := flat(here())+Vector2(-sin(turn),-cos(turn))*(36.0+(k%4)*7)
		var q: Array = cars["110"].kerbs(p,1)
		if q.is_empty(): continue
		var e: int = q[0][0]
		var d: Vector2 = flow._direction(e)
		var right: Vector2 = flow.right(e)
		for side in [flow.net.widths[e>>1]*0.5+3.3,flow.net.widths[e>>1]*0.5+4.3]:
			var s: Vector2 = flow._start(e)+d*q[0][1]+right*side
			var at := Vector3(s.x,0,s.y)
			var gap := far(at,here())
			if gap<22 or gap>85: continue
			at.y = 0.4
			var y := _floor(at,2.2,3.0)
			if is_nan(y) or y<-0.1 or y>0.45: continue
			at.y = y
			var box := BoxShape3D.new()
			box.size = Vector3(2.6,1.3,1.9)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = box
			var yaw := atan2(-d.y,d.x)      # 横着的那面顺着马路
			query.transform = Transform3D(Basis(Vector3.UP,yaw),to_global(at)+Vector3.UP*0.95)
			query.collision_mask = 1 | DriveVehicle.CROWD_MASK
			if not _space().intersect_shape(query,1).is_empty(): continue
			return [at,yaw]
	return []

## 附近哪栋走得进去的楼着火。only 是 店铺、居民楼、写字楼 里的一种，不给就随便挑，找不到再换别的；都没有是空的
## 返回 {kind, what 烧什么, name, fire, top 门头, door 门外, stands 消防员站哪, exit, pin}，坐标都换成了村庄坐标
func _find_fire(only := "") -> Dictionary:
	var kinds := ["店铺","店铺","居民楼","写字楼"]
	kinds.shuffle()
	if only: kinds = [only]
	var tried := {}
	for kind: String in kinds:
		if tried.has(kind): continue
		tried[kind] = true
		var list: Array = call("_fires_"+kind)
		list.shuffle()
		list.sort_custom(func(a,b): return a.ahead and not b.ahead)   # 先挑眼前的
		for i in mini(list.size(),12):
			var q: Dictionary = list[i].make.call()
			q.kind = kind
			for k in ["top","door"]: q[k] += world._city_at
			q.fire.origin += world._city_at
			q.stands = q.stands.map(func(p: Vector3) -> Vector3: return p+world._city_at)
			q.exit = q.door if kind=="写字楼" else Vector3.INF
			if _served(q.door): return q
	return {}

const HOSE := 170.0           # 水带最多拉多远

# 从车旁边走到门口：直着没有墙挡就是空的，要绕就是一串弯；绕也过不去返回假
func _approach(from: Vector3, door: Vector3) -> Variant:
	var a := Vector3(from.x,1.3,from.z)
	var b := Vector3(door.x,1.3,door.z)
	if far(a,b)<42 and _space().intersect_ray(PhysicsRayQueryParameters3D.create(to_global(a),to_global(b),1)).is_empty(): return PackedVector3Array()
	var base := flat(world._city_at)
	var r := PackedVector3Array()
	var long := 0.0
	var last := flat(from)
	for q: Vector2 in world.city.tenants.footpath(flat(from)-base,flat(door)-base):
		long += last.distance_to(q+base)
		last = q+base
		r.append(Vector3(last.x,0.1,last.y))
	return r if r and long<HOSE else false

# 消防车停得到跟前，人走得过去
func _served(door: Vector3) -> bool:
	for q in cars["119"].kerbs(flat(door),1):
		var e: int = q[0]
		var s: Vector2 = flow._start(e)+flow._direction(e)*q[1]+flow.right(e)*(flow.net.widths[e>>1]*0.5+0.5)
		var from := Vector3(s.x,1.3,s.y)
		if far(from,door)<HOSE and _approach(from,door) is PackedVector3Array: return true
	return false

func _candidate(list: Array, door: Vector3, make: Callable) -> void:
	var gap := far(door+world._city_at,here())
	if gap<18 or gap>60: return
	var to := door+world._city_at-here()
	list.append({ahead=Vector2(to.x,to.z).dot(Vector2(-sin(player._yaw),-cos(player._yaw)))>gap*0.4,make=make})

func _fires_店铺() -> Array:
	var list := []
	var shops = world.city._details.interiors
	for cell in world.city._details.live.values():
		if not cell or not cell.has_meta("bays"): continue
		for b in cell.get_meta("bays"):
			if shops.business(b.seed_id,b.index,shops.hour) and (b.face.affine_inverse()*(here()-world._city_at)).z>2:
				_candidate(list,b.face*Vector3(b.door,0,1.6),_shop_fire.bind(b))
	return list

func _shop_fire(b: Dictionary) -> Dictionary:
	return world.city._details.interiors.blaze(b.face,b.door,b.layout).merged({what="货堆",name=b.title,pin=b.key})

func _fires_居民楼() -> Array:
	var list := []
	for b in Folk.around(world.city,flat(here()-world._city_at),75.0,"homes"):
		if not world.city.has_box(b.at) and world.city.tenants.house.get("b",{}).get("at",Vector2.INF)!=b.at: continue   # 出生的家占着
		for col in b.units:
			var p := Folk.doorstep(b,col)
			_candidate(list,Vector3(p.x,0,p.y),_home_fire.bind(b,col))
	return list

func _home_fire(b: Dictionary, col: int) -> Dictionary:
	return world.city.tenants.stairwell(b,col).merged({what="电动车",name="居民楼",pin={what="楼道",at=b.at,col=col}})

func _fires_写字楼() -> Array:
	var list := []
	for t in Folk.around(world.city,flat(here()-world._city_at),90.0,"towers"):
		var p := Folk.lobby_step(t)
		_candidate(list,Vector3(p.x,0,p.y),_tower_fire.bind(t))
	return list

func _tower_fire(t: Dictionary) -> Dictionary:
	return world.city.tenants.foyer(t).merged({what="沙发",name=Folk.tower_name(world.city,t),pin={what="大堂",at=t.at,col=-1}})

## 路边的事和路上的事挑的地方不一样，一类放不下就换另一类
func _crop_up() -> bool:
	var groups := [["晕倒","着火","打架"],["剐蹭","抛锚","灯坏"]]
	groups.shuffle()
	for kinds: Array in groups:
		kinds.shuffle()      # 附近没有能着火的楼，就换同类里别的事
		if kinds.any(func(k: String) -> bool: return happen(k)): return true
	return false

## 让附近出一件事。place 不给就自己找地方：着火是 _find_fire 那样的字典，别的是 [在哪, 朝向]。出不来返回假
func happen(kind: String, place = null) -> bool:
	_clear_event()
	if kind in Road.KINDS: return road.start(kind)
	if not place: place = _find_fire() if kind=="着火" else _find_place()
	if place.is_empty(): return false
	var v := Event.new()
	v.kind = kind
	event = v
	if kind=="着火":
		v.place = place
		v.at = place.fire.origin
		var way: Vector3 = place.door-place.top
		v.yaw = atan2(way.x,way.z)          # +Z 朝楼外
	else:
		v.at = place[0]
		v.yaw = place[1]
	match kind:
		"晕倒":
			var w := _person("病人",v.at,_patient_words,_patient_use)
			w.yaw = v.yaw+PI/2
			w.spot.get_child(0).shape.size = Vector3(0.9,1.9,0.9)
			v.folk["病人"] = w
			_lie(w,0.0)
		"着火":
			v.fire = Fire.new()
			add_child(v.fire)
			v.fire.transform = place.fire
			v.fire.build(place.what)
			var turn: Basis = place.fire.basis.inverse()
			v.fire.enclose(place.fire.affine_inverse()*place.top,turn*(Basis(Vector3.UP,v.yaw)*Vector3.BACK))
			v.fire.ignite()
			_pin(place)
			# 里头的人跑出来，站在门边上喊
			var who: String = {"店铺":"店员","居民楼":"住户","写字楼":"保安"}[place.kind]
			var w := _person(who,_aside(v),func() -> String: return "" if v.over else "问问里头怎么了",_escaped_use.bind(who))
			w.yaw = v.yaw
			v.folk["跑出来的"] = w
			world.city.firehouse.others.append(v.fire)
		"打架":
			var side := Basis(Vector3.UP,v.yaw)*Vector3(0.48,0,0)
			v.folk["甲"] = _person("甲",v.at-side,func() -> String: return "" if v.over else "劝劝他们",_fighter_use.bind("甲"))
			v.folk["乙"] = _person("乙",v.at+side,func() -> String: return "" if v.over else "劝劝他们",_fighter_use.bind("乙"))
	return true

# 哪家店、哪栋楼着着火：叫它一直开着
func _pin(place: Dictionary) -> void:
	var on := not place.is_empty()
	world.city._details.interiors.ignite("急事",place.pin if on and place.kind=="店铺" else Vector3.INF)
	world.city.tenants.ignite("急事",place.pin if on and place.kind!="店铺" else {})

# 门外一侧空着的地方，别挡消防员的路
func _aside(v: Event) -> Vector3:
	var side := Basis(Vector3.UP,v.yaw)
	for q: Vector3 in [Vector3(2.4,0,1.2),Vector3(-2.4,0,1.2),Vector3(3.4,0,1.8),Vector3(-3.4,0,1.8)]:
		var p: Vector3 = v.place.door+side*q
		var shape := CapsuleShape3D.new()
		shape.radius = 0.35
		shape.height = 1.5
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis.IDENTITY,to_global(p+Vector3.UP*1.1))
		query.collision_mask = 1 | DriveVehicle.CROWD_MASK
		if _space().intersect_shape(query,1).is_empty(): return p
	return v.place.door+side*Vector3(1.4,0,1.6)

func _escaped_use(who: String) -> void:
	var v := event
	if not v or v.over: return
	var what: String = {"店员":"堆在地上的货烧着了，店里人都出来了","住户":"楼道里充电的电动车烧起来了，我刚跑下来","保安":"大堂的沙发着了，里头的人都疏散了"}[who]
	say("%s：%s。%s"%[who,what,"消防车在路上了" if v.called else "快打 119！"])

func _clear_event() -> void:
	if not event: return
	if event.place: _pin({})
	for w: Walker in event.folk.values(): w.actor.queue_free()
	road.clear(event)
	if event.fire:
		world.city.firehouse.others.erase(event.fire)
		event.fire.queue_free()
	event = null

# 仰面躺着：头朝身后，胸口按下去多少
func _lie(w: Walker, dip: float, lift := 0.13) -> void:
	var a := w.actor
	a.pose(0,0,0,false,false)
	a.body.transform = Transform3D.IDENTITY
	for i in 2: a.reach(i,Vector3((i*2-1)*0.27,0.72,0.02))
	a.expression(0)
	a.basis = Basis(Vector3.UP,w.yaw)*Basis(Vector3.RIGHT,PI/2)*Basis.from_scale(Vector3.ONE*a.look.height)
	a.position = w.at+Vector3.UP*(lift-dip*0.035)-Basis(Vector3.UP,w.yaw)*Vector3(0,0,0.85)

func _chest(w: Walker) -> Vector3: return w.at+Basis(Vector3.UP,w.yaw)*Vector3(0,0.24,0.35)

func _patient_words() -> String:
	if not event or event.over: return ""
	if not event.asked: return "拍拍他，喊两声"
	if teams.has("120") and teams["120"].stage in ["看病","抬"]: return "医生在忙，让一让"
	return "按压胸口，跟着数" if talk.taught else "他没有反应"

func _patient_use() -> void:
	var v := event
	if not v or v.over: return
	if not v.asked:
		v.asked = true
		say("喊了几声没反应！按 Y 拿手机打 120" if not v.called else "喊了几声没反应，救护车在路上了")
		return
	if not talk.taught:
		say("先打 120，接线员会教你怎么救" if not v.called else "守在他旁边，等救护车")
		return
	if teams.has("120") and teams["120"].stage in ["看病","抬"]: return
	var now := v.age
	var gap := now-v.pressed
	v.pressed = now
	v.dip = 1.0
	v.count += 1
	if gap>0.35 and gap<0.85: v.good += 1
	if v.count%10==0:
		if gap<=0.35: say("太快了，等胸口弹回来再按",2)
		elif gap>=0.85 and gap<4: say("再快一点，一秒两下",2)
		else: say("%d 下了，节奏很好，别停"%v.count,2)

func _fighter_use(who: String) -> void:
	var v := event
	if not v or v.over or teams.has("110") and teams["110"].stage!="路上": return
	v.tried += 1
	say({"甲":["穿卫衣的：你别管，他先骂的我！","穿卫衣的：让开，没你的事！"],"乙":["五金店老板：他撞翻我的货还想走！","五金店老板：今天谁劝都没用！"]}[who][v.tried%2]+("　劝不住，打 110 吧" if v.tried>1 and not v.called else ""))

# ───────── 接到电话 ─────────
## 离这儿最近的那件事，看得见才算
func nearby() -> Event:
	return event if event and not event.over and far(event.at,here())<80 else null

## 该哪边管：打错了号码，接线员替你转
func proper(num: String) -> String:
	var v := nearby()
	return OWNER[v.kind] if v else num

func where_words() -> String:
	var spot: String = hud._sample_zone
	if spot=="": spot = "枕川市区" if world.in_city else "星兜沟"
	return spot

## 派一队过去。返回 [派没派, 接线员怎么说]
func report(num: String, what: String) -> Array:
	if teams.has(num):
		if teams[num].stage!="收队": return [true,"%s已经在路上了，请原地等一等"%COMING[num]]
		_dismiss(num)
	var v := nearby()
	if v and OWNER[v.kind]!=num: v = null
	var at: Vector3 = here() if not v else v.place.door if v.place else v.at
	if not world.in_city: return [false,"您在城外，最近的队在枕川，隔着五十多公里赶不过来。先找身边的人帮忙，进了城再打"]
	if not cars[num].send(num,flat(at),road.beside(v)): return [false,"您那儿车开不进去，请走到大马路边再打过来"]
	var m := Team.new()
	m.num = num
	m.what = what
	m.car = cars[num]
	m.event = v
	m.at = at
	teams[num] = m
	if v: v.called = true
	return [true,"%s出发了，大约 %d 秒到，请保持电话畅通"%[COMING[num],ceili(m.car.left()/13.0/5)*5+5]]

func _dismiss(num: String) -> void:
	var m: Team = teams.get(num)
	if not m: return
	if m.riding: _alight(m)
	_strip(m)
	m.car._drop()
	teams.erase(num)

# 收起人和手里的东西，车还开着
func _strip(m: Team) -> void:
	if num_gun(m): world.city.firehouse._put_away("灭火器还给消防员了")
	if is_instance_valid(m.handle): world.city.firehouse._handles.erase(m.handle)
	for w in m.crew: if is_instance_valid(w.actor): w.actor.queue_free()
	for n in m.spots: if is_instance_valid(n): n.queue_free()
	for n in m.hoses: if is_instance_valid(n): n.queue_free()
	if is_instance_valid(m.bed): m.bed.queue_free()
	m.crew.clear()
	m.spots.clear()
	m.hoses.clear()
	m.bed = null
	m.handle = null

func num_gun(m: Team) -> bool: return m.num=="119" and is_instance_valid(m.handle) and world.city.firehouse.gun.kind=="灭火器"

# 车身坐标 -> 村庄坐标。ride 就摆在村庄坐标里
func _by(m: Team, v: Vector3) -> Vector3: return m.car.ride.transform*v

func _spot_on(m: Team, at: Vector3, size: Vector3, words: Callable, act: Callable) -> void:
	var s := Spot.make(m.car.ride,at,size,"",act)
	s.words = words
	m.spots.append(s)

func _lead_words(m: Team) -> String:
	if m.num=="122" and m.stage!="找人": return road.lead_words(m)
	if m.told or m.stage not in ["问","找人"]: return ""
	match m.num:
		"122": return "跟交警说说情况"
		"110": return "跟民警说说你看见的" if m.event else "跟民警说说情况"
		"119": return "跟消防员说说情况"
	return "跟医生说说哪儿不舒服"

func _get_out(m: Team) -> void:
	var half: float = m.car.ride.half
	var wide: float = m.car.ride.wide
	for i in 2:
		var at := _by(m,Vector3(wide+0.7,0.1,[-0.2,1.1][i]) if m.num!="120" else Vector3([-0.6,0.6][i],0.1,half+0.9))
		var w := _person(m.num+["甲","乙"][i],at,(func() -> String: return _lead_words(m)) if i==0 else (func() -> String: return ""),(func() -> void: _tell(m)) if i==0 else Callable())
		w.yaw = m.car.ride.rotation.y
		m.crew.append(w)
	if m.num=="120":
		m.bed = MeshInstance3D.new()
		m.bed.mesh = Ambulance.bed()
		add_child(m.bed)
		m.bed_at = _by(m,Vector3(0,0.05,half+1.9))
		m.bed_yaw = m.car.ride.rotation.y
		var s := Spot.make(m.bed,Vector3(0,0.2,0),Vector3(0.9,1.0,2.2),"",func() -> void:
			if m.stage=="推回": m.helping = not m.helping
			if m.helping: say("你扶住担架一边，跟着往车上推",2.5))
		s.words = func() -> String: return "" if m.stage!="推回" else "松开手" if m.helping else "搭把手推担架"
		_spot_on(m,Vector3(0,0.4,half),Vector3(1.9,2.0,0.7),func() -> String:
			return "" if m.stage!="等人" or m.riding else "上救护车" if m.mine else "跟车去医院",func() -> void: _board(m))
	elif m.num=="119":
		m.handle = world.city.firehouse._handle(m.car.ride,Vector3(wide,0.9,1.2),Vector3(0.5,1.3,1.6),world.city.firehouse._bottle_words,world.city.firehouse._bottle)
		m.spots.append(m.handle)

# ───────── 每队怎么走 ─────────
func _tick_team(m: Team, dt: float) -> void:
	m.t += dt
	var v := m.event
	if v and (v!=event): v = null
	var lead: Walker = m.crew[0] if m.crew else null
	var mate: Walker = m.crew[1] if m.crew.size()>1 else null
	var me := here()
	match m.stage:
		"路上":
			if m.car.arrived:
				m.car.car.siren = false
				_get_out(m)
				if m.event and not v: m.event = null
				_go(m,"过去" if v and not v.over else "找人")
			elif m.t>150: _dismiss(m.num)
			return
		"过去":
			if not v or v.over and m.num!="119":
				_go(m,"找人")
				return
			call("_reach_"+OWNER[v.kind],m,v,lead,mate,dt)
		"看病": _treat(m,v,lead,mate,dt)
		"抬","推回": _carry_bed(m,v,lead,mate,dt)
		"等人":
			if m.riding or m.t>(45.0 if m.mine else 14.0): _set_off(m)
		"扑火": _hose_down(m,v,lead,mate,dt)
		"问": _question(m,v,lead,mate,dt)
		"带走": _take_away(m,v,lead,mate,dt)
		"勘查","推车","指挥": road.work(m,v,lead,mate,dt)
		"找人": _seek(m,lead,mate,dt,me)
		"上车":
			var home := true
			for i in m.crew.size():
				var w := m.crew[i]
				if not w.actor.visible: continue
				if m.exit!=Vector3.INF and not w.has_meta("出来了"):
					if _walk(w,m.exit,2.6,dt,0.6): w.set_meta("出来了",true)
					home = false
					continue
				if m.path:   # 原路走回去
					var back := m.path.duplicate()
					back.reverse()
					if not _follow(w,back,"走回",4.4,dt):
						home = false
						continue
				if _walk(w,_by(m,Vector3(m.car.ride.wide+0.5,0,[-0.3,1.0][i])),2.6,dt,0.5): w.actor.hide()
				else: home = false
			if m.bed and is_instance_valid(m.bed) and not m.loaded:
				m.bed_at = m.bed_at.move_toward(_by(m,Vector3(0,0.05,m.car.ride.half+1.2)),dt*2)
			if home or m.t>25+m.long/3: _set_off(m)
		"收队":
			if m.riding:
				if m.car.arrived and not m.told:
					m.told = true
					say("到医院了，按 E 下车",5)
			elif far(m.car.ride.position,me)>AWAY or m.car.arrived and m.t>12: _dismiss(m.num)
			return
	if m.bed and not m.loaded:
		m.bed.position = m.bed_at
		m.bed.rotation.y = m.bed_yaw
	if m.num=="120": m.car.car.doors(move_toward(m.car.car.open,1.0 if m.stage!="收队" else 0.0,dt*1.4))
	for w in m.crew:
		if not w.actor.visible or w.has_meta("车上"): continue
		_show(w)
		if m.stage=="看病" and w.speed==0 and w==lead: _kneel(w)
		if m.num=="122": road.gesture(m,w,w==lead)
		w.spot.collision_layer = 2 if w==lead and _lead_words(m)!="" else 0

func _go(m: Team, stage: String) -> void:
	m.stage = stage
	m.t = 0
	for w in m.crew: w.stuck = 0

# 报的地方没有事：带头的来找你问
func _seek(m: Team, lead: Walker, mate: Walker, dt: float, me: Vector3) -> void:
	if player.riding or far(me,m.at)>70 or absf(me.y-lead.at.y)>3 or m.t>60:
		say("%s没找着报警的人，收队了"%NAMES[m.num])
		_prank(m,"")
		return
	var gap := far(lead.at,me)
	if gap>2.0:
		if _walk(lead,me,2.8 if gap>6 else 1.6,dt): m.t += dt*4
	else:
		_face(lead,me,dt)
		if not lead.has_meta("问过"):
			lead.set_meta("问过",true)
			say({"110":"民警：是你报的警？说说怎么回事","119":"消防员：是你打的 119？哪儿着火了？","120":"医生：是你叫的救护车？哪儿不舒服？","122":"交警：是你打的 122？哪儿出事故了？"}[m.num])
	if far(mate.at,lead.at)>1.6: _walk(mate,lead.at,2.8,dt)
	else: _face(mate,me,dt)

## 对着带头的按 E
func _tell(m: Team) -> void:
	if m.told: return
	var d := player.life.data
	if m.stage=="问":
		m.told = true
		say("民警：情况清楚了，谢谢你作证")
		return
	if m.num=="122" and m.stage!="找人":
		road.tell(m)
		return
	if m.stage!="找人": return
	m.told = true
	if m.num=="122" and road.rescue(m): return
	match [m.num,m.what]:
		["110","丢了"]:
			say("民警：记下了，找着了通知你。也去派出所失物招领看看，那儿每天都有人送东西来",6)
			_go(m,"上车")
			return
	if m.num=="120" and (Care.symptom(d)!="" and d.needs[0]<85 or d.get("story",{}).get("injury","")!=""):
		m.mine = true
		player.life.change(0,15)
		say("医生：%s，先给你处理一下，得去医院看看。从车后头上来"%Care.symptom(d),6)
		m.t = 0
		m.stage = "等人"
		return
	if m.event: # 事情已经自己了了
		say("%s：没事了就好，谢谢你打电话"%NAMES[m.num])
		_go(m,"上车")
		return
	_prank(m,{"110":"民警：这儿什么事也没有","119":"消防员：哪儿都没着火","120":"医生：血压心跳都正常，也没有别的病人","122":"交警：路上好好的，没有事故"}[m.num])

# 白跑一趟
func _prank(m: Team, words: String) -> void:
	_go(m,"上车")
	if m.event or m.what=="丢了": return
	pranks += 1
	if words=="": return
	var d := player.life.data
	if pranks<3: say(words+"。%s要留给真有急事的人，下回别这样了"%m.num,6)
	else:
		var fine := mini(FINE,d.cash) if d.enabled else 0
		d.cash -= fine
		say(words+"。这是第 %d 回了，谎报%s"%[pranks,"，罚款 ¥%d"%fine if fine else "是违法的"],6)

func _set_off(m: Team) -> void:
	var to: Vector2 = m.car.base(m.num)
	if m.riding: hud.atlas.navigate(hud.atlas.places.get("附属医院",to),"附属医院")
	var loud := m.num=="120" and (m.loaded or m.mine and m.riding)
	if m.loaded and event==m.event and event: event.over = true
	if m.num=="119" and num_gun(m): world.city.firehouse._put_away("灭火器还给消防员了")
	if is_instance_valid(m.handle):
		world.city.firehouse._handles.erase(m.handle)
		m.handle.queue_free()
		m.handle = null
	for w in m.crew: if not w.has_meta("车上"): w.actor.hide()
	if m.bed and not m.loaded: m.bed.hide()
	if m.num=="120": m.car.car.doors(0)
	m.told = false
	_go(m,"收队")
	if not m.car.onward(to,loud):   # 附近的路不通，走远了再收
		if m.riding: _alight(m)
		m.car.state = "等"
		m.car.arrived = false

# ───────── 120 ─────────
func _reach_120(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	var w: Walker = v.folk["病人"]
	var side := Basis(Vector3.UP,w.yaw)*Vector3(0.75,0,0.35)
	if far(w.at+side,lead.at)>far(w.at-side*Vector3(1,1,1),lead.at): side = Basis(Vector3.UP,w.yaw)*Vector3(-0.75,0,0.35)
	var a := _walk(lead,w.at+side,3.6,dt)
	var stop := w.at-side.normalized()*1.15
	var b := _push(m,mate,stop,2.4,dt,w.yaw+PI)
	if a: _face(lead,_chest(w),dt)
	if a and b or m.t>30:
		_go(m,"看病")
		say("医生：我们来了，让我看看"+("。你按得很到位，接着交给我们" if v.good>=20 else "。你一直按着，做得对" if v.count>=10 else ""))

# 推着担架走：人在后头，床在身前
func _push(m: Team, w: Walker, to: Vector3, pace: float, dt: float, end_yaw: float) -> bool:
	if far(m.bed_at,to)<0.25:
		m.bed_yaw = lerp_angle(m.bed_yaw,end_yaw,1-exp(-dt*4))
		m.bed_at = m.bed_at.lerp(Vector3(to.x,m.bed_at.y,to.z),1-exp(-dt*5))
		w.speed = 0
		return absf(angle_difference(m.bed_yaw,end_yaw))<0.08
	var d := Vector3(to.x-m.bed_at.x,0,to.z-m.bed_at.z).normalized()
	m.bed_yaw = lerp_angle(m.bed_yaw,atan2(-d.x,-d.z),1-exp(-dt*4))
	m.bed_at += d*minf(pace*dt,far(m.bed_at,to))
	var y := _floor(m.bed_at,0.9,1.8)
	if not is_nan(y): m.bed_at.y = lerpf(m.bed_at.y,y,1-exp(-dt*12))
	w.at = m.bed_at+Basis(Vector3.UP,m.bed_yaw)*Vector3(0,0,1.45)
	w.yaw = m.bed_yaw
	w.speed = pace
	w.phase += dt*pace*2.9/w.actor.scale.y
	_step(w,dt)
	return false

func _treat(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if not v:
		_go(m,"上车")
		return
	var w: Walker = v.folk["病人"]
	_face(lead,_chest(w),dt)
	mate.speed = 0
	if m.t>6.5:
		_go(m,"抬")
		player.life.change(5,8)
		say("医生：有心跳了！"+("多亏你一直按着。" if v.good>=20 else "")+"上担架，送医院")

func _carry_bed(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if not v:
		_go(m,"上车")
		return
	var w: Walker = v.folk["病人"]
	if m.stage=="抬":   # 从地上抬到担架上
		var k := smoothstep(0,1,m.t/2.2)
		var from := v.at+Vector3.UP*0.13
		var to := m.bed_at+Vector3.UP*0.76
		w.yaw = lerp_angle(w.yaw,m.bed_yaw+PI,1-exp(-dt*3))
		w.at = from.lerp(to,k)+Vector3.UP*0.25*sin(k*PI)
		_lie(w,0,0)
		if k>=1: _go(m,"推回")
		return
	if m.helping and far(here(),m.bed_at)>3.2: m.helping = false
	var rear := _by(m,Vector3(0,0.05,m.car.ride.half+1.15))
	var pace := 2.3 if m.helping else 1.25
	var done := _push(m,mate,rear,pace,dt,m.car.ride.rotation.y)
	w.at = m.bed_at+Vector3.UP*0.76
	w.yaw = m.bed_yaw+PI
	_lie(w,0,0)
	var beside := m.bed_at+Basis(Vector3.UP,m.bed_yaw)*Vector3(-0.85,0,0)
	if far(lead.at,beside)>0.3: _walk(lead,beside,pace*1.5,dt)
	else: lead.yaw = m.bed_yaw
	if not done and m.t<60: return
	# 装车：床、病人都挂到车上，医生护士坐好
	m.loaded = true
	m.helping = false
	var ride: Node3D = m.car.ride
	m.bed.reparent(ride,false)
	m.bed.transform = Transform3D(Basis.IDENTITY,Ambulance.BED)
	w.actor.reparent(ride,false)
	w.yaw = PI
	w.at = Ambulance.BED+Vector3.UP*0.76
	_lie(w,0,0)
	w.spot.collision_layer = 0
	m.spots.append(w.actor)
	v.folk.erase("病人")
	v.over = true
	for q in [[lead,Vector3(0.62,Ambulance.FLOOR+0.46,0.3),PI/2],[mate,Vector3(-0.45,0.95,-1.45),0.0]]:
		var a: Node3D = q[0].actor
		a.reparent(ride,false)
		a.position = q[1]-Vector3.UP*0.83*a.scale.y
		a.sit(q[2])
		q[0].set_meta("车上",true)
		q[0].spot.collision_layer = 0
	_go(m,"等人")
	say("医生：能跟车的上来一个，马上就走")

func _board(m: Team) -> void:
	if m.stage!="等人" or m.riding or player.riding or player.locked or player.held: return
	m.riding = true
	m.car.sit(Ambulance.SEAT+Vector3.UP*0.66)
	player.look_to(m.car.ride.rotation.y+0.5,-0.05)
	hud._help(10)
	say("坐稳了，去附属医院。想下车随时按 E",5)

func _alight(m: Team) -> void:
	m.riding = false
	var ride: Node3D = m.car.ride
	var door := _by(m,Vector3(m.car.ride.wide+0.8,0.25,1.6))
	var y := _floor(door,1.6,3.0)
	if not is_nan(y): door.y = y+0.05
	m.car.stand(door-world.origin())
	ride.reset_physics_interpolation()

func _aboard() -> Team:
	for m: Team in teams.values(): if m.riding: return m
	return null

## 坐在救护车里时按 E：到了就下，没到就靠边停
func _get_off(m: Team) -> void:
	var ride_done: bool = m.car.arrived
	if m.car.state=="走" and not ride_done:
		m.car._halt = not m.car._halt
		say("医生：好，前面靠边" if m.car._halt else "不下了，接着走",3)
		return
	_alight(m)
	m.t = 0
	if not ride_done:
		m.car.resume()
		return
	if hud.atlas.destination=="附属医院": hud.atlas.clear()
	if m.mine:
		var d := player.life.data
		var age: float = hud.life_story.years() if hud.life_story and hud.life_story.active() else 30.0
		var words := "" if not d.get("visit",{}).is_empty() else Care.visit(d,age,"挂号",world.day_night.date)
		say("到急诊门口了。"+(words if words else "请进去就诊"),6)
	else:
		player.life.change(5,10)
		say("病人推进急诊了。医生：送来得及时，人救回来了，谢谢你",6)

# ───────── 119 ─────────
func _reach_119(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if m.t<0.1: say("消防员：往后退！车侧面有灭火器，想帮忙就拿一瓶")
	if m.t<0.1:
		m.exit = v.place.exit
		var way = _approach(lead.at,v.place.door)
		m.path = way if way is PackedVector3Array else PackedVector3Array()
		if m.path: m.path.insert(0,lead.at)   # 两个人从同一处出发，后头的跟着走
		m.long = 0
		for i in range(1,m.path.size()): m.long += far(m.path[i-1],m.path[i])
	var ready_ := 0
	for i in 2:
		var w := m.crew[i]
		if not w.has_meta("到门口"):     # 先到门外，再站到浇得着火的地方
			if _follow(w,m.path,"走到",4.4,dt) and _walk(w,v.place.door,3.6,dt,0.9): w.set_meta("到门口",true)
		elif _walk(w,v.place.stands[i],2.4,dt,0.2): ready_ += 1
	if ready_==2 or m.t>30+m.long/3:
		for i in 2: m.hoses.append(_make_hose(m.long))
		_go(m,"扑火")

# 顺着一串弯走，走完返回真。title 是记走到第几个的地方
func _follow(w: Walker, path: PackedVector3Array, title: String, pace: float, dt: float) -> bool:
	var i: int = w.get_meta(title,0)
	if i>=path.size(): return true
	if w.stuck>2.5:   # 让灯杆、停着的车卡住了：路是通的，挤过去
		w.at += (path[i]-w.at).limit_length(1)*Vector3(1,0,1)*minf(1,dt*3)
		_step(w,dt)
	if _walk(w,path[i],pace,dt,0.8):
		w.stuck = 0
		w.set_meta(title,i+1)
	return false

func _make_hose(long: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = world.city.firehouse.gun._hose_mesh()
	mm.instance_count = 16+int(long)
	var line := MultiMeshInstance3D.new()
	line.name = "水带"
	line.multimesh = mm
	n.add_child(line)
	var tip := MeshInstance3D.new()
	tip.name = "枪"
	tip.mesh = world.city.firehouse.gun._nozzle["水带"].mesh
	n.add_child(tip)
	var jet := Fire.puff(Color(0.86,0.93,1.0,0.75),180,0.5,0.2,1.0)
	jet.name = "水"
	jet.direction = Vector3.FORWARD
	jet.spread = 2.5
	jet.initial_velocity_min = 11.0
	jet.initial_velocity_max = 13.0
	jet.gravity = Vector3(0,-5,0)
	jet.emission_sphere_radius = 0.03
	jet.position.z = -0.46
	jet.local_coords = false
	tip.add_child(jet)
	return n

func _hose_down(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if not v or not v.fire or v.fire.out:
		for n in m.hoses: n.queue_free()
		m.hoses.clear()
		if v:
			v.over = true
			player.life.change(5,8)
			say("消防员：火灭了，没烧着人。幸亏你打得早" if m.t>3 else "消防员：已经灭了？干得好，我们再看看有没有余火")
		_go(m,"上车")
		return
	m.due += dt
	for i in 2:
		var w := m.crew[i]
		_face(w,v.at,dt)
		# 挑烧得最旺的那团浇
		var best = null
		for c in v.fire.cells: if c.heat>0 and (best==null or c.heat*(1.0+0.3*((v.fire.cells.find(c)+i)%2))>best.heat): best = c
		if best==null: continue
		var goal: Vector3 = v.fire.transform*(best.at+Vector3.UP*0.3)
		var hand := w.at+Basis(Vector3.UP,w.yaw)*Vector3(0.05,1.08,-0.42)
		var n := m.hoses[i]
		var tip: Node3D = n.get_node("枪")
		tip.position = hand
		var aim := goal+Vector3.UP*0.35-hand
		tip.basis = Basis.looking_at(aim.normalized())
		tip.get_node("水").emitting = true
		if m.path.is_empty() or m.due>=0.1: _lay(n.get_node("水带"),_by(m,Vector3((i*2-1)*0.3,1.25,m.car.ride.half)),hand+tip.basis.z*0.16,m.path)
		if m.due>=0.1: v.fire.splash(to_global(goal+Vector3.UP*0.4),to_global(goal-Vector3.UP*0.4),0.018)
	if m.due>=0.1: m.due = 0

# 水带从车尾垂到地上，再到手里
func _lay(line: MultiMeshInstance3D, a: Vector3, b: Vector3, path := PackedVector3Array()) -> void:
	if path:
		_lay_along(line,a,b,path)
		return
	var last := a
	var count := line.multimesh.instance_count
	var ground := b.y-1.03
	for i in count:
		var k := float(i+1)/count
		var p := a.lerp(b,k)
		p.y = maxf(ground,lerpf(a.y,ground,smoothstep(0,0.18,k)) if k<0.5 else lerpf(ground,b.y,smoothstep(0.8,1,k)))
		p += Vector3(b.z-a.z,0,a.x-b.x).normalized()*sin(k*TAU)*0.5*(1-absf(2*k-1))
		if i==count-1: p = b
		var d := p-last
		if d.length()<0.001: d = Vector3.UP*0.001
		line.multimesh.set_instance_transform(i,Transform3D(Basis(Quaternion(Vector3.UP,d.normalized()) if d.normalized().y>-0.999 else Quaternion(Vector3.RIGHT,PI)).scaled_local(Vector3(1,d.length()+0.03,1)),(last+p)/2))
		last = p

# 路远要拐弯的：贴着地沿走过的路铺，两头垂下来、提起来
func _lay_along(line: MultiMeshInstance3D, a: Vector3, b: Vector3, path: PackedVector3Array) -> void:
	var ground := b.y-1.03
	var pts := PackedVector3Array([a,Vector3(a.x,ground,a.z).lerp(Vector3(path[0].x,ground,path[0].z),minf(1,1.2/maxf(1.2,far(a,path[0]))))])
	for q in path: pts.append(Vector3(q.x,ground,q.z))
	var back := (Vector3(path[-1].x,b.y,path[-1].z)-b).limit_length(0.9)
	pts.append(Vector3(b.x+back.x,ground,b.z+back.z))
	pts.append(b)
	var total := 0.0
	for i in range(1,pts.size()): total += pts[i-1].distance_to(pts[i])
	var count := line.multimesh.instance_count
	var last := a
	var i := 1
	var gone := 0.0      # 走过的整段有多长
	for n in count:
		var want := total*(n+1)/count
		while i<pts.size()-1 and gone+pts[i-1].distance_to(pts[i])<want:
			gone += pts[i-1].distance_to(pts[i])
			i += 1
		var p := pts[i-1].move_toward(pts[i],want-gone)
		var d := p-last
		if d.length()<0.001: d = Vector3.UP*0.001
		var up := d.normalized()
		line.multimesh.set_instance_transform(n,Transform3D(Basis(Quaternion(Vector3.UP,up) if up.y>-0.999 else Quaternion(Vector3.RIGHT,PI)).scaled_local(Vector3(1,d.length()+0.05,1)),(last+p)/2))
		last = p

# ───────── 122 ─────────
func _reach_122(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void: road.reach(m,v,lead,mate,dt)

# ───────── 110 ─────────
func _reach_110(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	var out := Vector3(lead.at.x-v.at.x,0,lead.at.z-v.at.z)
	var front := Basis(Vector3.UP,v.yaw)*Vector3(0,0,0.85)
	if front.dot(out)<0: front = -front
	var a := _walk(lead,v.at+front,3.8,dt,0.25)
	var b := _walk(mate,v.at+front*1.1+Basis(Vector3.UP,v.yaw)*Vector3(1.3,0,0),3.6,dt,0.25)
	if a and b or m.t>25:
		say("民警：都住手！分开站好。旁边那位，你看见怎么回事了？",6)
		_go(m,"问")

func _question(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if not v:
		_go(m,"上车")
		return
	var side := Basis(Vector3.UP,v.yaw)*Vector3(1.15,0,0)
	for q in [["甲",-side],["乙",side]]:
		var w: Walker = v.folk[q[0]]
		if not _walk(w,v.at+q[1],1.2,dt,0.15): continue
		_face(w,lead.at,dt)
	_face(mate,v.folk["乙"].at,dt)
	_face(lead,here() if far(here(),lead.at)<6 else v.folk["甲"].at,dt)
	if m.told and m.t<20: m.t = 20    # 说完了，几秒后带人走
	if m.t>24:
		if not m.told: say("民警：那就回所里慢慢说")
		else: player.life.change(5,8)
		v.over = true
		_go(m,"带走")

func _take_away(m: Team, v: Event, lead: Walker, mate: Walker, dt: float) -> void:
	if not v:
		_go(m,"上车")
		return
	var a: Walker = v.folk["甲"]
	var b: Walker = v.folk["乙"]
	_walk(b,v.at+Basis(Vector3.UP,v.yaw)*Vector3(60,0,0),1.3,dt)
	var door := _by(m,Vector3(m.car.ride.wide+0.6,0,0.9))
	_walk(lead,a.at+(lead.at-a.at).normalized()*0.9,1.7,dt,0.2)
	if far(mate.at,door)>1.8: _walk(mate,door+(mate.at-door).normalized()*1.6,1.9,dt,0.3)
	if (_walk(a,door,1.5,dt,0.35) or m.t>35) and v.folk.has("甲"):
		a.spot.collision_layer = 0
		v.folk.erase("甲")
		m.car.car.carry(a.actor)
		m.spots.append(a.actor)
		say("民警：人我们带走了，谢谢配合")
		_go(m,"上车")

# ───────── 每一步 ─────────
func _tick_event(dt: float) -> void:
	var v := event
	v.age += dt
	var gap := far(v.at,here())
	if not v.seen and gap<45:
		v.seen = true
		if v.place or SEEN[v.kind]: say(SEEN[v.kind] if not v.place else "前面的%s着火了，门口直冒烟"%({"店铺":"「%s」","居民楼":"%s楼道","写字楼":"%s大堂"}[v.place.kind]%v.place.name),5)
	match v.kind:
		"晕倒":
			if v.folk.has("病人"):
				v.dip = move_toward(v.dip,0,dt*4)
				var held: bool = teams.has("120") and teams["120"].stage in ["抬","推回"]
				if not held: _lie(v.folk["病人"],v.dip)
				v.folk["病人"].spot.collision_layer = 0 if held else 2
		"着火":
			v.fire.tick(dt)
			if v.fire.out: v.over = true
			var w: Walker = v.folk["跑出来的"]
			_step(w,dt)
			_face(w,here() if far(here(),w.at)<5 else v.at,dt)
			_show(w)
			w.spot.collision_layer = 0 if v.over else 2
			if not v.over:   # 朝里头指着喊
				w.actor.reach(1,Vector3(0.2,1.35+0.08*sin(v.age*5),-0.5))
		"打架": _brawl(v,dt)
		_: road.tick(v,dt)
	if event!=v: return
	if not v.called and not v.over and v.age>BYSTANDER and gap<AWAY and talk.num=="":
		v.called = true
		var num: String = OWNER[v.kind]
		if gap<80 and report(num,"")[0]: say("旁边的路人打了 %s"%num)
	var busy := teams.values().any(func(m: Team) -> bool: return m.event==v and m.stage!="收队")
	if gap>AWAY and not busy or v.over and not busy and gap>70:
		_clear_event()
		next = randf_range(150,280)

func _brawl(v: Event, dt: float) -> void:
	var held: bool = v.over or teams.has("110") and teams["110"].stage in ["问","带走","上车"]
	if v.over and not teams.has("110") and v.folk.has("乙"): _walk(v.folk["乙"],v.at+Basis(Vector3.UP,v.yaw)*Vector3(60,0,0),1.3,dt)
	if not held:
		v.clock += dt
		_face(v.folk["甲"],v.folk["乙"].at,dt)
		_face(v.folk["乙"],v.folk["甲"].at,dt)
	for title: String in v.folk:
		var w: Walker = v.folk[title]
		_show(w)
		w.spot.collision_layer = 0 if held else 2
		if held: continue
		# 轮着推搡：一个往前搡，另一个往后仰
		var beat := sin(v.clock*3.1+(0.0 if title=="甲" else PI))
		var push := maxf(0,beat)
		w.actor.position += Basis(Vector3.UP,w.yaw)*Vector3(0,0,0.09-0.2*push)
		for i in 2: w.actor.reach(i,Vector3((i*2-1)*(0.24-0.1*push),1.15+0.15*push+0.04*sin(v.clock*9+i),-0.3-0.28*push))

# 自己不动手也得露出手：第三人称蹲下去按，第一人称看得见两只手压在胸口
func _press_pose(dt: float) -> void:
	var on := event!=null and event.folk.has("病人") and event.pressed>=0 and event.age-event.pressed<1.4 \
		and not player.riding and not player.held and not player.flying and Vector2(player.velocity.x,player.velocity.z).length()<0.6 and far(event.at,here())<2.6
	_knelt = move_toward(_knelt,1.0 if on else 0.0,dt*3.5)
	if _knelt>0 and not player.third_person and not player.held and not player.riding:   # 眼睛跟着跪低
		var low := smoothstep(0,1,_knelt)
		var ahead := Vector3.ZERO
		if event and event.folk.has("病人"):
			var to_chest := to_global(_chest(event.folk["病人"]))-player.global_position
			to_chest.y = 0
			ahead = to_chest.normalized()*maxf(0,to_chest.length()-0.52)
		player.cam.position += (Vector3.DOWN*0.62+ahead)*low
	if not on: return
	var a := player._avatar
	var chest := _chest(event.folk["病人"])+Vector3.DOWN*0.05*event.dip
	if player.third_person:
		a.position = Vector3.ZERO
		a.squat(1.25)
	else:
		a.show()
		a.pose(player._yaw,0,0,false,false,false,false,true)
		a.transform = Transform3D(Basis(Vector3.UP,player._yaw),player.cam.position+Vector3.DOWN*1.5)
	var to: Vector3 = a.to_local(to_global(chest))
	for i in 2: a.reach(i,to+Vector3((i*2-1)*0.03,0.03,0))

func _physics_process(dt: float) -> void:
	if not world: return
	if position!=-world.origin(): position = -world.origin()
	var awake := world.dream.state==Dream.AWAKE
	visible = awake
	if not awake: return
	var m := _aboard()
	if m and (player.locked or not world.in_city): _dismiss(m.num)
	if world.in_city and _made.is_empty(): _sew()
	if event: _tick_event(dt)
	elif auto and _sewn() and _may():
		next -= dt
		if next<=0: next = randf_range(150,280) if _crop_up() else 6.0
	for num in teams.keys(): _tick_team(teams[num],dt)
	post.tick(dt)
	road.stand_in()
	_press_pose(dt)
	road.hold()
	talk.hold()

## 界面.gd 先问这里。返回真就是收下了
func key(code: int) -> bool:
	if talk.key(code) or road.key(code): return true
	if code==KEY_E:
		var m := _aboard()
		if m:
			_get_off(m)
			return true
	return false
