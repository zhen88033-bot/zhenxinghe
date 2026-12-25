extends "res://脚本/小学楼.gd"
## 全市实验小学共用的一座校园，新小学.gd 在人走近哪所时把它摆到哪所去，换上那所的校名和外墙颜色。
## 坐标从大门算：原点在大门正中，+Z 朝外，学校在 -Z 那边。前院左边游乐场、右边篮球场，楼后头是操场。
## 一年级（1）班随时能进去坐下听课，黑板上写着题，走上去按自己选的答案作答。
const Live := preload("res://脚本/校园动静.gd")
const Seats := preload("res://脚本/校园座.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Story := preload("res://脚本/人生档案.gd")
const Course := preload("res://脚本/小学课程.gd")
const HALF := 46.0
const DEEP := 112.0
const FRONT := -30.0
const PAINTS: Array[Color] = [Color("b9795e"),Color("c2a25c"),Color("7ba295")]
const ROOM := Vector3(-28,0.095,-33.3)   # 一年级（1）班，教室原点在走廊墙中点
const MID := -5.35
var city: City
var title := ""
var live := Live.new()
var seats := Seats.new()
var teacher: Node3D
var _names: Array[Label3D] = []
var _board: Label3D
var _choices: Array[Label3D] = []
var _spots := []
var _question := {}
var _asked := 0
var _lamps := PackedVector3Array()
var _wait := 0.0
var _trees := Node3D.new()

func _init() -> void:
	name = "实验小学"
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false

func build(parent: City) -> void:
	city = parent
	palettes = PAINTS
	facade_color = PAINTS[0]
	primary_desks = true
	var s := Shaper.new(61)
	_yard(s)
	_block(0,FRONT,66,14,4,"教学楼",0,true)
	_front(s)
	_back(s)
	add_child(s.build("院子"))
	add_child(_trees)
	_school_life()
	_classroom()

func _plan(_title: String, level: int, slot: int, _floors: int, _span: float) -> String:
	return "教室" if level<3 else ["阅览室","美术室","音乐室","实验室","微机室","微机室"][slot]

func _name_room(block: Node3D, at: Vector3, _title: String, level: int, slot: int, kind: String) -> void:
	_label(block,at+Vector3(0,2.12,0.14),"%s年级（%d）班"%["一二三四五六"[level*2+int(slot>2)],slot%3+1] if kind=="教室" else kind,0.15)

func _yard(s: Shaper) -> void:
	var pale := Color("b9ab98")
	s.solid_box(-HALF,-0.1,-60,HALF,0.07,-0.6,Shaper.SLAB,Color("9d958a"))
	s.solid_box(-HALF,-0.1,-DEEP,HALF,0.07,-60,Shaper.LAWN,Color("5f7d4f"))
	s.box(-3,0.07,-28.4,3,0.082,-0.6,Shaper.SLAB,pale)
	for x: float in [-3.15,3.0]: s.box(x,0.07,-28.4,x+0.15,0.09,-0.6,Shaper.KERB,Color("80766b"))
	# 游乐场
	s.box(-43,0.07,-26.5,-9,0.084,-6.5,Shaper.TRACK,Color("4f8a86"))
	s.at(-33,0.055,-19)
	Make.slide(s)
	s.pop()
	for i in 9:
		var x := -16.5+floorf(i/3.0)*1.65+(0.0 if i%3==0 else 0.82)
		var z := -9.0+(0.0 if i%3==0 else (-0.42 if i%3==1 else 0.42))
		s.box(x-0.38,0.084,z-0.38,x+0.38,0.092,z+0.38,Shaper.PAINT,BRIGHT[i%4])
		_label(self,Vector3(x,0.1,z),str(i+1),0.4)
		(get_child(-1) as Label3D).rotation = Vector3(-PI/2,-PI/2,0)
	_climber(s,-38,-10.5)
	# 篮球场
	s.box(9,0.07,-26.5,43,0.084,-6.5,Shaper.TRACK,Color("a85f4e"))
	s.at(26,0.086,-16.5)
	_court(s)
	s.pop()
	# 门房：玻璃窗朝着大门里的路
	s.at(9.4,0.07,-3.6)
	s.solid_box(-1.5,0,-1.5,1.5,0.95,1.5,Shaper.WALL_TILE,PLINTH)
	s.solid_box(-1.42,0.95,-1.42,1.42,2.3,1.42,Shaper.GLOSS,Color("5a7684"))
	for x: float in [-1.5,1.4]: for z: float in [-1.5,1.4]: s.box(x,0.95,z,x+0.1,2.3,z+0.1,Shaper.PAINT,CHALK)
	s.box(-1.8,2.3,-1.8,1.8,2.62,1.8,Shaper.PAINT,JADE)
	s.pop()
	_label(self,Vector3(7.56,2.53,-3.6),"门 卫 室",0.24,-PI/2)
	# 旗台
	s.solid_box(-8.6,0.07,-25.2,-4.6,0.3,-22.2,Shaper.QUARTZ,Color("8d4a40"))
	s.tube(Vector3(-6.6,0.3,-23.7),Vector3(-6.6,12,-23.7),0.08,0.045,12,Shaper.CHROME,CHALK)
	s.ell(Vector3(-6.6,12.1,-23.7),Vector3.ONE*0.12,12,8,Shaper.CHROME,Color("e2b74c"))
	s.col(-6.7,0.3,-23.8,-6.5,12,-23.6)
	for q in [[-31.5,-23.5],[-21.5,-13.5],[-11.5,-5.5],[5.5,11.5],[13.5,21.5],[23.5,31.5]]: _planter(s,q[0],-29.1,q[1],-28.1)
	for q in [[-4.6,-8],[4.6,-15],[-4.6,-20.5],[4.6,-25.6],[-30,-47],[30,-47],[0,-55]]: _lamps.append(_lantern(s,q[0],q[1]))
	for q in [[-4.8,-13,PI/2],[4.8,-9.5,-PI/2],[4.8,-20,-PI/2]]: _bench(s,q[0],q[1],q[2])

# 攀爬架：两头梯子，中间一根根横杠
func _climber(s: Shaper, x: float, z: float) -> void:
	s.at(x,0.07,z)
	for k: float in [-0.5,0.5]:
		for u: float in [-2,2]:
			s.tube(Vector3(u,0,k),Vector3(u,2.1,k),0.045,0.045,10,Shaper.PAINT,BRIGHT[3])
			s.col(u-0.05,0,k-0.05,u+0.05,2.1,k+0.05)
		s.tube(Vector3(-2,2.1,k),Vector3(2,2.1,k),0.045,0.045,10,Shaper.PAINT,BRIGHT[1])
	for i in 9: s.tube(Vector3(-1.8+i*0.45,2.1,-0.5),Vector3(-1.8+i*0.45,2.1,0.5),0.022,0.022,8,Shaper.PAINT,BRIGHT[0])
	for u: float in [-2,2]: for i in 5: s.tube(Vector3(u,0.35+i*0.35,-0.5),Vector3(u,0.35+i*0.35,0.5),0.022,0.022,8,Shaper.PAINT,BRIGHT[0])
	s.pop()

func _front(s: Shaper) -> void:
	s.box(-2.8,2.94,FRONT+1.2,2.8,3.72,FRONT+1.5,Shaper.PAINT,Color("20262c"))
	_light(self,Vector3(0,2.5,FRONT+1),6)
	for x: float in [-7.5,-2.5,2.5,7.5]: s.box(x-0.05,14.6,FRONT-0.45,x+0.05,17.2,FRONT-0.37,Shaper.METAL,FRAME)
	for y: float in [15.5,16.9]: s.box(-8.5,y,FRONT-0.42,8.5,y+0.07,FRONT-0.38,Shaper.METAL,FRAME)
	_sign(Vector3(0,16.3,FRONT-0.3),"",1.75,Color("bb263b"))
	_names.append(get_child(-1))
	for q in [["立德",-26.5],["启智",26.5]]: _sign(Vector3(q[1],16.2,FRONT-0.3),q[0],1.4,Color("cf9d3a"))

func _back(s: Shaper) -> void:
	for x: float in [-26,-21.5,-17,17,21.5,26]: _ping_pong(s,x,-52,PI/2)
	for q in [[-31,-24],[-14,-7],[7,14],[24,31]]: _planter(s,q[0],-46.6,q[1],-45.4)
	for x: float in [-10,10]: _bench(s,x,-48,PI)
	s.at(0,0.07,-84)
	_oval(s,18,22,0.004)
	for x: float in [-26,26]: _stripe(s,[Vector3(x,0,-13),Vector3(x,0,13)],0.1,0.03)
	for z: float in [-13,13]: _stripe(s,[Vector3(-26,0,z),Vector3(26,0,z)],0.1,0.03)
	_stripe(s,[Vector3(0,0,-13),Vector3(0,0,13)],0.1,0.03)
	var ring := []
	for i in 41: ring.append(Vector3(4*cos(i*TAU/40),0,4*sin(i*TAU/40)))
	_stripe(s,ring,0.1,0.03)
	for i in 6:   # 起跑线和道次
		s.box(-0.04-10,0.02,17.1+i*0.97,0.04-10,0.027,18.0+i*0.97,Shaper.PLAIN,CHALK)
		_label(self,Vector3(-9.2,0.1,-84+17.55+i*0.97),str(6-i),0.55)
		(get_child(-1) as Label3D).rotation = Vector3(-PI/2,-PI/2,0)
	_goal(s,-26,0,-PI/2,0.02)
	_goal(s,26,0,PI/2,0.02)
	s.pop()
	_stand(s,-28,-59.4,12,0.0)
	for q in [[-43,-60.5],[43,-60.5],[-43,-108],[43,-108]]: _lamps.append(_flood(s,q[0],q[1],atan2(-q[0],-84-q[1])))

func _school_life() -> void:
	add_child(live)
	live.setup(city,"实验小学")
	live.flag(Vector3(-6.6,0.3,-23.7),10.9)
	live.clock(Vector3(0,12.75,FRONT+0.08),0.0,0.95)
	live.led(Vector3(0,3.33,FRONT+1.53),0.0,0.42)
	live.bell(Vector3(0,9,FRONT+1))
	live.swing(Vector3(-23,0.084,-21.5),0.0)
	live.ball(Vector3(0,0.23,-84),Rect2(-31,-102,62,36),[[Vector3(-26,0,-84),-1.0],[Vector3(26,0,-84),1.0]])
	live.rope(Vector3(-22,0.084,-10.5))
	live.piano(Vector3(-8-5+1.15,0.095+10.8+0.7,-33.3+MID))
	var plays := [["摇绳",Vector3(-24.4,0.084,-10.5)],["摇绳",Vector3(-19.6,0.084,-10.5)],["乒乓",Vector3(-15.6,0.084,-13.6)],["乒乓",Vector3(-11.8,0.084,-13.6)],["追跑",Vector3(-26.4,0.084,-15.2)],["拍球",Vector3(17,0.09,-13)],
		["拍球",Vector3(31,0.09,-19)],["看旗",Vector3(-4.0,0.07,-22.0)],["闲聊",Vector3(-12.4,0.07,-27.2)],["闲聊",Vector3(-11.2,0.07,-27.4)],["追跑",Vector3(13.5,0.09,-22.5)],["看书",Vector3(4.8,0.07,-20)]]
	for i in plays.size():
		var row := 1+i%4
		var col := (i*2+i/4)%5
		var side := 1.0 if i%3 else -1.0
		var seat := ROOM+Vector3(-5+3.06+row*1.3,0,MID+(col-2)*2.02+side*0.34)
		var aisle := seat.z+side*0.67
		var at: Vector3 = plays[i][1]
		live.pupil([at,Vector3(clampf(at.x*0.15,-1.1,1.1),0.075,-27.4),Vector3(0.5,0.095,-31.7),Vector3(-24.15,0.095,-31.7),Vector3(-24.15,0.095,-34.3),Vector3(-24.15,0.095,aisle),Vector3(seat.x,0.095,aisle),seat],plays[i][0],PI/2)
	# 前院的乒乓球台给学生打，楼后头六张留给别人
	var s := Shaper.new()
	_ping_pong(s,-13.7,-13.6)
	add_child(s.build("前院球台"))
	var glow := preload("res://脚本/园灯.gd").new()
	add_child(glow)
	glow.setup(city,_lamps)

func _classroom() -> void:
	seats.city = city
	add_child(seats)
	for q in [[0,1,-1.0],[0,2,1.0],[0,3,-1.0]]:   # 头一排空着三个座位
		seats.desk(ROOM+Vector3(-1.94+q[0]*1.3,0.47,MID+(q[1]-2)*2.02+q[2]*0.34),Vector3.LEFT,Vector3(0,0,q[2]*0.67))
	for q in [[-4.8,-13,Vector3.RIGHT],[4.8,-9.5,Vector3.LEFT]]: seats.seat_at(Vector3(q[0],0.49,q[1]),q[2],Vector3(0.8,0.95,1.7),"在长椅上坐会儿")
	for x: float in [-10,10]: seats.seat_at(Vector3(x,0.49,-48),Vector3.FORWARD,Vector3(1.7,0.95,0.8),"在长椅上坐会儿")
	teacher = Actor.new()
	teacher.gear = false
	teacher.coat = Color("7a5a7d")
	teacher.grown("小学老师",true,19,33)
	add_child(teacher)
	teacher.position = ROOM+Vector3(-3.95,0,MID+1.5)
	for g: Node in teacher.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 40
	Spot.make(teacher,Vector3.ZERO,Vector3(0.7,1.8,0.7),"请老师换一道题",_ask)
	for node in get_node("教学楼").get_children():
		if not node is MeshInstance3D or node.position.distance_to(Vector3(-28,0,-3.3))>0.1: continue
		for l in node.find_children("*","Label3D",false,false): if l.text.begins_with("静夜思"): _board = l
	for i in 3:
		var at := ROOM+Vector3(-5+0.2,1.18,MID+(1-i)*1.55)
		_label(self,at,"",0.2,PI/2)
		_choices.append(get_child(-1))
		var spot := Spot.make(self,at-Vector3.UP*0.25,Vector3(0.24,0.5,1.4),"",_answer.bind(i))
		spot.words = func() -> String: return "选「%s」"%_question.options[i] if _question else ""
		_spots.append(spot)

func _ask() -> void:
	_asked += 1
	var day := city.travel.day_night
	var now: int = maxi(0,Live.period(day.hour))
	var week: PackedStringArray = Course.WEEK[clampi(posmod(day.date+3,7),0,4)].split(" ")   # 1970-01-01 是星期四
	_question = Course.question(week[now],2 if week[now]!="数学" else 1+_asked%2,day.date,_asked)
	_question.course = week[now]
	_board.text = "%s\n%s"%[week[now],_question.text]
	_board.position.y = 1.95
	for i in 3: _choices[i].text = "%s. %s"%["ABC"[i],_question.options[i]]

func _answer(i: int) -> void:
	if not _question: return
	if i==_question.answer:
		live.say("老师：对！%s"%["写得真工整。","大家给点掌声。","回座位吧，下一位。"][_asked%3])
		_ask()
	else: live.say("老师：再想想，看清题目。")

func _process(dt: float) -> void:
	_wait -= dt
	if _wait>0 or not city or not city.travel or not teacher: return
	_wait = 0.08
	var on: bool = live._outside_hours()<2 and live.school_day()
	teacher.visible = on
	teacher.get_child(-1).collision_layer = 2 if on else 0
	if on!=not _question.is_empty():
		if on: _ask()
		else:
			_question = {}
			_board.text = "静夜思\n床前明月光，疑是地上霜。\n举头望明月，低头思故乡。"
			_board.position.y = 1.72
			for l in _choices: l.text = ""
		for spot in _spots: spot.collision_layer = 2 if on else 0
	if not on or to_local(city.travel.player.global_position).distance_to(teacher.position)>45: return
	var t := Time.get_ticks_msec()*0.001
	teacher.pose(-PI/2+0.25*sin(t*0.4),0,0,false,false)
	teacher.reach(1,Vector3(0.28+0.06*sin(t*1.7),1.3+0.08*sin(t*2.3),-0.4))

## 摆到一所学校去
func move_to(site: Dictionary, paint: int) -> void:
	live._sleep()
	live._awake = false
	live.title = site.name
	live._led_words = ""
	live._best = 0
	title = site.name
	transform = site.at
	for l in _names: l.text = title
	repaint(paint)
	for n in _trees.get_children(): n.free()
	var s := Shaper.new(absi(hash(title)))
	# 围墙里种一圈，操场四角和多出来的地上撒几棵
	var back: Transform3D = site.at.affine_inverse()
	var area := PackedVector2Array()
	for v: Vector2 in site.poly:
		var q := back*Vector3(v.x,0,v.y)
		area.append(Vector2(q.x,q.z))
	var spots := []
	for z in range(-104,-6,14): for x: float in [-44.4,44.4]: spots.append(Vector2(x,z))
	var lo := area[0]
	var hi := area[0]
	for v in area:
		lo = lo.min(v)
		hi = hi.max(v)
	for x in range(int(lo.x)+7,int(hi.x)-5,15):
		for z in range(int(lo.y)+7,int(hi.y)-5,15):
			var p := Vector2(x+s.rnd(-3,3),z+s.rnd(-3,3))
			if absf(p.x)<HALF+4 and p.y>-DEEP-4: continue
			spots.append(p)
	for p: Vector2 in spots:
		var ok := Geometry2D.is_point_in_polygon(p,area)
		for i in area.size(): ok = ok and p.distance_to(Geometry2D.get_closest_point_to_segment(p,area[i],area[(i+1)%area.size()]))>3.2
		if not ok: continue
		var size := s.rnd(1.0,1.3)
		Trees.plant(_trees,Transform3D(Basis(Vector3.UP,s.rnd(0,TAU)).scaled(Vector3.ONE*size),Vector3(p.x,0,p.y)))
