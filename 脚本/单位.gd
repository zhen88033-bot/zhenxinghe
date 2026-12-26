extends Node3D
## 能去上班的地方都从这儿来：管事的坐在哪儿、红纸贴在哪儿、工服柜、付现钱，还有里头的人怎么走路。
## 房子和活各写各的（环卫.gd、便民店.gd、剧场.gd），应聘到领钱那一套在 岗位.gd。
const Post := preload("res://脚本/岗位.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const FONT := preload("res://资源/字体.tres")
const WHITE := Color("eceeea")
const DARK := Color("33393d")
const STEEL := Color("b9bec1")
const AWAKE := 240.0

var world: Travel
var player: Player
var hud
var post := Post.new()
# 下面几样各单位在 _init 里写好
var boss := ""
var trade := ""            # 手机求职页归在哪一类，空的直接列出来
var radio := "对讲机里"    # 不在跟前时怎么喊你
var shift := Vector2(4.0,20.0)      # 管事的几点到几点在
var chief_yaw := 0.0       # 没人理他时朝哪边坐
var gate := Vector3.ZERO   # 门口，导航指到这儿
var doorway := 4.5         # 门口那段路边留多宽，一半
var chief := Errands.Walker.new()
var _look := -1.0          # 抬头要一会儿
var _paying := 0.0
var _cash := MeshInstance3D.new()
var _paper: Node3D         # 红纸，缺人才贴
var _lamps: Array[Light3D] = []
var _awake := false
var _held: Node3D          # 正按住 E 的那样东西

func _done(s: Shaper, title: String, reach := 0.0) -> MeshInstance3D:
	var mi := s.build(title)
	mi.visibility_range_end = reach
	add_child(mi)
	return mi

func _word(words: String, at: Vector3, h: float, ink := WHITE, yaw := 0.0, parent: Node3D = self) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = h/64
	l.modulate = ink
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = clampf(h*220,24,200)
	parent.add_child(l)
	return l

func _lamp(at: Vector3, reach: float, power: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = power
	l.light_color = Color("ffe2b4")
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45
	l.distance_fade_length = 12
	add_child(l)
	_lamps.append(l)
	return l

## 招工的红纸，at 是纸当中，朝 +Z
func _red_paper(at: Transform3D, title: String, rows: String, tint := Color("e8412f")) -> void:
	_paper = Node3D.new()
	add_child(_paper)
	var s := Shaper.quick()
	s.quad(Vector3(-0.56,-0.5,0),Vector3(0.56,-0.5,0),Vector3(0.56,0.5,0),Vector3(-0.56,0.5,0),Vector3.BACK,Shaper.PLAIN,tint)
	for x: float in [-0.5,0.5]: s.box(x-0.05,0.44,0,x+0.05,0.5,0.003,Shaper.PLAIN,Color("ded9c4"))
	_paper.add_child(s.build("红纸"))
	_paper.transform = at
	_word(title,Vector3(0,0.3,0.006),0.19,Color("ffe9a8"),0,_paper)
	_word(rows,Vector3(0,-0.12,0.006),0.084,Color("ffe9a8"),0,_paper)

## 地图、告示上叫得出名字的一块地
func _place_name(half: Vector2) -> void:
	var a := Area3D.new()
	a.name = String(name)
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(half.x*2,10,half.y*2)
	a.add_child(cs)
	add_child(a)
	a.position.y = 4.5

## 门口在市区坐标的哪儿，步道上的长椅、花箱让开它
func door() -> Vector2:
	var p := transform*gate
	return Vector2(p.x,p.z)

func link_post(job: String, travel: Travel, owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	add_child(post)
	post.link(self,job,travel,owner_hud)
	post.changed.connect(_changed)
	hud.atlas.places[String(name)] = hud.atlas._city+door()
	_changed()

func _changed() -> void: if _paper: _paper.visible = post.hiring()   # 界面比市区先好，那会儿还没搭

# ───────── 管事的 ─────────
func _person(woman: bool, job: String, age: int, person_seed: int) -> Node3D:
	var a := Actor.new()
	a.gear = false
	a.long_hair = woman
	a.look = Looks.look(int(woman),job,1,person_seed%4,age,person_seed)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	return a

func _chief(a: Node3D, at: Vector3, yaw: float) -> void:
	chief.actor = a
	chief.at = at
	chief.yaw = yaw
	chief_yaw = yaw
	var s := Spot.make(a,Vector3(0,0.3,0),Vector3(0.85,1.5,0.85),"",func() -> void: if _look<0: _look = 0.0)
	s.words = func() -> String: return "领工钱 ¥%d"%post.row().owed if not post.duty and post.row().owed>0 else "跟%s说话"%boss
	a.set_meta("spot",s)
	_cash.mesh = _note()
	_cash.hide()
	add_child(_cash)

func boss_near() -> bool:
	return chief.actor.visible and to_global(chief.at).distance_to(player.global_position)<5.0

func boss_in() -> bool:
	var h: float = world.day_night.hour
	return h>=shift.x and h<shift.y

func hand_over(_sum: int) -> void: _paying = 2.6

func _note() -> Mesh:
	var s := Shaper.quick()
	for k in 3: s.box(-0.07+k*0.012,0.002*k,-0.035,0.07+k*0.012,0.002*k+0.001,0.035,Shaper.PLAIN,[Color("c8505a"),Color("5f8f6b"),Color("c8505a")][k])
	return s.mesh()

## 没人找他时手里忙什么
func _idle(_a: Node3D, _t: float) -> void: pass

func _tick_chief(dt: float) -> void:
	var a: Node3D = chief.actor
	a.visible = boss_in()
	a.get_meta("spot").collision_layer = 2 if a.visible else 0
	if not a.visible: return
	var to := to_local(player.global_position)-chief.at
	var talking: bool = _look>=0 or _paying>0 or hud.asks.visible and hud.asks.who==boss
	chief.yaw = lerp_angle(chief.yaw,atan2(-to.x,-to.z) if talking and to.length()<6 else chief_yaw,1-exp(-dt*5))
	a.position = chief.at+Vector3.UP*(0.42-0.83*a.scale.y)
	a.sit(chief.yaw)
	if _paying>0:
		_paying -= dt
		a.reach(1,Vector3(0.06,1.12,-0.55))
		_cash.show()
		_cash.global_position = a.hands[1].global_position+Vector3.UP*0.03
		_cash.global_rotation = Vector3(0.3,a.global_rotation.y,0)
	else:
		_cash.hide()
		if not talking: _idle(a,Time.get_ticks_msec()*0.001)
	if _look>=0:
		_look += dt
		if _look>0.9:
			_look = -1.0
			if to.length()<5: post.meet()

# ───────── 走路 ─────────
## 脚下多高，本地坐标
func _floor(p: Vector3) -> float: return p.y

func _go(w: Errands.Walker, to: Vector3, pace: float, dt: float) -> bool:
	var d := Vector2(to.x-w.at.x,to.z-w.at.z)
	if d.length()<0.08:
		w.speed = 0
		return true
	w.speed = pace
	var step := d.limit_length(pace*dt)
	w.at += Vector3(step.x,0,step.y)
	w.yaw = lerp_angle(w.yaw,atan2(-d.x,-d.y),1-exp(-dt*8))
	w.phase += dt*pace*2.9/w.actor.scale.y
	w.at.y = lerpf(w.at.y,_floor(w.at),0.25)
	return false

func _pose(w: Errands.Walker) -> void:
	w.actor.position = w.at
	w.actor.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-w.speed))

## 手里已经有东西（店里的箱子、快递、搬家的家当）就腾不出手，免得两样抢着拿
func hands_full() -> bool:
	if not is_instance_valid(player.spare): return false
	post.say("先把手里的东西放下")
	return true

# ───────── 按住 E ─────────
func pressing() -> bool:
	if player._key(KEY_E)>0: return true
	return player.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## 按着 E 又一直对准 spot
func holding(spot: Node3D) -> bool:
	if _held==null or _held!=spot: return false
	if pressing() and player.target==spot: return true
	_held = null
	return false
