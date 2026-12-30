extends Node3D
## 换上警服以后来的警情。人和物件都用派出所的坐标，现场在哪儿看 SITES；每一步都要走到跟前自己动手。
##   抢包：追上去抓住，捡起包还给失主，把人带回所里。
##   老人：问清楚了扶上车或者领着走，回大厅交给他女儿。
##   剐蹭：摆三个路锥、拍照、问两位司机，叫他们把车挪开，再把路锥收回来。
##   争执：站到两人中间，让他们先静下来，听两边说完再劝。
## 随时能走开：没人管的由同事接手，警服随时能脱。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const Models := preload("res://脚本/街景造型.gd")
const KERB := Errands.KERB
const QUIT := 480.0        # 一直没人到场，多久由同事处理
## [叫什么, 哪种, 市区坐标, 朝向]。沿望山路人行道的不给坐标，直接用派出所的
const SITES := [
	["望山路人行道","抢包",null,0.0],
	["丁香国际楼前车场","剐蹭",Vector3(239,0.08,25),0.478],
	["星华广场东北角","老人",Vector3(-29,0.16,61),0.36],
	["星华广场北侧","争执",Vector3(-44.9,0.16,58.4),0.36],
	["星华广场东南角","抢包",Vector3(-45,0.16,255),0.36],
	["星华广场东边小区","剐蹭",Vector3(118,0.08,68),0.36]]
const REPORT := {"抢包":"有人的挎包被抢了","剐蹭":"两辆车剐蹭，堵在道上","老人":"一位老人找不着家了","争执":"买东西的和摊主吵起来了"}
const RING := Vector3(17,8.5,-2.5)    # 广场上那场绕的椭圆：两个半轴、中心的 z
const FAR_END := -243.0               # 沿街那场，跑到这儿就钻进巷子了
const CONES := [Vector3(-9.2,0,-1.3),Vector3(-8.0,0,0.5),Vector3(-6.6,0,2.2)]
const DESK_WAY := [Vector3(10,0,10),Vector3(0,0,9),Vector3(0,0,1),Vector3(0,0,-4)]
const LEAVE := [Vector3(0,0,-3),Vector3(0,0,3),Vector3(0,0,9),Vector3(10,0,10),Vector3(10,0,KERB),Vector3(110,0,KERB)]

var station: Node3D
var duty := false
var next := 0.0            # 再过几秒来警情
var solved := 0
var kind := ""             # 眼下哪种，空的就是没有
var label := ""
var stage := 0
var open := false          # 还没办完
var since := 0.0
var spot := Transform3D()  # 现场，派出所的坐标
var folk := {}             # 名字 -> 人
var props := []            # 办完要收走的东西
var guest: Errands.Walker  # 要带回所里的人
var guest_state := ""      # 跟、等、车上、到了
var guest_name := ""
var watched := false       # 监控墙正照着现场，人离得远也要画
var _trail: Array[Vector3] = []
var _way: Array = []       # 送到以后自己走的路
var _left := 0.0
var _last := -1
var _run := 0.0
var _way_round := 1
var _turned := 0.0
var _calm := 0.0
var _hush := 0.0
var _asked := {}
var _cones: Array[MeshInstance3D] = []
var _cars := []
var _roll := -1.0
var _shot := false
var _flash := OmniLight3D.new()
var _late := 0.0
var _heard := false
var _far := INF            # 玩家离现场的人多远

func build() -> void:
	name = "警情"
	station.patrol.allowed = _may_drive
	_flash.omni_range = 7
	_flash.hide()
	add_child(_flash)

func say(words: String) -> void: station.say(words)

func _may_drive() -> String:
	if not station.player.can_drive: return ""   # 年纪不到，车辆.gd 自己会说
	return "" if duty else "警车是所里的，先到办公区柜子那儿换上警服"

# ───────── 上班 ─────────
func change() -> void:
	if duty:
		_off("警服挂好了，这一班办了 %d 件事"%solved if solved else "警服挂好了，下班")
		return
	var p: Player = station.player
	if p.baby or not p.can_drive:
		say("没有合身的警服，等满十八岁再来")
		return
	var fire: Node3D = station.travel.city.firehouse
	if fire and fire.duty:
		say("身上还穿着战斗服，先回消防站换下来")
		return
	var other: Node3D = station.travel.city.at_work()
	if other:
		say("身上还穿着%s的工服，先回去换下来"%other.name)
		return
	duty = true
	solved = 0
	next = 25.0
	p._avatar.uniform("警察")
	say("警服穿好了，值班中　院里靠门那辆警车能开，来了警情地图会指路")

func _off(words: String) -> void:
	duty = false
	next = 0.0
	station.player._avatar.uniform("")
	clear()
	if words: say(words)

func reset() -> void:
	if duty: _off("")
	clear()

## 上着班时去报案台问。答了返回真
func ask() -> bool:
	if not duty: return false
	if open: say("高警官：%s，%s。按 N 看地图"%[label,REPORT[kind]])
	else:
		next = 1.5
		say("高警官：正好来了个电话，我派给你")
	return true

## 派一件。pick 不给就随便挑一处，不跟上次一样
func alarm(pick := -1) -> void:
	clear()
	if pick<0:
		pick = randi()%SITES.size()
		if pick==_last: pick = (pick+1)%SITES.size()
	_last = pick
	var q: Array = SITES[pick]
	label = q[0]
	kind = q[1]
	stage = 0
	since = 0.0
	open = true
	spot = Transform3D(Basis.IDENTITY,Vector3(-60,0.1,KERB)) if q[2]==null else station.transform.affine_inverse()*Transform3D(Basis(Vector3.UP,q[3]),q[2])
	match kind:
		"抢包": _set_theft()
		"剐蹭": _set_crash()
		"老人": _set_elder()
		"争执": _set_quarrel()
	guide()
	say("警情：%s，%s。%s"%[label,REPORT[kind],"警车还在外头，先去车位叫回来" if station.astray() else "上车出发，走过去也行"])

func _goal() -> String: return label+"警情"

func guide() -> void:
	var at: Vector3 = station.transform*spot.origin+station.travel._city_at
	station.atlas.navigate(Vector2(at.x,at.z),_goal())

func _homeward() -> void:
	var at: Vector3 = station.transform*Vector3(10,0,17)+station.travel._city_at
	station.atlas.navigate(Vector2(at.x,at.z),station.NAME)

func clear() -> void:
	if label!="" and station.atlas and station.atlas.destination==_goal(): station.atlas.clear()
	for w in folk.values(): w.actor.queue_free()
	for n: Node in props: n.queue_free()
	folk.clear()
	props.clear()
	_cones.clear()
	_cars.clear()
	_trail.clear()
	_way.clear()
	_asked.clear()
	station.errands.held = ""
	guest = null
	guest_state = ""
	kind = ""
	label = ""
	open = false
	watched = false
	_run = 0.0
	_calm = 0.0
	_hush = 0.0
	_roll = -1.0
	_shot = false
	_left = 0.0
	if station.patrol: station.patrol.siren = false

func _finish(words: String) -> void:
	open = false
	solved += 1
	next = randf_range(60,120)
	station.patrol.siren = false
	if station.atlas.destination==_goal(): station.atlas.clear()
	var b: Dictionary = station.book()
	b.cases = mini(b.get("cases",0)+1,100000)
	station.cheer(12)
	var d: Dictionary = station.player.life.data
	if d.enabled:
		var pay := 60+maxi(0,40-int(since/12))
		d.cash += pay
		words += "　出警补助 ¥%d"%pay
	say(words)

# ───────── 人和东西 ─────────
func at(v: Vector3) -> Vector3: return spot*v

func _person(title: String, who: int, job: String, person_seed: int, age: int, where: Vector3, act: Callable) -> Errands.Walker:
	var w := Errands.Walker.new()
	var a := Actor.new()
	a.gear = false
	a.look = Looks.look(who,job,1,person_seed%4,age,person_seed)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	w.actor = a
	w.at = where
	var s := Spot.make(a,Vector3.ZERO,Vector3(0.85,1.9,0.85),"",act)
	s.words = func() -> String: return _words(title)
	a.set_meta("spot",s)
	preload("res://脚本/沿街居民.gd").street_body(a)
	folk[title] = w
	return w

func _thing(mesh: Mesh, where: Vector3, extent: Vector3, words: String, act: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = where
	add_child(mi)
	props.append(mi)
	if words!="": mi.set_meta("spot",Spot.make(mi,Vector3(0,-0.05,0),extent,words,act))
	return mi

## 对准这个人时的提示，空的就碰不着
func _words(title: String) -> String:
	if folk.get(title)==guest and guest!=null: return _guest_words()
	if not open: return "跟%s说句话"%title
	match title:
		"跑的人":
			if stage==1: return "抓住他"
			if stage==2: return "先把地上的包捡起来"
			if stage==3: return "先把包还给失主"
			return "带他回所里" if stage==4 else "看看这个人"
		"丢包的人": return "把包还给失主" if stage==3 else "问问丢包的人"
		"大爷": return ["问问大爷怎么了","领大爷回所里"][mini(stage,1)]
		"前车司机","后车司机":
			if stage==1: return "叫他们把车挪到边上"
			return "问问%s"%title if not _asked.has(title) else "再跟%s说一句"%title
		"摊主","顾客":
			if stage==0: return "站到两人中间，先让他们静下来"
			return "听%s说"%title if not _asked.has(title) else "劝%s两句"%title
	return "跟%s说句话"%title

# ───────── 抢包 ─────────
func _street() -> bool: return SITES[_last][2]==null

func _set_theft() -> void:
	_person("丢包的人",1,"会计",612,36,at(Vector3(0,0,-0.7)),_victim_use)
	_person("跑的人",0,"程序员",734,27,at(Vector3(-17,0,0) if _street() else Vector3(-12,0,-9)),_thief_use)

func _victim_use() -> void:
	if stage==3:
		station.errands.held = ""
		stage = 4
		station.cheer(6)
		say("失主：东西都在！太谢谢你了　该把人带回所里了")
	elif stage<2:
		say("失主：我的包！穿卫衣那个人，往%s跑了"%("便民药房那头" if _street() else "广场里头"))
		if stage==0: _bolt()
	else: say("失主：谢谢，谢谢！")

func _bolt() -> void:
	stage = 1
	_run = 0.0
	say("那人撒腿就跑！追上去，到跟前按 E 抓住")

func _thief_use() -> void:
	match stage:
		0: _bolt()
		1:
			stage = 2
			folk["跑的人"].speed = 0
			_drop_bag(folk["跑的人"].at)
			say("抓住了　他蹲下了，包掉在地上")
		2: say("包还在地上，先捡起来")
		3: say("先把包还给失主，她正赶过来")
		4: _take(folk["跑的人"],"他")

func _drop_bag(where: Vector3) -> void:
	var bag := _thing(station.errands.thing("挎包"),where+Vector3(0.75,0.02,0.35),Vector3(0.8,0.7,0.8),"捡起挎包",Callable())
	bag.get_meta("spot").action = func() -> void:
		if stage!=2: return
		stage = 3
		station.errands.held = "挎包"
		bag.hide()
		bag.get_meta("spot").collision_layer = 0
		say("包在手里了，还给失主")

func _tick_theft(dt: float, here: Vector3) -> void:
	var t: Errands.Walker = folk["跑的人"]
	var v: Errands.Walker = folk["丢包的人"]
	var e = station.errands
	var gap := t.at.distance_to(here)
	if stage==0:
		e._face(v,t.at,dt)
		# 他装作没事往远处晃，人一靠近就跑
		if gap<14: _bolt()
	elif stage==1:
		if gap>55: # 甩开了就停下来喘气，追上来还会跑
			t.speed = 0
			_run = maxf(0,_run-dt)
		else:
			_run += dt
			# 广场上来回躲，起步得比沿街跑更快，不然两步就追上了
			var pace := lerpf(4.9,2.3,smoothstep(8,24,_run)) if _street() else lerpf(5.9,2.3,smoothstep(6,22,_run))
			if _street():
				if e._walk(t,Vector3(FAR_END,0,KERB),pace,dt):
					folk.erase("跑的人")
					t.actor.queue_free()
					stage = 2
					_drop_bag(t.at)
					say("人钻进巷子没影了，包扔在地上　捡起来还给失主")
			else: e._walk(t,_dodge(t.at,here),pace,dt)
	if stage in [1,2,3] and v.at.distance_to(t.at)>2.2: e._walk(v,t.at,3.4,dt)
	elif stage>=1: e._face(v,here,dt)
	if stage==4 and not folk.has("跑的人") and open: _finish("包还回去了，跑掉的人交给同事接着查")

# 广场上绕着圈跑，追的人在前头堵着就掉头。抄近道横穿过去能截住他
func _dodge(from: Vector3, here: Vector3) -> Vector3:
	var back := spot.affine_inverse()
	var a := back*from
	var b := back*here
	var turn := atan2((a.z-RING.z)/RING.y,a.x/RING.x)
	var ahead := func(way: int) -> Vector3: return Vector3(cos(turn+way*0.45)*RING.x,0,RING.z+sin(turn+way*0.45)*RING.y)
	var gap := Vector2(b.x-a.x,b.z-a.z)
	var to: Vector3 = ahead.call(_way_round)
	_turned = maxf(0,_turned-0.016)
	if _turned<=0 and gap.length()<7 and gap.dot(Vector2(to.x-a.x,to.z-a.z))>0:
		_way_round = -_way_round
		_turned = 1.5   # 掉了头总得跑一段，不能原地打转
	return spot*ahead.call(_way_round)

# ───────── 老人 ─────────
func _set_elder() -> void: _person("大爷",2,"",845,74,at(Vector3.ZERO),_elder_use)

func _elder_use() -> void:
	if stage==0:
		stage = 1
		say("大爷：我出来买菜，走着走着就不认得路了……女儿的电话我也记不住　（领他回所里，女儿正往那儿赶）")
	else: _take(folk["大爷"],"大爷")

# ───────── 剐蹭 ─────────
func _set_crash() -> void:
	for q in [[Vector3.ZERO,-PI/2,Color("8c2f2b")],[Vector3(-4.45,0,0.75),-PI/2+0.2,Color("d7d9d6")]]:
		var car := _thing(Models.car(q[2],false),at(q[0]),Vector3.ONE,"",Callable())
		car.rotation.y = spot.basis.get_euler().y+q[1]
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(1.8,1.3,4.6)
		cs.position.y = 0.8
		body.add_child(cs)
		car.add_child(body)
		_cars.append([car,q[0],q[1]])
	_person("前车司机",0,"事业单位职员",918,41,at(Vector3(-1.6,0,2.4)),_driver_use.bind("前车司机"))
	_person("后车司机",1,"商场导购",927,33,at(Vector3(-3.3,0,2.7)),_driver_use.bind("后车司机"))
	for i in 3:
		var s := Shaper.quick()
		for k in 24: s.tube(Vector3(cos(k*TAU/24)*0.3,0.015,sin(k*TAU/24)*0.3),Vector3(cos((k+1)*TAU/24)*0.3,0.015,sin((k+1)*TAU/24)*0.3),0.018,0.018,4,Shaper.PLAIN,Color("f1e36b"))
		var ring := _thing(s.mesh(),at(CONES[i]),Vector3(0.9,0.7,0.9),"在这儿摆上路锥",_cone_use.bind(i))
		var cone := MeshInstance3D.new()
		cone.mesh = station.errands._cone.mesh
		cone.hide()
		ring.add_child(cone)
		_cones.append(cone)
	var dent := Node3D.new()
	add_child(dent)
	props.append(dent)
	dent.position = at(Vector3(-2.35,0,1.15))
	dent.set_meta("spot",Spot.make(dent,Vector3(0,0.25,0),Vector3(0.9,0.8,0.7),"拍下剐蹭的地方",_photo))

func _cone_use(i: int) -> void:
	if stage==0 and not _cones[i].visible:
		_cones[i].show()
		_check_crash("路锥摆好了，后头的车看得见")
	elif stage==2 and _cones[i].visible:
		_cones[i].hide()
		_cones[i].get_parent().hide()
		if _cones.any(func(c: Node3D) -> bool: return c.visible): say("收起一个路锥")
		else: _finish("路通了，剐蹭处理完了")

func _photo() -> void:
	if stage!=0 or _shot: return
	_shot = true
	_flash.position = at(Vector3(-2.4,1.5,2.6))
	_flash.light_energy = 6
	_flash.show()
	_check_crash("拍下来了")

func _driver_use(who: String) -> void:
	if stage==0:
		_asked[who] = true
		_check_crash({"前车司机":"前车司机：我好好停着等人，后头咣一下就撞上来了","后车司机":"后车司机：我低头看了眼导航，是我没留神，该我赔"}[who])
	elif stage==1:
		_roll = 0.0
		stage = 2
		say("司机：好，这就挪　（等车靠边，再把路锥收回来）")
	else: say(who+"：麻烦你跑一趟")

func _check_crash(words: String) -> void:
	var cones := _cones.filter(func(c: Node3D) -> bool: return c.visible).size()
	var rest := []
	if cones<3: rest.append("路锥还差 %d 个"%(3-cones))
	if not _shot: rest.append("还没拍照")
	if _asked.size()<2: rest.append("还有司机没问" if _asked else "两位司机都没问")
	if rest.is_empty():
		stage = 1
		words += "　都弄清楚了，叫他们把车挪到边上"
	else: words += "　（%s）"%"，".join(rest)
	say(words)

func _tick_crash(dt: float, here: Vector3) -> void:
	for title: String in ["前车司机","后车司机"]:
		var w: Errands.Walker = folk[title]
		if w.at.distance_to(here)<5: station.errands._face(w,here,dt)
		else: station.errands._face(w,folk["后车司机" if title=="前车司机" else "前车司机"].at,dt)
	for i in 3:
		var s: StaticBody3D = _cones[i].get_parent().get_meta("spot")
		s.label = "在这儿摆上路锥" if stage==0 else "收起路锥"
		s.collision_layer = 2 if open and (stage==0 and not _cones[i].visible or stage==2 and _roll>=1 and _cones[i].visible) else 0
	props[-1].get_meta("spot").collision_layer = 2 if stage==0 and not _shot else 0
	if _roll<0 or _roll>=1: return
	# 前头站着人就等一等
	var me := spot.affine_inverse()*here
	for q in _cars:
		var c: Vector3 = spot.affine_inverse()*q[0].position
		if me.x>c.x+1.5 and me.x<c.x+5.5 and absf(me.z-c.z)<1.7: return
	_roll = minf(1,_roll+dt/6)
	for i in 2:
		var from: Vector3 = _cars[i][1]
		var to := Vector3(11.5 if i==0 else 5.2,0,-3.4)
		var k := smoothstep(0,1,_roll)
		var v := Vector3(lerpf(from.x,to.x,k),0,lerpf(from.z,to.z,smoothstep(0,1,k)))
		var ahead := minf(1,k+0.02)
		var n := Vector3(lerpf(from.x,to.x,ahead),0,lerpf(from.z,to.z,smoothstep(0,1,ahead)))
		var car: MeshInstance3D = _cars[i][0]
		if n.distance_to(v)>0.01:
			var want := atan2(v.x-n.x,v.z-n.z)
			_cars[i][2] = lerp_angle(_cars[i][2],want,1-exp(-dt*3))
		car.position = at(v)
		car.rotation.y = spot.basis.get_euler().y+_cars[i][2]
		car.set_instance_shader_parameter("wheel_angle",(v.x-from.x)/0.335)
		car.set_instance_shader_parameter("crew",1.0 if _roll<1 else 0.0)
	# 司机坐进车里挪，停好了再下来
	for i in 2:
		var w: Errands.Walker = folk[["前车司机","后车司机"][i]]
		w.at = at(spot.affine_inverse()*_cars[i][0].position+Vector3(-0.3,0,1.6))
	if _roll>=1: say("车都靠边了，把路锥收回来")

# ───────── 争执 ─────────
func _set_quarrel() -> void:
	var s := Shaper.quick()
	s.solid_box(-1.1,0.12,-1.5,1.1,0.86,-0.7,Shaper.PAINT,Color("3f7566"))
	s.box(-1.2,0.86,-1.6,1.2,0.92,-0.6,Shaper.METAL,Color("b9bdbd"))
	for x: float in [-1.1,1.06]: for z: float in [-1.5,-0.74]: s.box(x,0.92,z,x+0.04,2.2,z+0.04,Shaper.METAL,Color("b9bdbd"))
	for i in 8: s.box(-1.4+i*0.35,2.2,-1.8,-1.05+i*0.35,2.25,-0.3,Shaper.CLOTH,Color("d2542f") if i%2 else Color("efe8d8"))
	for i in 5:   # 摊上摆的水果
		s.box(-1.05+i*0.43,0.92,-1.45,-0.68+i*0.43,1.0,-0.72,Shaper.WOOD,Color("b48a5e"))
		for k in 9: s.ell(Vector3(-0.97+i*0.43+(k%3)*0.11,1.05,-1.32+(k/3)*0.2),Vector3.ONE*0.055,8,6,Shaper.GLOSS,[Color("d9622b"),Color("b52f2c"),Color("e3b53a"),Color("7da24a"),Color("d9622b")][i])
	for x: float in [-0.8,0.8]: for z: float in [-1.45,-0.75]: s.tube(Vector3(x-0.03,0.14,z),Vector3(x+0.03,0.14,z),0.14,0.14,14,Shaper.PLAIN,Color("232326"),true)
	var stall := s.build("水果摊")
	stall.transform = spot
	add_child(stall)
	props.append(stall)
	_person("摊主",1,"菜市场摊贩",1033,48,at(Vector3(-0.95,0,1.0)),_side_use.bind("摊主"))
	_person("顾客",0,"开五金店的",1048,52,at(Vector3(0.95,0,1.0)),_side_use.bind("顾客"))

func _side_use(who: String) -> void:
	if not open:
		say(who+"：不吵了，不吵了")
		return
	if stage==0:
		say("两人嗓门都大，谁也听不进去　站到他们中间")
		return
	if not _asked.has(who):
		_asked[who] = false
		say({"摊主":"摊主：他挑了半天，捏坏我三个桃子，还不肯认","顾客":"顾客：桃子本来就是软的，她倒多算了我五块钱"}[who])
	elif _asked.size()<2: say("另一头还没听呢，别急着劝")
	elif not _asked[who]:
		_asked[who] = true
		say({"摊主":"摊主：账是我按错了，五块钱退你","顾客":"顾客：桃子我也捏得重了，那三个算我买的"}[who])
	if _asked.size()==2 and _asked.values().all(func(v: bool) -> bool: return v):
		stage = 2
		_left = 0.0
		_finish("话说开了，两人握手言和")

func _tick_quarrel(dt: float, here: Vector3) -> void:
	var a: Errands.Walker = folk["摊主"]
	var b: Errands.Walker = folk["顾客"]
	var e = station.errands
	if stage==0:
		e._face(a,b.at,dt)
		e._face(b,a.at,dt)
		var near := Vector2(here.x-(a.at.x+b.at.x)/2,here.z-(a.at.z+b.at.z)/2).length()
		_hush -= dt
		if near<0.75 and not station.player.riding:
			_calm += dt
			if _calm>3:
				stage = 1
				say("两人都收了声　听听各自怎么说")
		else:
			_calm = maxf(0,_calm-dt)
			if near<9 and _hush<=0:
				_hush = 5
				_heard = not _heard
				say("摊主：捏坏了就得赔！" if _heard else "顾客：你先把钱算明白！")
	elif stage==1:
		e._face(a,here,dt)
		e._face(b,here,dt)
	else:
		_left += dt
		if _left<4:
			e._face(a,b.at,dt)
			e._face(b,a.at,dt)
		else:
			if e._walk(a,at(Vector3(-0.2,0,-2.1)) if a.at.distance_to(at(Vector3(-1.7,0,-1.6)))<0.4 or (spot.affine_inverse()*a.at).z<-1.7 else at(Vector3(-1.7,0,-1.7)),1.2,dt): e._face(a,at(Vector3.ZERO),dt)
			e._walk(b,at(Vector3(18,0,3)),1.3,dt)

# ───────── 带人回所里 ─────────
func _take(w: Errands.Walker, title: String) -> void:
	if guest==null:
		guest = w
		guest_name = title
		guest_state = "跟"
		_trail.clear()
		_homeward()
		say("%s跟着你走　到警车边上请他坐后座，走回去也行"%title)
		return
	match guest_state:
		"跟":
			if _by_car(): _board()
			else:
				guest_state = "等"
				say("%s在这儿等着"%title)
		"等":
			guest_state = "跟"
			_trail.clear()

func _guest_words() -> String:
	if guest_state=="跟": return "请%s坐到后座"%guest_name if _by_car() else "让%s在这儿等等"%guest_name
	return "带%s走"%guest_name if guest_state=="等" else "跟%s说句话"%guest_name

func _by_car() -> bool:
	return Vector2(station.patrol.position.x-guest.at.x,station.patrol.position.z-guest.at.z).length()<5 and absf(station.patrol.speed)<0.5

func _board() -> void:
	guest_state = "车上"
	guest.actor.get_meta("spot").collision_layer = 0
	station.patrol.carry(guest.actor)
	_homeward()
	say("%s坐好了　开回派出所院里"%guest_name)

## 把后座上的人放下来，站到车旁边
func unload() -> void:
	if guest_state!="车上": return
	var a: Node3D = guest.actor
	var beside: Vector3 = station.patrol.transform*Vector3(-0.9,0,1.7)
	a.reparent(self,false)
	guest.at = beside
	guest_state = "等"
	a.get_meta("spot").collision_layer = 2

func _tick_guest(dt: float, here: Vector3) -> void:
	var e = station.errands
	var p: Player = station.player
	var car = station.patrol
	match guest_state:
		"车上":
			guest.at = car.position
			if absf(car.position.x)<21 and car.position.z<19.5 and car.position.z>-1 and absf(car.speed)<0.4:
				unload()
				_arrive([Vector3(clampf(guest.at.x,-4,9),0,10)]+DESK_WAY.slice(1))
		"跟":
			var gap := Vector2(guest.at.x-here.x,guest.at.z-here.z).length()
			if p.riding==car and gap<8: _board()
			elif p.riding or p.flying or p.held or gap>18:
				guest_state = "等"
				say("%s没跟上，站在原地等你"%guest_name)
			else:
				if _trail.is_empty() or _trail[-1].distance_to(here)>0.5: _trail.append(here)
				if _trail.size()>80: _trail.pop_front()
				if gap>1.7 and _trail:
					if e._walk(guest,_trail[0],2.4 if gap<4 else 4.0,dt): _trail.pop_front()
				else:
					e._face(guest,here,dt)
					while _trail.size()>3: _trail.pop_front()
				if absf(guest.at.x)<7.5 and guest.at.z<-1.6 and guest.at.z>-7: _arrive([Vector3(0,0,-4)])
		"等": e._face(guest,here,dt)
		"到了":
			if _way:
				if e._walk(guest,_way[0],1.5,dt): _way.pop_front()
			elif kind=="抢包" and not open:
				if folk.has("跑的人"):
					guest.actor.queue_free()
					folk.erase("跑的人")
				guest = null
				guest_state = ""

func _arrive(way: Array) -> void:
	guest_state = "到了"
	guest.actor.get_meta("spot").collision_layer = 0
	if station.atlas.destination==station.NAME: station.atlas.clear()
	_way = way
	if kind=="抢包":
		_way += [Vector3(6.4,0,-5.4),Vector3(6.4,0,-10.6)]
		_finish("人带回来了，同事接手做笔录")
		return
	# 女儿在大厅等着，见了面一起回家
	_person("大爷的女儿",1,"银行职员",861,44,Vector3(1.4,station.F,-4.0),func() -> void: say("女儿：我爸最近老忘事，回头给他口袋里放张卡片"))
	stage = 2
	_left = 0.0
	_finish("女儿：爸！可算找着您了　多谢，多谢")

func _tick_home(dt: float) -> void:
	var d: Errands.Walker = folk["大爷的女儿"]
	var e = station.errands
	if _way:
		e._face(d,guest.at,dt)
		return
	_left += dt
	if _left<6:
		e._face(d,guest.at,dt)
		e._face(guest,d.at,dt)
		return
	var i := int(d.get_meta("leg",0))
	if i>=LEAVE.size(): return
	if e._walk(d,LEAVE[i],1.1,dt): d.set_meta("leg",i+1)
	if guest.at.distance_to(d.at)>1.0: e._walk(guest,d.at,1.3,dt)
	else: guest.speed = 0

## 有人要过大厅的自动门
func at_door() -> bool:
	for w in folk.values():
		if guest_state in ["跟","到了"] and Vector2(w.at.x,w.at.z+1).length()<2.2 and absf(w.at.y)<3: return true
	return false

# ───────── 每一步，派出所.gd 叫 ─────────
func _show(w: Errands.Walker, title: String, here: Vector3) -> void:
	var a: Node3D = w.actor
	if w==guest and guest_state=="车上": return
	a.visible = watched or w.at.distance_to(here)<110
	if not a.visible: return
	var driving := title.ends_with("司机") and _roll>=0 and _roll<1
	a.visible = not driving
	a.get_meta("spot").collision_layer = 0 if driving or w==guest and guest_state=="到了" else 2
	a.position = w.at
	a.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-w.speed))
	if title=="跑的人" and guest==null and stage in [2,3,4]:   # 蹲在地上
		a.position = Vector3.ZERO
		a.squat(1.15)
		a.position += w.at
	elif kind=="争执" and stage==0:   # 指手画脚
		var t := Time.get_ticks_msec()*0.006+w.at.x
		a.reach(1,Vector3(0.24+0.06*sin(t),1.25+0.12*sin(t*1.7),-0.46))
		if sin(t*0.5)>0: a.reach(0,Vector3(-0.3,1.1+0.1*sin(t*1.3),-0.38))
	elif kind=="争执" and stage==2 and _left<4: a.reach(1,Vector3(0.0,1.02+0.03*sin(_left*9),-0.62))

func tick(dt: float, here: Vector3) -> void:
	if not duty and kind=="": return
	_late += dt
	if _late<0.012: return
	dt = _late
	_late = 0
	var travel: Travel = station.travel
	if duty and (not travel.in_city or Vector2(here.x,here.z).length()>4000):
		_off("离所里太远了，这一班先算下班")
		return
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy,0,dt*20)
		if _flash.light_energy<=0: _flash.hide()
	if kind!="":
		if open: since += dt
		var far := here.distance_to(spot.origin)
		for w: Errands.Walker in folk.values(): far = minf(far,here.distance_to(w.at))
		_far = far
		if far<110 or watched or guest_state=="车上":
			match kind:
				"抢包": _tick_theft_safe(dt,here)
				"剐蹭": _tick_crash(dt,here)
				"争执": _tick_quarrel(dt,here)
				"老人":
					if guest==null: station.errands._face(folk["大爷"],here,dt) if far<6 else null
					elif folk.has("大爷的女儿"): _tick_home(dt)
			if guest: _tick_guest(dt,here)
			for title: String in folk.keys(): _show(folk[title],title,here)
		else:
			for w: Errands.Walker in folk.values(): w.actor.hide()
		if not station.patrol.by_hand: station.patrol.siren = open and guest==null and station.player.riding==station.patrol and here.distance_to(spot.origin)>22
		if open:
			_left = _left+dt if far>120 and guest_state!="车上" else 0.0
			if since>QUIT and _left>5 or stage>0 and _left>90:
				say("%s的事由同事接手了"%label)
				clear()
				next = 60.0
		elif far>70: clear()
	if duty and not open and next>0:
		next -= dt
		if next<=0:
			if kind=="" or _far>35: alarm()
			else: next = 1.0   # 上一件的人还在眼前，别让他们凭空不见

func _tick_theft_safe(dt: float, here: Vector3) -> void:
	if folk.has("跑的人"):
		if guest==null: _tick_theft(dt,here)
		return
	var v: Errands.Walker = folk["丢包的人"]   # 人跑了，只剩还包
	if not open: station.errands._face(v,here,dt)
	elif stage==4: _finish("包还回去了，跑掉的人交给同事接着查")
	elif v.at.distance_to(props[-1].position)>2.2: station.errands._walk(v,props[-1].position,3.4,dt)
	else: station.errands._face(v,here,dt)
