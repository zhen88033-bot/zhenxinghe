extends Node3D
## 调解室：白天有两位邻居为楼道里的东西闹别扭，谁都能去劝。
## 两边都听完，到大厅饮水机接水，一人端一杯过去，气就消了；两人起身握个手，自己走回家。一天一回，半路走开他们就坐着等。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const CHAIR := [1,3]        # 坐哪两把椅子
const NAMES := ["孙叔","李婶"]
const GRIPE := ["孙叔：她家纸箱堆到我门口，晚上回家绊了我一跤","李婶：我就放了两天，他倒好，把我的箱子全扔楼下去了"]
const SOFT := ["孙叔：……扔箱子是我脾气急了，回头我帮你搬","李婶：……那箱子我今天就收，绊着你了，对不住"]
const UP := [[Vector3(-9.2,0,-3.1),Vector3(-8.9,0,-5.0),Vector3(-9.0,0,-6.2)],[Vector3(-11.6,0,-6.3),Vector3(-9.9,0,-6.3)]]
const OUT := [Vector3(-8.7,0,-4),Vector3(-6.4,0,-4),Vector3(0,0,-3),Vector3(0,0,3),Vector3(0,0,9),Vector3(10,0,10),Vector3(10,0,23.6),Vector3(70,0,23.6)]

var station: Node3D
var pair := []              # 两位邻居
var state := "没人"         # 没人、坐着、起身、握手、回家
var heard := [false,false]
var cups := [false,false]
var _legs := [0,0]
var _time := 0.0
var _glass: Array[MeshInstance3D] = []

func build() -> void:
	name = "调解"
	for i in 2:
		var w := Errands.Walker.new()
		var a := Actor.new()
		a.gear = false
		a.look = Looks.look(i,"开五金店的" if i==0 else "家政阿姨",1,i+1,57-i*4,1200+i*7)
		add_child(a)
		a.scale = Vector3.ONE*a.look.height
		a.hide()
		w.actor = a
		var s := Spot.make(a,Vector3(0,0.35,0),Vector3(0.8,1.3,0.8),"",_use.bind(i))
		s.words = _words.bind(i)
		s.collision_layer = 0
		a.set_meta("spot",s)
		pair.append(w)
		var cup := MeshInstance3D.new()
		cup.mesh = station.errands.thing("水杯")
		var k := _angle(i)
		cup.position = Vector3(-11+cos(k)*0.62,station.F+0.762,-4.2+sin(k)*0.62)
		cup.hide()
		add_child(cup)
		_glass.append(cup)

func _angle(i: int) -> float: return CHAIR[i]*TAU/5

func reset() -> void:
	state = "没人"
	heard = [false,false]
	cups = [false,false]
	_legs = [0,0]
	if station.errands.held=="水杯": station.errands.held = ""
	for i in 2:
		_glass[i].hide()
		pair[i].actor.hide()
		pair[i].actor.get_meta("spot").collision_layer = 0
		station.seats[CHAIR[i]].collision_layer = 2

func _sit_down() -> void:
	reset()
	state = "坐着"
	for i in 2:
		var k := _angle(i)
		pair[i].at = Vector3(-11+cos(k)*1.35,station.F,-4.2+sin(k)*1.35)
		pair[i].yaw = -k-PI/2+PI
		pair[i].speed = 0
		station.seats[CHAIR[i]].collision_layer = 0

func _words(i: int) -> String:
	if state!="坐着": return "跟%s说句话"%NAMES[i]
	if station.errands.held=="水杯" and not cups[i]: return "把水端给"+NAMES[i]
	return ("听%s说" if not heard[i] else "再听%s说两句")%NAMES[i]

func _use(i: int) -> void:
	if state!="坐着":
		station.say(NAMES[i]+"：都是邻居，以后有话好好说")
		return
	if station.errands.held=="水杯" and not cups[i]:
		cups[i] = true
		station.errands.held = ""
		_glass[i].show()
		station.say(SOFT[i])
		if cups[0] and cups[1]:
			state = "起身"
			_legs = [0,0]
			station.book().talk = station.date()
			station.cheer(10)
		return
	heard[i] = true
	if cups[i]: station.say(NAMES[i]+"端着杯子，不吭声了")
	else: station.say(GRIPE[i]+("　（都在气头上，去大厅饮水机接杯水来）" if heard[0] and heard[1] else ""))

## 饮水机：两边都听过，就接一杯端走；返回假是自己喝
func pour() -> bool:
	var e = station.errands
	if state!="坐着" or not (heard[0] and heard[1]) or e.held!="": return false
	e.held = "水杯"
	station.say("接了杯温水，给%s端过去"%("孙叔或者李婶" if not cups[0] and not cups[1] else NAMES[0] if not cups[0] else NAMES[1]))
	return true

func at_door() -> bool:
	return state=="回家" and pair.any(func(w) -> bool: return Vector2(w.at.x,w.at.z+1).length()<2.2 and w.actor.visible)

func tick(dt: float, here: Vector3) -> void:
	var hour: float = station.travel.day_night.hour
	var today: bool = hour>=9 and hour<19 and station.book().get("talk",-1)!=station.date()
	if state=="没人":
		if today and Vector2(here.x+11,here.z+4).length()>6: _sit_down()   # 不在人眼前冒出来
		return
	if state=="坐着" and not today:
		if Vector2(here.x+11,here.z+4).length()>9: reset()
		return
	var e = station.errands
	var close := here.length()<70
	match state:
		"坐着":
			for i in 2:
				var a: Node3D = pair[i].actor
				a.visible = close
				if not close: continue
				a.position = pair[i].at+Vector3.UP*(0.47-0.83*a.scale.y)
				a.get_meta("spot").collision_layer = 2
				a.sit(pair[i].yaw+(0.0 if heard[i] else 0.25*sin(Time.get_ticks_msec()*0.001+i)))
			return
		"起身":
			var there := 0
			for i in 2:
				if _legs[i]>=UP[i].size(): there += 1
				elif e._walk(pair[i],UP[i][_legs[i]],1.2,dt): _legs[i] += 1
			for i in 2:
				station.seats[CHAIR[i]].collision_layer = 2
				if _legs[i]>=UP[i].size(): e._face(pair[i],pair[1-i].at,dt)
			if there==2:
				state = "握手"
				_time = 0.0
				station.say("孙叔、李婶：行了，以后有事敲门说一声")
		"握手":
			_time += dt
			for i in 2: e._face(pair[i],pair[1-i].at,dt)
			if _time>3.5:
				state = "回家"
				_legs = [0,0]
		"回家":
			for i in 2:
				if i==1 and _time<5: _time += dt   # 一前一后出门
				elif _legs[i]<OUT.size() and e._walk(pair[i],OUT[_legs[i]],1.25,dt): _legs[i] += 1
			if pair.all(func(w) -> bool: return w.at.distance_to(here)>45) or _legs[0]+_legs[1]>=OUT.size()*2:
				reset()
				return
	for i in 2:
		var w = pair[i]
		w.actor.visible = close
		if not close: continue
		w.actor.position = w.at
		w.actor.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-w.speed))
		if state=="握手" and _time>0.5: w.actor.reach(1,Vector3(0.0,1.02+0.03*sin(_time*9),-0.42))
