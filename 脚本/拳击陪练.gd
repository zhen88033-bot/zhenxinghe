extends "res://脚本/人生互动.gd"
## 每按一次出一拳；命中后教练蓄力还击，玩家可自行后退或绕开。
const Actor := preload("res://脚本/旅人.gd")
var coach := Actor.new()
var p: Player
var swing := 0.0
var counter := 0.0
var hand := 0
var hits := 0
var taken := 0
var rest := 0.0
var idle := 0.0

func setup(player: Player) -> void:
	p = player
	process_physics_priority = 20
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = .29
	shape.shape.height = 1.72
	shape.position.y = .86
	add_child(shape)
	coach.coat = Color("b83c32")
	coach.grown("工人",false,931)
	add_child(coach)
	coach.rotation.y = PI
	action = punch
	words = prompt_fight
	p.life.restored.connect(reset_round)

func reset_round() -> void:
	swing = 0
	counter = 0
	hits = 0
	taken = 0
	rest = 0
	idle = 0
	coach.pose(PI,0,0,false,false)

func prompt_fight() -> String:
	if rest > 0: return "拳击陪练 · 休息一下"
	if counter > .2: return "对方准备还击 · 后退躲拳"
	return "出拳切磋 · 先中三拳胜  %d : %d" % [hits,taken]

func punch() -> void:
	if swing > 0 or counter > 0 or rest > 0 or p.locked or p.riding or p.flying or p.baby or not p.is_on_floor(): return
	if p.global_position.distance_to(global_position) > 1.18:
		p.notice.emit("靠近陪练再出拳")
		return
	idle = 0
	hand = 1-hand
	swing = .5
	Foley.play(self,Foley.CLOTH,-10)

func _guard(a: Actor, side: int, extension: float, recoil: float) -> void:
	a.bend(-.11-.26*extension+.32*recoil)
	a.head.rotation.x = .26*recoil
	for i in 2:
		var fist := Vector3((i*2-1)*.18,1.4,-.31)
		if i == side: fist = fist.lerp(Vector3((i*2-1)*.1,1.24,-.81),extension)
		a.reach(i,fist)

func _physics_process(dt: float) -> void:
	if rest > 0: rest = maxf(0,rest-dt)
	var delta_pos := p.global_position-global_position
	var distance := delta_pos.length()
	if distance > 3 or not is_visible_in_tree() or p.locked or p.riding or p.flying or p.baby:
		if hits or taken or swing or counter: reset_round()
		return
	var yaw := atan2(-delta_pos.x,-delta_pos.z)
	var before := swing
	swing = maxf(0,swing-dt)
	if before > .3 and swing <= .3:
		if distance < 1.2 and p.target == self:
			hits += 1
			Foley.play(self,Foley.LAND,-6)
			if hits < 3: counter = 1.05
			else: p.notice.emit("切磋获胜  3 : %d" % taken)
		else: p.notice.emit("这一拳落空了")
	if hits > 0 and hits < 3 and taken < 3 and not swing and not counter and distance < 1.32:
		idle += dt
		if idle >= 1.15:
			counter = .86
			idle = 0
	var windup := counter
	counter = maxf(0,counter-dt)
	if windup > .2 and counter <= .2:
		if distance < 1.32:
			taken += 1
			Foley.play(self,Foley.LAND,-6)
			p.notice.emit("被还击了，下一拳记得后退" if taken < 3 else "陪练获胜  %d : 3" % hits)
		else: p.notice.emit("躲开了！靠近再出拳")
	var jab := sin(PI*clampf((.5-swing)/.4,0,1))
	var reply := sin(PI*clampf((.4-counter)/.4,0,1))
	coach.pose(yaw,0,0,false,false)
	_guard(coach,hand,reply,jab if hits else 0.0)
	if counter > .4 and counter < .85: coach.reach(hand,Vector3((hand*2-1)*.35,1.25,-.08))
	if swing or counter:
		var actor := p._avatar
		var first := not p.third_person or not actor.visible
		if first:
			actor.show()
			actor.pose(p.facing(),0,0,false,false,false,false,true)
			var size := actor.scale
			actor.transform = p.cam.transform.translated_local(Vector3(0,-1.47*size.y,0))
			actor.scale = size
		else: actor.rotation.y = yaw+PI
		_guard(actor,hand,jab,reply if distance < 1.32 else 0.0)
	elif hits >= 3 or taken >= 3:
		reset_round()
		rest = 2.0
