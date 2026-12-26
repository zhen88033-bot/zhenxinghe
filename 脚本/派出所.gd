extends Node3D
## 星华派出所：望山路东边，富康西区临街的那块空地。整夜亮灯，随时能走进去。
## 坐标是派出所自己的：+Z 朝望山路，x 往南，原点在院子当中。楼占 z -14 到 -1，前院一直到 z 20 的院门，再往外是人行道。
## 这里管楼、院子和柜台上的事；捡东西、送孩子、巡逻这些要走到外头去的在 派出所差事.gd。
## 换警服上班、出警在 派出所警情.gd，车在 警车.gd，值班室的监控墙在 派出所监控.gd，调解室在 派出所调解.gd。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Trees := preload("res://脚本/树木.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const Patrol := preload("res://脚本/警车.gd")
const Cases := preload("res://脚本/派出所警情.gd")
const Mediation := preload("res://脚本/派出所调解.gd")
const Monitors := preload("res://脚本/派出所监控.gd")
const Story := preload("res://脚本/人生档案.gd")
const FONT := preload("res://资源/字体.tres")
const NAME := "星华派出所"
const SITE := Transform3D(Basis(Vector3(0.363,0,0.932),Vector3.UP,Vector3(-0.932,0,0.363)),Vector3(179.8,0,363.7))
const HALF := Vector2(23,20)
const GX := 10.0       # 院门开在 x 哪儿：北边那段人行道上立着公交站棚，往南让开
const YARD := 0.16     # 院子的地面
const F := 0.32        # 屋里的地面
const CEIL := 3.6
const TOP := 7.4
const AWAKE := 300.0   # 玩家离这么远以内，里头的人才动
const CARD_PRICE := 20
const CARD_AGE := 16
const BAY := Transform3D(Basis(Vector3.UP,-PI/2),Vector3(10,YARD,5.4))   # 能开的那辆警车的车位，车头朝院门
const MARK := Vector2(11,-6.2)   # 拍证件照站的地方
const WHITE := Color("eceeec")
const NAVY := Color("1f3f77")
const PALE := Color("d5dce2")
const STONE := Color("b9b6ae")
const STEEL := Color("c4c8ca")
const WOODY := Color("b48a5e")
const DARK := Color("2a3038")
const GOLD := Color("e8c25a")

var travel: Travel
var player: Player
var atlas: Control
var errands := Errands.new()
var cases := Cases.new()
var talks := Mediation.new()
var monitors := Monitors.new()
var patrol: CharacterBody3D
var _recall: StaticBody3D
var seats := {}             # 调解室的五把椅子
var desk: StaticBody3D      # 报案台
var window: StaticBody3D    # 户籍窗口
var staff := []             # [人, 坐着没有, 朝哪边]
var _leaves: Array[Node3D] = []
var _open := 0.0
var _awake := false
var _late := 0.0
var _clock := 0.0
var _shot := -1.0           # 快门倒数
var _flash := OmniLight3D.new()
var _yard_lamps: Array[Light3D] = []
var _shelf: Array[MeshInstance3D] = []
var _line := 0

func _init() -> void:
	name = NAME
	transform = SITE

# ───────── 给别处用的 ─────────
## 小区地块里划给派出所的那一块不再停车，地图上也让出来。要赶在 小区.gd 记下这些地方之前
static func carve(places: Array, site := SITE, half := HALF) -> void:
	var lot := PackedVector2Array()
	for c: Vector2 in [Vector2(-1,1.4),Vector2(1,1.4),Vector2(1,-1),Vector2(-1,-1)]:
		var v := site*Vector3(c.x*half.x,0,c.y*half.y)
		lot.append(Vector2(v.x,v.z))
	var back := site.affine_inverse()
	for p: Dictionary in places:
		if Vector2(p.x-site.origin.x,p.z-site.origin.z).length()>260 or p.poly.is_empty(): continue
		var rest := Geometry2D.clip_polygons(PackedVector2Array(p.poly),lot)
		if rest.is_empty(): continue
		rest.sort_custom(func(a: PackedVector2Array,b: PackedVector2Array) -> bool: return _area(a)>_area(b))
		p.poly = rest[0]
		if not p.has("park"): continue
		var kept := PackedFloat32Array()
		for i in range(0,p.park.size(),2):
			var q := back*Vector3(p.park[i],0,p.park[i+1])
			if absf(q.x)>half.x+8 or absf(q.z)>half.y+8: kept.append_array([p.park[i],p.park[i+1]])
		p.park = kept

static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size(): sum += p[i].cross(p[(i+1)%p.size()])
	return absf(sum)

## 院门在市区坐标的哪儿，步道上的长椅、花箱让开它
func door() -> Vector2:
	var p := transform*Vector3(GX,0,HALF.y)
	return Vector2(p.x,p.z)

## 楼占的地方，和 City.boxes 里一样的七个数。街上的人找路时绕开
func footprint() -> Array:
	var p := transform*Vector3(0,0,-7.5)
	return [p.x,p.z,14.2,6.7,transform.basis.get_euler().y,0.0,TOP]

## p 是市区坐标
func indoors(p: Vector3) -> bool:
	var q := transform.affine_inverse()*p
	return absf(q.x)<14 and q.z<-1 and q.z>-14 and q.y>-0.5 and q.y<CEIL+0.2

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	for key in ["lost","found","kid","card","day","mask","talk","cases"]:
		if not d.get(key,0) is int: return false
	return d.get("carry","") is String and d.get("card",0) in [0,1,2] and d.get("mask",0)>=0 and d.get("mask",0)<8

## 存档里派出所那一页。读档会换掉整个 data，所以每次现取
func book() -> Dictionary: return player.life.data.get_or_add("station",{})

func say(words: String) -> void: travel.notice.emit(words)

func cheer(amount: float) -> void:
	if player.life.data.enabled: player.life.change(5,amount)

func date() -> int: return travel.day_night.date

# ───────── 搭起来 ─────────
func build() -> void:
	_yard()
	_shell()
	_rooms()
	_cars()
	_people()
	_marks()
	add_child(errands)
	errands.station = self
	errands.build()
	for n in [cases,talks,monitors]:
		n.station = self
		add_child(n)
		n.build()
	if travel: errands.link()

func link(world: Travel, map: Control) -> void:
	travel = world
	player = world.player
	atlas = map
	player.life.restored.connect(errands.reset)
	player.life.restored.connect(cases.reset)
	player.life.restored.connect(talks.reset)
	if errands.station: errands.link()   # 界面的 _ready 比市区早，平常是楼后搭好

func _done(s: Shaper, title: String, reach := 0.0) -> MeshInstance3D:
	var mi := s.build(title)
	mi.visibility_range_end = reach
	add_child(mi)
	return mi

func _word(words: String, at: Vector3, h: float, ink := WHITE, yaw := 0.0) -> Label3D:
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
	l.visibility_range_end = clampf(h*220,24,300)
	add_child(l)
	return l

func _yard() -> void:
	var s := Shaper.quick()
	s.solid_box(-HALF.x,-0.3,-HALF.y,HALF.x,YARD,HALF.y,Shaper.SLAB,Color("b3b1a8"))
	s.box(GX-4.4,0.02,HALF.y,GX+4.4,0.12,21.6,Shaper.SLAB,Color("a8a69e"))
	# 进门的路和车位线
	for q in [[-3.2,1.6,3.2,8.4],[-3.2,8.4,GX+3.2,11.6],[GX-3.2,11.6,GX+3.2,HALF.y]]: s.box(q[0],YARD,q[1],q[2],YARD+0.006,q[3],Shaper.SLAB,Color("8f9496"))
	for i in 5: s.box(8.4+i*3.1,YARD,2.6,8.52+i*3.1,YARD+0.008,8.2,Shaper.PLAIN,WHITE)
	s.box(8.4,YARD,2.6,20.92,YARD+0.008,2.72,Shaper.PLAIN,WHITE)
	# 围墙：矮墙加栏杆，院门敞着
	for q in [[-HALF.x,HALF.y,GX-4.4,HALF.y],[GX+4.4,HALF.y,HALF.x,HALF.y],[-HALF.x,-HALF.y,HALF.x,-HALF.y],[-HALF.x,-HALF.y,-HALF.x,HALF.y],[HALF.x,-HALF.y,HALF.x,HALF.y]]:
		var a := Vector2(q[0],q[1])
		var b := Vector2(q[2],q[3])
		var long := a.distance_to(b)
		s.at((a.x+b.x)/2,YARD,(a.y+b.y)/2,-(b-a).angle())
		s.solid_box(-long/2,-0.2,-0.13,long/2,0.55,0.13,Shaper.CONCRETE,PALE)
		s.box(-long/2,0.55,-0.17,long/2,0.62,0.17,Shaper.CONCRETE,WHITE)
		s.col(-long/2,0.6,-0.05,long/2,1.75,0.05)
		for y: float in [0.8,1.6]: s.box(-long/2,y,-0.025,long/2,y+0.05,0.025,Shaper.PAINT,NAVY)
		var n := roundi(long/0.16)
		for k in range(1,n):
			var x := -long/2+long*k/n
			var post := k%16==0
			s.box(x-(0.05 if post else 0.011),0.6,-(0.05 if post else 0.011),x+(0.05 if post else 0.011),1.85 if post else 1.72,0.05 if post else 0.011,Shaper.PAINT,NAVY)
		s.pop()
	# 门垛，左边那座挂灯箱
	for x: float in [GX-4.7,GX+4.7]:
		s.solid_box(x-0.4,YARD,19.6,x+0.4,2.6,20.4,Shaper.QUARTZ,WHITE)
		s.box(x-0.48,2.6,19.52,x+0.48,2.72,20.48,Shaper.CONCRETE,NAVY)
		s.box(x-0.4,0.5,20.4,x+0.4,0.62,20.42,Shaper.PLAIN,NAVY)
	# 收在一边的伸缩门
	for i in 9:
		var x := GX+5.3+i*0.2
		for y: float in [0.3,0.7,1.1]: s.box(x,y,19.35,x+0.03,y+0.04,19.55,Shaper.CHROME,STEEL)
		s.solid_box(x,YARD+0.05,19.4,x+0.05,1.35,19.5,Shaper.CHROME,STEEL)
	# 旗杆
	s.solid_box(-8.2,YARD,8.8,-5.8,0.46,11.2,Shaper.QUARTZ,STONE)
	s.tube(Vector3(-7,0.46,10),Vector3(-7,10.6,10),0.06,0.035,12,Shaper.CHROME,STEEL)
	s.ell(Vector3(-7,10.65,10),Vector3.ONE*0.08,10,6,Shaper.GLOSS,GOLD)
	for i in 8:
		var x := -7+i*0.225
		var bulge := func(v: float) -> float: return 0.09*sin(v*3.4)
		s.quad(Vector3(x,9.15,10+bulge.call(x+7)),Vector3(x+0.225,9.15,10+bulge.call(x+7.225)),Vector3(x+0.225,10.35,10+bulge.call(x+7.225)),Vector3(x,10.35,10+bulge.call(x+7)),Vector3.BACK,Shaper.CLOTH,Color("c5272b"))
		s.quad(Vector3(x+0.225,9.15,10+bulge.call(x+7.225)),Vector3(x,9.15,10+bulge.call(x+7)),Vector3(x,10.35,10+bulge.call(x+7)),Vector3(x+0.225,10.35,10+bulge.call(x+7.225)),Vector3.FORWARD,Shaper.CLOTH,Color("c5272b"))
	# 公告栏
	s.at(-15,YARD,17.4,PI)
	for x: float in [-2.3,2.3]: s.solid_box(x-0.05,0,-0.05,x+0.05,2.5,0.05,Shaper.CHROME,STEEL)
	s.solid_box(-2.25,0.8,-0.06,2.25,2.3,0.06,Shaper.PAINT,NAVY)
	s.box(-2.15,0.9,0.06,2.15,2.05,0.07,Shaper.PLAIN,WHITE)
	s.box(-2.5,2.45,-0.35,2.5,2.52,0.45,Shaper.PAINT,NAVY)
	s.pop()
	# 绿篱和花坛
	for q in [[-11.8,4.4,18.6],[17.4,22.2,18.6]]:
		s.solid_box(q[0],YARD,q[2]-0.5,q[1],YARD+0.14,q[2]+0.5,Shaper.KERB,PALE)
		var n := int((q[1]-q[0])/0.5)
		for i in n: s.ell(Vector3(q[0]+0.3+i*0.5,YARD+0.42,q[2]),Vector3(0.36,0.36,0.42),8,5,Shaper.LEAF,Color("4c7038") if i%3 else Color("5d8344"))
	# 自行车棚里的巡逻电动车位、垃圾桶、石凳
	for x: float in [-20.5,-17.5]: s.solid_box(x-0.9,YARD,5.6,x+0.9,YARD+0.44,6.1,Shaper.QUARTZ,STONE)
	s.solid_box(-10.6,YARD,1.9,-10.0,YARD+0.9,2.4,Shaper.PAINT,Color("3f7566"))
	# 院灯
	for x: float in [-12,5.6]:
		s.lathe(Vector3(x,YARD,13),[[0.16,0],[0.14,0.3],[0.06,0.4],[0.05,3.9]],10,Shaper.PAINT,DARK)
		s.col(x-0.1,0,12.9,x+0.1,3.9,13.1)
		Parts.lit(s,x-0.2,YARD+3.9,12.8,x+0.2,YARD+4.2,13.2,Color("fff1d2"),-1.6)
		_lamp(Vector3(x,4.2,13),12,2.0,true)
	_done(s,"院子")
	for p in [Vector3(-19,YARD,13),Vector3(-19,YARD,-4),Vector3(20,YARD,-6),Vector3(-18,YARD,-16),Vector3(19,YARD,14.5)]:
		Trees.plant(self,Transform3D(Basis(Vector3.UP,p.x).scaled(Vector3.ONE*0.6),p),700)
	_word("警民公告栏",Vector3(-15,YARD+2.17,17.32),0.17,WHITE,PI)
	_word("陌生来电要转账　先挂断　再核实\n雨雪天路滑　过街走斑马线\n捡到东西　送到报案台\n老人孩子走失　随时来找我们",Vector3(-15,YARD+1.47,17.32),0.17,NAVY,PI)

func _lamp(at: Vector3, reach: float, power: float, night := false) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = power
	l.light_color = Color("ffe6bd") if night else Color("f6f8ff")
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60 if night else 26
	l.distance_fade_length = 15 if night else 6
	add_child(l)
	if night:
		l.hide()
		_yard_lamps.append(l)

# ───────── 外墙 ─────────
const FRONT := [[-12.6,-9.4],[-7,-3],[3,7],[9.4,12.6]]
func _shell() -> void:
	var s := Shaper.quick()
	s.solid_box(-14.2,-0.2,-14.2,14.2,F,-0.8,Shaper.FLOOR_TILE,Color("d9dcda"))
	# 门前平台：两级矮台阶
	s.solid_box(-4.2,0,-0.8,4.2,F,1.0,Shaper.QUARTZ,STONE)
	s.solid_box(-4.6,0,1.0,4.6,F-0.08,1.4,Shaper.QUARTZ,STONE)
	var gaps := FRONT.map(func(q: Array) -> Array: return q+[1.15,2.95])
	gaps.insert(2,[-1.6,1.6,F,2.95])   # 洞口要从左到右给
	s.wall_x(-14,14,-1,0.24,F,CEIL+0.2,gaps,Shaper.PLASTER,WHITE)
	s.wall_x(-14,14,-14,0.24,F,CEIL+0.2,[],Shaper.PLASTER,WHITE)
	for x: float in [-14,14]: s.wall_z(-14,-1,x,0.24,F,CEIL+0.2,[],Shaper.PLASTER,WHITE)
	s.solid_box(-14.12,CEIL,-14.12,14.12,CEIL+0.12,-0.88,Shaper.PLASTER,Color("f4f4f0"))
	# 二层整块，窗子贴在外头
	s.solid_box(-14.12,CEIL+0.12,-14.12,14.12,TOP,-0.88,Shaper.PLASTER,WHITE,{ny=null})
	s.solid_box(-14.3,TOP,-14.3,14.3,TOP+0.7,-0.7,Shaper.CONCRETE,PALE)
	s.box(-14.36,TOP+0.7,-14.36,14.36,TOP+0.78,-0.64,Shaper.CONCRETE,WHITE)
	# 蓝色腰带绕一圈
	s.box(-14.3,CEIL+0.1,-14.3,14.3,CEIL+0.75,-0.7,Shaper.PAINT,NAVY)
	s.box(-14.32,CEIL+0.75,-14.32,14.32,CEIL+0.81,-0.68,Shaper.PAINT,WHITE)
	s.box(-14.2,F,-14.2,14.2,0.75,-0.86,Shaper.QUARTZ,Color("7d868d"),{py=null,ny=null,pz=null})
	for q in [[-14.2,-1.6],[1.6,14.2]]: s.box(q[0],F,-0.88,q[1],0.75,-0.84,Shaper.QUARTZ,Color("7d868d"))
	for q in FRONT: _window(s,q[0],q[1],1.15,2.95,-0.94,true)
	for i in 7:
		if i==3: continue
		_window(s,-12.9+i*4.0,-11.1+i*4.0,CEIL+1.35,TOP-0.55,-0.86,false)
	s.at(0,0,-15,PI)
	for i in 7: _window(s,-12.9+i*4.0,-11.1+i*4.0,CEIL+1.35,TOP-0.55,-0.86,false)
	s.pop()
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(side*13.26,0,-7.5)))
		for x: float in [-4,0,4]: _window(s,x-0.9,x+0.9,CEIL+1.35,TOP-0.55,0.88,false)
		s.pop()
		# 空调外机
		s.solid_box(side*14.1 if side>0 else -14.6,1.6,-11,side*14.6 if side>0 else -14.1,2.3,-10,Shaper.GLOSS,Color("dcdcd4"))
	# 门头：雨棚、灯箱、盾牌
	s.solid_box(-4.6,3.1,-0.9,4.6,3.42,1.5,Shaper.PAINT,NAVY)
	s.box(-4.66,3.42,-0.9,4.66,3.5,1.56,Shaper.CHROME,STEEL)
	for x: float in [-4.1,4.1]: s.solid_box(x-0.16,F,0.9,x+0.16,3.1,1.22,Shaper.QUARTZ,WHITE)
	for x: float in [-2.4,0,2.4]: Parts.lit(s,x-0.3,3.07,0.1,x+0.3,3.1,0.5,Color("fff6e4"),2.2)
	Parts.lit(s,-7.4,CEIL+0.98,-0.72,7.4,CEIL+2.42,-0.6,NAVY,0.75,Shaper.SCREEN)
	_shield(s,Vector3(0,TOP+1.05,-0.55),1.5)
	s.box(-0.9,TOP+0.7,-0.85,0.9,TOP+2.0,-0.72,Shaper.QUARTZ,WHITE)
	_lamp(Vector3(0,2.7,1.2),9,2.2,true)
	# 楼顶：机房、天线
	s.box(6,TOP+0.7,-12,11,TOP+2.9,-8,Shaper.PLASTER,WHITE)
	s.tube(Vector3(9,TOP+2.9,-10),Vector3(9,TOP+9.5,-10),0.08,0.03,8,Shaper.METAL,STEEL)
	for k in 3: s.box(8.4+k*0.12,TOP+5+k*1.4,-10.03,9.6-k*0.12,TOP+5.05+k*1.4,-9.97,Shaper.METAL,STEEL)
	# 门边竖着的蓝灯箱，夜里老远看得见
	Parts.lit(s,GX-5.02,2.8,19.72,GX-4.38,3.9,20.28,Color("2f6fd0"),1.5,Shaper.SCREEN)
	s.box(GX-5.08,2.7,19.66,GX-4.32,2.8,20.34,Shaper.PAINT,DARK)
	s.box(GX-5.08,3.9,19.66,GX-4.32,3.98,20.34,Shaper.PAINT,DARK)
	_done(s,"楼")
	var title := Parts.letters("星 华 派 出 所",1.05,Color("ffffff"),700)
	title.position = Vector3(0,CEIL+1.7,-0.45)
	add_child(title)
	_word("报警求助",Vector3(0,3.26,1.52),0.2,WHITE)
	_word("警",Vector3(GX-4.7,3.35,20.3),0.46,WHITE)
	_word("警",Vector3(GX-4.7,3.35,19.7),0.46,WHITE,PI)
	_word("星\n华\n派\n出\n所",Vector3(GX+4.7,1.6,20.42),0.24,NAVY)
	# 两扇玻璃门，人走近就往两边让
	for side: float in [-1,1]:
		var leaf := Shaper.quick()
		leaf.glass(Vector3(-0.78,0.05,0),Vector3(0.78,0.05,0),Vector3(0.78,2.55,0),Vector3(-0.78,2.55,0),Vector3.BACK)
		for q in [[-0.8,0,0.8,0.09],[-0.8,2.5,0.8,2.6],[-0.8,0,-0.74,2.6],[0.74,0,0.8,2.6]]: leaf.box(q[0],q[1],-0.03,q[2],q[3],0.03,Shaper.CHROME,STEEL)
		leaf.box(-0.74,1.0,-0.01,0.74,1.16,0.012,Shaper.PLAIN,NAVY)
		leaf.col(-0.8,0,-0.05,0.8,2.6,0.05)
		var node := leaf.build("门扇")
		node.position = Vector3(side*0.8,F,-0.78)
		add_child(node)
		_leaves.append(node)

# 窗框、玻璃；open 是真洞口，能看见里头，另加碰撞
func _window(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, open: bool) -> void:
	if open:
		s.glass(Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x0,y1,z),Vector3.BACK)
		s.col(x0,y0,z-0.05,x1,y1,z+0.05)
	else:
		s.box(x0,y0,z-0.02,x1,y1,z+0.01,Shaper.GLOSS,Color("3c5668"))
		if int(absf(x0*7))%3: Parts.lit(s,x0+0.06,y0+0.06,z+0.012,x1-0.06,y1-0.06,z+0.02,Color("ffe9c4"),-0.45)
	for x: float in [x0,(x0+x1)/2-0.03,x1-0.06]: s.box(x,y0,z-0.05,x+0.06,y1,z+0.06,Shaper.CHROME,STEEL)
	for y: float in [y0,y1-0.06]: s.box(x0,y,z-0.05,x1,y+0.06,z+0.06,Shaper.CHROME,STEEL)
	s.box(x0-0.1,y0-0.08,z-0.05,x1+0.1,y0,z+0.18,Shaper.QUARTZ,STONE)

# 蓝盾金边，当中一颗星。只是个示意，不照着真的徽章画
func _shield(s: Shaper, o: Vector3, h: float) -> void:
	for layer in 2:
		var k := h/2*(1.0 if layer==0 else 0.86)
		var z := o.z+layer*0.03
		var rim := []
		for p in [Vector2(0,1),Vector2(0.45,0.82),Vector2(0.86,0.8),Vector2(0.84,0.1),Vector2(0.62,-0.45),Vector2(0,-1),Vector2(-0.62,-0.45),Vector2(-0.84,0.1),Vector2(-0.86,0.8),Vector2(-0.45,0.82)]:
			rim.append(Vector3(o.x+p.x*k,o.y+p.y*k,z))
		_fan(s,Vector3(o.x,o.y,z),rim,GOLD if layer==0 else NAVY)
	var star := []
	for i in 10:
		var a := PI/2-i*TAU/10
		var r := h*(0.24 if i%2==0 else 0.095)
		star.append(Vector3(o.x+cos(a)*r,o.y+h*0.06+sin(a)*r,o.z+0.05))
	_fan(s,Vector3(o.x,o.y+h*0.06,o.z+0.05),star,GOLD)

func _fan(s: Shaper, mid: Vector3, rim: Array, c: Color) -> void:
	for i in rim.size():
		for p: Vector3 in [mid,rim[i],rim[(i+1)%rim.size()]]: s.v(p,Vector3.BACK,c,Shaper.GLOSS)

# ───────── 屋里 ─────────
func _rooms() -> void:
	var s := Shaper.quick()
	var way := [F,2.5]
	for x: float in [-8,8]: s.wall_z(-14,-1,x,0.16,F,CEIL,[[-12.8,-11.6]+way,[-4.6,-3.4]+way],Shaper.PLASTER,WHITE)
	s.wall_x(-8,8,-9,0.16,F,CEIL,[[5.7,7.1]+way],Shaper.PLASTER,WHITE)
	for q in [[-14,-8],[8,14]]: s.wall_x(q[0],q[1],-7.6,0.16,F,CEIL,[],Shaper.PLASTER,WHITE)
	# 大厅的蓝墙裙
	for side: float in [-1,1]:
		for q in [[-8.92,-4.6],[-3.4,-1.12]]:
			var x := side*7.92
			s.box(minf(x,x-side*0.02),F,q[0],maxf(x,x-side*0.02),1.3,q[1],Shaper.PAINT,PALE)
			s.box(minf(x,x-side*0.03),1.3,q[0],maxf(x,x-side*0.03),1.36,q[1],Shaper.PAINT,NAVY)
	# 后墙：蓝底大字和盾牌
	s.box(-5.2,1.5,-8.92,5.2,3.3,-8.88,Shaper.PAINT,NAVY)
	_shield(s,Vector3(-4.1,2.42,-8.86),1.1)
	# 报案台：两段，中间隔一道
	s.solid_box(-5,F,-7.3,5,F+0.74,-6.7,Shaper.PAINT,WHITE)
	s.box(-5.06,F+0.74,-7.4,5.06,F+0.81,-6.55,Shaper.QUARTZ,Color("8d969c"))
	s.box(-5.02,F+0.24,-6.7,5.02,F+0.54,-6.68,Shaper.PAINT,NAVY)
	s.box(-0.04,F+0.81,-7.35,0.04,F+1.2,-6.6,Shaper.GLOSS,PALE)
	for x: float in [-3.4,1.6]:   # 电脑、文件、对讲机座
		_screen(s,Vector3(x,F+0.81,-7.12),PI)
		s.box(x+0.75,F+0.81,-7.2,x+1.1,F+0.88,-6.9,Shaper.PLAIN,Color("e6e0cd"))
		s.box(x+0.78,F+0.88,-7.18,x+1.07,F+0.92,-6.92,Shaper.PLAIN,Color("5a7fb0"))
		s.box(x+1.3,F+0.81,-7.0,x+1.36,F+1.0,-6.95,Shaper.PLAIN,DARK)
	# 候在窗下的长椅，两排
	for q in [[-7,-3],[3,7]]:
		var n := 5
		for i in n:
			var x: float = lerpf(q[0]+0.35,q[1]-0.35,i/float(n-1))
			s.box(x-0.34,F+0.4,-2.0,x+0.34,F+0.45,-1.5,Shaper.PAINT,NAVY)
			s.box(x-0.34,F+0.5,-1.5,x+0.34,F+0.95,-1.45,Shaper.PAINT,NAVY)
		s.box(q[0],F+0.32,-1.8,q[1],F+0.38,-1.7,Shaper.CHROME,STEEL)
		for x: float in [q[0]+0.4,q[1]-0.4]: s.box(x-0.03,F,-1.95,x+0.03,F+0.34,-1.5,Shaper.CHROME,STEEL)
		s.col(q[0],F,-2.0,q[1],F+0.45,-1.45)
	# 饮水机、绿植、墙上的钟
	s.solid_box(-7.75,F,-6.4,-7.4,F+1.1,-6.05,Shaper.GLOSS,WHITE)
	s.tube(Vector3(-7.57,F+1.1,-6.22),Vector3(-7.57,F+1.5,-6.22),0.14,0.14,14,Shaper.GLOSS,Color("7fb4d8"),true)
	for p in [Vector3(7.4,F,-2.4),Vector3(-7.4,F,-2.5)]:
		s.lathe(p,[[0.2,0],[0.26,0.42],[0.22,0.42],[0,0.38]],16,Shaper.GLOSS,WHITE)
		for k in 16: s.leaf(p+Vector3.UP*0.4,Vector3(cos(k*2.4)*0.5,1.1+0.3*sin(k),sin(k*2.4)*0.5).normalized(),0.62,0.13,Color("4b7a3c"),0.1)
	# 调解室：圆桌、椅子、锦旗
	s.lathe(Vector3(-11,F,-4.2),[[0.3,0],[0.06,0.06],[0.06,0.7],[0.85,0.72],[0.85,0.76],[0,0.76]],28,Shaper.VENEER,WOODY)
	s.col(-11.7,F,-4.9,-10.3,F+0.76,-3.5)
	for k in 5: _chair(s,Vector3(-11+cos(k*TAU/5)*1.35,F,-4.2+sin(k*TAU/5)*1.35),-k*TAU/5+PI/2,WOODY)
	for i in 3:
		var x := -12.7+i*1.4
		s.box(x-0.4,1.7,-7.5,x+0.4,2.9,-7.48,Shaper.CLOTH,Color("b3202a"))
		s.box(x-0.46,2.88,-7.5,x+0.46,2.94,-7.44,Shaper.WOOD,GOLD)
		for k in 9: s.box(x-0.38+k*0.09,1.55,-7.49,x-0.34+k*0.09,1.7,-7.48,Shaper.CLOTH,GOLD)
	# 值班室：监控墙、值班床
	s.solid_box(-13.7,F,-13.6,-9.6,F+0.74,-12.9,Shaper.VENEER,WOODY)
	for i in 3:
		for j in 2:
			var x := -13.2+i*1.15
			s.box(x-0.52,1.55+j*0.72,-13.86,x+0.52,2.2+j*0.72,-13.8,Shaper.GLOSS,DARK)
	s.solid_box(-13.8,F,-9.9,-11.7,F+0.42,-8.0,Shaper.WOOD,WOODY)
	s.box(-13.75,F+0.42,-9.0,-11.75,F+0.55,-8.05,Shaper.QUILT,Color("5b7d6b"))
	_chair(s,Vector3(-12,F,-12.3),PI,DARK)
	# 后头的办公区
	for x: float in [-5,-1,3]:
		s.solid_box(x-0.8,F,-12.1,x+0.8,F+0.74,-11.4,Shaper.VENEER,WOODY)
		_screen(s,Vector3(x-0.2,F+0.74,-11.6),PI)
		s.box(x+0.35,F+0.74,-11.95,x+0.65,F+0.86,-11.65,Shaper.PLAIN,Color("e6e0cd"))
		_chair(s,Vector3(x,F,-12.65),PI,DARK)
	for i in 5:
		s.solid_box(-7.8+i*0.95,F,-13.85,-6.9+i*0.95,F+1.9,-13.4,Shaper.PAINT,PALE)
		for y: float in [0.5,1.0,1.5]: s.box(-7.5+i*0.95,F+y,-13.4,-7.2+i*0.95,F+y+0.03,-13.37,Shaper.CHROME,STEEL)
	# 照相室：白幕、三脚架、地上的脚印
	s.box(9.4,F+0.02,-7.5,12.6,3.2,-7.46,Shaper.PLAIN,Color("f8f9f9"))
	s.box(9.4,F+0.004,-7.5,12.6,F+0.02,-5.6,Shaper.PLAIN,Color("f1f3f3"))
	for x: float in [-0.13,0.13]: s.ell(Vector3(MARK.x+x,F+0.022,MARK.y),Vector3(0.055,0.004,0.14),12,4,Shaper.PLAIN,NAVY)
	for k in 3: s.tube(Vector3(11,F+1.35,-3.4),Vector3(11+cos(k*TAU/3)*0.45,F,-3.4+sin(k*TAU/3)*0.45),0.018,0.018,6,Shaper.METAL,DARK)
	s.box(10.9,F+1.35,-3.5,11.1,F+1.52,-3.32,Shaper.PLAIN,DARK)
	s.tube(Vector3(11,F+1.43,-3.5),Vector3(11,F+1.43,-3.66),0.06,0.065,14,Shaper.GLOSS,DARK,true)
	s.col(10.7,F,-3.7,11.3,F+1.5,-3.1)
	for x: float in [9.2,12.8]:
		s.tube(Vector3(x,F,-4.2),Vector3(x,F+2.0,-4.2),0.02,0.02,6,Shaper.METAL,DARK)
		Parts.lit(s,x-0.3,F+1.8,-4.26,x+0.3,F+2.3,-4.2,Color("fffaf0"),0.9)
	s.solid_box(12.7,F,-6.4,12.9,F+1.05,-6.2,Shaper.PAINT,PALE)
	s.ell(Vector3(12.8,F+1.07,-6.3),Vector3(0.06,0.035,0.06),14,6,Shaper.GLOSS,Color("c5302c"))
	# 失物招领：靠墙的货架
	for y: float in [0.1,0.75,1.4,2.05]: s.box(9,F+y,-13.8,13.8,F+y+0.04,-13.2,Shaper.VENEER,WOODY)
	for x: float in [9,11.4,13.75]: s.box(x,F,-13.8,x+0.05,F+2.1,-13.2,Shaper.VENEER,WOODY)
	s.col(9,F,-13.8,13.8,F+2.1,-13.2)
	for q in [[9.5,0.14,"2f6d8c"],[10.4,0.14,"8c4a3b"],[12.2,0.14,"5e6a3f"],[13.1,0.79,"3b3f46"]]:   # 早就在架上的几件：书包、箱子
		s.box(q[0]-0.24,F+q[1],-13.7,q[0]+0.24,F+q[1]+0.42,-13.35,Shaper.CLOTH,Color(q[2]))
		s.box(q[0]-0.18,F+q[1]+0.06,-13.35,q[0]+0.18,F+q[1]+0.24,-13.32,Shaper.CLOTH,Color(q[2]).lightened(0.15))
	for i in 4: s.tube(Vector3(9.3+i*0.16,F+0.02,-12.9),Vector3(9.24+i*0.17,F+0.86,-13.1),0.035,0.018,8,Shaper.CLOTH,[NAVY,Color("8a2f3c"),DARK,Color("3f7566")][i])
	# 灯盘
	for p in [Vector2(-4,-4),Vector2(4,-4),Vector2(-11,-4.2),Vector2(11,-4.8),Vector2(-11,-10.8),Vector2(11,-10.8),Vector2(-3,-11.2),Vector2(4,-11.2)]:
		Parts.lit(s,p.x-0.6,CEIL-0.05,p.y-0.3,p.x+0.6,CEIL-0.01,p.y+0.3,Color("f8faff"),1.6)
	for q in [[Vector3(-3.6,2.5,-4.4),7.5],[Vector3(3.6,2.5,-4.4),7.5],[Vector3(-11,2.5,-4.2),5.0],[Vector3(11,2.5,-4.8),5.0],[Vector3(-11,2.5,-10.8),5.0],[Vector3(11,2.5,-10.8),5.0],[Vector3(0,2.5,-11.4),7.5]]: _lamp(q[0],q[1],1.3)
	_done(s,"屋里",110)
	_word("有 事 好 好 说　难 处 一 起 办",Vector3(0.9,2.45,-8.85),0.4)
	_word("报案求助",Vector3(-2.5,F+0.39,-6.66),0.2)
	_word("户籍窗口",Vector3(2.5,F+0.39,-6.66),0.2)
	for q in [[-7.9,-4,"调解室",PI/2],[-7.9,-12.2,"值班室",PI/2],[7.9,-4,"照相室",-PI/2],[7.9,-12.2,"失物招领",-PI/2]]: _word(q[2],Vector3(q[0],2.75,q[1]),0.24,NAVY,q[3])
	_word("办公区",Vector3(6.4,2.75,-8.9),0.24,NAVY)
	for i in 3: _word(["热\n心\n为\n民","拾\n金\n不\n昧","一\n路\n平\n安"][i],Vector3(-12.7+i*1.4,2.32,-7.47),0.19,GOLD)
	_flash.position = Vector3(11,2.2,-4.0)
	_flash.omni_range = 7
	_flash.light_energy = 0
	_flash.hide()
	add_child(_flash)
	for i in 8:
		var mi := MeshInstance3D.new()
		mi.position = Vector3(9.5+(i%4)*0.62+(0.25 if i%4>2 else 0.0),F+(0.79 if i<4 else 1.44),-13.45)
		mi.visibility_range_end = 30
		add_child(mi)
		_shelf.append(mi)

# 背朝 -Z 的显示器，yaw 转向坐着的人
func _screen(s: Shaper, o: Vector3, yaw: float) -> void:
	s.at(o.x,o.y,o.z,yaw)
	s.box(-0.12,0,-0.08,0.12,0.02,0.08,Shaper.PLAIN,DARK)
	s.box(-0.02,0,-0.03,0.02,0.16,0,Shaper.PLAIN,DARK)
	s.box(-0.27,0.12,-0.02,0.27,0.44,0.01,Shaper.PLAIN,DARK)
	Parts.lit(s,-0.255,0.135,0.01,0.255,0.425,0.014,Color("8fb2d6"),0.6,Shaper.SCREEN)
	s.box(-0.2,0,0.14,0.2,0.02,0.28,Shaper.PLAIN,DARK)
	s.pop()

# 坐下脸朝 -Z
func _chair(s: Shaper, o: Vector3, yaw: float, c: Color) -> void:
	s.at(o.x,o.y,o.z,yaw)
	s.box(-0.22,0.42,-0.22,0.22,0.47,0.22,Shaper.CLOTH,c)
	s.box(-0.22,0.55,0.2,0.22,0.95,0.24,Shaper.CLOTH,c)
	for x: float in [-0.2,0.17]:
		for z: float in [-0.2,0.2]: s.box(x,0,z,x+0.03,0.95 if z>0 else 0.42,z+0.03,Shaper.CHROME,STEEL)
	s.col(-0.22,0,-0.22,0.22,0.47,0.24)
	s.pop()

# ───────── 警车 ─────────
## 头一辆换上警服就能开，另两辆摆着
func _cars() -> void:
	for i in 3:
		if i==0:
			patrol = Patrol.make()
			patrol.name = "警车1"
			patrol.transform = BAY
			add_child(patrol)
			continue
		var car := Patrol.parked()
		car.name = "警车%d"%(i+1)
		add_child(car)
		car.position = Vector3(10+i*3.1,YARD,5.4)
		car.rotation.y = PI
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(1.8,1.3,4.6)
		cs.position.y = 0.8
		body.add_child(cs)
		car.add_child(body)

## 车扔在外头，没停在自己的车位上
func astray() -> bool: return player.riding!=patrol and patrol.position.distance_to(BAY.origin)>8

# ───────── 人 ─────────
## seed 一样的两位共用一身衣服，省加载
func officer(woman: bool, person_seed: int) -> Node3D:
	var a := Actor.new()
	a.gear = false
	a.long_hair = woman
	a.look = Looks.look(int(woman),"警察",1,person_seed%4,34,person_seed)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	return a

func _people() -> void:
	for q in [[true,41,Vector3(-2.5,F,-8.0),PI,false],[false,42,Vector3(2.5,F,-8.0),PI,false],
			[false,42,Vector3(-5,F,-12.6),PI,true],[true,41,Vector3(3,F,-12.6),PI,true]]:
		var a := officer(q[0],q[1])
		a.position = q[2]
		staff.append([a,q[4],q[3]])
		if q[4]:
			a.position.y = F+0.52-0.83*a.scale.y
			Spot.make(self,Vector3(q[2].x,F+0.75,q[2].z+0.1),Vector3(0.7,0.7,0.6),"跟民警说句话",_chat)

func _marks() -> void:
	desk = Spot.make(self,Vector3(-2.5,F+0.5,-7.3),Vector3(4.4,1.6,1.5),"问问值班民警",_desk)
	window = Spot.make(self,Vector3(2.5,F+0.5,-7.3),Vector3(4.4,1.6,1.5),"户籍窗口",_window_use)
	Spot.make(self,Vector3(12.8,F+0.85,-6.3),Vector3(0.45,0.5,0.45),"按快门拍证件照",_shutter)
	Spot.make(self,Vector3(-7.57,F+0.7,-6.22),Vector3(0.6,0.9,0.6),"接杯水喝",func() -> void:
		if talks.pour(): return
		if player.life.data.enabled: player.life.change(2,18)
		say("喝了杯温水"))
	for q in [Vector3(-6.6,F,-1.75),Vector3(4.0,F,-1.75),Vector3(6.0,F,-1.75)]: _seat(q,PI)
	for x: float in [-20.5,-17.5]: _seat(Vector3(x,YARD,5.85),0.0)
	for k in 5: seats[k] = _seat(Vector3(-11+cos(k*TAU/5)*1.35,F,-4.2+sin(k*TAU/5)*1.35),-k*TAU/5-PI/2)
	var locker := Spot.make(self,Vector3(-7.35,F,-13.4),Vector3(0.95,1.9,0.5),"",cases.change)
	locker.words = func() -> String: return "脱下警服，下班" if cases.duty else "换上警服上班"
	_recall = Spot.make(self,Vector3(10,YARD,5.4),Vector3(1.6,0.9,3.6),"请同事把警车开回来",func() -> void:
		if not astray(): return
		cases.unload()
		patrol.park(BAY)
		say("警车开回来了"))
	Spot.make(self,Vector3(11.4,F+0.4,-13.4),Vector3(4.6,1.7,0.8),"看看失物架",func() -> void:
		var n: int = book().get("found",0)
		say("架上有书包、行李箱和几把伞，都贴着捡到的日子" if n==0 else "你送来的 %d 件都登了记，等着人来领"%n))
	var a := Area3D.new()
	a.name = NAME
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(HALF.x*2,14,HALF.y*2)
	a.add_child(cs)
	add_child(a)
	a.position.y = 6

# yaw 是坐下时脸朝 +Z 转过多少。坐和起身都交给广场那边的长椅，迈一步就起来
func _seat(at: Vector3, yaw: float) -> StaticBody3D:
	var spot := Spot.make(self,at,Vector3(0.7,0.95,0.6),"坐下歇会儿",func() -> void:
		var plaza: Node3D = get_parent().get_node("星华广场实景")
		plaza.sit(plaza.transform.affine_inverse()*(transform*(at+Vector3.UP*0.46)),rotation.y-plaza.rotation.y+yaw+PI))
	spot.rotation.y = yaw
	return spot

# ───────── 柜台 ─────────
func _chat() -> void:
	_line += 1
	say(["民警：手头几份笔录，写完还得去趟小区","民警：这片夜里也有人值班，门一直开着","民警：过街慢点，望山路车多","民警：丢了东西先别急，想想最后在哪儿用过"][_line%4])

func _desk() -> void:
	if book().get("carry","")!="": errands.hand_in()
	elif not cases.ask(): say(errands.news())

func young() -> bool:
	var d := player.life.data
	return player.baby or d.has("story") and Story.age(d.story,date()+travel.day_night.hour/24.0)<CARD_AGE

func _window_use() -> void:
	var b := book()
	match int(b.get("card",0)):
		2: say("苏警官：证件办过了，收好别丢")
		1:
			var d := player.life.data
			if d.enabled and d.cash<CARD_PRICE:
				say("苏警官：工本费 ¥%d，钱不够，凑齐了再来，照片给你留着"%CARD_PRICE)
				return
			if d.enabled: d.cash -= CARD_PRICE
			b.card = 2
			errands.show_card()
			cheer(6)
			say("苏警官：核对一下，没错就收好　身份证到手")
		_: say("苏警官：满 %d 周岁再来办证"%CARD_AGE if young() else "苏警官：办身份证先拍照，右手边照相室，站到白幕前的脚印上按快门")

func _on_mark() -> bool:
	var q := to_local(player.global_position)
	return Vector2(q.x,q.z).distance_to(MARK)<0.85 and absf(q.y-F)<0.6

func _shutter() -> void:
	if young(): say("满 %d 周岁才拍证件照"%CARD_AGE)
	elif book().get("card",0)==2: say("证件已经办好了")
	elif not _on_mark(): say("站到白幕前的脚印上再按")
	elif _shot<0:
		_shot = 1.6
		say("看镜头，别眨眼")

func _snap() -> void:
	if not _on_mark():
		say("人走开了，没拍上")
		return
	_flash.show()
	_flash.light_energy = 9
	book().card = 1
	say("拍好了　去大厅户籍窗口领证")

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not travel: return
	var here := to_local(player.global_position)
	var near := travel.in_city and Vector2(here.x,here.z).length()<AWAKE
	cases.tick(dt,here)   # 出警会走得很远，不管离所里多远都要算
	if near!=_awake:
		_awake = near
		errands.appear(near)
	if not near: return
	if _shot>=0:
		_shot -= dt
		if _shot<0: _snap()
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy,0,dt*22)
		if _flash.light_energy<=0: _flash.hide()
	_late += dt
	if _late<0.012: return   # 物理一秒 120 步时隔一步走一次
	dt = _late
	_late = 0
	_clock -= dt
	if _clock<=0:
		_clock = 0.4
		_refresh()
	var close := here.length()<60
	for q in staff:
		q[0].visible = close
		if not close: continue
		if q[1]: q[0].sit(q[2])
		else: q[0].pose(q[2],0,0,false,false)
	var want := errands.at_door() or cases.at_door() or talks.at_door() or Vector2(here.x,here.z+1).length()<3.2 and here.y<3
	_open = move_toward(_open,1.0 if want else 0.0,dt*2.2)
	for i in 2: _leaves[i].position.x = (i*2-1)*(0.8+1.5*smoothstep(0,1,_open))
	errands.tick(dt,here)
	talks.tick(dt,here)
	monitors.tick(dt,here)

func _refresh() -> void:
	var hour := travel.day_night.hour
	for l in _yard_lamps: l.visible = hour<6.6 or hour>18.4
	var b := book()
	var carry: String = b.get("carry","")
	_recall.collision_layer = 2 if astray() else 0
	if patrol.position.distance_to(BAY.origin)<8 and absf(patrol.speed)<0.5: patrol.service()
	desk.label = "把捡到的%s交给高警官"%carry if carry!="" else "问问高警官"
	window.label = ["户籍窗口　办身份证","领身份证"+(" ¥%d"%CARD_PRICE if player.life.data.enabled else ""),"户籍窗口"][int(b.get("card",0))]
	var n := mini(b.get("found",0),_shelf.size())
	for i in _shelf.size():
		if (_shelf[i].mesh!=null)==(i<n): continue
		_shelf[i].mesh = errands.thing(Errands.THINGS[i%Errands.THINGS.size()]) if i<n else null
