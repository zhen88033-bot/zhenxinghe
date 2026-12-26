extends Node3D
## 出警时要救的：困在树上的小猫，火边呛着走不动的人。都得玩家自己动手——扛梯子、爬上去、抱下来还给主人；把人扶到安全的地方。
const Cat := preload("res://脚本/院猫.gd")
const Walker := preload("res://脚本/消防行人.gd")
const Look := preload("res://脚本/父母造型.gd")
const Sound := preload("res://脚本/东院生气.gd")
## 猫会爬上去的树：[叫什么, 树根的市区坐标, 树多大（得和 新华广场.gd 种出来的对上）]
const TREES := [
	["星华广场北边的大树",Vector3(-7.616,0.16,87.745),0.861],
	["星华广场东边的大树",Vector3(8.896,0.16,108.766),0.881],
	["星华广场西北角的大树",Vector3(-74.402,0.16,46.279),0.768]]
const LONG := 3.6       # 拉梯多长
const FOOT := 1.25      # 梯脚离树多远
const SAFE := 11.0      # 离火多远算安全
const QUIT := 480.0

var station: Node3D
var label := ""
var cat: Node3D          # 等着救的小猫，没有就是空
var owner_: Walker       # 猫的主人
var arms := false        # 小猫在怀里
var ladder := "车上"     # 车上、扛着、靠着
var victim: Walker       # 火边的人
var follow := false
var safe := false
var since := 0.0
var _tree := Vector3.ZERO
var _root := Node3D.new()
var _dir := Vector3.BACK
var _mesh: MeshInstance3D
var _bar: StaticBody3D   # 靠好的梯子，对准能爬
var _talk: StaticBody3D
var _help_: StaticBody3D
var _was := true
var _told := ""
var _voice: AudioStreamPlayer3D
var _cry := 2.0
var _over := -1.0        # 猫还回去以后，主人再站多久
var _cough := 0.0

func setup(at: Node3D) -> void:
	station = at
	name = "救援"
	add_child(_root)
	_mesh = station.truck.get_node("车架/梯子")
	station._handle(station.truck.get_node("车架"),Vector3(-4.15,1.5,0.85),Vector3(0.5,1.1,0.6),_rack_words,_take)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 6
	_voice.max_distance = 60
	_voice.stream = _meow()
	add_child(_voice)

static func _meow() -> AudioStreamWAV:
	var rate := 16000
	var out := PackedFloat32Array()
	var ph := 0.0
	var n := int(rate*0.62)
	for i in n:   # 喵：音先挑上去再落下来，嘴张开时亮、合上时闷
		var k := float(i)/n
		ph += TAU*(560+330*sin(PI*pow(k,0.7)))/rate
		var open_ := sin(PI*k)
		out.append((sin(ph)+open_*(0.7*sin(ph*2)+0.45*sin(ph*3)+0.2*sin(ph*4)))*smoothstep(0,0.1,k)*(1-smoothstep(0.7,1.0,k)))
	return Sound._pack(out,rate)

# ───────── 小猫 ─────────
## 树根那个点，跟车的队友认这儿
func scene() -> Node3D: return _root if cat and _over<0 else null
func leaning() -> bool: return ladder=="靠着"
func foot() -> Vector3: return _tree+_dir*FOOT

func _from_city(at: Vector3) -> Vector3: return station.transform.affine_inverse()*at

func start_cat(pick: int) -> void:
	clear()
	var q: Array = TREES[pick]
	label = q[0]
	since = 0.0
	_tree = _from_city(q[1])
	_root.position = _tree
	_dir = Vector3.BACK
	cat = Cat.new()
	cat.ginger = true
	station.add_child(cat)
	cat.state = Cat.State.WATCH
	cat.timer = 1e9
	cat.rise = 1.0
	cat.position = _perch()
	owner_ = Walker.new()
	owner_.dress(Look.look(3,"",1,1,66,40+pick))
	station.add_child(owner_)
	owner_.position = _tree+Vector3(-2.6,0.3,2.2)
	owner_.settle()
	_talk = station._handle(owner_,Vector3.ZERO,Vector3(0.7,1.75,0.7),func() -> String: return "问问老人家" if _over<0 else "和老人家说说话",_chat)

# 猫趴在树杈上，梯子靠哪边就往哪边凑
func _perch() -> Vector3: return _tree+_dir*0.42+Vector3.UP*2.95

func _chat() -> void:
	if _over>=0: station._say("老人家：可算下来了，回家给它炖鱼吃。谢谢你啊孩子！")
	elif ladder=="靠着": station._say("老人家：慢点爬，它不咬人，就是吓着了")
	else: station._say("老人家：它追麻雀蹿上去的，下不来了。你们消防车后头有梯子吧？")

func _rack_words() -> String:
	if ladder=="靠着": return "把梯子收回车上"
	return "取下拉梯" if cat and _over<0 and ladder=="车上" and station.gun.kind=="" and not arms else ""

func _take() -> void:
	if ladder=="靠着": return rack("梯子收回车上了")
	if station.player.baby: return
	ladder = "扛着"
	_was = true
	_mesh.reparent(self,false)
	station._say("扛上梯子了，走到树跟前靠上去")

func rack(words := "") -> void:
	if ladder=="车上": return
	ladder = "车上"
	if station.climb.on and _bar: station.climb.let_go()
	if _bar: _drop_handle(_bar)
	_bar = null
	_mesh.reparent(station.truck.get_node("车架"),false)
	_mesh.transform = station.truck.RACK
	if words: station._say(words)

func _drop_handle(h: StaticBody3D) -> void:
	station._handles.erase(h)
	h.queue_free()

func _lean() -> void:
	var here: Vector3 = station.to_local(station.player.global_position)
	_dir = Vector3(here.x-_tree.x,0,here.z-_tree.z).normalized()
	ladder = "靠着"
	var x := Vector3(-_dir.x*(FOOT-0.32),sqrt(LONG*LONG-pow(FOOT-0.32,2)),-_dir.z*(FOOT-0.32))/LONG
	var z := Vector3(-_dir.z,0,_dir.x)
	_mesh.transform = Transform3D(Basis(x,z.cross(x),z),foot()+Vector3.UP*0.03)
	_bar = station._handle(self,foot()-_dir*0.3,Vector3(0.75,2.3,0.75),func() -> String: return "爬梯子",_up)
	_bar.rotation.y = atan2(_dir.x,_dir.z)
	if cat and not arms:
		cat.position = _perch()
		cat.rotation.y = atan2(_dir.x,_dir.z)
	station._say("梯子靠稳了，爬上去把小猫抱下来")

func _up() -> void:
	var slope := Vector3(-_dir.x*0.18,1,-_dir.z*0.18)
	if station.climb.start(foot()+_dir*0.34,1.75,atan2(_dir.x,_dir.z),slope): station.climb.grab = _reach_cat

func _reach_cat() -> Array:
	if not cat or arms or _over>=0 or station.climb.h<1.25: return []
	return ["抱住小猫",_hug]

func _hug() -> void:
	arms = true
	_was = true
	_voice.global_position = cat.global_position
	_voice.play()
	station._say("小猫缩进你怀里了，下去还给主人")

func _give() -> void:
	arms = false
	_over = 25.0
	cat.position = owner_.position+Vector3(0.75,0,0.35)
	cat.rotation = Vector3.ZERO
	station.player.life.change(5,6)
	station._done("小猫还给主人了",45,since)

func _seize(car: Node3D) -> bool:   # 正对着车尾的梯架
	var at: Vector3 = car.to_global(Vector3(-4.15,2.0,0.85))-station.player.eye()
	return at.length()<3.0 and (-station.player.cam.global_basis.z).dot(at.normalized())>0.75

func _hands() -> void:
	var p: Player = station.player
	var words := ""
	var act := Callable()
	if ladder=="扛着":
		var here: Vector3 = station.to_local(p.global_position)
		if p.locked or p.riding or p.flying or p.held or not station.travel.in_city or p.global_position.distance_to(station.truck.global_position)>90:
			rack("梯子收回车上了")
		elif _seize(station.truck):
			words = "把梯子放回车上"
			act = rack.bind("梯子放回车上了")
		elif cat and Vector2(here.x-_tree.x,here.z-_tree.z).length()<3.2:
			words = "把梯子靠到树上"
			act = _lean
		else: words = "扛着梯子，到树跟前靠上去"
	elif arms:
		if p.riding or p.flying or p.locked or not station.travel.in_city or p.global_position.distance_to(owner_.global_position)>70:
			_escape()
		elif not station.climb.on:
			if p.global_position.distance_to(owner_.global_position)<2.4:
				words = "把小猫还给主人"
				act = _give
			else: words = "抱着小猫，去还给主人"
	if words:
		p.full = words
		_told = words
		var press: bool = station.gun.pressing()
		if press and not _was and act.is_valid(): act.call()
		_was = press
	elif _told:
		if p.full==_told: p.full = ""
		_told = ""

func _escape() -> void:
	arms = false
	station._say("小猫从怀里跳下来，自己跑回主人那儿去了")
	cat.position = owner_.position+Vector3(0.75,0,0.35)
	cat.rotation = Vector3.ZERO
	_over = 20.0
	station._stand_down()

# 每帧画之前把手里的东西摆好
func _process(_dt: float) -> void:
	if not station or not station.player: return
	var p: Player = station.player
	var b := p.cam.global_basis
	var flat := Basis(Vector3.UP,p.facing())
	var seen: bool = p.third_person and p._avatar.visible
	if ladder=="扛着":
		var at := p.global_position+flat*Vector3(0.4,1.22,0.0)
		if not seen: at = p.cam.global_position+flat*Vector3(0.42,-0.42,0)
		_mesh.global_transform = Transform3D(flat*Basis(Vector3.UP,PI/2)*Basis(Vector3.RIGHT,PI/2),at-flat*Vector3(0,0,-1)*1.5)
		if seen: p._avatar.reach(1,Vector3(0.38,1.2,-0.3))
	if arms and cat:
		if seen:
			cat.global_transform = Transform3D(p._avatar.global_basis.orthonormalized()*Basis(Vector3.UP,-1.3),p._avatar.global_transform*Vector3(0,1.0,-0.34))
			for i in 2: p._avatar.reach(i,Vector3((i*2-1)*0.13,1.03,-0.38))
		else: cat.global_transform = Transform3D(b*Basis(Vector3.UP,-1.3),p.cam.global_position+b*Vector3(0.05,-0.56,-0.62))

# ───────── 火边的人 ─────────
func add_victim(fire: Node3D) -> void:
	victim = Walker.new()
	victim.dress(Look.look(0,"出租车司机",1,2,41,17) if fire.kind=="轿车" else Look.look(1,"在外地饭店打工",1,2,38,23))
	station.add_child(victim)
	victim.position = fire.position+fire.basis*Vector3(2.7,0.4,1.2)
	victim.settle()
	follow = false
	safe = false
	_help_ = station._handle(victim,Vector3.ZERO,Vector3(0.75,1.5,0.75),func() -> String: return "" if follow else "问问怎么样了" if safe else "扶起来，往外走",_lift)

func _lift() -> void:
	if safe:
		station._say("好多了，刚才吸了两口烟，腿都软了。多亏你们来得快")
		return
	if station.gun.kind:
		station._say("手里拿着%s，先放回去再扶人"%station.gun.kind)
		return
	follow = true
	station._say("他扶着你站起来了。慢点走，带到离火远的地方")

func _victim(dt: float) -> void:
	if not victim: return
	var fire: Node3D = station.fire
	if not safe and (not fire or fire.out or victim.position.distance_to(fire.position)>SAFE):
		safe = true
		if follow and fire and not fire.out:
			station._bonus(30,"人带到安全的地方了")
		follow = false
	var p: Player = station.player
	var here: Vector3 = station.to_local(p.global_position)
	if follow:
		var gap := victim.position.distance_to(here)
		if gap>5.5 or p.riding or p.flying:
			follow = false
			station._say("他跟不上，又蹲下了。回去再扶一把")
		else:
			if victim.go(here,minf(2.3,1.2+gap*0.5),dt,1.05,true):
				victim.stand(victim.face(here))
				victim.actor.tired(Time.get_ticks_msec()*0.004)
		return
	if safe: victim.stand(victim.face(here))
	else:
		# 蹲着捂嘴咳
		_cough += dt
		var a = victim.actor
		a.reset_pose(false)
		a.rotation.y = victim.face(here) if victim.position.distance_to(here)<9 else 0.6
		a.position = Vector3.ZERO
		a.squat(1.05)
		a.bend(-0.45-0.12*maxf(0,sin(_cough*7))*float(fmod(_cough,3.0)<1.3))
		a.reach(0,a.body.transform*Vector3(0,1.38,-0.17))
		a.reach(1,a.body.transform*Vector3(0.12,0.85,-0.38))

# ───────── 每一步 ─────────
func tick(dt: float) -> void:
	_victim(dt)
	_hands()
	if ladder!="车上" and station.player.riding==station.truck: rack("梯子收回车上了")
	if not cat: return
	var here: Vector3 = station.to_local(station.player.global_position)
	var far := here.distance_to(_tree)
	owner_.stand(owner_.face(here if far<14 else _tree))
	if _over<0:
		for i in 2: if far>=4 and not arms: owner_.actor.reach(i,owner_.actor.body.transform*Vector3((i*2-1)*0.2,1.62,-0.32))
		since += dt
		_cry -= dt
		if _cry<=0 and not arms:
			_cry = randf_range(4,8)
			_voice.global_position = cat.global_position
			_voice.play()
		if since>QUIT and far>90:
			station._say("%s上的小猫自己下来了"%label)
			station._stand_down()
			clear()
	else:
		_over = maxf(0,_over-dt)
		if _over<=0 and far>45: clear()

func clear_victim() -> void:
	if not victim: return
	_drop_handle(_help_)
	victim.queue_free()
	victim = null
	follow = false

func clear() -> void:
	rack()
	if not cat: return
	arms = false
	_drop_handle(_talk)
	cat.queue_free()
	owner_.queue_free()
	cat = null
	owner_ = null
	_over = -1.0
	label = ""

func reset() -> void:
	if not station: return
	clear()
	clear_victim()
	_hands()
