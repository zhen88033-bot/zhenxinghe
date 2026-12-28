extends "res://脚本/农活.gd"
## 石大爷的羊圈和鸡舍：添草，开栏把羊赶到南边草滩上吃饱再赶回来，捡蛋；春天抓绒；隔天白大夫来打针，得有人按住羊。
## 小羊羔能买下来，背上抹一道红，搭在这群里养，添过草就长膘，长大了卖掉，抓下来的绒也归你。
const PEN := Rect2(-7,-7.5,14,11.5)
const GAP := Rect2(-1.4,3,2.8,4)
const GRASS := Rect2(-22,6,48,42)
const GATE := Vector3(-1.4,0,4)
const TROUGH := Vector3(-6.18,0,-0.6)
const FLOCK := 8
const HAY := 4               ## 一天添几捆
const FULL := 45.0           ## 在草滩上吃多少秒算饱
const COOP := Vector3(-16.5,0,-2)
const HEN_FEED := COOP+Vector3(2.26,0,2.50)
const HEN_BIN := COOP+Vector3(4.81,0,0.25)
const NESTS := 8
const SHOTS := 3
const WATER := Vector3(5.87,0,1.8)
var _trough_water: MeshInstance3D
var _trough_spot: StaticBody3D
var _trough_stream: MeshInstance3D

class Sheep:
	var node: Node3D
	var head: MeshInstance3D
	var legs: Array[MeshInstance3D] = []
	var at := Vector2.ZERO
	var yaw := 0.0
	var speed := 0.0
	var phase := 0.0
	var goal := Vector2.INF
	var wait := 0.0
	var fed := 0.0
	var handle: StaticBody3D
	var own := -1            # 是自己买的第几只
	var shorn := false
	var shot := false
	var tug := Vector2.ZERO  # 按着时往哪边挣

var boss: Person
var vet: Person
var flock: Array[Sheep] = []
var want_open := false
var out := false             # 今天这回放出去了
var _open := 0.0
var _gate: Node3D
var _hay: Array[Node3D] = []
var _eggs := []
var _hens := []
var _grain: MeshInstance3D
var _grain_spot: StaticBody3D
var _feed_for := 0.0
var _lambs := []
var _held: Sheep             # 正按着的那只
var _day := -1
var _done := false

func build() -> void:
	reach = 52
	var s := Shaper.new(961)
	s.box(PEN.position.x,0,PEN.position.y,PEN.end.x,0.025,PEN.end.y+3,Shaper.SOIL,Color("7a664a"),{ny=null})
	Dress.track(self,Rect2(PEN.position,PEN.size+Vector2(0,3.0)),0.026,Color("8c775a"),Vector4(0,0,0,0.35))
	for q in [[PEN.position,Vector2(PEN.position.x,PEN.end.y)],[PEN.position,Vector2(PEN.end.x,PEN.position.y)],[Vector2(PEN.end.x,PEN.position.y),PEN.end],[Vector2(PEN.position.x,PEN.end.y),Vector2(-1.4,PEN.end.y)],[Vector2(1.4,PEN.end.y),PEN.end]]: Art.fence(s,q[0],q[1])
	# 北边半截棚子
	for x: float in [-6.6,-2.2,2.2,6.6]:
		s.solid_box(x-0.07,0,-7.3,x+0.07,2.6,-7.16,Shaper.WOOD,Art.WOOD)
		s.solid_box(x-0.07,0,-4.6,x+0.07,2.15,-4.46,Shaper.WOOD,Art.WOOD)
	s.slope(Vector3(-7.1,2.1,-4.2),Vector3(14.2,0,0),Vector3(0,0.65,-3.4),Color("8a5846"),0.1,Shaper.FLAT_TILE)
	for x: float in [-6.6,-2.2,2.2,6.6]:
		s.tube(Vector3(x,1.65,-4.56),Vector3(x,2.08,-5.18),0.047,0.047,7,Shaper.GREY_WOOD,Color("786143"))
	# 背风侧挡板留着上沿通风，南面仍能绕到草槽和羊群后头。
	for i in 25:
		var x := -6.82+i*0.55
		s.box(x,0.13,-7.33,x+0.52,s.rnd(1.35,1.5),-7.27,Shaper.PLANK,s.vary(Color("857259"),0.13))
	for y: float in [0.32,1.24]:
		s.box(-6.9,y,-7.26,6.9,y+0.11,-7.19,Shaper.GREY_WOOD,Color("725d46"))
	Art.trough(s,Vector3(-6.5,0,-4.0),Vector3(-5.85,0.45,2.8),Shaper.WOOD,Color("8a6a48"))   # 靠西墙根，中间让出来好赶羊
	Art.trough(s,Vector3(5.2,0,1.0),Vector3(6.6,0.4,2.6))
	s.path([WATER+Vector3(0,0,0.94),WATER+Vector3(0,0.88,0.94),WATER+Vector3(0,0.88,0.49),WATER+Vector3(0,0.74,0.49)],0.033,10,Shaper.SATIN_STEEL,Art.IRON)
	s.box(WATER.x-0.12,0.8,WATER.z+0.64,WATER.x+0.12,0.85,WATER.z+0.69,Shaper.PAINT,Color("8b5140"))
	# 雨篷下是卧料，水槽边铺耐踩的石砾，中央赶羊通道留空。
	s.box(-6.4,0,-7.1,6.4,0.04,-4.55,Shaper.STRAW,Color("a18d59"),{ny=null})
	for i in 157:
		var at := Vector3(s.rnd(-6.38,6.36),0.044,s.rnd(-7.08,-4.0))
		var end := at+Vector3(s.rnd(-0.17,0.17),s.rnd(0.014,0.038),s.rnd(-0.14,0.14))
		s.tube(at,end,0.008,0.003,3,Shaper.STRAW,s.vary(Color("ba9e66"),0.19))
	Dress.headland(s,Rect2(4.6,0.4,2.2,2.9),0.047)
	Dress.headland(s,Rect2(-1.3,3.98,2.6,3.44),0.045,Color("988262"))
	Dress.lamp(self,Vector3(0,2.1,-5.13),6.0,0.72)
	Dress.lamp(self,COOP+Vector3(0,1.92,-0.7),4.3,0.6)
	# 草垛
	for i in 10:
		s.push(Transform3D(Basis(Vector3.UP,0.05*(i%3)),Vector3(9.4+0.78*(i%4),0.37*(i/4),-3.0)))
		s.box(-0.36,0,-0.2,0.36,0.36,0.2,Shaper.STRAW,s.vary(Art.STRAW,0.08))
		for x: float in [-0.2,0.2]: s.box(x-0.012,-0.004,-0.206,x+0.012,0.366,0.206,Shaper.PLAIN,Color("3f7a9a"))
		s.pop()
	s.col(9.0,0,-3.3,12.2,1.0,-2.7)
	# 羊羔栏
	for q in [[Vector2(9,1.5),Vector2(13,1.5)],[Vector2(9,1.5),Vector2(9,4.5)],[Vector2(13,1.5),Vector2(13,4.5)],[Vector2(9,4.5),Vector2(13,4.5)]]: Art.fence(s,q[0],q[1],0.7)
	# 鸡舍：架空的木屋，前头一排产蛋窝
	s.at(COOP.x,0,COOP.z)
	s.box(-4.07,0,-2.49,4.06,0.023,3.33,Shaper.SOIL,Color("92815e"),{ny=null})
	for center in [Vector2(-2.75,-0.4),Vector2(-0.19,0.8),Vector2(1.95,2.37),Vector2(3.52,0.0)]:
		for i in 37:
			var at := Vector3(center.x+s.rnd(-0.58,0.58),0.026,center.y+s.rnd(-0.48,0.48))
			var end := at+Vector3(s.rnd(-0.11,0.11),s.rnd(0.014,0.033),s.rnd(-0.11,0.11))
			s.tube(at,end,0.006,0.003,3,Shaper.STRAW,s.vary(Color("bc9f66"),0.18))
	s.solid_box(-2.6,0.45,-2.4,2.6,2.1,-0.9,Shaper.PLANK,Color("9a6a42"))
	for x: float in [-2.5,2.5]: for z: float in [-2.3,-1.0]: s.box(x-0.06,0,z-0.06,x+0.06,0.45,z+0.06,Shaper.WOOD,Art.WOOD)
	for z: float in [-2.29,-1.02]:
		s.box(-2.66,0.34,z-0.06,2.66,0.46,z+0.06,Shaper.GREY_WOOD,Color("765a41"))
	for x: float in [-2.52,2.52]:
		s.tube(Vector3(x,0.08,-2.3),Vector3(x,0.41,-1.05),0.041,0.041,6,Shaper.GREY_WOOD,Color("795e43"))
	s.slope(Vector3(-2.8,2.05,-0.6),Vector3(5.6,0,0),Vector3(0,0.55,-2.1),Color("6d7a86"),0.06,Shaper.CORRUGATED)
	# 前檐通风格、滴水边及斜坡鸡梯。
	for x in [-2.35,1.47]:
		s.box(x,1.52,-0.897,x+0.88,1.78,-0.88,Shaper.PLAIN,Color("39332b"))
		for i in 4: s.box(x-0.035,1.53+i*0.065,-0.88,x+0.915,1.554+i*0.065,-0.85,Shaper.GREY_WOOD,Art.WOOD)
	for i in 6:
		var z := -0.68+i*0.16
		var y := 0.43-i*0.077
		s.box(-2.52,y,z,-1.9,y+0.04,z+0.18,Shaper.GREY_WOOD,Color("73543c"))
	for i in NESTS:
		var x := -2.4+i*0.62
		s.box(x,0.62,-0.9,x+0.56,0.66,-0.42,Shaper.WOOD,Art.WOOD)
		s.box(x,0.66,-0.46,x+0.56,0.8,-0.42,Shaper.WOOD,Art.WOOD)
		for e: float in [0.0,0.53]: s.box(x+e,0.66,-0.9,x+e+0.03,1.12,-0.42,Shaper.WOOD,Art.WOOD)
		for k in 14: s.blade(Vector3(x+0.28+s.rnd(-0.18,0.18),0.67,-0.66+s.rnd(-0.14,0.14)),s.rnd(0,TAU),0.16,0.008,0.35,0.4,s.vary(Art.STRAW,0.15),0,2)
	for q in [[-4.2,-2.6,4.2,-2.6],[-4.2,-2.6,-4.2,3.4],[4.2,-2.6,4.2,3.4],[-4.2,3.4,1.0,3.4],[2.2,3.4,4.2,3.4]]: Art.fence(s,Vector2(q[0],q[1]),Vector2(q[2],q[3]),0.8)
	s.pop()
	# 梳子架
	Art.rack(s,8.4,-6.4,0,["梳子","梳子"])
	put(s,"羊圈")
	var edge := Shaper.quick(966)
	Dress.verge(edge,Rect2(-8.7,-7.91,16.9,0.44),84)
	Dress.verge(edge,Rect2(7.12,-6.1,0.47,9.4),48)
	Dress.verge(edge,Rect2(-8.2,4.1,6.5,1.4),62)
	Dress.wind(put(edge,"羊栏边草",65,false),0.027,0.47)
	_build_hen_feeder()
	plaque("鸡舍",COOP+Vector3(0,1.7,-0.84),0.3,0.9,Color("8e2a22"))
	_gate = Node3D.new()
	add_child(_gate)
	_gate.position = GATE
	_gate.add_child(Art.show(Art.gate(2.8),80))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(2.8,1.2,0.1)
	cs.position = Vector3(1.4,0.6,0)
	wall.add_child(cs)
	_gate.add_child(wall)
	spot(Vector3(1.4,0.1,0),Vector3(2.8,1.15,0.4),func() -> String: return "关上圈门" if want_open else "打开圈门",func() -> void:
		want_open = not want_open
		Foley.play(_gate,Foley.WOOD)
		if want_open and not _done: farm.say("石大爷：从北头往外撵，别跑，羊胆子小"),_gate)
	spot(Vector3(10.6,0,-3.0),Vector3(3.3,1.1,0.9),func() -> String: return "抱一捆草" if farm.empty() else "把草放回垛上" if farm.holds("草") else "",func() -> void:
		if farm.empty(): farm.take_load("草","一捆草")
		else: farm.clear())
	spot(TROUGH,Vector3(0.8,0.7,6.8),_trough_words,_feed)
	_trough_water = Dress.trough_water(self,WATER+Vector3.UP*0.12,Vector2(1.24,1.42),Color("587069"),Vector2(0,0.49))
	_trough_stream = Art.show(Art.kept("羊饮水流",func(w: Shaper) -> void:
		w.tube(Vector3.DOWN*0.53,Vector3.ZERO,0.026,0.021,8,Shaper.GLOSS,Color("799b9b"))),28)
	add_child(_trough_stream)
	_trough_stream.position = WATER+Vector3(0,0.74,0.49)
	_trough_stream.hide()
	_trough_spot = spot(WATER+Vector3(0,0.47,0.76),Vector3(0.57,0.77,0.59),_water_words,_water_use)
	for i in HAY:
		var h := Art.show(Art.load_mesh("草"),50)
		add_child(h)
		h.position = TROUGH+Vector3(0,0.14,-2.5+1.66*i)
		h.rotation.y = PI/2
		h.scale = Vector3(1.25,0.7,0.8)
		_hay.append(h)
	spot(Vector3(8.4,0,-6.2),Vector3(1.4,1.4,0.6),func() -> String: return "拿抓绒的梳子" if farm.empty() else "把梳子挂回去" if farm.holds("梳子") else "",func() -> void:
		if farm.empty(): farm.take_tool("梳子")
		else: farm.clear())
	for i in FLOCK+Book.FLOCK: _add_sheep(i)
	for i in 3:
		var l := _model(i%2,0.55)
		add_child(l[0])
		l[0].position = Vector3(10+i*1.0,0,2.6+0.6*(i%2))
		l[0].rotation.y = i*2.1
		_lambs.append([l[0],l[2],spot(Vector3(0,0.1,0),Vector3(1.5,1.6,1.5),func() -> String: return "买下这只羊羔　¥%d"%Book.LAMB if farm.empty() and book().sheep.size()<Book.FLOCK else "",_buy,l[0])])
	for i in NESTS:
		var e := Art.show(Art.one("鸡蛋"),25)
		add_child(e)
		e.position = COOP+Vector3(-2.12+i*0.62,0.72,-0.66)
		e.scale = Vector3.ONE*1.25
		_eggs.append([e,spot(e.position-Vector3(0,0.1,0),Vector3(0.5,0.36,0.4),func() -> String: return "捡鸡蛋" if farm.room("鸡蛋",farm.to_local(to_global(COOP)),9) else "捡蛋得有个空筐",_egg.bind(i))])
	for i in 6:
		var hen: Node3D = load("res://物件/鸡_%s.tscn"%["棕","白","黑","棕","红公鸡","白"][i]).instantiate()
		hen.phase = i*1.9
		hen.pecking = i!=4
		add_child(hen)
		hen.position = COOP+Vector3(-3+i*1.15,0,1.2+1.1*sin(i*2.0))
		_hens.append([hen,hen.position,Vector3.INF,i*1.3])
	refresh()

func _build_hen_feeder() -> void:
	var s := Shaper.quick(962)
	s.at(HEN_BIN.x,0,HEN_BIN.z)
	s.lathe(Vector3.ZERO,[[0,0],[0.31,0],[0.32,0.69],[0.28,0.77],[0,0.78]],22,Shaper.METAL,Color("6e8380"))
	for y in [0.19,0.59]: s.tube(Vector3(0,y,0),Vector3(0,y+0.035,0),0.333,0.333,22,Shaper.PAINT,Color("4e6764"))
	s.tube(Vector3(0,0.75,0),Vector3(0,0.83,0),0.059,0.058,10,Shaper.METAL,Art.IRON,true)
	s.col(-0.31,0,-0.31,0.31,0.77,0.31)
	s.pop()
	s.at(HEN_FEED.x,0,HEN_FEED.z)
	s.lathe(Vector3.ZERO,[[0,0.01],[0.37,0.01],[0.43,0.15],[0.40,0.18],[0.34,0.048],[0,0.048]],24,Shaper.PAINT,Color("889c95"))
	s.tube(Vector3(0,0.145,0),Vector3(0,0.172,0),0.414,0.414,24,Shaper.METAL,Color("607877"))
	s.pop()
	put(s,"鸡舍料罐与食盆",55)
	plaque("鸡食",HEN_BIN+Vector3(0,0.53,0.326),0.119,0.49,Color("736343"))
	spot(HEN_BIN+Vector3(0,0.26,0.18),Vector3(0.77,0.62,0.55),_hen_bin_words,_hen_bucket)
	_grain_spot = spot(HEN_FEED+Vector3(0,0.09,0.15),Vector3(0.90,0.38,0.84),_hen_feed_words,_hen_feed)
	_grain = Art.show(Art.kept("食盆碎谷",func(w: Shaper) -> void:
		for i in 66:
			var a := i*2.39996
			var r := w.rnd(0.03,0.33)
			w.ell(Vector3(cos(a)*r,0.045+0.02*(1-r/0.33),sin(a)*r),Vector3(0.022,0.012,0.016),5,4,Shaper.STRAW,w.vary(Color("d4a667"),0.23))),40)
	add_child(_grain)
	_grain.position = HEN_FEED+Vector3.UP*0.016
	_grain.hide()

func _hen_bin_words() -> String:
	if farm.holds("鸡食桶"): return "把鸡食桶放回去"
	return "取一小桶鸡食" if farm.empty() and not today().get("鸡食",false) else ""

func _hen_bucket() -> void:
	if farm.holds("鸡食桶"): farm.clear()
	elif farm.empty() and not today().get("鸡食",false):
		farm.take({kind="鸡食桶",title="一小桶鸡食",mesh=Art.load_mesh("食桶"),two=true})

func _hen_feed_words() -> String:
	if today().get("鸡食",false): return "这群鸡今天喂过了" if farm.empty() else ""
	if farm.holds("鸡食桶"): return farm.bar("往食盆倒鸡食") if farm.holding(_grain_spot) else "按住　往食盆倒鸡食"
	return "鸡食盆　料在鸡舍东边铁罐里" if farm.empty() else ""

func _hen_feed() -> void:
	if not farm.holds("鸡食桶") or today().get("鸡食",false): return
	farm.hold(_grain_spot,1.3,func() -> void:
		if not farm.holds("鸡食桶") or today().get("鸡食",false): return
		farm.clear()
		today()["鸡食"] = true
		_feed_for = 20.0
		_grain.show()
		for i in _hens.size():
			var a := TAU*i/_hens.size()
			_hens[i][2] = HEN_FEED+Vector3(cos(a),0,sin(a))*0.57
		Foley.play(self,Foley.CLOTH,-10.0,1.3,HEN_FEED)
		farm.owe("石大爷","给鸡舍添了食",0.43))

## 羊模型头朝 +X，这儿拧成朝 -Z
func _model(kind: int, size: float) -> Array:
	var root := Node3D.new()
	var tilt := Node3D.new()
	tilt.rotation.y = PI/2
	root.add_child(tilt)
	var body := Art.show(Art.kept("农场羊背与颈",_sheep_body),110)
	tilt.add_child(body)
	var head := Art.show(load("res://资源/网格/动物_羊头_%s.res"%["白脸","黑脸"][kind]),110)
	head.position = Vector3(0.58,0.9,0)
	tilt.add_child(head)
	var legs: Array[MeshInstance3D] = []
	for i in 4:
		var rear := i>=2
		var leg := Art.show(Art.kept(["农场羊腿",rear,kind],_sheep_leg.bind(rear,kind)),110)
		leg.position = Vector3(-0.415 if rear else 0.395,0.48,-0.177 if i%2==0 else 0.177)
		tilt.add_child(leg)
		legs.append(leg)
	root.scale = Vector3.ONE*size
	return [root,legs,head]

func _sheep_body(s: Shaper) -> void:
	s.ell(Vector3(-0.056,0.738,0),Vector3(0.629,0.318,0.29),24,16,Shaper.WOOL,Color("d5cdb8"),0.021)
	s.ell(Vector3(0.40,0.763,0),Vector3(0.209,0.266,0.233),18,12,Shaper.WOOL,Color("d4cbb7"),0.014)
	s.ell(Vector3(0.512,0.842,0),Vector3(0.144,0.194,0.143),16,10,Shaper.WOOL,Color("cec4af"),0.013)
	s.path([Vector3(-0.60,0.876,0),Vector3(-0.69,0.804,0.015),Vector3(-0.70,0.675,0.019)],0.046,9,Shaper.WOOL,Color("bcb09a"))

func _sheep_leg(s: Shaper, rear: bool, kind: int) -> void:
	var hide := Color("6b6050") if kind else Color("bfae94")
	var knee := Vector3(-0.054 if rear else 0.012,-0.22,0)
	s.tube(Vector3(0,0.10,0),knee,0.071 if rear else 0.056,0.033,10,Shaper.WOOL,hide)
	s.ell(knee,Vector3(0.037,0.046,0.034),9,7,Shaper.WOOL,hide)
	s.tube(knee,Vector3(0.005,-0.422,0),0.028,0.023,9,Shaper.PLAIN,hide)
	for side: float in [-1,1]:
		s.ell(Vector3(0.018,-0.443,side*0.016),Vector3(0.044,0.031,0.016),8,6,Shaper.PLAIN,Color("38312a"))

func _add_sheep(i: int) -> void:
	var m := _model(i%2,1.0)
	var q := Sheep.new()
	q.node = m[0]
	q.legs = m[1]
	q.head = m[2]
	q.at = Vector2(-5+(i%6)*2.0,-3.2+3.4*(i/6))
	q.yaw = i*1.3
	q.own = i-FLOCK if i>=FLOCK else -1
	add_child(q.node)
	q.handle = spot(Vector3(0,0.15,0),Vector3(0.75,1.05,1.25),_sheep_words.bind(q),_sheep_use.bind(q),q.node)
	if q.own>=0:   # 自己的，背上一道红
		var dab := Art.show(Art.kept("红记号",func(s: Shaper) -> void: s.ell(Vector3(0,1.03,0.08),Vector3(0.12,0.06,0.2),10,6,Shaper.WOOL,Color("c8322a"))),60)
		q.node.add_child(dab)
	flock.append(q)

func staff() -> void:
	boss = person("石大爷",false,"货车司机",67,Vector3(4.2,0.02,6.0),PI,func() -> String:
		return "把鸡蛋交给石大爷" if farm.hand.get("q",{}).get("what","")=="鸡蛋" else boss_words("石大爷"),_talk)
	vet = person("白大夫",true,"医生",41,Vector3(-3.6,0.02,5.6),PI,func() -> String:
		return "跟白大夫说话",func() -> void:
		var n := flock.filter(func(q): return q.shot).size()
		farm.say("白大夫：今天的针打完了，谢谢你搭手" if _shots_done() else "白大夫：你进圈里按住一只，按稳了我就下针　还差 %d 只"%(SHOTS-n),5))
	vet.here = func() -> bool: return farm.day.date%2==0 and farm.day.hour>=8 and farm.day.hour<18

func _talk() -> void:
	if farm.hand.get("q",{}).get("what","")=="鸡蛋":
		var q: Dictionary = farm.hand.q
		var n: int = q.n
		farm.lose(q)
		farm.owe("石大爷","交了 %d 个鸡蛋"%n,0.1*n)
		return
	if settle(boss): return
	var t := today()
	if t.get("草",0)<HAY: farm.say("石大爷：东头有草垛，一天 %d 捆，添到圈里那条木槽"%HAY,5)
	elif not t.get("放羊",false) and not farm.frozen(): farm.say("石大爷：羊还没出去呢。开了圈门，绕到后头慢慢撵到南边草滩，吃饱了再赶回来",6)
	elif farm.season()==0: farm.say("石大爷：开春了该抓绒，梳子在架上，羊身上一梳一把",5)
	else: farm.say("石大爷：鸡窝里的蛋帮我捡了。想养羊？栏里那几只羔子能挑，¥%d 一只"%Book.LAMB,5)

# ───────── 添草、捡蛋、买羊 ─────────
func _water_words() -> String:
	if not farm.empty(): return ""
	if farm.frozen(): return "饮水管冻住了"
	if today().get("饮水",false): return "饮水槽已添满"
	return farm.bar("给羊添饮水") if farm.holding(_trough_spot) else "按住　开阀给羊添饮水"

func _water_use() -> void:
	if not farm.empty() or farm.frozen() or today().get("饮水",false): return
	farm.hold(_trough_spot,2.5,func() -> void:
		today()["饮水"] = true
		farm.owe("石大爷","给羊添满饮水",0.4),func(_i: int) -> void: Foley.play(self,Foley.WATER,-11.0,1.0,WATER),0.8)

func _trough_words() -> String:
	if not farm.holds("草"): return ""
	return "把草添进槽里" if today().get("草",0)<HAY else "槽满了"

func _feed() -> void:
	var t := today()
	if not farm.holds("草") or t.get("草",0)>=HAY: return
	farm.clear()
	t["草"] = t.get("草",0)+1
	Foley.play(self,Foley.CLOTH,-6.0,0.8,TROUGH)
	if t["草"]==HAY: for s in book().sheep: s[1] = mini(s[1]+1,1000000)
	farm.owe("石大爷","添了一捆草",0.35)
	_show_hay()

func _show_hay() -> void:
	var n: int = today().get("草",0)
	for i in HAY: _hay[i].visible = i<n

func _egg(i: int) -> void:
	if not farm.stow("鸡蛋",farm.to_local(_eggs[i][0].global_position),9): return farm.say("羊圈东头没筐的话，去场部或者菜地头拿一个")
	var t := today()
	if not t.has("蛋"): t["蛋"] = []
	t["蛋"].append(i)
	_eggs[i][0].hide()
	_eggs[i][1].collision_layer = 0
	Foley.play(player,Foley.PLATE,-16.0,1.5)

func _buy() -> void:
	var own: Array = book().sheep
	if own.size()>=Book.FLOCK: return
	if player.life.data.cash<Book.LAMB: return farm.say("钱不够，一只羊羔 ¥%d"%Book.LAMB)
	player.life.data.cash -= Book.LAMB
	own.append([maxf(0,farm.now()),0])
	Foley.play(self,Foley.SHEEP,-4.0,1.3)
	farm.say("石大爷：背上给你抹道红，搭在我这群里养。添够草它就长膘，长大了再来卖",6)
	refresh()

func _grown(q: Sheep) -> float:
	if q.own<0: return 1.0
	var s: Array = book().sheep[q.own]
	return clampf(0.55+0.45*(farm.now()-s[0])/(24.0*6),0.55,1.0)

func _shots_done() -> bool: return today().get("针",0)>=SHOTS

# ───────── 一只羊 ─────────
func _inside(q: Sheep) -> bool: return PEN.has_point(q.at)

func _sheep_words(q: Sheep) -> String:
	if farm.holds("梳子"):
		if farm.season()!=0: return "这会儿不抓绒，等开春"
		if q.shorn: return "这只抓过了"
		return farm.bar("顺着毛往下梳") if farm.holding(q.handle) else "按住　抓绒"
	if not farm.empty(): return ""
	if vet and vet.present() and _inside(q) and not q.shot and not _shots_done() and vet.here.call():
		return farm.bar("按稳了，别让它挣脱") if farm.holding(q.handle) else "按住羊，让白大夫打针"
	if q.own>=0 and _grown(q)>=1:
		return farm.bar("卖掉") if farm.holding(q.handle) else "按住　把这只卖给石大爷　¥%d"%Book.sheep_price(book().sheep[q.own])
	if q.own>=0: return "你的羊，还在长"
	return ""

func _sheep_use(q: Sheep) -> void:
	if farm.holds("梳子"):
		if farm.season()!=0 or q.shorn: return
		_held = q
		farm.hold(q.handle,3.0,func() -> void:
			if q.shorn: return
			var personal: bool = q.own>=0 and farm.stow("羊绒",farm.to_local(q.node.global_position),12)
			if not personal and not Book.publish(player.life,"farm_wool","wool",1,"shear",floori(farm.now())): return
			q.shorn = true
			var t := today()
			if not t.has("绒"): t["绒"] = []
			t["绒"].append(flock.find(q))
			if personal: return farm.say("自家羊的绒，装进筐里了，拿去场部过秤")
			if q.own>=0: farm.say("自己羊的绒没筐装，石大爷替你收着，按工钱算")
			farm.owe("石大爷","抓下一把绒",0.7,1.3),func(_k: int) -> void: Foley.play(q.node,Foley.CLOTH,-9.0,1.1),0.6)
	elif not farm.empty(): return
	elif vet and vet.present() and _inside(q) and not q.shot and not _shots_done() and vet.here.call():
		_held = q
		q.tug = Vector2.from_angle(randf()*TAU)
		Foley.animal(q.node,Foley.SHEEP,1.15)
		farm.hold(q.handle,4.5,func() -> void:
			q.shot = true
			var t := today()
			t["针"] = t.get("针",0)+1
			farm.owe("石大爷","打好一针（%d/%d）"%[t["针"],SHOTS],0.6))
	elif q.own>=0 and _grown(q)>=1:
		_held = q
		farm.hold(q.handle,2.0,func() -> void:
			var sum := Book.sheep_price(book().sheep[q.own])
			book().sheep.remove_at(q.own)
			farm.earn(sum)
			farm.say("石大爷数了 ¥%d 给你：膘不错"%sum)
			refresh())

func _allowed(p: Vector2) -> bool:
	return PEN.grow(-0.55).has_point(p) and not Rect2(-7,-4.4,1.6,7.6).has_point(p) or want_open and GAP.has_point(p) or GRASS.has_point(p)

func _tick_sheep(i: int, dt: float) -> void:
	var q := flock[i]
	if not q.node.visible: return
	var me := Vector2(mine().x,mine().z)
	var away := q.at-me
	var goal := Vector2.INF
	var pace := 0.0
	var pinned: bool = farm.holding(q.handle)
	if pinned:
		# 挣扎：慢慢往一边挪，准星得跟着
		if fmod(farm._press.t,1.2)<dt: q.tug = Vector2.from_angle(randf()*TAU)
		var to := q.at+q.tug*dt*0.28
		if _allowed(to): q.at = to
		q.yaw += sin(farm.clock*9)*dt*0.9
	elif away.length()<4.4 and not (farm.holds("梳子") or farm.holds("草") or farm.hand.has("q")) and not (vet and vet.present() and _inside(q) and not want_open) and (want_open or not _inside(q)):
		pace = lerpf(2.6,1.3,away.length()/4.4)
		var run := away.normalized()
		if want_open:
			if _inside(q) and me.y<q.at.y+1.0: run = run*0.45+(Vector2(0,4.6 if absf(q.at.x)<1.0 else 2.6)-q.at).normalized()
			elif not _inside(q) and me.y>q.at.y-0.5:
				run = run*0.45+(Vector2(0,1.4 if absf(q.at.x)<1.1 and q.at.y<9 else 7.4)-q.at).normalized()
		goal = q.at+run.normalized()*2
		q.wait = 1.0
		q.goal = Vector2.INF
	else:
		q.wait -= dt
		if q.wait<0:
			q.wait = randf_range(4,12)
			var r := PEN.grow(-1.2) if _inside(q) else Rect2(q.at-Vector2(5,5),Vector2(10,10)).intersection(GRASS.grow(-1))
			q.goal = r.position+Vector2(randf(),randf())*r.size if randf()<0.55 else Vector2.INF
		if q.goal.is_finite():
			goal = q.goal
			pace = 0.55
			if q.at.distance_to(q.goal)<0.3: q.goal = Vector2.INF
	if not _inside(q) and q.speed<0.8: q.fed += dt
	q.speed = move_toward(q.speed,pace if goal.is_finite() else 0.0,dt*4)
	if goal.is_finite() and q.speed>0.02 and not pinned:
		var d := goal-q.at
		q.yaw = rotate_toward(q.yaw,atan2(-d.x,-d.y),dt*5)
		var step := d.limit_length(q.speed*dt)
		for o in flock:
			var gap := q.at-o.at
			if o!=q and o.node.visible and gap.length()<0.95: step += gap.normalized()*(0.95-gap.length())*dt*3
		var to := q.at+step
		if _allowed(to): q.at = to
		elif _allowed(Vector2(to.x,q.at.y)): q.at.x = to.x
		elif _allowed(Vector2(q.at.x,to.y)): q.at.y = to.y
		else: q.goal = Vector2.INF
		q.phase += dt*q.speed*7
	var w := minf(1,q.speed/1.2)
	q.node.position = Vector3(q.at.x,0.02+0.045*absf(sin(q.phase))*w,q.at.y)
	q.node.rotation = Vector3(0.05*sin(q.phase)*w,q.yaw,0.035*cos(q.phase)*w)
	q.node.scale = Vector3.ONE*_grown(q)
	for k in 4:
		q.legs[k].rotation.z = w*0.37*sin(q.phase+(PI if k in [1,2] else 0.0))
	var eat := q.speed<0.1 and (not _inside(q) or i%3==0)
	q.head.rotation = Vector3(0,0.3*sin(farm.clock*0.4+i),lerpf(q.head.rotation.z,-0.62+0.06*sin(farm.clock*4+i) if eat else -0.05,1-exp(-dt*3)))

func tick(dt: float) -> void:
	if _day!=farm.day.date: refresh()
	var filling: bool = farm.holding(_trough_spot) and not farm.frozen() and farm.pressing() and player.target==_trough_spot
	var fill: float = 1.0 if today().get("饮水",false) else farm._press.t/2.5 if filling else 0.0
	_trough_water.position.y = lerpf(0.12,0.33,fill)
	_trough_stream.visible = filling
	_trough_stream.scale.y = (0.74-_trough_water.position.y)/0.53
	_trough_water.set_instance_shader_parameter("inflow",float(filling))
	_open = move_toward(_open,float(want_open),dt*1.6)
	_gate.rotation.y = -_open*1.8
	for i in flock.size(): _tick_sheep(i,dt)
	_crew_shear(dt)
	_feed_for = maxf(0.0,_feed_for-dt)
	_grain.visible = _feed_for>0.0
	if _grain.visible:
		var size := clampf(_feed_for/12.0,0.15,1.0)
		_grain.scale = Vector3(size,1,size)
	for h in _hens: _tick_hen(h,dt)
	for i in _lambs.size(): _lambs[i][1].rotation = Vector3(0,0.4*sin(farm.clock*0.9+i*2),-0.1)
	_tick_vet(dt)
	# 放羊：都出去吃饱、都回来关上门，算一趟
	var all: Array = flock.filter(func(q): return q.node.visible)
	if not out and all.all(func(q): return not _inside(q)):
		out = true
		farm.say("石大爷：都出来了，让它们吃一会儿，低头的先别撵",4)
	elif out and not _done and all.all(func(q): return q.fed>=FULL) and not has_meta("饱"):
		set_meta("饱",true)
		farm.say("石大爷：肚子都圆了，往回赶吧　绕到南边撵",4)
	elif out and not want_open and all.all(func(q): return _inside(q)):
		out = false
		var full: bool = has_meta("饱")
		remove_meta("饱")
		if full and not today().get("放羊",false):
			today()["放羊"] = true
			_done = true
			farm.owe("石大爷","羊吃饱回圈，一只不少",2.6)
		elif not full: farm.say("石大爷：没吃几口就回来了，下午还得再放一趟",4)
	if farm.day.hour>=20 and (out or want_open):
		leave()
		farm.say("天黑了，石大爷一声吆喝，羊自己排着队回圈了")

func _tick_vet(dt: float) -> void:
	if not vet or not vet.present(): return
	vet.handle.collision_layer = 0 if _held and farm.holding(_held.handle) else 2      # 走过来下针时别挡着准星
	var to := vet.home
	if _held and farm.holding(_held.handle) and not farm.holds("梳子") and _inside(_held) and not _held.shot:
		var side := Vector2(cos(_held.yaw),-sin(_held.yaw))
		if (_held.at+side*0.8).distance_to(Vector2(mine().x,mine().z))<0.9: side = -side
		to = Vector3(_held.at.x+side.x*0.8,0.02,_held.at.y+side.y*0.8)
	elif not _shots_done(): to = Vector3(-3.4,0.02,1.9)
	if vet.at.distance_to(to)>0.15:
		# 圈里圈外都从门口过
		if (vet.at.z>4.0)!=(to.z>4.0) and absf(vet.at.x)>0.6: to = Vector3(0,0.02,4.9 if vet.at.z>4.0 else 3.0)
		elif (vet.at.z>4.0)!=(to.z>4.0): to = Vector3(0,0.02,3.0 if to.z<4.0 else 4.9)
		walk(vet,to,1.5,dt)
	else:
		vet.speed = 0
		if _held and farm.holding(_held.handle):
			pose(vet)
			vet.actor.reach(1,vet.actor.to_local(to_global(Vector3(_held.at.x,0.85,_held.at.y))))

func _tick_hen(h: Array, dt: float) -> void:
	h[3] -= dt
	var n: Node3D = h[0]
	if h[3]<0 and _feed_for<=0:
		h[3] = randf_range(3,9)
		h[2] = COOP+Vector3(randf_range(-3.7,3.7),0,randf_range(-0.1,3.0)) if randf()<0.7 else Vector3.INF
	if h[2].is_finite():
		var d: Vector3 = h[2]-n.position
		if d.length()<0.1: h[2] = Vector3.INF
		else:
			n.position += d.limit_length(dt*(1.0 if _feed_for>0 else 0.6))
			n.rotation.y = lerp_angle(n.rotation.y,atan2(-d.z,d.x),1-exp(-dt*6))

func refresh() -> void:
	if flock.is_empty(): return
	var t := today()
	if _day!=farm.day.date:
		_crew_shear_time = 0.0
		if is_instance_valid(_crew_comb): _crew_comb.hide()
		_feed_for = 0.0
		_day = farm.day.date
		for q in flock:
			q.shot = false
			q.shorn = false
	for i in t.get("绒",[]): if i<flock.size(): flock[i].shorn = true
	_done = t.get("放羊",false)
	for q in flock:
		q.node.visible = q.own<book().sheep.size()
		q.handle.collision_layer = 2 if q.node.visible else 0
	var got: Array = t.get("蛋",[])
	for i in NESTS:
		var on: bool = not i in got and hash([_day,i,"蛋"])%10<8
		_eggs[i][0].visible = on
		_eggs[i][1].collision_layer = 2 if on else 0
	_show_hay()

func leave() -> void:
	_crew_shear_time = 0.0
	if is_instance_valid(_crew_comb): _crew_comb.hide()
	_trough_stream.hide()
	want_open = false
	out = false
	remove_meta("饱")
	_held = null
	for i in flock.size():
		var q := flock[i]
		q.fed = 0
		q.goal = Vector2.INF
		if not _inside(q): q.at = Vector2(-5+(i%6)*2.0,-3.2+4.6*(i/6))

var _crew_shear_time := 0.0
var _crew_comb: MeshInstance3D
## 春季石大爷实际走到公羊旁抓绒，优先让在场的玩家干活；私羊永远不自动剪。
func _crew_shear(dt: float) -> void:
	if farm.season()!=0 or farm.day.hour<14 or farm.day.hour>=18 or (farm.jobs.has("羊圈") and farm.on("羊圈")) or farm.holds("梳子") or not boss or not boss.actor or not boss.present():
		_crew_shear_time = 0.0
		if is_instance_valid(_crew_comb): _crew_comb.hide()
		return
	if today().get("工友抓绒",0)>=2: return
	for q in flock:
		if q.own>=0 or q.shorn or q==_held or not q.node.visible or not _inside(q): continue
		var to := Vector3(q.at.x+0.5,0.03,q.at.y+0.3)
		if boss.at.distance_to(to)>0.8:
			walk(boss,to,1.1,dt)
			_crew_shear_time = 0.0
			return
		boss.speed = 0
		if not is_instance_valid(_crew_comb):
			_crew_comb = Art.show(Art.tool_mesh("梳子"),35)
			boss.actor.add_child(_crew_comb)
		_crew_comb.show()
		_crew_comb.position = Vector3(0.18,0.78+0.08*sin(farm.clock*5),-0.45)
		boss.actor.reach(1,_crew_comb.position)
		boss.actor.head.rotation.x = -0.22
		_crew_shear_time += dt
		if _crew_shear_time<3.0: return
		if not Book.publish(player.life,"farm_wool","wool",1,"crew_shear",floori(farm.now())): return
		q.shorn = true
		var t := today()
		if not t.has("绒"): t["绒"] = []
		t["绒"].append(flock.find(q))
		t["工友抓绒"] = t.get("工友抓绒",0)+1
		_crew_shear_time = 0.0
		_crew_comb.hide()
		Foley.play(q.node,Foley.CLOTH,-10.0,1.0)
		return

func coop_need() -> bool:
	return today().get("草",0)<HAY and not farm.holds("草")

func coop_perform(_assisted: bool) -> bool:
	if not coop_need(): return false
	var t := today()
	t["草"] = t.get("草",0)+1
	if t["草"]==HAY:
		for s in book().sheep: s[1] = mini(s[1]+1,1000000)
	_show_hay()
	Foley.play(self,Foley.CLOTH,-10.0,0.9,TROUGH)
	return true
