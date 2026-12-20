extends "res://脚本/校园.gd"
## 大学西街校区，原点为 OSM way 1133683992 西北角。+X 沿街向东，+Z 进校。
const RED := Color("af5540")
const STONE := Color("d6cbb6")
const BLUE := Color("405c72")
const GRASS := Color("60814c")
var hands: Array[Node3D] = []
@onready var day: DayNight = get_node("../../昼夜")

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(162,0,110)), Vector2(177,128))
	city.clear_site(transform.translated_local(Vector3(220,0,255)), Vector2(112,42))
	var s := Shaper.new(1960)
	s.solid_box(3,-0.1,0,321,0.055,229,Shaper.PAVE,STONE)
	s.solid_box(122,-0.1,229,318,0.055,280,Shaper.PAVE,STONE)
	s.solid_box(187,-0.1,-17,245,0.055,0,Shaper.PAVE,STONE)
	var fence := [Vector2(190,0),Vector2(3,0),Vector2(3,229),Vector2(122,229),
		Vector2(122,280),Vector2(318,280),Vector2(321,0),Vector2(236,0)]
	for i in fence.size()-1:
		_wall(s,fence[i].x,fence[i].y,fence[i+1].x,fence[i+1].y)
	_entrance(s)
	_academic(s)
	_sports(s)
	_garden(s)
	add_child(s.build("附中校园"))

func _north(pos: Vector3, words: String, height: float, color := GOLD) -> void:
	_sign(pos,words,height,color)
	var label := get_child(-1) as Label3D
	label.rotation.y = PI

func _entrance(s: Shaper) -> void:
	s.solid_box(190,0,-1,213,2.8,1,Shaper.CONCRETE,Color("99604a"))
	s.box(190,2.3,-1.04,213,2.6,1.04,Shaper.METAL,STONE)
	_north(Vector3(201.5,1.66,-1.06),"内 蒙 古 师 范 大 学 附 属 中 学",1.06)
	_north(Vector3(201.5,0.87,-1.06),"HIGH SCHOOL ATTACHED TO INNER MONGOLIA NORMAL UNIVERSITY",0.36)
	s.solid_box(190,0,-1.8,213,0.36,-1,Shaper.BRICK,RED)
	for i in 57:
		s.ell(Vector3(190.3+i*0.4,0.44,-1.4),Vector3(0.27,0.25,0.35),6,4,Shaper.PLAIN,GRASS)
	for i in 7:
		var x := 192+i*3.2
		_light(self,Vector3(x,0.75,-2),4)
		s.box(x,2.8,0,x+0.04,4.8,0.04,Shaper.METAL,TRIM)
		s.box(x,4,0,x+1.16,4.8,0.03,Shaper.CLOTH,[RED,JADE,GOLD][i%3])
	s.solid_box(232,0,-1,236,3.4,5,Shaper.PLASTER,STONE)
	s.box(231.95,1,-1.04,236.05,2.8,5.04,Shaper.PLAIN,BLUE)
	s.box(231.4,3.4,-1.6,236.6,3.7,5.6,Shaper.METAL,FRAME)
	_north(Vector3(234,0.72,-1.09),"大学西街 10 号",0.36,WHITE)
	_clock(s)
	for side in [-1,1]:
		var x: float = 218+side*26
		s.box(x-10,0,29,x+10,0.13,56,Shaper.PLAIN,GRASS)
		for z in [31,40,49,55]:
			_tree(s,x,z)
		for i in 3:
			var a := Vector3(218+side*(12+i*5),0,62)
			s.tube(a,a+Vector3.UP*0.52,2,1.8,20,Shaper.BRICK,RED,true)
			s.ell(a+Vector3.UP*0.57,Vector3(1.8,0.42,1.8),12,5,Shaper.PLAIN,Color("cc5660"))

func _clock(s: Shaper) -> void:
	s.at(247,0,27)
	s.solid_box(-2.8,0,-2.8,2.8,25,2.8,Shaper.BRICK,RED)
	for i in 4:
		s.at(0,0,0,i*PI/2)
		for side in [-1,1]:
			var x: float = side*2.45
			s.box(x-0.48,0,2.8,x+0.48,19,3.15,Shaper.PLAIN,STONE)
			s.box(x*0.65-0.4,3,2.8,x*0.65+0.4,18,2.88,Shaper.PLAIN,BLUE)
			s.box(x-0.35,25,2.1,x+0.35,28,2.8,Shaper.BRICK,RED)
		s.tube(Vector3(0,22,2.8),Vector3(0,22,2.91),2.42,2.42,48,Shaper.PLAIN,WHITE,true)
		for j in 12:
			var v := Vector3(sin(j*PI/6),cos(j*PI/6),0)
			s.tube(Vector3(0,22,2.94)+v*1.8,Vector3(0,22,2.94)+v*2.26,0.1,0.1,6,Shaper.PLAIN,GLASS)
		s.pop()
		var face := Node3D.new()
		face.position = Vector3(247,22,27)
		face.rotation.y = i*PI/2
		add_child(face)
		for j in 2:
			var hand := Shaper.new()
			hand.box(-0.09,-0.25,3+j*0.08,0.09,1.35+j*0.57,3.07+j*0.08,Shaper.PLAIN,GLASS)
			var needle := hand.build("时针" if j==0 else "分针")
			face.add_child(needle)
			hands.append(needle)
	s.box(-2.8,28,-2.8,2.8,28.75,2.8,Shaper.BRICK,RED)
	s.pop()

func _process(_dt: float) -> void:
	for i in hands.size():
		hands[i].rotation.z = -TAU*day.hour/(12 if i%2==0 else 1)

func _academic(s: Shaper) -> void:
	facade_color = RED
	_block(218,77,94,16,5,"教学楼",PI,true,true)
	_block(220,180,96,16,5,"南教学楼",0,true)
	for x in [172,268,302]:
		_wing(s,x,93,16,71,5)
	_wing(s,162,22,64,14,4)
	_wing(s,281,22,50,14,4)
	_wing(s,220,257,80,18,5)
	_wing(s,295,265,36,14,4)
	_wing(s,145,251,36,30,3)
	# 白色外框与跨过入口的红砖门廊
	s.box(165,18.4,74,271,19.3,94,Shaper.PLAIN,STONE)
	for side in [-1,1]:
		var x: float = 218+side*51
		s.solid_box(x-1,0,75,x+1,18.5,94,Shaper.PLAIN,STONE)
		x = 218+side*13
		s.solid_box(x-1,0,73,x+1,16,77,Shaper.BRICK,RED)
		for j in 2:
			var pole: float = 218+side*(4+j*2)
			s.tube(Vector3(pole,0,57),Vector3(pole,14,57),0.1,0.07,8,Shaper.METAL,WHITE)
	s.box(204,14,73,232,16,77,Shaper.BRICK,RED)
	_north(Vector3(218,15,72.94),"敦品　砺学　养志　创新",1.22)
	_front_steps(s)
	# 中庭的环形顶架和双曲面玻璃塔
	s.at(220,0,130)
	for x in [-11,11]:
		s.tube(Vector3(x,0,-7),Vector3(x,15,-7),5,5,32,Shaper.PLAIN,BLUE,true)
		for y in [0,4,8,12,15]:
			s.tube(Vector3(x,y,-7),Vector3(x,y+0.28,-7),5.1,5.1,32,Shaper.METAL,FRAME,true)
		for i in 16:
			s.at(x,0,-7,i*TAU/16)
			s.box(-0.065,0,4.95,0.065,15,5.05,Shaper.METAL,FRAME)
			s.col(-1,0,4.6,1,15,5)
			s.pop()
	s.solid_box(-13,0,-7,13,15,10,Shaper.PLAIN,BLUE)
	for i in range(-6,7,2):
		s.box(i-0.05,0,-7.09,i+0.05,15,-7,Shaper.METAL,FRAME)
	s.box(-4,0,-7.15,4,3,-7.1,Shaper.PLAIN,Color("26354a"))
	for i in range(-4,5,2):
		s.box(i-0.05,0,-7.2,i+0.05,3,-7.14,Shaper.METAL,TRIM)
	for y in [3,6,9,12,15]:
		s.box(-9,y,-7.1,9,y+0.2,-7,Shaper.METAL,FRAME)
	for i in 48:
		var p := Vector3(18,16,0).rotated(Vector3.UP,i*TAU/48)
		s.tube(p,p.rotated(Vector3.UP,TAU/48),0.45,0.45,6,Shaper.PLAIN,TRIM)
		if i%2==0:
			s.tube(p,Vector3(p.x*0.46,15,p.z*0.46),0.27,0.27,6,Shaper.PLAIN,TRIM)
	s.pop()
	_north(Vector3(220,10.5,122.8),"S T E A M",1.45,WHITE)
	_north(Vector3(220,7.5,122.8),"科创教育中心",1.03,WHITE)
	# 东南角天文台
	var dome := Vector3(302,19,154)
	s.ell(dome,Vector3.ONE*6,18,12,Shaper.PLAIN,WHITE)
	for i in 12:
		var arc: Array = []
		for j in 9:
			var a := j*PI/16
			arc.append(dome+Vector3(6*cos(a),6*sin(a),0).rotated(Vector3.UP,i*PI/6))
		s.path(arc,0.055,4,Shaper.METAL,FRAME)

# 正面大台阶通二层，平台下仍可从两侧进入首层。
func _front_steps(s: Shaper) -> void:
	s.at(218,0,77)
	s.solid_box(-11,3.32,-5,11,3.695,0,Shaper.CONCRETE,STONE)
	s.at(0,1.895,-9)
	s.push(Transform3D(Basis(Vector3.RIGHT,-atan2(3.6,8)),Vector3.ZERO))
	s.col(-10,-0.25,-4.39,10,0,4.39)
	for x in [-9.8,9.8]:
		s.solid_box(x-0.2,-0.3,-4.39,x+0.2,0.9,4.39,Shaper.BRICK,RED)
		s.box(x-0.25,0.9,-4.39,x+0.25,1,4.39,Shaper.PLAIN,STONE)
	s.pop()
	s.pop()
	for i in 20:
		var z := -13+i*0.4
		var y := 0.095+0.18*(i+1)
		s.box(-10,0,z,10,y,z+0.4,Shaper.CONCRETE,STONE)
		s.box(-9.6,y-0.04,z-0.01,9.6,y+0.005,z+0.04,Shaper.PLAIN,FRAME)
	s.col(-10,0,-5.2,10,3.35,-5)
	for x in [-10.5,10.5]:
		s.solid_box(x-0.25,3.69,-5,x+0.25,4.65,0,Shaper.BRICK,RED)
		s.solid_box(x-0.35,0,-4.9,x+0.35,3.35,-4.2,Shaper.CONCRETE,STONE)
	s.pop()

func _wing(s: Shaper, x: float, z: float, w: float, d: float, floors: int) -> void:
	s.at(x,0,z)
	s.solid_box(-w/2,0,-d/2,w/2,floors*3.6,d/2,Shaper.BRICK,RED)
	s.box(-w/2-0.4,floors*3.6,-d/2-0.4,w/2+0.4,floors*3.6+0.5,d/2+0.4,Shaper.PLAIN,STONE)
	for i in 4:
		var length := w if i%2==0 else d
		var edge := (d if i%2==0 else w)/2
		s.at(0,0,0,i*PI/2)
		for j in int(length/4):
			var a := j*4-length/2+0.9
			for k in floors:
				var y := k*3.6+1
				s.box(a,y,edge,a+2.25,y+2,edge+0.06,Shaper.PLAIN,BLUE)
				s.box(a-0.1,y-0.12,edge,a+2.35,y,edge+0.18,Shaper.PLAIN,STONE)
		s.pop()
	s.pop()

func _sports(s: Shaper) -> void:
	for i in 6:
		s.at(15+i*16.6,0.085,41 if i==0 or i==5 else 33,PI/2)
		s.box(-16,-0.04,-8,16,0,8,Shaper.PLAIN,Color("428572"))
		_court(s)
		s.pop()
	s.at(54,0,140)
	s.box(-46,0.05,-42,46,0.08,42,Shaper.PLAIN,BLUE)
	for side in [-1,1]:
		s.tube(Vector3(0,0.055,42*side),Vector3(0,0.077,42*side),46,46,72,Shaper.PLAIN,BLUE,true)
	for lane in 9:
		var r := 36.5+lane*1.18
		var line: Array = []
		for side in [1,-1]:
			for i in 41:
				var a := i*PI/40
				line.append(Vector3(side*r*cos(a),0.095,side*(42+r*sin(a))))
		line.append(line[0])
		s.path(line,0.038,4,Shaper.PLAIN,WHITE)
	for i in 14:
		s.box(-34,0.075,-52.5+i*7.5,34,0.1,-45+i*7.5,Shaper.PLAIN,GRASS if i%2==0 else Color("50764a"))
	for side in [-1,1]:
		s.box(side*33.6-0.07,0.1,-52,side*33.6+0.07,0.12,52,Shaper.PLAIN,WHITE)
		s.at(0,0,side*52,0 if side==1 else PI)
		s.box(-33.6,0.1,-0.07,33.6,0.12,0.07,Shaper.PLAIN,WHITE)
		s.box(-20,0.1,-16.5,20,0.12,-16.35,Shaper.PLAIN,WHITE)
		for x in [-20,20]:
			s.box(x-0.07,0.1,-16.5,x+0.07,0.12,0,Shaper.PLAIN,WHITE)
		for x in [-3.66,3.66]:
			s.solid_box(x-0.07,0,-0.07,x+0.07,2.55,0.07,Shaper.METAL,WHITE)
		s.box(-3.73,2.5,-0.07,3.73,2.64,0.07,Shaper.METAL,WHITE)
		s.pop()
	s.box(-34,0.1,-0.07,34,0.12,0.07,Shaper.PLAIN,WHITE)
	var ring: Array = []
	for i in 49:
		ring.append(Vector3(9.15*cos(i*TAU/48),0.12,9.15*sin(i*TAU/48)))
	s.path(ring,0.075,5,Shaper.PLAIN,WHITE)
	s.pop()
	# 场边体育馆，西侧百叶和挑檐
	s.solid_box(119,0,101,152,16,178,Shaper.PLASTER,TRIM)
	s.box(116,16,99,154,17,180,Shaper.METAL,FRAME)
	for j in 11:
		for y in [4,10]:
			s.box(118.9,y,103+j*6.8,119,y+4.2,108+j*6.8,Shaper.PLAIN,BLUE)
			for k in 6:
				s.box(118.7,y+k*0.7,103+j*6.8,119,y+k*0.7+0.14,108+j*6.8,Shaper.METAL,TRIM)
	s.box(113,3.1,99,119,3.4,180,Shaper.METAL,JADE)
	for z in [80,204]:
		s.box(119,0.05,z-17,154,0.08,z+17,Shaper.PLAIN,JADE)
		for side in [-1,1]:
			s.at(136,0.09,z+side*8)
			s.box(-12,-0.02,-5.6,12,0,5.6,Shaper.PLAIN,BLUE)
			for a in [-5.5,5.5]:
				s.box(-12,0,a-0.06,12,0.02,a+0.06,Shaper.PLAIN,WHITE)
			for a in [-12,12]:
				s.box(a-0.06,0,-5.5,a+0.06,0.02,5.5,Shaper.PLAIN,WHITE)
			s.solid_box(-0.05,0,-6,0.05,0.95,6,Shaper.PLAIN,FRAME)
			s.pop()

func _tree(s: Shaper, x: float, z: float) -> void:
	var h := s.rnd(5,9)
	s.solid_box(x-0.17,0,z-0.17,x+0.17,h*0.71,z+0.17,Shaper.WOOD,Shaper.C.wood_dark)
	s.ell(Vector3(x,h*0.77,z),Vector3(2.4,h*0.42,2.4),9,6,Shaper.PLAIN,s.vary(GRASS,0.15),0.15)

func _garden(s: Shaper) -> void:
	s.box(164,0,188,277,0.09,226,Shaper.PLAIN,GRASS)
	s.box(164,0.09,205,277,0.11,209,Shaper.PAVE,STONE)
	s.box(217,0.09,185,223,0.12,228,Shaper.PAVE,STONE)
	for i in 12:
		for z in [193,221]:
			if i!=5 and i!=6: _tree(s,169+i*9,z)
	for i in 15:
		_tree(s,158,70+i*10)
	s.ell(Vector3(246,0.12,197),Vector3(14,0.05,6),32,6,Shaper.GLOSS,BLUE)
	for side in [-1,1]:
		var z: float = 207+side*2.3
		for i in 6:
			s.solid_box(177+i*4,0,z,177.25+i*4,3.3,z+0.25,Shaper.WOOD,OAK)
		s.box(176,3.1,z,198,3.4,z+0.25,Shaper.WOOD,OAK)
		s.solid_box(177,0.1,z-0.24,197,0.58,z+0.24,Shaper.WOOD,OAK)
	for i in 32:
		s.box(176+i*0.7,3.4,204,176.15+i*0.7,3.59,210,Shaper.WOOD,OAK)
