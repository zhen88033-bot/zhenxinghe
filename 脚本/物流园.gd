extends Node3D
## 枕川物流园：星华大街南段路东，锦绣小区沿街那一段。全城店铺的货、网购的快递都从这儿发车。
## 坐标是园里自己的：x 顺着马路往南，z 朝马路为正，原点在大门正中。院子在前，分拣大棚在后。
## 分拣线一直在转：谁都能拿起一件照着面单放进对的笼车，放对一件记一件的钱；不拿也有分拣员在干。
## 车辆调度、送货单、快递外卖都在 物流.gd。
const Carry := preload("res://脚本/搬货.gd")
const Review := preload("res://脚本/物流复核.gd")
const Actor := preload("res://脚本/旅人.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Drivable := preload("res://脚本/街车驾驶.gd")
const Freight := preload("res://脚本/货运车.gd")
const NAME := "枕川物流园"
const SITE := Transform3D(Basis(Vector3(0.12447,0,0.99222),Vector3.UP,Vector3(-0.99222,0,0.12447)),Vector3(-374.5,0,416))
const HALF := Vector2(32,29)      # 占地半宽半深，中心在 z=-28
const TOP := 0.14
const X0 := -27.0                 # 大棚左右
const X1 := 27.0
const FRONT := -27.0              # 大棚前墙、后墙
const BACK := -55.0
const TALL := 7.4
const DOCKS := [-18.0,-9.0,0.0,9.0]
const DOCK := 2.1                 # 装卸门半宽
const HIGH := 4.0
const BELT := Vector3(-22,0.82,-42)
const BELT_END := 17.0
const PACE := 0.55
const BINS := ["便利店","药房","商场","驿站"]
const TINTS := [Color("1f7a78"),Color("2f6fb0"),Color("9a3f68"),Color("e07b2a")]
const VAN := Vector3(9,TOP,-20.5)         # 自己能开的那辆停这儿，车尾朝里
const PALLET := Vector3(12.8,TOP,-23.6)   # 领了送货单，要装的货码在这儿
const ORANGE := Color("e07b2a")
const NAVY := Color("2b3346")
const PALE := Color("e6e5df")
const GREY := Color("a3a9ad")
const NEAR := 230.0
const PAY := 3
## 货车从装卸口开出去、开回来在院子里走的点
const OUT := [Vector3(-9,TOP,-22),Vector3(-8,TOP,-14),Vector3(-3.5,TOP,-6),Vector3(-3.0,TOP,1.5)]
const IN := [Vector3(3.2,TOP,1.5),Vector3(2,TOP,-7),Vector3(-6,TOP,-13),Vector3(-9,TOP,-19)]

var review := Review.new()
var system                 # 物流.gd
var player: Player
var van: CharacterBody3D
var parked: Node3D         # 停在装卸口等着出车的货车
var parcels := []          # 线上的件：{node, handle, to, x, state, t, from, goal}
var bins := []             # 每个笼车里 [装了几件, 看得见的箱子]
var crew := []             # [人, 朝向, 坐着, 位置, 名字]
var fork: Node3D
var good := 0
var bad := 0
var _lift: Node3D
var _fork_t := 0.0
var _fork_stop := 0.0
var _next := 0.0
var _pose := 0.0
var _hands := [0.0,0.0]    # 两个分拣员手上的活还剩几秒
var _awake := true
var _lights: Array[OmniLight3D] = []
var _rollers: Array[Node3D] = []

func _init() -> void:
	name = NAME

## 占着这块地的小区景观不再摆。要赶在 小区.gd 按序号记下这些地方之前
static func carve(places: Array) -> Array:
	var back := SITE.affine_inverse()
	return places.filter(func(p: Dictionary) -> bool:
		var q := back*Vector3(p.x,0,p.z)
		return absf(q.x)>HALF.x+6 or q.z>4 or q.z<-HALF.y*2-6)

static func lot() -> Transform3D: return SITE*Transform3D(Basis.IDENTITY,Vector3(0,0,-28))

func build() -> void:
	_ground()
	_shed()
	_inside()
	_line()
	_zone()
	_signs()
	_vehicles()
	_people()
	review.setup(self)

func _ground() -> void:
	var s := Shaper.new(61)
	s.solid_box(-HALF.x,-0.3,-HALF.y*2,HALF.x,TOP,1.0,Shaper.CONCRETE,Color("84837d"))
	s.solid_box(-8,-0.3,1.0,8,TOP-0.03,5.0,Shaper.CONCRETE,Color("7a7974"))   # 大门口接到人行道
	var white := Color("eceae2")
	var yellow := Color("f2c230")
	for x: float in DOCKS:   # 车位线、倒车挡
		for d: float in [-DOCK-0.2,DOCK+0.2]: s.box(x+d-0.06,TOP,-26,x+d+0.06,TOP+0.006,-15.5,Shaper.PLAIN,yellow)
		s.solid_box(x-1.1,TOP,-26.3,x+1.1,TOP+0.16,-26.1,Shaper.PAINT,yellow)
	for q in [[-4.0,-11,PI],[4.0,-9,0.0]]:   # 进出的箭头
		s.at(q[0],TOP,q[1],q[2])
		s.box(-0.09,0,-1.4,0.09,0.006,0.6,Shaper.PLAIN,white)
		s.quad(Vector3(-0.5,0.006,-1.2),Vector3(0.5,0.006,-1.2),Vector3(0.02,0.006,-2.2),Vector3(-0.02,0.006,-2.2),Vector3.UP,Shaper.PLAIN,white)
		s.pop()
	s.box(-0.07,TOP,-14,0.07,TOP+0.006,0.6,Shaper.PLAIN,yellow)
	# 围栏：前面留大门
	for q in [[-HALF.x,1,-8,1],[8,1,HALF.x,1],[-HALF.x,-58,-HALF.x,1],[HALF.x,-58,HALF.x,1],[-HALF.x,-58,HALF.x,-58]]:
		var a := Vector2(q[0],q[1])
		var b := Vector2(q[2],q[3])
		var long := a.distance_to(b)
		s.at((a.x+b.x)/2,TOP,(a.y+b.y)/2,-(b-a).angle())
		s.solid_box(-long/2,-TOP,-0.1,long/2,0.4,0.1,Shaper.CONCRETE,GREY)
		for y: float in [0.6,1.8]: s.box(-long/2,y,-0.02,long/2,y+0.05,0.02,Shaper.PAINT,NAVY)
		for k in int(long/0.3): s.box(-long/2+k*0.3-0.01,0.4,-0.01,-long/2+k*0.3+0.01,1.95,0.01,Shaper.PAINT,NAVY)
		s.col(-long/2,0.4,-0.05,long/2,2.0,0.05)
		s.pop()
	# 门柱、门头、抬着的道闸
	for x: float in [-8.4,8.4]: s.solid_box(x-0.45,0,0.3,x+0.45,5.4,1.2,Shaper.WALL_TILE,PALE)
	s.box(-8.85,5.4,0.2,8.85,6.7,1.3,Shaper.PAINT,NAVY)
	s.box(-8.87,5.4,0.18,8.87,5.55,1.32,Shaper.GLOSS,ORANGE)
	s.solid_box(-0.25,TOP,-0.6,0.25,TOP+1.05,-0.1,Shaper.PAINT,ORANGE)
	for d: float in [-1,1]: s.tube(Vector3(0,TOP+0.95,-0.35),Vector3(d*0.9,TOP+4.6,-0.35),0.045,0.035,8,Shaper.PAINT,white,true)
	# 门卫房
	s.at(12.2,TOP,-3.2)
	s.wall_x(-1.8,1.8,1.5,0.16,0,2.7,[[-1.2,1.2,1.0,2.3]],Shaper.PAINT,PALE)
	s.wall_x(-1.8,1.8,-1.5,0.16,0,2.7,[],Shaper.PAINT,PALE)
	s.wall_z(-1.42,1.42,-1.72,0.16,0,2.7,[[-1.2,-0.2,0,2.2]],Shaper.PAINT,PALE)
	s.wall_z(-1.42,1.42,1.72,0.16,0,2.7,[[-0.8,0.8,1.0,2.3]],Shaper.PAINT,PALE)
	s.solid_box(-2.0,2.7,-1.8,2.0,2.9,1.9,Shaper.PAINT,NAVY)
	s.glass(Vector3(-1.2,1.0,1.5),Vector3(1.2,1.0,1.5),Vector3(1.2,2.3,1.5),Vector3(-1.2,2.3,1.5),Vector3.BACK)
	s.solid_box(-1.1,0,0.75,1.4,0.8,1.3,Shaper.WOOD,Color("8a6440"))
	s.pop()
	# 栈板、空笼、充电桩
	for i in 3: _pallet(s,Vector3(24+0.1*i,TOP+0.15*i,-9))
	for i in 2: _pallet(s,Vector3(26.5,TOP+0.15*i,-14))
	s.col(22.8,TOP,-9.7,25.4,TOP+0.5,-8.4)
	for i in 3:
		s.solid_box(-30.6,TOP,-8-i*4.0,-30.1,TOP+1.5,-7.5-i*4.0,Shaper.GLOSS,PALE)
		s.box(-30.1,TOP+1.0,-7.95-i*4.0,-30.08,TOP+1.3,-7.6-i*4.0,Shaper.SCREEN,Color("7fd6a8"))
		s.path([Vector3(-30.1,TOP+0.8,-7.75-i*4.0),Vector3(-29.8,TOP+0.25,-7.6-i*4.0),Vector3(-30.05,TOP+0.5,-7.3-i*4.0)],0.02,6,Shaper.PLAIN,Color("1b1c1f"))
	add_child(s.build("院子"))

static func _pallet(s: Shaper, o: Vector3) -> void:
	for i in 6: s.box(o.x-0.6,o.y+0.11,o.z-0.5+i*0.18,o.x+0.6,o.y+0.13,o.z-0.38+i*0.18,Shaper.WOOD,Color("b08a5c"))
	for x: float in [-0.55,-0.05,0.45]: s.box(o.x+x,o.y,o.z-0.5,o.x+x+0.1,o.y+0.11,o.z+0.52,Shaper.WOOD,Color("9a7448"))

func _shed() -> void:
	var s := Shaper.new(62)
	s.at(0,TOP,0)
	s.box(X0,0,BACK,X1,0.012,FRONT,Shaper.FLOOR_TILE,Color("8f9698"))
	var gaps := []
	for x: float in DOCKS: gaps.append([x-DOCK,x+DOCK,0.0,HIGH])
	gaps.append([13.6,15.4,0.0,2.4])   # 走人的门
	gaps.append([18.0,25.0,1.0,2.6])   # 调度室的窗
	s.wall_x(X0,X1,FRONT,0.24,0,TALL,gaps,Shaper.PAINT,PALE)
	s.wall_x(X0,X1,BACK,0.24,0,TALL,[[-20,-8,5.2,6.6],[-4,8,5.2,6.6]],Shaper.PAINT,PALE)
	for x: float in [X0+0.12,X1-0.12]: s.wall_z(BACK+0.12,FRONT-0.12,x,0.24,0,TALL,[[-50,-44,5.2,6.6],[-40,-34,5.2,6.6]],Shaper.PAINT,PALE)
	for q in [[-20,-8],[-4,8]]: s.glass(Vector3(q[0],5.2,BACK),Vector3(q[1],5.2,BACK),Vector3(q[1],6.6,BACK),Vector3(q[0],6.6,BACK),Vector3.BACK)
	for x: float in [X0+0.12,X1-0.12]: for q in [[-50,-44],[-40,-34]]:
		s.glass(Vector3(x,5.2,q[0]),Vector3(x,5.2,q[1]),Vector3(x,6.6,q[1]),Vector3(x,6.6,q[0]),Vector3.RIGHT)
	s.glass(Vector3(18,1,FRONT),Vector3(25,1,FRONT),Vector3(25,2.6,FRONT),Vector3(18,2.6,FRONT),Vector3.BACK)
	s.col(18,1,FRONT-0.03,25,2.6,FRONT+0.03)
	# 压型钢板的竖棱、色带
	for i in int((X1-X0)/0.9):
		var x := X0+0.45+i*0.9
		s.box(x-0.04,HIGH+0.5,FRONT+0.12,x+0.04,TALL,FRONT+0.17,Shaper.PAINT,PALE)
	s.box(X0-0.02,HIGH+0.28,FRONT+0.12,X1+0.02,HIGH+0.5,FRONT+0.2,Shaper.GLOSS,ORANGE)
	s.box(X0-0.02,TALL-0.5,FRONT+0.12,X1+0.02,TALL,FRONT+0.2,Shaper.PAINT,NAVY)
	# 屋顶、梁、柱
	s.solid_box(X0-0.3,TALL,BACK-0.3,X1+0.3,TALL+0.25,FRONT+0.3,Shaper.METAL,Color("b9bec1"))
	for i in 6:
		var x := X0+4.5+i*9.0
		s.box(x-0.1,TALL-0.45,BACK+0.2,x+0.1,TALL,FRONT-0.2,Shaper.PAINT,GREY)
	for x: float in [-13.5,13.5]: s.solid_box(x-0.16,0,-46.2,x+0.16,TALL,-45.8,Shaper.PAINT,GREY)
	for i in 4: s.box(-20+i*12,TALL+0.25,-44,-18+i*12,TALL+0.9,-42,Shaper.METAL,GREY)
	# 每个装卸口：黑胶条、卷到顶的门、门号灯
	for i in DOCKS.size():
		var x: float = DOCKS[i]
		for d: float in [-1,1]: s.box(x+d*(DOCK+0.16)-0.16,0,FRONT+0.12,x+d*(DOCK+0.16)+0.16,HIGH+0.2,FRONT+0.4,Shaper.PLAIN,Color("1d1f22"))
		s.box(x-DOCK,HIGH-0.3,FRONT-0.4,x+DOCK,HIGH+0.05,FRONT-0.12,Shaper.METAL,GREY)
		s.box(x-DOCK-0.4,HIGH+0.05,FRONT+0.12,x+DOCK+0.4,HIGH+0.22,FRONT+1.7,Shaper.PAINT,NAVY)
	s.solid_box(13.2,2.6,FRONT+0.1,15.8,2.72,FRONT+1.4,Shaper.PAINT,NAVY)
	s.pop()
	add_child(s.build("大棚"))
	for i in DOCKS.size(): Carry.text(self,str(i+1),Vector3(DOCKS[i]-DOCK-0.75,TOP+3.2,FRONT+0.14),0.9,NAVY,0.0,90)

func _inside() -> void:
	var s := Shaper.new(63)
	s.at(0,TOP,0)
	# 后墙的重型货架，三层码着整箱
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 8:
		var x := -25.6+i*4.6
		for e: float in [0.0,4.4]: for z: float in [-54.6,-53.2]: s.box(x+e,0,z,x+e+0.1,5.0,z+0.1,Shaper.PAINT,Color("2d5c96"))
		for y: float in [0.25,1.9,3.55]:
			s.box(x,y,-54.6,x+4.5,y+0.1,-53.1,Shaper.PAINT,ORANGE)
			for k in 4:
				if rng.randf()<0.18: continue
				var h := rng.randf_range(0.6,1.25)
				s.box(x+0.2+k*1.07,y+0.1,-54.4,x+1.15+k*1.07,y+0.1+h,-53.3,Shaper.PLASTER,Carry.CARD.darkened(rng.randf()*0.22))
				s.box(x+0.62+k*1.07,y+0.1,-53.3,x+0.72+k*1.07,y+0.1+h,-53.297,Shaper.GLOSS,Color("dcc68e"))
		s.col(x,0,-54.6,x+4.5,5.0,-53.0)
	# 门里头：人走的绿道、每个口的待发区、码好的栈板
	s.box(13.9,0.012,-46,15.1,0.016,FRONT-0.2,Shaper.PLAIN,Color("4f9a6a"))
	s.box(-24,0.012,-37.6,13.9,0.016,-36.6,Shaper.PLAIN,Color("4f9a6a"))
	for i in DOCKS.size():
		var x: float = DOCKS[i]
		for d: float in [-3.4,3.4]: s.box(x+d-0.05,0.012,-35.8,x+d+0.05,0.017,-28.4,Shaper.PLAIN,Color("f2c230"))
		s.box(x-3.4,0.012,-35.85,x+3.4,0.017,-35.75,Shaper.PLAIN,Color("f2c230"))
		for k in 3:
			if k==1 and i%2==0: continue
			var o := Vector3(x-2.5 if k<2 else x+2.5,0.012,-33.6+2.0*(k%2))
			_pallet(s,o)
			var tall := 2+(i+k)%2
			for c in tall*4:
				var u := Vector3(-0.58+0.59*(c%2),0.13+0.42*(c/4),-0.5+0.51*(c/2%2))
				s.box(o.x+u.x,o.y+u.y,o.z+u.z,o.x+u.x+0.56,o.y+u.y+0.41,o.z+u.z+0.49,Shaper.PLASTER,Carry.CARD.darkened(0.06*(c%3)))
				s.box(o.x+u.x+0.25,o.y+u.y,o.z+u.z+0.49,o.x+u.x+0.31,o.y+u.y+0.41,o.z+u.z+0.493,Shaper.GLOSS,Color("dcc68e"))
			s.box(o.x-0.6,o.y+0.13,o.z-0.52,o.x+0.6,o.y+0.13+0.42*tall,o.z-0.515,Shaper.PLAIN,TINTS[i])
			s.col(o.x-0.6,0,o.z-0.52,o.x+0.6,o.y+0.13+0.42*tall,o.z+0.52)
	for z: float in [-49.0,-36.0]: for k in 7:   # 吊着的灯管
		s.box(-24.5+k*8,TALL-1.0,z-0.09,-22.0+k*8,TALL-0.92,z+0.09,Shaper.GLOW,Color("fff4e2"))
		for e: float in [0.3,2.2]: s.box(-24.5+k*8+e,TALL-0.92,z-0.01,-24.48+k*8+e,TALL-0.3,z+0.01,Shaper.PLAIN,NAVY)
	# 冷库：白板墙、大拉门、风机
	s.solid_box(15.0,0,-54.7,26.7,3.4,-48.4,Shaper.GLOSS,Color("eef2f3"))
	s.box(18.6,0.05,-48.4,21.4,2.7,-48.28,Shaper.CHROME,Color("cfd8dc"))
	s.box(21.0,1.1,-48.28,21.1,1.7,-48.2,Shaper.PAINT,NAVY)
	s.box(23.0,1.4,-48.4,23.8,1.8,-48.36,Shaper.SCREEN,Color("7fd0ff"))
	for x: float in [17.0,24.5]: s.solid_box(x-0.7,3.4,-51.5,x+0.7,4.3,-50.3,Shaper.METAL,GREY)
	# 调度室：矮墙、台子、三块屏、线路板
	s.wall_z(-34.0,FRONT-0.12,16.6,0.14,0,2.8,[[-33.2,-31.8,0,2.3]],Shaper.PAINT,PALE)
	s.wall_x(16.6,X1-0.2,-34.0,0.14,0,2.8,[[18,25,1.0,2.3]],Shaper.PAINT,PALE)
	s.solid_box(19.0,0,-30.2,24.4,0.78,-29.5,Shaper.WOOD,Color("9a7448"))
	for x: float in [20.2,21.7,23.2]:
		s.box(x-0.34,0.92,-29.8,x+0.34,1.34,-29.76,Shaper.PLAIN,Color("16181b"))
		s.box(x-0.32,0.94,-29.815,x+0.32,1.32,-29.8,Shaper.SCREEN,[Color("7fc4d8"),Color("8fd6a0"),Color("e0b46a")][int((x-20.2)/1.4)])
		s.box(x-0.04,0.78,-29.8,x+0.04,0.95,-29.75,Shaper.PLAIN,NAVY)
	s.solid_box(26.0,0,-33.4,26.7,1.9,-31.6,Shaper.PAINT,GREY)
	s.pop()
	add_child(s.build("棚里"))
	Carry.text(self,"冷 链 库   -18℃",Vector3(20,TOP+3.0,-48.3),0.34,Color("2f6fb0"))
	Carry.text(self,"调 度 室",Vector3(21.5,TOP+2.5,-34.1),0.34,NAVY,PI)
	Carry.text(self,"轻拿轻放   看准面单",Vector3(17.5,TOP+5.7,BACK+0.2),0.8,ORANGE,0.0,70)
	for x: float in [-18,-6,6,20]: for z: float in [-49,-36]:
		var l := OmniLight3D.new()
		l.position = Vector3(x,TOP+5.8,z)
		l.omni_range = 13
		l.light_energy = 1.7
		l.light_color = Color("fff4e2")
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80
		l.distance_fade_length = 25
		add_child(l)
		_lights.append(l)
	for x: float in [-20,4]:
		var l := OmniLight3D.new()
		l.position = Vector3(x,TOP+5.6,-18)
		l.omni_range = 19
		l.light_energy = 2.2
		l.light_color = Color("ffe6bd")
		add_child(l)
		_lights.append(l)

# 分拣线：皮带机、四个笼车、尽头的异常件筐
func _line() -> void:
	var s := Shaper.new(64)
	var a := BELT.x-0.6
	var b := BELT_END+0.6
	var y := TOP+BELT.y
	s.box(a,y-0.1,BELT.z-0.42,b,y,BELT.z+0.42,Shaper.PLAIN,Color("2a2c30"))
	for z: float in [-0.5,0.42]: s.box(a,y-0.16,BELT.z+z,b,y+0.07,BELT.z+z+0.08,Shaper.PAINT,ORANGE)
	for i in 14:
		var x := lerpf(a+0.3,b-0.3,i/13.0)
		for z: float in [-0.44,0.36]: s.box(x-0.04,TOP,BELT.z+z,x+0.04,y-0.1,BELT.z+z+0.08,Shaper.PAINT,NAVY)
	s.col(a,TOP,BELT.z-0.5,b,y+0.05,BELT.z+0.5)
	# 进口的扫码龙门、卸货的滑梯
	for z: float in [-0.75,0.65]: s.solid_box(BELT.x+2.4,TOP,BELT.z+z,BELT.x+2.7,TOP+2.1,BELT.z+z+0.1,Shaper.PAINT,NAVY)
	s.box(BELT.x+2.2,TOP+1.9,BELT.z-0.75,BELT.x+2.9,TOP+2.2,BELT.z+0.75,Shaper.PAINT,NAVY)
	s.box(BELT.x+2.4,TOP+1.88,BELT.z-0.3,BELT.x+2.7,TOP+1.9,BELT.z+0.3,Shaper.GLOW,Color("ff4a30"))
	s.solid_box(BELT_END+0.7,TOP,BELT.z-0.7,BELT_END+2.1,TOP+0.7,BELT.z+0.7,Shaper.PAINT,GREY)
	add_child(s.build("分拣线"))
	Carry.text(self,"异常件",Vector3(BELT_END+1.4,TOP+0.35,BELT.z+0.71),0.24,NAVY)
	for i in 24:   # 皮带上的压条，跟着走，看得出在转
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.05,0.008,0.8)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("44474d")
		box.material = mat
		m.mesh = box
		m.visibility_range_end = 45
		m.position = Vector3(BELT.x+i*(BELT_END-BELT.x)/24,y+0.004,BELT.z)
		add_child(m)
		_rollers.append(m)
	for i in BINS.size():
		var o := bin_at(i)
		var c := Shaper.new(65)
		c.box(-0.62,0.16,-0.45,0.62,0.2,0.45,Shaper.METAL,GREY)
		for x: float in [-0.6,0.6]:
			for z: float in [-0.43,0.43]:
				c.tube(Vector3(x,0.05,z),Vector3(x,1.6,z),0.018,0.018,6,Shaper.METAL,GREY)
				c.tube(Vector3(x,0.07,z-0.03),Vector3(x,0.07,z+0.03),0.07,0.07,10,Shaper.PLAIN,Color("1b1c1f"),true)
		for h: float in [0.5,0.85,1.2,1.58]:
			c.tube(Vector3(-0.6,h,0.43),Vector3(0.6,h,0.43),0.012,0.012,5,Shaper.METAL,GREY)
			for x: float in [-0.6,0.6]: c.tube(Vector3(x,h,-0.43),Vector3(x,h,0.43),0.012,0.012,5,Shaper.METAL,GREY)
		for k in 9: c.tube(Vector3(-0.6+k*0.15,0.18,0.43),Vector3(-0.6+k*0.15,1.58,0.43),0.008,0.008,4,Shaper.METAL,GREY)
		c.box(-0.45,1.62,0.4,0.45,1.98,0.44,Shaper.PAINT,TINTS[i])
		c.col(-0.62,0,-0.45,0.62,1.6,0.45)
		var cage := c.build("笼车"+BINS[i])
		add_child(cage)
		cage.position = o
		for side: float in [0,PI]: Carry.text(cage,BINS[i],Vector3(0,1.8,0.45 if side==0 else 0.39),0.26,Color.WHITE,side)
		var shown := []
		for k in 8:
			var m := Carry.carton(BINS[i],TINTS[i])
			cage.add_child(m)
			m.position = Vector3(-0.3+0.58*(k%2),0.2+0.33*(k/4),-0.2+0.36*(k/2%2))
			m.hide()
			shown.append(m)
		bins.append([0,shown])
		Carry.handle(self,o,Vector3(1.4,2.0,1.1),_bin_words.bind(i),_drop_in.bind(i))

static func bin_at(i: int) -> Vector3: return Vector3(-12+i*6.0,TOP,BELT.z+3.2)

func _signs() -> void:
	for q in [["枕 川 物 流 园",Vector3(0,6.05,1.36),0.85,0.0],["枕 星 物 流",Vector3(-13.5,TOP+6.0,FRONT+0.24),1.35,0.0]]:
		var words := Parts.letters(q[0],q[2],Color("fff2cf"),420)
		add_child(words)
		words.position = q[1]
		words.rotation.y = q[3]
	Carry.text(self,"人 员 通 道",Vector3(14.5,TOP+3.05,FRONT+0.14),0.3,NAVY,0.0,60)
	Carry.text(self,"门 卫",Vector3(12.2,TOP+2.5,-1.6),0.26,NAVY,0.0,50)

func _zone() -> void:
	var a := Area3D.new()
	a.name = NAME
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF.x*2,24,HALF.y*2+3)
	cs.shape = box
	a.add_child(cs)
	add_child(a)
	a.position = Vector3(0,10,-28)

# ───────── 车和人 ─────────
func _truck(at: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	var m := MeshInstance3D.new()
	Freight.paint(m)
	m.set_instance_shader_parameter("crew",0.0)
	body.add_child(m)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.1,2.4,5.9)
	cs.shape = box
	cs.position.y = 1.35
	body.add_child(cs)
	add_child(body)
	body.position = at
	body.rotation.y = PI   # 车头朝大门
	return body

func _vehicles() -> void:
	parked = _truck(Vector3(DOCKS[1],TOP,-22.4))
	parked.name = "待发的货车"
	_truck(Vector3(DOCKS[0],TOP,-22.4)).name = "装货的货车"
	van = Drivable.of("货车",ORANGE,ORANGE,36.0)
	van.name = "物流货车"
	add_child(van)
	van.transform = Transform3D(Basis(Vector3.UP,-PI/2),VAN)
	van.initial_transform = van.transform
	Carry.handle(van.get_node("车架"),Vector3(-3.05,0.6,0),Vector3(0.7,1.9,2.0),
		func() -> String: return system._van_words(van) if system else "",func() -> void: system._van(van))
	for side: float in [-1,1]: Carry.text(van.get_node("车架"),"枕星物流",Vector3(-1.0,2.12,side*1.07),0.46,NAVY,0.0 if side>0 else PI,90)
	# 叉车：在院子里来回倒栈板
	fork = StaticBody3D.new()
	fork.name = "叉车"
	var s := Shaper.quick(66)
	s.box(-0.55,0.25,-0.5,0.55,0.95,1.1,Shaper.GLOSS,ORANGE)
	s.box(-0.55,0.95,0.5,0.55,1.25,1.15,Shaper.GLOSS,NAVY)
	s.box(-0.28,0.95,-0.05,0.28,1.08,0.42,Shaper.CLOTH,Color("26282c"))
	for x: float in [-0.5,0.5]:
		s.tube(Vector3(x,0.95,-0.4),Vector3(x*0.9,2.15,-0.2),0.03,0.03,6,Shaper.PAINT,NAVY)
		s.tube(Vector3(x,1.2,1.0),Vector3(x*0.9,2.15,0.8),0.03,0.03,6,Shaper.PAINT,NAVY)
		s.box(x*0.5-0.05,0.1,-0.78,x*0.5+0.05,2.3,-0.66,Shaper.METAL,GREY)
		for z: float in [-0.25,0.8]: s.tube(Vector3(x*1.05,0.25,z),Vector3(x*1.35,0.25,z),0.25,0.25,16,Shaper.PLAIN,Color("1b1c1f"),true)
	for d: float in [-1,1]:
		for z: float in [-0.25,0.8]:
			var hub := Vector3(d*0.675,0.25,z)
			s.tube(hub,hub+Vector3.RIGHT*d*0.025,0.15,0.13,16,Shaper.CHROME,GREY,true)
			s.tube(hub,hub+Vector3.RIGHT*d*0.045,0.069,0.06,8,Shaper.METAL,NAVY,true)
		s.box(d*0.42-0.09,2.04,-0.29,d*0.42+0.09,2.15,-0.22,Shaper.GLOSS,Color("fff0c9"))
	s.box(-0.55,2.12,-0.25,0.55,2.18,0.85,Shaper.PAINT,NAVY)
	s.tube(Vector3(0,1.0,-0.45),Vector3(0,1.4,-0.25),0.02,0.02,6,Shaper.PLAIN,NAVY)
	var m := s.build("车身")
	fork.add_child(m)
	var cs2 := CollisionShape3D.new()
	var box2 := BoxShape3D.new()
	box2.size = Vector3(1.3,2.1,2.9)
	cs2.shape = box2
	cs2.position = Vector3(0,1.1,-0.35)
	fork.add_child(cs2)
	fork.collision_layer = DriveVehicle.CROWD_MASK
	_lift = Node3D.new()
	fork.add_child(_lift)
	var g := Shaper.quick(67)
	for x: float in [-0.28,0.28]: g.box(x-0.05,0,-1.75,x+0.05,0.04,-0.72,Shaper.METAL,Color("55595e"))
	_pallet(g,Vector3(0,0.04,-1.25))
	for k in 4: g.box(-0.55+0.56*(k%2),0.18,-1.72+0.5*(k/2),-0.02+0.56*(k%2),0.72,-1.26+0.5*(k/2),Shaper.PLASTER,Carry.CARD.darkened(0.05*k))
	_lift.add_child(g.build("货叉"))
	add_child(fork)
	fork.position = Vector3(20,TOP,-20)

func _people() -> void:
	for q in [["调度员",Vector3(21.7,TOP,-30.8),PI,true,true,33],["分拣组长",Vector3(-15.6,TOP,-39.6),0.3,false,false,7],
			["分拣员",Vector3(-6.0,TOP,BELT.z+0.95),0.0,false,true,18],["分拣员",Vector3(3.0,TOP,BELT.z+0.95),0.0,false,false,26],
			["装卸工",Vector3(-14.0,TOP,-24.6),2.4,false,false,41],["门卫",Vector3(12.2,TOP,-3.0),PI,true,false,52],["叉车司机",Vector3.ZERO,0.0,true,false,63]]:
		var a := Actor.new()
		a.gear = false
		a.grown("物流员",q[4],q[5],27+q[5]%19,false)
		(fork if q[0]=="叉车司机" else self).add_child(a)
		a.position = q[1]
		if q[0]=="叉车司机": a.position = Vector3(0,0.25,0.2)
		elif q[3]:
			var s := Shaper.quick()
			s.box(-0.24,0.42,-0.24,0.24,0.5,0.24,Shaper.CLOTH,NAVY)
			s.box(-0.22,0.5,0.24,0.22,1.0,0.28,Shaper.CLOTH,NAVY)
			s.tube(Vector3(0,0.05,0),Vector3(0,0.42,0),0.03,0.03,8,Shaper.METAL,GREY)
			var chair := s.build("椅子")
			add_child(chair)
			chair.position = q[1]
			chair.rotation.y = q[2]
		for g: Node in a.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 75
		crew.append([a,q[2],q[3],q[1],q[0]])
		if q[0]!="叉车司机": Carry.handle(self,q[1],Vector3(0.7,1.85,0.7),_crew_words.bind(q[0]),_talk.bind(q[0]))

func _crew_words(who: String) -> String:
	if who=="调度员": return system.dispatcher_words() if system else ""
	if who=="分拣组长": return "问组长怎么分拣"
	return "和%s聊聊" % who

func _talk(who: String) -> void:
	match who:
		"调度员": system.ask_dispatcher()
		"分拣组长": system.say("分拣组长：从皮带上拿一件，看面单上写的去哪儿，放进挂着那块牌子的笼车。放对一件 ¥%d，想干多久干多久" % PAY,6)
		"分拣员": system.say("分拣员：便利店、药房、商场的货走大车，驿站的是快递。赶上过节，这条线一天不停",5)
		"装卸工": system.say("装卸工：早上 5 点、下午 2 点两趟车，装好就走。想开车送货，去调度室领单子",5)
		"门卫": system.say("门卫：找调度室？院子里走右手，人员通道进去就是。小心倒车",5)

# ───────── 分拣 ─────────
func _feed() -> void:
	var to := randi()%BINS.size()
	var node := Carry.carton(BINS[to],TINTS[to])
	add_child(node)
	var q := {node=node,to=to,x=BELT.x,state="线上",t=0.0}
	node.position = Vector3(q.x,TOP+BELT.y,BELT.z)
	q.handle = Carry.handle(node,Vector3.ZERO,Vector3(0.5,0.4,0.6),func() -> String: return "" if q.state!="线上" else "拿起  ·  寄往"+BINS[to],func() -> void: _pick(q))
	parcels.append(q)

func _pick(q: Dictionary) -> void:
	if q.state!="线上" or not system: return
	var why: String = system.may_work()
	if why=="": why = system.carry.take({kind="分拣",title="寄往%s的包裹" % BINS[q.to],tag=BINS[q.to],tint=TINTS[q.to],to=q.to,down_words="放回皮带",down=_put_back})
	if why:
		system.say(why,3)
		return
	parcels.erase(q)
	q.node.queue_free()

func _put_back() -> void:
	if review.player_slot()>=0:
		review.return_player()
		return
	if absf(to_local(player.global_position).z-BELT.z)>3.2:
		system.say("别放地上，送回皮带那儿",3)
		return
	Foley.play(player,Foley.CARTON,-12.0)
	system.carry.clear()

func _bin_words(i: int) -> String:
	if system and system.carry.held.get("kind","")=="分拣": return "放进%s的笼车" % BINS[i]
	return ""

func _drop_in(i: int) -> void:
	if system.carry.held.get("kind","")!="分拣": return
	if review.player_slot()>=0 and not system.carry.held.verified:
		system.say("异常件先去扫码复核台。",3)
		return
	if system.carry.held.to!=i:
		bad += 1
		system.say("分拣组长：放错了，面单上写的是%s" % BINS[system.carry.held.to],3)
		return
	if not review.finish_player(i): return
	system.carry.clear()
	Foley.play(player,Foley.CARTON,-9.0,1.1)
	fill(i)
	good += 1
	system.sorted(good)

func fill(i: int) -> void:
	bins[i][0] += 1
	if bins[i][0]>8: bins[i][0] = 1   # 满了就换一个空笼
	for k in 8: bins[i][1][k].visible = k<bins[i][0]

func _run_line(dt: float) -> void:
	_next -= dt
	if _next<=0 and parcels.size()<12:
		_next = randf_range(2.6,4.6)
		_feed()
	var step := (BELT_END-BELT.x)/24
	for m in _rollers:
		m.position.x += PACE*dt
		if m.position.x>BELT_END: m.position.x -= step*24
	var front_limit := BELT_END+0.9
	for q in parcels.duplicate():
		if q.state=="线上":
			q.x = minf(q.x+PACE*dt,front_limit)
			front_limit = q.x-0.72
			q.node.position.x = q.x
			for k in 2:   # 分拣员：件到跟前了就拿，活干不过来的放过去
				if _hands[k]<=0 and absf(q.x-(-6.0 if k==0 else 3.0))<0.12 and randf()<0.75:
					_hands[k] = 1.5
					q.state = "手里"
					q.by = k
					q.t = 0.0
					break
			if q.x>=BELT_END+0.89:
				# 末端没分的包裹进入实际异常台，台满就暂缓进入。
				if review.add(q.to):
					parcels.erase(q)
					q.node.queue_free()
				else:
					q.x = BELT_END+0.9
					q.node.position.x = q.x
		else:
			q.t += dt/1.4
			var goal := bin_at(q.to)+Vector3(0,1.1,-0.2)
			var from := Vector3(q.x,TOP+BELT.y,BELT.z)
			q.node.position = from.lerp(goal,smoothstep(0.15,1,q.t))+Vector3.UP*sin(minf(q.t,1)*PI)*0.7
			if q.t>=1:
				fill(q.to)
				parcels.erase(q)
				q.node.queue_free()
	for k in 2: _hands[k] = maxf(0,_hands[k]-dt)

func _drive_fork(dt: float) -> void:
	# 沿着院子右侧来回：装上，开过去，放下，倒回来
	var me := to_local(player.global_position)
	var ahead := fork.basis.inverse()*(me-fork.position)
	if absf(ahead.x)<1.5 and absf(ahead.z)<4.0 and absf(ahead.y)<2.5: _fork_stop = 0.8
	_fork_stop = maxf(0,_fork_stop-dt)
	if _fork_stop>0: return
	_fork_t = fposmod(_fork_t+dt,30.0)
	var t := _fork_t
	var k := smoothstep(3,12,t)-smoothstep(18,27,t)
	fork.position = Vector3(20,TOP,lerpf(-20.5,-8.0,k))
	fork.rotation.y = PI
	_lift.position.y = 0.05+0.35*(smoothstep(1,3,t)-smoothstep(12.5,14.5,t))
	_lift.get_child(0).visible = true

func _physics_process(dt: float) -> void:
	if not system: return
	var here := to_local(player.global_position)
	var far := Vector2(here.x,here.z+28).length()
	var near: bool = system.world.in_city and far<NEAR
	if near!=_awake:
		_awake = near
		for q in crew: q[0].visible = near
	review.tick(dt,near)
	if not near: return
	_run_line(dt)
	_drive_fork(dt)
	if van.position.distance_to(VAN)<12 and absf(van.speed)<0.5:
		van.fuel = minf(100,van.fuel+dt*10)
		van.condition = 100
	_pose -= dt
	if _pose>0 or far>80: return
	_pose = 0.05
	var hand := 0
	for q in crew:
		var a: Actor = q[0]
		if q[2]: a.sit(q[1])
		else: a.pose(q[1],0,0,false,false)
		if q[4]=="分拣员":
			var busy: float = _hands[hand]
			for p in parcels: if p.state=="手里" and p.by==hand:
				var side := signf(bin_at(p.to).z-q[3].z)
				a.pose(PI if p.t>0.5 and side>0 else 0.0,0,0,false,false)
				for i in 2: a.reach(i,a.to_local(p.node.global_position)+Vector3((i*2-1)*0.2,0.1,0))
			if busy<=0: for i in 2: a.reach(i,Vector3((i*2-1)*0.2,1.0,-0.38))
			hand += 1
