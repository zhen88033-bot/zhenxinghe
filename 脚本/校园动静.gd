extends Node3D
## 小学校园里会动、能动手的东西：升降国旗、走时的钟、滚动的电子屏、上下课铃、秋千、足球、长绳，还有课间出来玩的学生。
## 星河小学和全市的实验小学共用。坐标都是学校自己的。人走开就停，学生也收走。
## 学生按钟点从教室走出来、玩、听到铃再走回去，玩家随时能凑过去跳绳、踢球、荡秋千，也随时能走开。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Story := preload("res://脚本/人生档案.gd")
const Course := preload("res://脚本/小学课程.gd")
const Sound := preload("res://脚本/东院生气.gd")
const FONT := preload("res://资源/字体.tres")
const AWAKE := 150.0
const LESSON := 40
const ROPE_R := 0.88        # 长绳中段离手多低
const TURN := 1.7           # 长绳几秒一圈
const BALL_R := 0.13
const TUNE := [0,0,7,7,9,9,7,5,5,4,4,2,2,0,7,7,5,5,4,4,2,7,7,5,5,4,4,2,0,0,7,7,9,9,7,5,5,4,4,2,2,0]
const NAMES := ["小雨","晨晨","乐乐","朵朵","航航","安安","妞妞","豆豆","阳阳","可可","果果","童童"]

var city: City
var title := ""
var kids := []              # {a 人, path 从玩的地方到教室的路, long 路长, u 走了多远, play 玩什么, seat 座位朝向, name}
var _plan := []             # 学生的安排，人走近了才一个个请出来
var _flag: MeshInstance3D
var _flag_at := Vector3.ZERO
var _flag_top := 10.0
var _flag_u := 0.0
var _flag_want := -1.0      # 有人动手升降过就听他的，过一天再回到自动
var _flag_day := -1
var _hands: Array[MeshInstance3D] = []
var _led: Label3D
var _led_words := ""
var _bell: AudioStreamPlayer3D
var _ringing := 0.0
var _last_bell := -1
var _swings := []           # {node, angle, speed}
var _riding := -1
var _ball: MeshInstance3D
var _ball_home := Vector3.ZERO
var _speed := Vector3.ZERO
var _field := Rect2()
var _goals := []            # [球门中心, 朝哪边进]
var _goal_wait := 0.0
var _rope: Node3D
var _rope_at := Vector3.ZERO
var _jumps := 0
var _best := 0
var _turned := 0
var _piano: AudioStreamPlayer3D
var _note := 0
var _clock := 0.0
var _slow := 0.0
var _awake := false

func setup(parent: City, school: String) -> void:
	name = "校园动静"
	city = parent
	title = school

func say(words: String) -> void: city.travel.notice.emit(words)
func hour() -> float: return city.travel.day_night.hour
func school_day() -> bool: return Story.school_day(city.travel.day_night.date)

## 现在第几节，课间和放学后是 -1
static func period(h: float) -> int:
	var minute := floori(h*60+0.0001)
	for i in Course.START.size(): if minute>=Course.START[i] and minute<Course.START[i]+LESSON: return i
	return -1

# ───────── 摆东西 ─────────
## 旗杆底在 at，旗能升到离地 top 米
func flag(at: Vector3, top: float) -> void:
	_flag_at = at
	_flag_top = top
	_flag = MeshInstance3D.new()
	_flag.name = "国旗"
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(2.4,1.6)
	cloth.subdivide_width = 20
	cloth.subdivide_depth = 6
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/国旗.gdshader")
	cloth.material = m
	_flag.mesh = cloth
	_flag.extra_cull_margin = 2
	add_child(_flag)
	var spot := Spot.make(self,at+Vector3(0,0.3,0),Vector3(0.6,1.8,0.6),"",_pull)
	spot.words = func() -> String: return "拉绳升旗　%d%%"%roundi(_want()*100) if _want()<0.99 else "拉绳降旗"

func _want() -> float:
	if _flag_want>=0: return _flag_want
	return smoothstep(6.8,7.0,hour())*(1.0-smoothstep(17.8,18.0,hour()))

var _lowering := false
func _pull() -> void:   # 一把一把地拉，拉八下到头
	var now := _want()
	if now>=0.99: _lowering = true
	elif now<=0.01: _lowering = false
	_flag_want = clampf(snappedf(now,0.125)+(-0.125 if _lowering else 0.125),0,1)
	_flag_day = city.travel.day_night.date
	if _flag_want==1.0: say("国旗升到顶了")
	elif _flag_want==0.0: say("国旗降下来了，叠好收起")

## 墙上的钟，指针跟游戏里的时间走
func clock(at: Vector3, yaw: float, r: float) -> void:
	var o := Node3D.new()
	o.position = at
	o.rotation.y = yaw
	add_child(o)
	var s := Shaper.new()
	s.tube(Vector3(0,0,-0.06),Vector3(0,0,0.05),r*1.1,r*1.1,40,Shaper.METAL,Color("3b464d"),true)
	s.tube(Vector3(0,0,0.05),Vector3(0,0,0.06),r,r,40,Shaper.PLAIN,Color("f3f0e4"),true)
	for i in 12:
		s.push(Transform3D(Basis(Vector3.BACK,-i*TAU/12),Vector3.ZERO))
		s.box(-r*0.025,r*(0.76 if i%3 else 0.68),0.06,r*0.025,r*0.92,0.07,Shaper.PLAIN,Color("2a3238"))
		s.pop()
	o.add_child(s.build("钟面"))
	_hands.clear()
	for q in [[r*0.52,r*0.05,0.075],[r*0.8,r*0.032,0.085]]:
		var h := Shaper.new()
		h.box(-q[1],-r*0.12,q[2],q[1],q[0],q[2]+0.008,Shaper.PLAIN,Color("1f262b"))
		var mi := h.build("指针")
		o.add_child(mi)
		_hands.append(mi)

## 电子屏上滚动的字
func led(at: Vector3, yaw: float, size: float) -> void:
	_led = Label3D.new()
	_led.font = FONT
	_led.font_size = 48
	_led.pixel_size = size/48
	_led.outline_size = 0
	_led.modulate = Color("ff5a35")
	_led.shaded = false
	_led.visibility_range_end = 80
	_led.position = at
	_led.rotation.y = yaw
	add_child(_led)

func _led_text() -> String:
	var day: DayNight = city.travel.day_night
	var d := Time.get_date_dict_from_unix_time(int(day.date*86400))
	var now := period(day.hour) if school_day() else -1
	return "欢迎来到%s　　%d月%d日 星期%s　%s　　%s　　好好学习 天天向上　　"%[title,d.month,d.day,"日一二三四五六"[d.weekday],day.weather.get_slice(" · ",1),
		"第%d节课正在进行"%(now+1) if now>=0 else ("课间活动，注意安全" if school_day() and day.hour>7.3 and day.hour<17.5 else "校园开放，欢迎来运动")]

func bell(at: Vector3) -> void:
	var rate := 16000
	var out := PackedFloat32Array()
	for i in rate:
		var t := float(i)/rate
		out.append((sin(TAU*930*t)+0.6*sin(TAU*2150*t)+0.3*sin(TAU*3420*t))*exp(-fposmod(t,1.0/18)*20))
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = Sound._pack(out,rate,true)
	_bell.unit_size = 9
	_bell.max_distance = 130
	_bell.volume_db = -11
	_bell.position = at
	add_child(_bell)

## 双人秋千架。座位能荡：W 往前蹬，松手慢慢停，后退或跳就下来
func swing(at: Vector3, yaw: float) -> void:
	var o := Node3D.new()
	o.position = at
	o.rotation.y = yaw
	add_child(o)
	var s := Shaper.new()
	for x: float in [-2.1,2.1]:
		for z: float in [-1.0,1.0]: s.tube(Vector3(x,0,z),Vector3(x,2.75,0),0.05,0.05,10,Shaper.PAINT,Color("4d7fb5"))
		s.tube(Vector3(x,0.9,-0.68),Vector3(x,0.9,0.68),0.03,0.03,8,Shaper.PAINT,Color("4d7fb5"))
		s.col(x-0.06,0,-1,x+0.06,2.6,1)
	s.tube(Vector3(-2.2,2.75,0),Vector3(2.2,2.75,0),0.06,0.06,12,Shaper.PAINT,Color("d8694f"),true)
	s.box(-2.8,0.0,-2.6,2.8,0.03,2.6,Shaper.TRACK,Color("3f7a74"))
	o.add_child(s.build("秋千架"))
	for x: float in [-0.95,0.95]:
		var hang := Node3D.new()
		hang.position = Vector3(x,2.72,0)
		o.add_child(hang)
		var q := Shaper.new()
		for k: float in [-0.24,0.24]: q.tube(Vector3(k,0,0),Vector3(k,-2.2,0),0.012,0.012,6,Shaper.METAL,Color("8e979b"))
		q.box(-0.28,-2.24,-0.12,0.28,-2.2,0.12,Shaper.PAINT,Color("e3ab3f"))
		hang.add_child(q.build("座"))
		var i := _swings.size()
		_swings.append({node=hang,angle=0.0,speed=0.0})
		Spot.make(hang,Vector3(0,-2.45,0),Vector3(0.7,0.9,0.5),"坐上去荡秋千",_ride.bind(i))

func _ride(i: int) -> void:
	var p := city.travel.player
	if p.locked or p.held or p.riding: return
	_riding = i
	p.held = true
	p.velocity = Vector3.ZERO
	p.sunk = p._cam_y*0.53-0.45
	p.look_to((_swings[i].node as Node3D).get_parent().global_rotation.y,0)
	_swings[i].speed = 0.5

func _off() -> void:
	if _riding<0: return
	var p := city.travel.player
	var hang: Node3D = _swings[_riding].node
	var frame: Node3D = hang.get_parent()
	_riding = -1
	p.held = false
	p.sunk = 0.0
	p.global_position = frame.to_global(Vector3(hang.position.x,0.1,-1.5))
	p.hint.emit("")

## 足球：跑过去就带着走，按 E 大脚。field 是球能滚的范围，goals 是两边球门
func ball(home: Vector3, field: Rect2, goals: Array) -> void:
	_ball_home = home
	_field = field
	_goals = goals
	_ball = MeshInstance3D.new()
	_ball.name = "足球"
	var s := Shaper.new()
	s.ell(Vector3.ZERO,Vector3.ONE*BALL_R,20,12,Shaper.GLOSS,Color("f0eee6"))
	var g := (1+sqrt(5.0))/2
	for v: Vector3 in [Vector3(0,1,g),Vector3(0,1,-g),Vector3(0,-1,g),Vector3(0,-1,-g),Vector3(1,g,0),Vector3(1,-g,0),Vector3(-1,g,0),Vector3(-1,-g,0),Vector3(g,0,1),Vector3(g,0,-1),Vector3(-g,0,1),Vector3(-g,0,-1)]:
		var n := v.normalized()
		s.tube(n*BALL_R*0.955,n*BALL_R*1.004,0.047,0.036,5,Shaper.GLOSS,Color("26292c"),true)
	_ball.mesh = s.mesh()
	_ball.visibility_range_end = 90
	_ball.position = home
	add_child(_ball)
	Spot.make(self,Vector3.ZERO,Vector3(0.9,1.3,0.9),"大脚踢出去",_kick).name = "踢球"

func _kick() -> void:
	var look: Vector3 = global_basis.inverse()*-city.travel.player.cam.global_basis.z
	_speed = Vector3(look.x,0,look.z).normalized()*13+Vector3.UP*(3.4+maxf(0,look.y)*7)

## 长绳：两个孩子摇，人走到中间，绳扫到脚边时跳起来
func rope(at: Vector3) -> void:
	_rope_at = at
	_rope = Node3D.new()
	_rope.position = at+Vector3.UP*(ROPE_R+0.05)
	add_child(_rope)
	var s := Shaper.new()
	var pts := []
	for i in 25:
		var f := i/12.0-1.0
		pts.append(Vector3(f*2.4,-ROPE_R*(1-f*f),0))
	s.path(pts,0.016,6,Shaper.CLOTH,Color("e6a432"))
	_rope.add_child(s.build("长绳"))

## 音乐室的钢琴，按一下弹一个音，连着按就是《小星星》
func piano(at: Vector3) -> void:
	_piano = AudioStreamPlayer3D.new()
	var rate := 22050
	var out := PackedFloat32Array()
	for i in int(rate*1.6):
		var t := float(i)/rate
		var v := 0.0
		for k in 6: v += sin(TAU*261.63*(k+1)*t*(1+0.0004*k*k))*exp(-t*(2.2+k*1.3))/pow(k+1,1.25)
		out.append(v*minf(1,t*300))
	_piano.stream = Sound._pack(out,rate)
	_piano.max_distance = 40
	_piano.max_polyphony = 4
	_piano.position = at
	add_child(_piano)
	var spot := Spot.make(self,at-Vector3.UP*0.3,Vector3(1.0,0.9,1.6),"弹钢琴",func() -> void:
		_piano.pitch_scale = pow(2,TUNE[_note%TUNE.size()]/12.0)
		_piano.play()
		_note += 1
		if _note%TUNE.size()==0: say("《小星星》弹完了一遍"))
	spot.words = func() -> String: return "弹钢琴　按一下一个音"

## 安排一个学生：path 从玩的地方走到教室里，play 玩什么，face 坐下时朝哪边（弧度），NAN 就是进楼看不见
func pupil(path: Array, play: String, face := NAN) -> void:
	_plan.append([path,play,face])

# ───────── 每一帧 ─────────
func _physics_process(dt: float) -> void:
	var world := city.travel
	if not world: return
	var here := to_local(world.player.global_position)
	var near := world.in_city and is_visible_in_tree() and Vector2(here.x,here.z).length()<AWAKE
	if near!=_awake:
		_awake = near
		if near: _flag_u = _want()
		else: _sleep()
	if not near: return
	_clock += dt
	_slow -= dt
	if _slow<=0:
		_slow = 0.2
		_tick()
	if _flag:
		_flag_u = move_toward(_flag_u,_want(),dt*0.16)
		_flag.visible = _flag_u>0.01
		_flag.position = _flag_at+Vector3(1.26,lerpf(1.7,_flag_top,_flag_u),0)
	_swing(dt)
	if _ball: _roll(here,dt)
	if _rope: _skip(here,dt)

# 摆姿势费时，一帧只摆一次，不跟着物理步走；离得越远摆得越稀
func _process(dt: float) -> void:
	if _awake and not kids.is_empty(): _children(dt)

func _sleep() -> void:
	_off()
	for k in kids: k.a.queue_free()
	kids.clear()
	if _bell: _bell.stop()

func _tick() -> void:
	var h := hour()
	if _flag_want>=0 and city.travel.day_night.date!=_flag_day: _flag_want = -1
	if _hands.size()==2:
		_hands[0].rotation.z = -fposmod(h,12)*TAU/12
		_hands[1].rotation.z = -fposmod(h,1)*TAU
	if _led:
		_led_words = _led_text()
		var from := int(_clock*4)%_led_words.length()
		_led.text = (_led_words+_led_words).substr(from,14)
	var now := period(h) if school_day() else -1
	if now!=_last_bell:
		if _bell and _last_bell!=-2 and _clock>1: _ringing = 3.2
		_last_bell = now
	if _bell:
		_ringing -= 0.2
		if _ringing>0 and not _bell.playing: _bell.play()
		elif _ringing<=0 and _bell.playing: _bell.stop()
	if kids.size()<(_plan.size() if school_day() else ceili(_plan.size()*0.5)) and _outside_hours()<2: _invite(kids.size())
	elif _outside_hours()==2 and not kids.is_empty():
		for k in kids: k.a.queue_free()
		kids.clear()

## 0 在上课，1 在外头玩，2 学校里没有学生
func _outside_hours() -> int:
	var h := hour()
	if city.travel.day_night.climate.y>0.5 and not school_day(): return 2
	if not school_day(): return 1 if h>=9 and h<17.5 else 2
	if h<7.3 or h>=17.5: return 2
	return 0 if period(h)>=0 or city.travel.day_night.climate.y>0.5 else 1

func _invite(i: int) -> void:
	var q: Array = _plan[i]
	var a := Actor.new()
	a.gear = false
	var id := absi(hash(title))%5000+i*7
	a.classmate({k=id,s="女" if i%2 else "男"})
	a.scale = Vector3.ONE*(0.70+0.02*(id%5))
	add_child(a)
	for g: Node in a.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 75
	var long := 0.0
	var path: Array = q[0]
	for j in path.size()-1: long += path[j].distance_to(path[j+1])
	var kid := {a=a,path=path,long=long,u=long if _outside_hours()==0 else 0.0,play=q[1],face=q[2],name=NAMES[id%12],i=i,phase=i*1.7,wait=i*0.02}
	kids.append(kid)
	Spot.make(a,Vector3.ZERO,Vector3(0.7,1.8,0.7),"和%s说话"%kid.name,_chat.bind(kid))

func _chat(k: Dictionary) -> void:
	if _outside_hours()==0: return say("%s：嘘，上课呢。"%k.name)
	say(k.name+"："+{"摇绳":"站到绳子中间来，绳子到脚边就跳！最多跳了 %d 个。"%_best,"追跑":"来呀，看你追不追得上我！","乒乓":"等我这局打完，你来接。","拍球":"我一口气能拍一百下。",
		"跑步":"我在练接力，这是第三圈。","看书":"我在看《十万个为什么》。","看旗":"今天轮到我们班升旗。"}.get(k.play,"下课一起玩吧！"))

# ───────── 秋千、球、绳 ─────────
func _swing(dt: float) -> void:
	for i in _swings.size():
		var w: Dictionary = _swings[i]
		w.speed += -9.8/2.2*sin(w.angle)*dt
		w.speed *= exp(-dt*(0.10 if i==_riding else 0.35))
		if i==_riding:
			var p := city.travel.player
			if p.locked or not city.travel.in_city or p._key(KEY_S)+p._key(KEY_SPACE)>0:
				_off()
				continue
			if p._key(KEY_W)>0 and absf(w.angle)<0.95: w.speed += (signf(w.speed) if absf(w.speed)>0.02 else 1.0)*0.75*dt
		elif absf(w.speed)<0.02 and absf(w.angle)<0.02: w.speed += 0.03*city.travel.day_night.climate.x*sin(_clock)
		w.angle += w.speed*dt
		w.node.rotation.x = w.angle
		if i==_riding:
			var p := city.travel.player
			p.carried(w.node.to_global(Vector3(0,-2.2+p._cam_y*0.47,0)),0.0,dt)
			p.hint.emit("按住前进往高荡　后退下来")

func _roll(here: Vector3, dt: float) -> void:
	var b := _ball.position
	var flat := Vector3(b.x-here.x,0,b.z-here.z)
	var v := global_basis.inverse()*city.travel.player.velocity
	v.y = 0
	if flat.length()<0.55 and absf(here.y-_ball_home.y)<1.0 and v.length()>0.5 and v.dot(flat)>0 and not city.travel.player.riding:
		_speed = flat.normalized()*maxf(2.0,v.length()*1.35)+Vector3.UP*0.5
	var floor_y := _ball_home.y
	_speed.y -= 9.8*dt
	b += _speed*dt
	if b.y<floor_y:
		b.y = floor_y
		_speed.y = -_speed.y*0.55 if _speed.y<-1.0 else 0.0
		var ground := Vector2(_speed.x,_speed.z)*exp(-dt*0.75)
		if ground.length()<0.05: ground = Vector2.ZERO
		_speed.x = ground.x
		_speed.z = ground.y
	for goal in _goals:
		var d: Vector3 = b-goal[0]
		if absf(d.z)<2.4 and d.y<2.0 and signf(d.x)==goal[1] and absf(d.x)<1.3 and _goal_wait<=0:
			_goal_wait = 2.0
			say("球进了！")
	if _goal_wait>0:
		_goal_wait -= dt
		_speed *= exp(-dt*6)
		if _goal_wait<=0:
			b = _ball_home
			_speed = Vector3.ZERO
	for axis: int in [0,2]:   # 碰到场边就弹回来，不滚丢
		var lo := _field.position[axis/2]
		var hi := _field.end[axis/2]
		if b[axis]<lo or b[axis]>hi:
			b[axis] = clampf(b[axis],lo,hi)
			_speed[axis] *= -0.45
	_ball.position = b
	var ground := Vector3(_speed.x,0,_speed.z)
	if ground.length()>0.05: _ball.basis = (Basis(Vector3.UP.cross(ground).normalized(),ground.length()*dt/BALL_R)*_ball.basis).orthonormalized()
	(get_node("踢球") as Node3D).position = b-Vector3.UP*0.4

func _skip(here: Vector3, dt: float) -> void:
	var on := kids.any(func(k: Dictionary) -> bool: return k.play=="摇绳" and k.u<=0) and _outside_hours()==1
	_rope.visible = on
	if not on: return
	_rope.rotation.x += TAU/TURN*dt
	var laps := floori(_rope.rotation.x/TAU)
	if laps==_turned: return
	_turned = laps   # 绳子正好扫过脚底
	var d := here-_rope_at
	if absf(d.x)>1.2 or absf(d.z)>0.75 or d.y>2:
		if _jumps>0: say("一共跳了 %d 个，最多 %d 个"%[_jumps,_best])
		_jumps = 0
		return
	if d.y>0.12:
		_jumps += 1
		_best = maxi(_best,_jumps)
		say("%d 个！"%_jumps)
	else:
		if _jumps>0: say("绊住了。跳了 %d 个，最多 %d 个"%[_jumps,_best])
		else: say("绳子到脚边时跳起来")
		_jumps = 0

# ───────── 学生 ─────────
func _along(path: Array, u: float) -> Array:   # [位置, 方向]
	for j in path.size()-1:
		var l: float = path[j].distance_to(path[j+1])
		if u<=l or j==path.size()-2: return [path[j].lerp(path[j+1],clampf(u/maxf(l,0.001),0,1)),(path[j+1]-path[j]).normalized()]
		u -= l
	return [path[0],Vector3.FORWARD]

func _children(dt: float) -> void:
	var mode := _outside_hours()
	var eye := to_local(city.travel.player.global_position)
	for k in kids:
		var a: Node3D = k.a
		var away := a.position.distance_to(eye)
		k.wait += dt
		if k.wait<(0.0 if away<9 else 0.034 if away<20 else 0.09 if away<45 else 0.25): continue
		var gone: float = k.wait
		k.wait = 0.0
		_child(k,a,mode,gone)

func _child(k: Dictionary, a: Node3D, mode: int, dt: float) -> void:
	var goal: float = k.long if mode==0 else 0.0
	if k.u!=goal:
		var pace: float = 2.3+0.2*(k.i%4)
		k.u = move_toward(k.u,goal,pace*dt)
		var q := _along(k.path,k.u)
		var d: Vector3 = q[1]*(1.0 if goal>0 else -1.0)
		a.show()
		a.position = q[0]
		k.phase += dt*8.5
		a.pose(atan2(-d.x,-d.z),0,k.phase,false,false,false,false,false,Vector3(0,0,-pace))
		return
	k.phase += dt
	if mode==0:
		if is_nan(k.face): a.hide()
		else:
			a.show()
			a.position = k.path[-1]+Vector3.UP*(0.47-0.83*a.scale.y)
			a.sit(k.face,0.12+0.06*sin(k.phase*0.7),1 if fposmod(k.phase+k.i*5.0,23.0)<3.0 else -1)
		return
	a.show()
	_play(k,a,dt)

func _play(k: Dictionary, a: Node3D, dt: float) -> void:
	var o: Vector3 = k.path[0]
	var t: float = k.phase
	match k.play:
		"追跑","跑步":
			var r := Vector2(4.6,3.2) if k.play=="追跑" else Vector2(_field.size.x*0.62,_field.size.y*0.66)
			var c: Vector3 = o-Vector3(r.x,0,0) if k.play=="追跑" else Vector3(_field.get_center().x,o.y,_field.get_center().y)
			var w := 3.1/((r.x+r.y)/2)
			var g: float = t*w+(0.0 if k.play=="追跑" else k.i*0.35)
			var at: Vector3 = c+Vector3(cos(g)*r.x,0,sin(g)*r.y)
			var d := Vector3(-sin(g)*r.x,0,cos(g)*r.y).normalized()
			# 从站的地方跑进圈里，头一秒并过去
			a.position = a.position.move_toward(at,5.4*dt)
			a.pose(atan2(-d.x,-d.z),0,t*9,false,false,false,false,false,Vector3(0,0,-3.4))
		"摇绳":
			var side := signf(_rope_at.x-o.x)
			a.position = o
			a.pose(-side*PI/2,0,0,false,false)
			var c: float = _rope.rotation.x if _rope else t*3
			a.reach(1,Vector3(0.24+0.12*sin(c),1.18-0.13*cos(c),-0.34))
		"乒乓":
			var side: float = 1.0 if k.i%2 else -1.0
			a.position = o+Vector3(0,0,0.35*sin(t*2.1))
			a.pose(PI/2*side,0,0,false,false)
			a.reach(1,Vector3(0.28*cos(t*4.2),1.22,-0.42+0.12*sin(t*4.2)))
		"拍球":
			a.position = o
			a.pose(k.i*1.3,0,0,false,false)
			a.reach(1,Vector3(0.2,0.98+0.13*absf(sin(t*5)),-0.36))
		"看书":
			a.position = o+Vector3.UP*(0.45-0.83*a.scale.y)
			a.sit(k.face if not is_nan(k.face) else 0.0,0.3)
		_:
			a.position = o
			a.pose(k.i*0.8+0.3*sin(t*0.4),0.1,0,false,false)
			a.reach(0,Vector3(-0.22,1.2+0.06*sin(t*3),-0.3))
