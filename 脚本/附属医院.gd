extends Node3D
const Care := preload("res://脚本/诊疗.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const ROOMS := ["产房","儿科","内科","体检室","骨科","急诊外科","手术室","复苏室"]
const WHITE := Color("f3f2e9")
const GREEN := Color("12777a")
const BLUE := Color("324e62")
const RED := Color("bb3946")
const ALU := Color("c9ced0")
const Parts := preload("res://脚本/楼房细部.gd")
const MINT := Color("a7d7ce")
var s := Shaper.new()
var life: Control
const Cover := preload("res://脚本/加载幕.gd")
var parents := Node3D.new()
var birth := Marker3D.new()
var entry := Marker3D.new()
var _cradle_time := 0.0

func setup(controller: Control) -> void:
	life = controller
	name = "附属医院"
	position = Vector3(-1090,0,248)
	rotation.y = .25
	life.world.city.clear_site(transform,Vector2(50,28))  # 临街的门脸留着
	add_child(parents)
	parents.hide()
	add_child(birth)
	add_child(entry)
	birth.name = "产房婴儿床"
	birth.position = Vector3(-21,.91,-5)
	entry.name = "门诊入口"
	entry.position = Vector3(0,.2,15)
	life.hud.atlas.places[name] = life.hud.atlas.flat(entry.global_position)
	_building()
	_lobby()
	for i in ROOMS.size(): _clinic(i)
	add_child(s.build("门诊住院楼"))
	s = null

## 守在产床边的就是这家的爸妈，和回家以后见到的是同样的人
func dress(story: Dictionary) -> void:
	for old in parents.get_children():
		parents.remove_child(old)
		old.queue_free()
	for i in 2:
		var visitor := Actor.new()
		visitor.look = preload("res://脚本/父母造型.gd").of(story,i,0,true)
		visitor.position = Vector3(-22.15+i*2.3,.08,-5.78)
		visitor.rotation.y = -2.2 if i==0 else 2.2
		parents.add_child(visitor)

# 从婴儿床看去，家人俯身伸手，把孩子抱起。只在出生过场更新。
func _process(dt: float) -> void:
	if parents.get_child_count() < 2 or not parents.visible or not life.player.locked:
		_cradle_time = 0
		return
	if life.player.global_position.distance_to(birth.global_position) > .2: return
	if not Cover.up(): _cradle_time += dt  # 等加载幕掀开才俯下身来
	var u := smoothstep(.45,1.9,_cradle_time)
	for i in 2:
		var person := parents.get_child(i) as Actor
		var side := i*2-1
		person.position.x = -21+side*lerpf(1.15,.86,u)
		person.bend(-.32*u)
		for hand in 2:
			person.reach(hand,Vector3((hand*2-1)*.21,lerpf(.73,1.02,u),lerpf(-.1,-.68,u)))
	life.player.cam.position.y = .28 + .31*smoothstep(1.65,2.35,_cradle_time)

func _sign(x: float,y: float,z: float,words: String,h: float,ink := WHITE) -> void:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 64
	l.outline_size = 2
	l.pixel_size = h/64
	l.position = Vector3(x,y,z)
	l.modulate = ink
	l.visibility_range_end = maxf(36,h*280)
	add_child(l)

func _building() -> void:
	s.solid_box(-25,-.12,-11,25,.08,15,Shaper.FLOOR_TILE,Color("dce7e6"))
	s.wall_x(-24,24,-10,.24,0,3.8,[],Shaper.PLASTER,WHITE)
	s.wall_x(-24,24,10,.24,0,3.8,[[-2.6,2.6,0,3.1]],Shaper.QUARTZ,WHITE)
	for x in [-24,24]: s.wall_z(-10,10,x,.24,0,3.8,[],Shaper.PLASTER,WHITE)
	s.solid_box(-24.3,3.7,-10.3,24.3,8,10.3,Shaper.CONCRETE,Color("aaa89d"))
	s.solid_box(-20,8,-10,20,32,6,Shaper.CONCRETE,Color("b5a895"))
	_walls()
	for x: float in [-6.0,6.0]:  # 楼梯间的竖条
		s.box(x-.3,8,6,x+.3,30.9,6.55,Shaper.GLOSS,WHITE)
	s.box(-14,31,6,14,34,6.35,Shaper.METAL,BLUE)
	for y: float in [30.94,33.96]: s.box(-14.1,y,5.95,14.1,y+.08,6.45,Shaper.CHROME,ALU)
	var word := Parts.letters("云岫医科大学附属医院",1.75,WHITE)
	word.position = Vector3(0,32.5,6.45)
	add_child(word)
	# 落客雨棚：铝板檐、玻璃顶、筒灯
	s.box(-10,3.25,10,10,3.4,14,Shaper.GLOSS,WHITE)
	Parts.lit(s,-10.1,3.2,13.9,10.1,4.05,14.1,GREEN,.85,Shaper.SCREEN)
	for x: float in [-10.1,9.96]: s.box(x,3.2,10,x+.14,4.05,14,Shaper.GLOSS,GREEN)
	for y: float in [3.16,4.03]: s.box(-10.14,y,13.88,10.14,y+.05,14.16,Shaper.CHROME,ALU)
	for i in 6:
		for z: float in [11.2,12.9]: Parts.lit(s,-7.9+i*3,3.22,z-.14,-7.1+i*3,3.26,z+.14,Color("f4f8ff"),2.4)
	word = Parts.letters("门 诊 大 厅",.62,WHITE,240)
	word.position = Vector3(0,3.64,14.14)
	add_child(word)
	_roof()
	for side in [-1,1]:
		s.solid_box(side*9-.18,0,13,side*9+.18,3.3,13.36,Shaper.METAL,WHITE)
		# 入口两侧花池与常绿灌木
		s.at(side*16,0,13.6)
		s.solid_box(-4,.08,-.75,4,.54,.75,Shaper.CONCRETE,BLUE)
		s.box(-4.05,.54,-.8,4.05,.64,.8,Shaper.QUARTZ,WHITE)
		for j in 11:
			s.ell(Vector3(j*.68-3.4,.84,0),Vector3(.55,.43,.56),10,5,Shaper.PLAIN,Color("346755") if j%2 else Color("507a53"))
		s.pop()
		for i in 7:
			var x: float = side*(4.4+i*2.85)
			Parts.lit(s,x-1.34,.55,10.12,x+1.34,3.12,10.16,Color("dfeaf0"),-.4)
			for q in [[-1.38,-1.3],[-.04,.04],[1.3,1.38]]: s.box(x+q[0],.5,10.12,x+q[1],3.16,10.24,Shaper.GLOSS,WHITE)
			for y: float in [.5,2.56,3.12]: s.box(x-1.38,y,10.12,x+1.38,y+.07,10.24,Shaper.GLOSS,WHITE)
			s.box(x-1.3,1.02,10.16,x+1.3,1.14,10.17,Shaper.PLAIN,MINT)  # 防撞条
			s.box(x-1.43,.38,10.12,x+1.43,.5,10.34,Shaper.QUARTZ,WHITE)
			s.box(x-1.43,.08,10.12,x+1.43,.38,10.2,Shaper.QUARTZ,Color("7d8487"))
		s.at(side*13,1.9,10.25)
		Parts.lit(s,-.23,-.94,0,.23,.94,.1,RED,.9,Shaper.SCREEN)
		Parts.lit(s,-.94,-.23,0,.94,.23,.11,RED,.9,Shaper.SCREEN)
		s.pop()

# 裙楼和住院塔楼的外墙：带形窗、窗间铝板、遮阳板、空调机位，四面都做
func _walls() -> void:
	# [在哪一面, 墙离中心, 墙中点, 半宽, 从第几层, 到第几层]
	for q in [[0.0,10.3,0.0,24.3,0,1],[PI,10.3,0.0,24.3,0,1],[PI/2,24.3,0.0,10.3,0,1],[-PI/2,24.3,0.0,10.3,0,1],
			[0.0,6.0,0.0,20.0,1,8],[PI,10.0,0.0,20.0,1,8],[PI/2,20.0,2.0,8.0,1,8],[-PI/2,20.0,-2.0,8.0,1,8]]:
		s.push(Transform3D(Basis(Vector3.UP,q[0]),Vector3.ZERO))
		s.at(q[2],0,q[1])
		var w: float = q[3]
		var n := maxi(2,floori((w*2-1.6)/2.0))
		var step := (w*2-1.6)/n
		for f in range(q[4],q[5]):
			var y: float = f*3.5+4.5
			s.box(-w+.8,y-.1,0,w-.8,y+2.2,.04,Shaper.GLOSS,Color("56676f"),{nz=null})
			s.box(-w+.5,y+2.2,0,w-.5,y+2.3,.5,Shaper.GLOSS,WHITE,{nz=null})   # 遮阳板
			s.box(-w+.5,y-.2,0,w-.5,y-.1,.2,Shaper.GLOSS,WHITE,{nz=null})     # 窗台
			s.box(-w,y-.62,0,w,y-.58,.03,Shaper.METAL,Color("7d8487"),{nz=null})
			for i in n:
				var x := -w+.8+(i+.5)*step
				var lit := (i*7+f*3+int(q[0]*2))%5
				s.box(x-step*.42,y,.04,x+step*.42,y+2.1,.07,Shaper.GLOSS,[Color("34505d"),Color("2c4350"),Color("3a5866"),Color("2c4350"),Color("6d828a")][lit],{nz=null})
				if (i*5+f*7+int(q[0]))%3: Parts.lit(s,x-step*.4,y+.04,.05,x+step*.4,y+2.06,.074,Color("ffe6bd") if (i+f)%4 else Color("e4eef8"),-.25-.12*((i*3+f)%4))
				if lit==4: s.box(x-step*.42,y+.7+(i%3)*.3,.07,x+step*.42,y+2.1,.075,Shaper.CORRUGATED,Color("cfd3cc"),{nz=null})  # 放下来的百叶
				if lit==1: s.box(x-step*.42,y,.07,x-step*.22,y+2.1,.078,Shaper.CLOTH,MINT,{nz=null})
				for k: float in [-.44,0.0,.44]: s.box(x+step*k-.025,y-.1,.04,x+step*k+.025,y+2.2,.13,Shaper.GLOSS,ALU,{nz=null})
				s.box(x-step*.42,y+1.5,.04,x+step*.42,y+1.55,.11,Shaper.GLOSS,ALU,{nz=null})
				if (i+f)%6==2: s.box(x-.38,y-.95,.02,x+.38,y-.3,.34,Shaper.GLOSS,Color("d9d9d2"))
		for x: float in [-w,w-.5]: s.box(x,(3.7 if q[4]==0 else 8.0),0,x+.5,(8.0 if q[4]==0 else 32.0),.16,Shaper.QUARTZ,WHITE,{nz=null})
		var top := 8.0 if q[4]==0 else 32.0
		for k in [[-.5,-.2,.14],[-.2,.1,.34],[.7,.82,.12]]: s.box(-w-.1,top+k[0],-.3,w+.1,top+k[1],k[2],Shaper.CONCRETE,WHITE)
		s.box(-w,top+.1,-.3,w,top+.7,.02,Shaper.CONCRETE,Color("b5a895"))
		s.pop()
		s.pop()

# 楼顶：电梯机房、水箱、风机，正中一块停直升机的坪
func _roof() -> void:
	s.box(-17,32,-8,-10,35.4,-2,Shaper.CONCRETE,Color("b5a895"))
	s.box(-17.2,35.4,-8.2,-9.8,35.7,-1.8,Shaper.CONCRETE,WHITE)
	for i in 10: s.box(-15.6,33+i*.2,-2,-11.4,33.1+i*.2,-1.94,Shaper.METAL,BLUE)
	s.tube(Vector3(-13.5,35.7,-5),Vector3(-13.5,42,-5),.1,.04,8,Shaper.METAL,ALU)
	for k: float in [-1,1]:
		s.tube(Vector3(15,32.3,-4+k*2.2),Vector3(15,34.2,-4+k*2.2),.95,.95,20,Shaper.CHROME,ALU,true)
		s.tube(Vector3(15,34.2,-4+k*2.2),Vector3(15,34.5,-4+k*2.2),.95,.12,20,Shaper.CHROME,ALU)
	s.tube(Vector3(2,32.0,-2),Vector3(2,32.9,-2),6.2,6.2,40,Shaper.CONCRETE,Color("6d7274"),true)
	s.tube(Vector3(2,32.9,-2),Vector3(2,32.93,-2),5.4,5.4,40,Shaper.PLAIN,Color("e4e6e0"),true)
	s.tube(Vector3(2,32.93,-2),Vector3(2,32.95,-2),5.0,5.0,40,Shaper.CONCRETE,Color("4e5a5e"),true)
	for x: float in [.6,3.0]: s.box(x,32.95,-4.2,x+.45,32.97,.2,Shaper.PLAIN,WHITE)
	s.box(1.0,32.95,-2.22,3.1,32.97,-1.78,Shaper.PLAIN,WHITE)
	for i in 5:  # 裙楼顶上的风冷机组
		s.at(-19+i*9.5,8,8.2)
		s.box(-1.5,.2,-.8,1.5,1.7,.8,Shaper.GLOSS,Color("d9d9d2"))
		for x: float in [-.75,.75]: s.tube(Vector3(x,1.7,0),Vector3(x,1.82,0),.55,.6,20,Shaper.METAL,BLUE,true)
		for k in 8: s.box(-1.4,.35+k*.16,.8,1.4,.42+k*.16,.83,Shaper.METAL,Color("8d9396"))
		s.pop()

func _staff(x: float,z: float,coat: Color) -> void:
	var person := Actor.new()
	person.gear = false
	person.long_hair = int(absf(x))%2==0
	person.hair = BLUE if coat == MINT else Color("432f2b")
	person.coat = coat
	person.position = Vector3(x,.08,z)
	person.rotation.y = PI
	add_child(person)

func _station(x: float,z: float,title: String,action: String,color: Color) -> void:
	s.solid_box(x-1.1,.08,z-.4,x+1.1,.95,z+.4,Shaper.PAINT,color)
	s.box(x-1.15,.95,z-.45,x+1.15,1.03,z+.45,Shaper.QUARTZ,WHITE)
	s.box(x-.96,1.04,z-.1,x-.38,1.42,z,Shaper.METAL,BLUE)
	s.box(x-.92,1.08,z,x-.42,1.38,z+.01,Shaper.SCREEN,MINT)
	_sign(x,.63,z+.42,title,.18)
	Spot.make(self,Vector3(x,.08,z),Vector3(2.35,1.95,1.1),title,_use.bind(action))
	_staff(x+.32,z-.88,WHITE if action in ROOMS else MINT)

func _light(x: float,z: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,3.25,z)
	lamp.omni_range = 5.5
	lamp.light_energy = 1.15
	lamp.light_color = Color("fff7e9")
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24
	lamp.distance_fade_length = 6
	add_child(lamp)

func _lobby() -> void:
	for x in [-16,-7,0,7,16]: _light(x,4)
	for i in range(-3,4):
		s.box(i*6-1.2,3.62,3,i*6+1.2,3.68,3.5,Shaper.GLOW,WHITE)
	s.box(-23,.081,.8,23,.084,1.02,Shaper.PLAIN,GREEN)
	s.box(-.11,.082,1,.11,.085,10,Shaper.PLAIN,GREEN)
	_station(-4,5,"挂号分诊  ¥5","挂号",GREEN)
	_station(4,5,"处方取药  ¥8","药房",GREEN)
	_station(8,5,"饮水服药","服药",BLUE)
	for row in 5:
		var y := .45+row*.38
		s.box(2.6,y,2.6,5.5,y+.05,3,Shaper.METAL,WHITE)
		for i in 12:
			s.box(2.7+i*.22,y+.05,2.7,2.88+i*.22,y+.3,2.98,Shaper.PLAIN,[MINT,WHITE,RED][(i+row)%3])
	s.box(-6,2.55,5,6,3.25,5.12,Shaper.PAINT,GREEN)
	_sign(0,2.9,5.14,"← 01 产房  02 儿科  03 内科  04 体检    |    05 骨科  06 急诊  07 手术  08 复苏 →",.23)
	for side in [-1,1]:
		for row in [4,7]:
			for i in 10:
				var x: float = side*(12+i*.95)
				s.solid_box(x-.4,.12,row-.4,x+.4,.55,row+.3,Shaper.METAL,BLUE)
				s.box(x-.4,.55,row-.4,x+.4,1.1,row-.31,Shaper.PAINT,GREEN)

func _bed(x: float,z: float,tint: Color) -> void:
	s.solid_box(x-.58,.08,z-1.12,x+.58,.63,z+1.12,Shaper.METAL,WHITE)
	s.solid_box(x-.61,.63,z-1.13,x+.61,.84,z+1.13,Shaper.CLOTH,tint)
	s.box(x-.48,.84,z-1.06,x+.48,.96,z-.6,Shaper.QUILT,WHITE)
	for side in [-1,1]:
		s.box(x+side*.57-.03,.62,z-.94,x+side*.57+.03,1,z+.3,Shaper.CHROME,WHITE)

func _clinic(i: int) -> void:
	var x := i*6-21
	var title: String = ROOMS[i]
	_light(x,-5)
	var tint: Color = [Color("c47180"),Color("d79545"),GREEN,BLUE,GREEN,RED,BLUE,GREEN][i]
	if i: s.wall_z(-10,-1,x-3,.16,0,3.7,[],Shaper.PLASTER,WHITE)
	s.wall_x(x-3,x+3,-1,.16,0,3.7,[[x-1,x+1,0,2.55]],Shaper.PLASTER,WHITE)
	s.box(x-1.5,2.55,-.9,x+1.5,3.15,-.82,Shaper.PAINT,tint)
	_sign(x,2.85,-.8,"0%d   %s" % [i+1,title],.29)
	s.box(x-2.85,.1,-9.86,x+2.85,1.4,-9.8,Shaper.PAINT,MINT)
	_sign(x,2.65,-9.78,title,.36,tint)
	s.box(x-1.2,3.6,-5,x+1.2,3.68,-4.55,Shaper.GLOW,WHITE)
	_bed(x-1.88,-6.9,tint)
	# 床旁监护仪、输液架
	s.box(x-2.5,1.4,-8.55,x-1.35,2.15,-8.4,Shaper.METAL,BLUE)
	_sign(x-1.92,1.8,-8.37,"♥  76\nSpO₂  98",.14,MINT)
	s.tube(Vector3(x-1,.1,-7),Vector3(x-1,2.35,-7),.025,.025,8,Shaper.CHROME,WHITE)
	s.box(x-1.16,1.78,-7.1,x-.92,2.17,-6.94,Shaper.GLOSS,MINT)
	# 帘轨、收拢的隔帘和双侧防撞扶手
	s.tube(Vector3(x-1.03,3.28,-9),Vector3(x-1.03,3.28,-4.7),.025,.025,8,Shaper.CHROME,WHITE)
	for j in 8:
		var z := -9.22+j*.1
		s.box(x-1.1+j%2*.05,.35,z,x-1+j%2*.05,3.26,z+.11,Shaper.CLOTH,MINT if j%2 else WHITE)
	for side in [-1,1]:
		s.at(x+side*2.86,0,0)
		s.box(-.04,.88,-9.8,.04,1.03,-1.15,Shaper.PAINT,tint)
		s.box(-.04,.1,-9.8,.04,.23,-1.15,Shaper.PAINT,BLUE)
		s.pop()
	var label: String = ["办理出院","儿科就诊 ¥12","内科就诊 ¥12","综合体检 ¥80","骨科就诊 ¥12","急诊就诊 ¥12","确认手术 ¥30","术后观察"][i]
	_station(x+.62,-7.12,label,title,tint)
	if i==0:
		_bed(x,-5,Color("f1bdb6"))
		Spot.make(self,Vector3(x,.8,-6),Vector3(1.6,1.1,.45),"家人抱你出院",_use.bind(title))
	if i==6:
		_bed(x,-4.2,GREEN)
		s.tube(Vector3(x,2.6,-4),Vector3(x,3.7,-4),.06,.06,8,Shaper.METAL,WHITE)
		s.tube(Vector3(x,2.5,-4),Vector3(x,2.65,-4),.78,.55,32,Shaper.GLOW,WHITE,true)
	if i==1:
		for j in 5:
			s.ell(Vector3(x+2.3,.32,-3-j*.52),Vector3.ONE*.24,12,6,Shaper.PLAIN,[RED,MINT,GREEN][j%3])
	if i in [2,3]:
		# 诊室身高体重秤
		s.solid_box(x+1.6,.08,-4.8,x+2.36,.21,-4,Shaper.METAL,BLUE)
		s.box(x+1.94,.2,-4.8,x+2.02,2.25,-4.7,Shaper.METAL,WHITE)
		for j in 19:
			s.box(x+1.95,.4+j*.1,-4.7,x+2,.415+j*.1,-4.68,Shaper.PLAIN,BLUE)
		s.box(x+1.85,2.1,-4.8,x+2.1,2.14,-4.25,Shaper.METAL,BLUE)
	if i in [5,6,7]:
		# 器械车与抽屉
		s.solid_box(x+1.68,.1,-4.8,x+2.6,1,-4.15,Shaper.METAL,MINT)
		for j in 3:
			s.box(x+1.75,.2+j*.25,-4.15,x+2.54,.42+j*.25,-4.1,Shaper.PAINT,WHITE)
			s.box(x+2,.3+j*.25,-4.1,x+2.3,.34+j*.25,-4.05,Shaper.CHROME,BLUE)
	if i==3:
		_sign(x+2,1.92,-9.73,"E\nƎ E\nE Ǝ E",.23,BLUE)
	if i==4:
		for j in 2:
			s.tube(Vector3(x+2,.1,-4-j*.4),Vector3(x+2.45,1.46,-4-j*.4),.045,.045,8,Shaper.WOOD,Color("ac815a"))

func _use(action: String) -> void:
	var d: Dictionary = life.player.life.data
	if action=="产房":
		if life.active(): life.go_home_with("家人陪你出院，回到了家")
		else: life.hud.say("产房 · 新生儿出院处")
		return
	if action=="体检室":
		if not life.active(): life.hud.say("人生模式可查看体检报告")
		elif d.cash<80: life.hud.say("体检需要 ¥80")
		else:
			life.open()
			life.check_up()
		return
	if not d.enabled and not life.active():
		life.hud.say("按 I 开启生存玩法后使用服务")
		return
	var before := Care.next(d.get("visit",{}))
	var words := Care.visit(d,life.years() if life.active() else 18.0,action,life.day.date)
	if before == action and before != Care.next(d.get("visit",{})):
		life.day.advance_time({"手术室":2.0,"复苏室":1.0}.get(action,.15))
		if life.active(): life._apply_age()
	life.hud.say(words,6)
