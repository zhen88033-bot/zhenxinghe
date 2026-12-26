extends Node
## 爬梯子：玩家自己按 W 往上、S 往下，随时能按 E 松手。训练塔的直梯和靠在树上的拉梯都用它。坐标是消防站里的。
var station: Node3D
var on := false
var foot := Vector3.ZERO     # 站在最下头那一级时脚在哪
var lean := Vector3.UP       # 往上爬一米，人挪多少
var rise := 0.0
var landing := Vector3.INF   # 爬到顶跨上去站在哪；没有就停在顶上
var yaw := 0.0               # 脸朝哪边是梯子
var h := 0.0
var grab := Callable()       # 够得着什么：[提示, 按 E 做什么]，没有就给空数组
var _was := true

func start(from: Vector3, up: float, face: float, slope := Vector3.UP, top := Vector3.INF, high := false) -> bool:
	var p: Player = station.player
	if on or p.locked or p.held or p.riding or p.flying or p.baby: return false
	foot = from
	rise = up
	yaw = face
	lean = slope
	landing = top
	h = up-0.15 if high else 0.15
	on = true
	_was = true
	p.held = true
	p.glide = p.global_position-_at()
	p.look_to(station.global_rotation.y+yaw,0.25 if not high else -0.3)
	station._help()
	return true

func _at() -> Vector3: return station.to_global(foot+lean*h)

func let_go(to := Vector3.INF) -> void:
	if not on: return
	on = false
	grab = Callable()
	var p: Player = station.player
	p.held = false
	p.glide = Vector3.ZERO
	p.velocity = Vector3.ZERO
	if to.is_finite(): p.global_position = station.to_global(to)
	p.hint.emit("")
	station._help()

func tick(dt: float) -> void:
	if not on: return
	var p: Player = station.player
	if p.locked or p.riding or p.flying or not station.travel.in_city: return let_go()
	var way := clampf(p._key(KEY_W)+p._key(KEY_UP)-p._key(KEY_S)-p._key(KEY_DOWN),-1,1)
	var old := h
	h = clampf(h+way*dt*(1.5 if way>0 else 2.0),0,rise)
	if floori(old/0.6)!=floori(h/0.6):
		Foley.play(p, Foley.LADDER, -10.0, 1.06 if floori(h/.6)%2 else .97)
	if h>=rise and way>0 and landing.is_finite(): return let_go(landing)
	if h<=0 and way<0: return let_go(foot+Vector3.UP*0.03)
	p.carried(_at()+Vector3.UP*p._cam_y,0,dt)
	var near: Array = grab.call() if grab.is_valid() else []
	p.hint.emit(near[0] if near else "松手　W 往上爬　S 往下爬")
	var e: bool = p._key(KEY_E)>0
	if e and not _was:
		if near: near[1].call()
		else: let_go()
	_was = e

# 第三人称看得见手脚倒着往上攀。鼠标一动玩家就重摆姿势，所以每帧画之前再摆一次
func _process(_dt: float) -> void:
	if not on or not station.player.third_person: return
	var a: Node3D = station.player._avatar
	if not a.visible: return
	a.reset_pose(false)
	a.rotation = Vector3(0,station.global_rotation.y+yaw,0)
	for i in 2:
		var k := sin(h*PI/0.6+i*PI)
		a.reach(i,Vector3((i*2-1)*0.2,1.5+0.16*k,-0.4))
		a.legs[i].rotation.x = 0.75-0.3*k
		a.knees[i].rotation.x = -1.2+0.3*k
