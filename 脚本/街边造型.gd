extends RefCounted
## 共用局部坐标，X 沿街，Z 从车道指向店铺，正面朝 -Z。
const DARK := Color("24303b")
const WHITE := Color("f2f0de")
const GOLD := Color("edb335")
const BLUE := Color("1162ae")
const GLASS := Color("385769")
const TEAL := Color("127c76")
const RED := Color("c23729")
const METAL := Shaper.METAL
const SHOPS := ["青城烧麦","草原奶食","星河便利","北疆书屋","焙子铺","青山药房"]
var cache := {}

## 路边物件挡人挡车的形状，照上面的造型量的。[中心, 大小] 是方块，[底面中心, 半径, 高] 是圆柱
const SOLID := {
	"护栏":[[Vector3(0,0.5,0),Vector3(4.1,1.0,0.14)]],
	"路牌":[[Vector3(0,1.75,0.055),Vector3(0.13,3.5,0.13)]],
	"信号大":[[Vector3.ZERO,0.17,6.7]], "信号小":[[Vector3.ZERO,0.17,6.7]],
	"人行灯":[[Vector3.ZERO,0.08,3.0]],
	"单车":[[Vector3(0,0.52,0),Vector3(1.75,1.04,0.3)]], "电动车":[[Vector3(0,0.52,0),Vector3(1.75,1.04,0.34)]],
	"垃圾桶":[[Vector3(0,0.51,0),Vector3(1.38,1.03,0.62)]],
	"消防栓":[[Vector3.ZERO,0.2,1.0]],
	"配电箱":[[Vector3(0,0.78,0),Vector3(1.3,1.57,0.7)]],
	"长椅":[[Vector3(0,0.24,0),Vector3(1.9,0.48,0.5)],[Vector3(0,0.7,0.2),Vector3(1.9,0.44,0.12)]],
	"花箱":[[Vector3(0,0.4,0),Vector3(1.68,0.8,0.68)]],
	"石墩":[[Vector3.ZERO,0.16,0.65]],
	"邮筒":[[Vector3(0,0.65,0),Vector3(0.54,1.3,0.46)]],
	"报刊亭":[[Vector3(0,1.22,-0.05),Vector3(2.4,2.44,1.7)]],
	"阅报栏":[[Vector3(0,1.15,0),Vector3(2.7,2.3,0.2)]],
	"监控杆":[[Vector3.ZERO,0.08,4.2]],
	"灯箱":[[Vector3(0,1.2,0),Vector3(1.36,2.4,0.22)]],
	"外摆":[[Vector3.ZERO,0.45,0.75],[Vector3.ZERO,0.05,2.3],[Vector3(-0.8,0,0),0.2,0.47],[Vector3(0.8,0,0),0.2,0.47]],
	"路灯":[[Vector3.ZERO,0.27,0.2],[Vector3.ZERO,0.17,9.0]],
	"摊子":[[Vector3(0,0.49,0.55),Vector3(3.2,0.98,0.9)],[Vector3(-1.46,1.25,-0.72),Vector3(0.1,2.5,0.1)],[Vector3(1.46,1.25,-0.72),Vector3(0.1,2.5,0.1)]],
	"站杆":[[Vector3.ZERO,0.07,2.75]]
}
static var _solids := {}   # 物件 -> [[形状, 摆放], …]，同款共用

## parent 下面所有路边物件合用一个静态体，不挡镜头
static func body(parent: Node3D) -> StaticBody3D:
	var b := parent.get_node_or_null("路边碰撞") as StaticBody3D
	if b: return b
	b = StaticBody3D.new()
	b.name = "路边碰撞"
	b.collision_layer = DriveVehicle.CROWD_MASK
	b.collision_mask = 0
	parent.add_child(b)
	return b

static func add_shape(b: StaticBody3D, shape: Shape3D, at: Transform3D) -> void:
	var id := b.create_shape_owner(b)
	b.shape_owner_add_shape(id,shape)
	b.shape_owner_set_transform(id,at)

## 给摆在 at 的物件加碰撞，没列在 SOLID 里的（井盖、地上的标记）不挡路
static func block(parent: Node3D, key: String, at: Transform3D) -> void:
	if not SOLID.has(key): return
	if not _solids.has(key):
		var list := []
		for q: Array in SOLID[key]:
			if q.size()==2:
				var box := BoxShape3D.new()
				box.size = q[1]
				list.append([box,Transform3D(Basis.IDENTITY,q[0])])
			else: list.append([pillar(q[1],q[2]),Transform3D(Basis.IDENTITY,q[0]+Vector3.UP*q[2]/2)])
		_solids[key] = list
	var b := body(parent)
	for q: Array in _solids[key]: add_shape(b,q[0],at.orthonormalized()*q[1])

static func pillar(radius: float, height: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	return c

func model(key: String) -> Mesh:
	if cache.has(key): return cache[key]
	var s := Shaper.new()
	match key:
		"步道":
			s.box(0,-0.16,0,1,0.058,4.4,Shaper.SLAB,Color("aaa397"))
			s.box(0,-0.1,0,1,0.075,0.21,Shaper.KERB,WHITE)
			s.box(0,0.058,1.66,1,0.065,2.06,Shaper.BLIND,GOLD)
			for i in 4:
				var z := 1.69+i*0.1
				s.box(0,0.065,z,1,0.078,z+0.04,Shaper.BLIND,Color("ffcf61"))
			for z in [0.25,1.52,2.16,4.18]:
				s.box(0,0.057,z,1,0.063,z+0.085,Shaper.KERB,Color("666865"))
		"门前":  # 步道到楼脚之间的铺装，略低一点，压在小区路口底下
			s.box(0,-0.16,4.4,1,0.05,6.5,Shaper.SLAB,Color("b5ab9c"))
		"护栏":
			for x in [-2,0,2]:
				s.box(x-0.05,0,-0.06,x+0.05,0.99,0.06,METAL,BLUE)
				s.box(x-0.07,0.92,-0.08,x+0.07,1.02,0.08,METAL,WHITE)
			for y in [0.19,0.83]: s.box(-2,y,-0.03,2,y+0.06,0.03,METAL,WHITE)
			for i in 16: s.box(-1.89+i*0.25,0.2,-0.02,-1.86+i*0.25,0.84,0.02,METAL,WHITE)
			for x in [-2,0,2]:
				s.box(x-0.13,0,-0.14,x+0.13,0.13,0.14,METAL,DARK)
				s.box(x-0.04,0.68,-0.07,x+0.04,0.81,-0.06,METAL,GOLD)
		"井盖":
			for r in [0.38,0.33,0.28]:
				s.tube(Vector3.ZERO,Vector3.UP*(0.06-r*0.1),r,r,24,METAL,DARK if r!=0.33 else Shaper.C.steel,true)
			for x in [-0.14,0,0.14]: s.box(x-0.02,0.032,-0.18,x+0.02,0.038,0.18,METAL,Shaper.C.steel)
		"站台":
			for x in [-3,0,3]: s.box(x-0.07,0,0,x+0.07,2.85,0.14,METAL,DARK)
			s.box(-3.3,2.68,-1.42,3.3,2.88,0.42,METAL,TEAL)
			s.box(-3.3,2.66,-1.46,3.3,2.72,-1.42,METAL,WHITE)
			s.box(-3,0.7,0.04,3,2.68,0.12,METAL,GLASS)
			s.box(-2.85,0.78,-0.02,-0.18,2.53,0,METAL,WHITE)
			for i in 5:
				s.box(-2.65,1+i*0.28,-0.04,-0.4,1.06+i*0.28,-0.02,METAL,BLUE if i%2 else RED)
			s.box(0.15,0.78,-0.03,2.85,2.54,0,METAL,TEAL)
			s.box(-2.5,0.47,-0.84,2.5,0.56,-0.32,Shaper.WOOD,Shaper.C.wood)
			for x in [-2,2]: s.box(x,0,-0.72,x+0.12,0.47,-0.44,METAL,DARK)
			for x in [-3,0,3]:
				s.tube(Vector3(x,2.07,0),Vector3(x,2.68,-1.25),0.046,0.046,8,METAL,DARK)
				s.box(x-0.15,0,-0.08,x+0.15,0.16,0.23,METAL,Shaper.C.steel)
			for i in 9:
				var x := -3.16+i*0.79
				s.box(x-0.03,2.62,-1.41,x+0.03,2.69,0.4,METAL,DARK)
			for i in 5:
				for j in 7:
					var p := Vector3(-2.53+j*0.33,1.03+i*0.28,-0.042)
					s.tube(p,p+Vector3.FORWARD*0.012,0.052,0.052,10,METAL,DARK,true,METAL,WHITE)
			for x in [-2.45,-1.25,0,1.25,2.45]:
				s.path([Vector3(x,0.55,-0.8),Vector3(x,0.76,-0.78),Vector3(x,0.76,-0.35),Vector3(x,0.55,-0.35)],0.024,7,METAL,DARK)
		"路牌":
			s.tube(Vector3(0,0,0.055),Vector3(0,3.62,0.055),0.055,0.05,12,METAL,Shaper.C.alu,true)
			s.tube(Vector3(0,0,0.055),Vector3(0,0.05,0.055),0.14,0.14,16,METAL,Shaper.C.steel,true)
			for y in [2.62,3.32]:  # 抱箍
				s.box(-0.09,y,-0.01,0.09,y+0.06,0.12,METAL,Shaper.C.steel)
				s.box(-1.75,y+0.01,-0.005,1.75,y+0.05,0.02,METAL,Shaper.C.steel)
			s.box(-1.94,2.36,-0.1,1.94,3.6,0,METAL,WHITE)
			s.box(-1.89,2.41,-0.12,1.89,3.55,-0.1,METAL,BLUE)
			for y in [2.45,3.12,3.49]: s.box(-1.84,y,-0.124,1.84,y+0.018,-0.12,Shaper.PLAIN,WHITE)
			for x in [-1.84,1.822]: s.box(x,2.45,-0.124,x+0.018,3.508,-0.12,Shaper.PLAIN,WHITE)
		"信号大","信号小": _gantry(s,key=="信号大")
		"人行灯": _walk_signal(s)
		"单车标": _bike_mark(s)
		"单车","电动车": _bike(s,key=="电动车")
		"垃圾桶":
			for x in [-0.32,0.32]:
				s.box(x-0.29,0,-0.26,x+0.29,0.94,0.26,METAL,TEAL if x<0 else BLUE)
				s.box(x-0.23,0.68,-0.28,x+0.23,0.84,-0.26,METAL,DARK)
			s.box(-0.69,0.95,-0.32,0.69,1.03,0.32,METAL,Shaper.C.alu)
			s.box(-0.64,0,-0.29,0.64,0.1,0.29,METAL,DARK)
			for x in [-0.32,0.32]:
				s.box(x-0.23,0.85,-0.335,x+0.23,0.9,-0.25,METAL,Shaper.C.alu)
				for j in 3:
					var a := j*TAU/3
					var b := (j+1)*TAU/3
					s.tube(Vector3(x+sin(a)*0.12,0.43+cos(a)*0.12,-0.27),Vector3(x+sin(b)*0.12,0.43+cos(b)*0.12,-0.27),0.017,0.017,5,METAL,WHITE)
		"消防栓":
			s.tube(Vector3.ZERO,Vector3.UP*0.82,0.14,0.13,12,METAL,RED,true)
			s.tube(Vector3.UP*0.82,Vector3.UP*0.96,0.18,0.06,12,METAL,RED,true)
			s.tube(Vector3(-0.24,0.58,0),Vector3(0.24,0.58,0),0.084,0.084,12,METAL,RED,true,METAL,WHITE)
			for h in [0.07,0.72,0.82]:
				s.tube(Vector3.UP*h,Vector3.UP*(h+0.05),0.175,0.175,16,METAL,RED,true)
			s.tube(Vector3.UP*0.95,Vector3.UP*1.03,0.055,0.055,6,METAL,Shaper.C.steel,true)
			s.tube(Vector3(0,0.53,-0.1),Vector3(0,0.53,-0.22),0.103,0.103,12,METAL,RED,true,METAL,WHITE)
			for j in 8:
				var o := Vector3.RIGHT.rotated(Vector3.UP,j*PI/4)*0.152
				s.tube(o+Vector3.UP*0.12,o+Vector3.UP*0.15,0.018,0.018,6,METAL,DARK,true)
		"配电箱":
			var grey := Color("859695")
			s.box(-0.65,0,-0.35,0.65,0.14,0.35,Shaper.CONCRETE,Color("9c978c"))
			s.box(-0.61,0.14,-0.31,0.61,1.5,0.31,METAL,grey)
			s.box(-0.65,1.5,-0.35,0.65,1.54,0.35,METAL,DARK)
			s.box(-0.6,1.54,-0.3,0.6,1.57,0.3,METAL,DARK)
			for x in [-0.3,0.3]:  # 两扇门：门缝、合页、把手、散热百叶
				s.box(x-0.28,0.18,-0.325,x+0.28,1.45,-0.31,METAL,grey.lightened(0.08))
				for i in 6: s.box(x-0.2,0.26+i*0.05,-0.335,x+0.2,0.285+i*0.05,-0.325,METAL,DARK)
				for y in [0.3,1.3]: s.box(signf(x)*0.585-0.015,y,-0.34,signf(x)*0.585+0.015,y+0.1,-0.31,METAL,Shaper.C.steel)
				s.box(signf(x)*0.07-0.018,0.78,-0.35,signf(x)*0.07+0.018,0.95,-0.325,Shaper.CHROME,Shaper.C.steel)
			s.quad(Vector3(0.42,1.05,-0.328),Vector3(0.18,1.05,-0.328),Vector3(0.3,1.27,-0.328),Vector3(0.3,1.27,-0.328),Vector3.FORWARD,Shaper.PLAIN,GOLD)
			s.box(0.29,1.1,-0.331,0.31,1.19,-0.328,Shaper.PLAIN,DARK)
			s.box(-0.46,1.02,-0.33,-0.14,1.3,-0.325,Shaper.PLAIN,WHITE)
			for i in 4: s.box(-0.42,1.06+i*0.055,-0.333,-0.2-i%2*0.06,1.075+i*0.055,-0.33,Shaper.PLAIN,BLUE)
			for i in 3: s.box(0.61,1.15+i*0.07,-0.2,0.62,1.18+i*0.07,0.2,METAL,DARK)
		"长椅":
			for x in [-0.75,0.75]:
				s.box(x-0.04,0,-0.22,x+0.04,0.44,0.22,METAL,DARK)
				s.box(x-0.04,0.44,0.18,x+0.04,0.92,0.24,METAL,DARK)
			for i in 4: s.box(-0.95,0.44,-0.25+i*0.11,0.95,0.48,-0.16+i*0.11,Shaper.WOOD,Shaper.C.wood_light)
			for i in 3: s.box(-0.95,0.55+i*0.12,0.15,0.95,0.63+i*0.12,0.2,Shaper.WOOD,Shaper.C.wood_light)
			for x in [-0.75,0.75]:
				s.path([Vector3(x,0.45,-0.2),Vector3(x,0.62,-0.2),Vector3(x,0.69,-0.14),Vector3(x,0.69,0.2)],0.026,8,METAL,DARK)
				s.box(x-0.075,0,-0.27,x+0.075,0.045,0.27,METAL,DARK)
				for i in 3:
					var bolt := Vector3(x,0.59+i*0.12,0.15)
					s.tube(bolt,bolt+Vector3.FORWARD*0.011,0.014,0.014,8,METAL,DARK,true)
		"花箱":
			s.box(-0.8,0,-0.3,0.8,0.55,0.3,Shaper.CONCRETE,Color("b9b2a4"))
			s.box(-0.84,0.5,-0.34,0.84,0.58,0.34,Shaper.CONCRETE,Color("cfc8b9"))
			s.box(-0.72,0.5,-0.22,0.72,0.6,0.22,Shaper.SOIL,Shaper.C.soil)
			for i in 23:
				var o := Vector3(s.rnd(-0.68,0.68),0.59,s.rnd(-0.16,0.16))
				var tip := o+Vector3(s.rnd(-0.06,0.06),s.rnd(0.18,0.45),0)
				s.tube(o,tip,0.009,0.005,4,Shaper.LEAF,Shaper.C.leaf_dark)
				for j in 7:
					var dir := Vector3(1,s.rnd(0.1,1),0).rotated(Vector3.UP,j*2.4+i)
					s.leaf(o.lerp(tip,j*0.1),dir,s.rnd(0.13,0.27),0.094,s.vary(Shaper.C.leaf,0.32))
				var c: Color = [Color("d83545"),Color("ff9561"),GOLD][i%3]
				for j in 5:
					var dir := Vector3(1,0.38,0).rotated(Vector3.UP,j*TAU/5)
					s.leaf(tip,dir,0.071,0.065,c)
				s.ell(tip+Vector3.UP*0.02,Vector3.ONE*0.023,6,3,Shaper.PLAIN,GOLD)
		"石墩":
			s.tube(Vector3.ZERO,Vector3.UP*0.55,0.16,0.14,12,Shaper.CONCRETE,Color("c9c4b8"),true)
			s.ell(Vector3.UP*0.55,Vector3(0.14,0.1,0.14),12,5,Shaper.CONCRETE,Color("c9c4b8"))
			s.tube(Vector3.UP*0.4,Vector3.UP*0.46,0.152,0.152,12,Shaper.PLAIN,GOLD)
		"邮筒":
			var green := Color("1f6b3a")
			s.box(-0.27,0,-0.23,0.27,0.18,0.23,METAL,DARK)
			s.box(-0.25,0.18,-0.21,0.25,1.18,0.21,METAL,green)
			s.ell(Vector3.UP*1.18,Vector3(0.25,0.12,0.21),20,8,METAL,green)
			for y in [0.18,1.14]: s.box(-0.262,y,-0.222,0.262,y+0.04,0.222,METAL,green.lightened(0.1))
			s.box(-0.18,0.94,-0.222,0.18,1.05,-0.21,METAL,Shaper.C.alu)
			s.box(-0.15,0.965,-0.226,0.15,0.995,-0.222,METAL,DARK)
			s.hexa([Vector3(-0.17,1.0,-0.27),Vector3(0.17,1.0,-0.27),Vector3(0.17,1.03,-0.21),Vector3(-0.17,1.03,-0.21),
				Vector3(-0.17,1.012,-0.27),Vector3(0.17,1.012,-0.27),Vector3(0.17,1.05,-0.21),Vector3(-0.17,1.05,-0.21)],METAL,green.lightened(0.1))
			s.box(-0.2,0.5,-0.218,0.2,0.78,-0.21,METAL,GOLD)
			s.box(-0.2,0.24,-0.22,0.2,0.46,-0.21,METAL,green.darkened(0.15))
			s.tube(Vector3(0.14,0.35,-0.22),Vector3(0.14,0.35,-0.232),0.02,0.02,10,Shaper.CHROME,Shaper.C.steel,true)
			s.box(-0.14,0.83,-0.215,0.14,0.91,-0.21,Shaper.PLAIN,WHITE)
			for i in 2: s.box(-0.12,0.85+i*0.028,-0.218,0.1-i*0.05,0.861+i*0.028,-0.215,Shaper.PLAIN,DARK)
		"报刊亭":
			var green := Color("2a6d55")
			s.box(-1.22,0,-0.82,1.22,0.12,0.82,Shaper.CONCRETE,Color("8f8a81"))
			s.box(-1.2,0.12,-0.8,1.2,0.86,0.8,METAL,green)
			for x in [-1.0,-0.5,0.0,0.5]:  # 台面下的裙板
				s.box(x+0.03,0.2,-0.815,x+0.47,0.78,-0.8,METAL,green.lightened(0.12))
			s.box(-1.2,0.86,0.74,1.2,2.3,0.8,METAL,green)
			for x in [-1.2,1.14]:
				s.box(x,0.86,-0.8,x+0.06,2.3,0.8,METAL,green)
			s.box(-1.14,0.86,-0.78,1.14,0.88,0.74,Shaper.WOOD,Shaper.C.wood)
			s.box(-1.14,2.0,-0.82,1.14,2.3,-0.74,METAL,green)
			for r in 3:  # 里头一排排书报
				s.box(-1.12,1.05+r*0.34,0.5,1.12,1.07+r*0.34,0.74,Shaper.WOOD,Shaper.C.wood_light)
				for i in 9: s.box(-1.08+i*0.245,1.07+r*0.34,0.56+(i+r)%2*0.02,-0.88+i*0.245,1.31+r*0.34,0.6+(i+r)%2*0.02,Shaper.PLAIN,s.vary([RED,WHITE,BLUE,GOLD,WHITE,TEAL][(i*2+r)%6],0.15))
			s.box(-1.35,2.3,-1.05,1.35,2.36,0.95,METAL,DARK)
			s.box(-1.28,2.36,-0.98,1.28,2.44,0.88,METAL,green.lightened(0.08))
			for i in 12:  # 前面挑出来的条纹布篷
				var x := -1.32+i*0.22
				var c := WHITE if i%2 else green.lightened(0.15)
				s.quad(Vector3(x,2.28,-0.82),Vector3(x+0.22,2.28,-0.82),Vector3(x+0.22,2.03,-1.42),Vector3(x,2.03,-1.42),Vector3(0,0.92,-0.38),Shaper.CLOTH,c)
				s.quad(Vector3(x,2.03,-1.42),Vector3(x+0.22,2.03,-1.42),Vector3(x+0.22,1.92,-1.42),Vector3(x,1.92,-1.42),Vector3.FORWARD,Shaper.CLOTH,c)
			for x in [-1.28,1.28]: s.tube(Vector3(x,1.75,-0.8),Vector3(x,2.05,-1.4),0.014,0.014,6,METAL,Shaper.C.steel)
			s.box(-1.12,0.86,-1.1,1.12,0.92,-0.8,METAL,Shaper.C.alu)
			for x in [-0.9,0.9]: s.tube(Vector3(x,0.6,-0.81),Vector3(x,0.87,-1.05),0.014,0.014,6,METAL,Shaper.C.steel)
			for i in 6:  # 台面上斜靠着的杂志，一摞报纸
				var x := -1.05+i*0.3
				s.box(x,0.92,-1.0+i%2*0.04,x+0.24,1.22,-0.97+i%2*0.04,Shaper.PLAIN,[RED,WHITE,BLUE,GOLD,WHITE,TEAL][i])
				s.box(x+0.03,1.13,-1.005+i%2*0.04,x+0.21,1.18,-1.0+i%2*0.04,Shaper.PLAIN,[GOLD,RED,WHITE,DARK,BLUE,WHITE][i])
				s.box(x+0.05,0.98,-1.005+i%2*0.04,x+0.19,1.1,-1.0+i%2*0.04,Shaper.PLAIN,[WHITE,TEAL,GOLD,RED,GOLD,RED][i])
			for i in 5: s.box(0.76+i%2*0.01,0.92+i*0.02,-1.06,1.06+i%2*0.01,0.938+i*0.02,-0.84,Shaper.PLAIN,WHITE.darkened(0.05*(i%2)))
			s.box(-0.1,1.9,-0.79,0.1,1.93,-0.6,Shaper.GLOSS,Color("fff1d2"))
			s.box(1.2,1.1,-0.5,1.23,2.0,0.5,METAL,Shaper.C.alu)   # 侧面的海报框
			s.box(1.23,1.15,-0.45,1.235,1.95,0.45,Shaper.PLAIN,GOLD)
			s.box(1.235,1.3,-0.35,1.24,1.7,0.35,Shaper.PLAIN,RED)
		"灯箱":
			for x in [-0.45,0.45]: s.box(x-0.05,0,-0.06,x+0.05,0.4,0.06,METAL,Shaper.C.steel)
			s.box(-0.62,0,-0.14,0.62,0.05,0.14,METAL,DARK)
			s.box(-0.68,0.4,-0.1,0.68,2.4,0.1,METAL,Shaper.C.alu)
			s.box(-0.7,2.4,-0.13,0.7,2.46,0.13,METAL,DARK)
			for k: float in [-1,1]:  # 两面画：远山、草坡、太阳，底下一条字
				var f := func(x0: float,y0: float,x1: float,y1: float,d: float,c: Color) -> void: s.box(x0,y0,minf(k*0.1,k*(0.1+d)),x1,y1,maxf(k*0.1,k*(0.1+d)),Shaper.PLAIN,c)
				f.call(-0.6,0.5,0.6,2.3,0.01,Color("bcd9e6"))
				s.tube(Vector3(0.28,2.02,k*0.11),Vector3(0.28,2.02,k*0.112),0.12,0.12,20,Shaper.PLAIN,Color("f3c65b"),true)
				for i in 12:
					var x := -0.6+i*0.1
					f.call(x,0.95,x+0.1,1.24+0.13*sin(i*0.9)+0.05*sin(i*2.1),0.012,Color("7fa6b8"))
					f.call(x,0.95,x+0.1,1.1+0.06*sin(i*0.6+2.0),0.014,Color("6d9a58"))
				f.call(-0.6,0.5,0.6,0.95,0.015,TEAL)
				for i in 3: f.call(-0.5,0.62+i*0.09,0.36-i*0.22,0.655+i*0.09,0.018,WHITE)
				for x in [-0.64,0.6]: f.call(x,0.46,x+0.04,2.34,0.022,Shaper.C.alu)
				for y in [0.46,2.3]: f.call(-0.64,y,0.64,y+0.04,0.022,Shaper.C.alu)
		"阅报栏":
			for x in [-1.3,1.3]:
				s.box(x-0.05,0,-0.05,x+0.05,2.2,0.05,METAL,DARK)
				s.box(x-0.1,0,-0.1,x+0.1,0.08,0.1,Shaper.CONCRETE,Color("9c978c"))
			s.box(-1.25,0.75,-0.05,1.25,2.0,0.05,METAL,Shaper.C.alu)
			for i in 6:  # 每格一张对开的报纸
				var x := -1.16+i%3*0.8
				var y := 0.82+i/3*0.58
				s.box(x,y,-0.058,x+0.72,y+0.52,-0.05,Shaper.PLAIN,Color("ebe6d6"))
				s.box(x+0.04,y+0.42,-0.061,x+0.44,y+0.48,-0.058,Shaper.PLAIN,RED if i%2==0 else DARK)
				s.box(x+0.4,y+0.2,-0.061,x+0.68,y+0.38,-0.058,Shaper.PLAIN,[Color("7d98a6"),Color("a98d6a"),Color("7f9a6a")][i%3])
				for j in 8: s.box(x+0.04,y+0.04+j*0.042,-0.06,x+(0.34 if j>3 else 0.66),y+0.052+j*0.042,-0.058,Shaper.PLAIN,Color("8a877e"))
			for x in [-1.25,-0.42,0.38,1.21]: s.box(x,0.75,-0.09,x+0.04,2.0,-0.05,METAL,Shaper.C.alu)
			for y in [0.75,1.96]: s.box(-1.25,y,-0.09,1.25,y+0.04,-0.05,METAL,Shaper.C.alu)
			s.hexa([Vector3(-1.5,2.2,-0.45),Vector3(1.5,2.2,-0.45),Vector3(1.5,2.2,0.3),Vector3(-1.5,2.2,0.3),
				Vector3(-1.5,2.24,-0.45),Vector3(1.5,2.24,-0.45),Vector3(1.5,2.34,0.3),Vector3(-1.5,2.34,0.3)],METAL,Color("8c3b2e"))
			s.box(-1.0,2.03,-0.08,1.0,2.19,-0.04,METAL,Color("8c3b2e"))
		"监控杆":
			s.box(-0.16,0,-0.16,0.16,0.03,0.16,METAL,Shaper.C.steel)
			s.tube(Vector3.ZERO,Vector3.UP*4.2,0.06,0.045,12,METAL,WHITE,true)
			s.tube(Vector3(0,4.0,0),Vector3(0,4.12,-1.0),0.03,0.025,8,METAL,WHITE)
			s.box(-0.16,1.5,0.04,0.16,1.95,0.2,METAL,Color("c5c9c8"))
			s.box(-0.13,1.53,0.2,0.13,1.92,0.21,METAL,Color("d5d9d8"))
			s.tube(Vector3(0,1.95,0.09),Vector3(0,2.6,0.07),0.012,0.012,5,Shaper.PLAIN,DARK)
			for q in [[-0.09,-0.95],[0.09,-0.7]]:  # 两只枪机
				s.box(q[0]-0.045,3.93,q[1]-0.2,q[0]+0.045,4.02,q[1]+0.1,Shaper.GLOSS,WHITE)
				s.box(q[0]-0.055,4.02,q[1]-0.24,q[0]+0.055,4.032,q[1]+0.1,Shaper.GLOSS,WHITE)
				s.tube(Vector3(q[0],3.975,q[1]-0.2),Vector3(q[0],3.975,q[1]-0.212),0.032,0.032,12,Shaper.GLOSS,DARK,true)
			s.ell(Vector3(0,3.78,-0.3),Vector3(0.09,0.1,0.09),14,8,Shaper.GLOSS,DARK)
			s.tube(Vector3(0,3.82,-0.3),Vector3(0,4.03,-0.3),0.095,0.07,14,Shaper.GLOSS,WHITE,true)
		"雨水箅":  # 路沿下头的铸铁箅子，长边顺着街
			s.box(-0.4,0.0,-0.24,0.4,0.012,0.24,METAL,Color("15181a"))
			for k: float in [-1,1]:
				s.box(-0.42,0,k*0.23-0.03,0.42,0.024,k*0.23+0.03,METAL,Color("4c5052"))
				s.box(k*0.39-0.03,0,-0.2,k*0.39+0.03,0.024,0.2,METAL,Color("4c5052"))
			s.box(-0.36,0,-0.015,0.36,0.024,0.015,METAL,Color("4c5052"))
			for i in 10: s.box(-0.335+i*0.07,0,-0.2,-0.305+i*0.07,0.022,0.2,METAL,Color("4c5052"))
		"外摆":
			s.tube(Vector3.ZERO,Vector3.UP*2.3,0.03,0.03,6,METAL,Shaper.C.alu)
			for i in 8:
				var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)*1.25
				var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/8)*1.25
				var tip := Vector3.UP*2.45
				s.quad(tip,a+Vector3.UP*2.05,b+Vector3.UP*2.05,tip,Vector3.UP,Shaper.CLOTH,RED if i%2 else WHITE)
			s.tube(Vector3.UP*0.72,Vector3.UP*0.75,0.45,0.45,16,Shaper.PLAIN,WHITE,true)
			s.tube(Vector3.ZERO,Vector3.UP*0.72,0.05,0.05,6,METAL,DARK)
			for x in [-0.8,0.8]:
				s.tube(Vector3(x,0,0),Vector3(x,0.44,0),0.03,0.03,6,METAL,DARK)
				s.tube(Vector3(x,0.44,0),Vector3(x,0.47,0),0.2,0.2,12,Shaper.PLAIN,Color("e07a3a"),true)
		_: _shop(s,SHOPS.find(key))
	cache[key] = s.mesh()
	return cache[key]

# 悬臂红绿灯，正面朝 -Z 对着来车，立柱在来车的右手边，横臂往 +X 伸到车道上方。
# 大路口两组灯：左转箭头和直行圆灯；小路口一组。亮着的那一盏由 街道设施.gd 另外贴上去。
const HEADS := {"信号大":[6.3,4.3],"信号小":[3.5]}
const TIMER := {"信号大":2.75,"信号小":1.95}
const HEAD_Y := 5.95

func _gantry(s: Shaper, large: bool) -> void:
	var key := "信号大" if large else "信号小"
	var paint := Color("aeb6ba")
	var tip: float = HEADS[key][0]+0.9
	s.tube(Vector3.ZERO,Vector3.UP*0.05,0.3,0.3,20,METAL,Shaper.C.steel,true)
	for i in 6:
		var o := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*0.235
		s.tube(o+Vector3.UP*0.05,o+Vector3.UP*0.11,0.025,0.025,6,METAL,DARK,true)
	s.tube(Vector3.UP*0.05,Vector3.UP*6.75,0.15,0.105,18,METAL,paint,true)
	s.ell(Vector3.UP*6.75,Vector3(0.12,0.06,0.12),14,5,METAL,paint)
	s.box(-0.09,1.0,-0.17,0.09,1.42,-0.12,METAL,Shaper.C.steel)
	var arm := []
	for i in 9:
		var t := i/8.0
		arm.append(Vector3(tip*t,6.22+0.36*sin(t*PI/2),0))
	for i in 8: s.tube(arm[i],arm[i+1],lerpf(0.095,0.05,i/8.0),lerpf(0.095,0.05,(i+1)/8.0),14,METAL,paint,i==7)
	s.tube(Vector3(0,6.05,0),Vector3(0,6.4,0),0.17,0.17,16,METAL,Shaper.C.steel,true)
	for x: float in HEADS[key]:
		s.box(x-0.8,HEAD_Y-0.27,-0.11,x+0.8,HEAD_Y+0.27,0.09,METAL,DARK)
		s.box(x-0.86,HEAD_Y-0.33,0.08,x+0.86,HEAD_Y+0.33,0.1,METAL,Color("151b20"))
		for d: float in [-0.5,0.5]: s.box(x+d-0.03,HEAD_Y+0.25,-0.03,x+d+0.03,6.62,0.03,METAL,Shaper.C.steel)
		for i in 3:
			var c := Vector3(x+0.5-i*0.5,HEAD_Y,-0.11)
			s.tube(c,c+Vector3.FORWARD*0.012,0.19,0.19,22,METAL,Color("0b0f12"),true)
			_visor(s,c,0.205,0.2)
	var t: float = TIMER[key]
	s.box(t-0.42,HEAD_Y-0.3,-0.11,t+0.42,HEAD_Y+0.3,0.09,METAL,DARK)
	s.box(t-0.37,HEAD_Y-0.25,-0.118,t+0.37,HEAD_Y+0.25,-0.11,METAL,Color("0b0f12"))
	for d: float in [-0.25,0.25]: s.box(t+d-0.03,HEAD_Y+0.28,-0.03,t+d+0.03,6.5,0.03,METAL,Shaper.C.steel)

# 灯罩上半圈的遮阳檐
func _visor(s: Shaper, c: Vector3, r: float, depth: float) -> void:
	var n := 14
	for i in n:
		var a := deg_to_rad(-20+220.0*i/n)
		var b := deg_to_rad(-20+220.0*(i+1)/n)
		var p := c+Vector3(cos(a),sin(a),0)*r
		var q := c+Vector3(cos(b),sin(b),0)*r
		var out := Vector3.FORWARD*depth
		s.quad(p,q,q+out,p+out,(p-c).normalized(),METAL,DARK)
		s.quad(p,q,q+out,p+out,(c-p).normalized(),METAL,Color("151b20"))

func _walk_signal(s: Shaper) -> void:
	s.tube(Vector3.ZERO,Vector3.UP*0.04,0.15,0.15,14,METAL,Shaper.C.steel,true)
	s.tube(Vector3.UP*0.04,Vector3.UP*3.0,0.055,0.05,12,METAL,Color("aeb6ba"),true)
	s.box(-0.19,2.05,-0.13,0.19,2.95,0.05,METAL,DARK)
	for y: float in [2.7,2.3]:
		s.box(-0.15,y-0.16,-0.138,0.15,y+0.16,-0.13,METAL,Color("0b0f12"))
		s.box(-0.18,y+0.16,-0.26,0.18,y+0.18,-0.12,METAL,DARK)
	s.box(-0.08,1.0,-0.11,0.08,1.25,-0.05,METAL,GOLD)
	s.tube(Vector3(0,1.12,-0.11),Vector3(0,1.12,-0.13),0.035,0.035,12,METAL,RED,true)

# 亮着的灯：圆的、左转箭头、站着和走着的人。朝 -Z，画在原点
func lit(shape: String, tint: Color) -> Mesh:
	var key := "亮"+shape+tint.to_html()
	if cache.has(key): return cache[key]
	var s := Shaper.new()
	var bar := func(a: Vector2, b: Vector2, w: float) -> void:
		var u := (b-a).normalized().orthogonal()*w/2
		var p := [a-u,b-u,b+u,a+u].map(func(q: Vector2) -> Vector3: return Vector3(-q.x,q.y,0))
		s.quad(p[0],p[1],p[2],p[3],Vector3.FORWARD,Shaper.PLAIN,tint)
	match shape:
		"圆": s.tube(Vector3.ZERO,Vector3.FORWARD*0.01,0.18,0.17,22,Shaper.PLAIN,tint,true)
		"左":
			bar.call(Vector2(-0.12,0),Vector2(0.16,0),0.06)
			bar.call(Vector2(-0.15,0.0),Vector2(-0.01,0.12),0.06)
			bar.call(Vector2(-0.15,0.0),Vector2(-0.01,-0.12),0.06)
		"站","走":
			s.tube(Vector3(0,0.1,0),Vector3(0,0.1,-0.008),0.033,0.033,12,Shaper.PLAIN,tint,true)
			bar.call(Vector2(0,0.06),Vector2(0,-0.03),0.06)
			var far := 0.055 if shape=="走" else 0.018
			bar.call(Vector2(0.0,-0.02),Vector2(far,-0.14),0.027)
			bar.call(Vector2(0.0,-0.02),Vector2(-far,-0.14),0.027)
			bar.call(Vector2(0,0.05),Vector2(0.07 if shape=="走" else 0.045,-0.03),0.02)
			bar.call(Vector2(0,0.05),Vector2(-0.07 if shape=="走" else -0.045,-0.03),0.02)
	var mesh := s.mesh()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	cache[key] = mesh
	return mesh

# 地上的自行车标记，车头朝 +X
func _bike_mark(s: Shaper) -> void:
	var y := Vector3.UP*0.014
	var line := func(a: Vector2, b: Vector2) -> void:
		var u := (b-a).normalized().orthogonal()*0.045
		s.quad(v3(a-u)+y,v3(b-u)+y,v3(b+u)+y,v3(a+u)+y,Vector3.UP,Shaper.PLAIN,WHITE)
	for x: float in [-0.52,0.52]:
		for i in 18:
			line.call(Vector2(x,0.28)+Vector2.from_angle(i*TAU/18)*0.32,Vector2(x,0.28)+Vector2.from_angle((i+1)*TAU/18)*0.32)
	for q in [[-0.52,0.28,-0.2,-0.22],[-0.2,-0.22,0.33,-0.22],[0.33,-0.22,0.0,0.28],[0.0,0.28,-0.52,0.28],[0.0,0.28,-0.25,-0.32],[0.52,0.28,0.28,-0.38],[0.28,-0.38,0.45,-0.4],[-0.38,-0.33,-0.12,-0.33]]:
		line.call(Vector2(q[0],q[1]),Vector2(q[2],q[3]))

static func v3(p: Vector2) -> Vector3: return Vector3(p.x,0,p.y)

func _outdoor_unit(s: Shaper,o: Vector3) -> void:
	s.push(Transform3D(Basis.IDENTITY,o))
	s.box(-0.5,0.12,-0.25,0.5,0.95,0.25,Shaper.GLOSS,Color("d9d9d2"))
	s.box(-0.53,0.93,-0.28,0.53,0.98,0.28,Shaper.GLOSS,Color("d9d9d2"))
	for x: float in [-0.38,0.38]: s.box(x-0.04,0,-0.3,x+0.04,0.12,0.3,METAL,DARK)
	var c := Vector3(-0.12,0.53,-0.25)
	s.tube(c,c+Vector3.FORWARD*0.02,0.33,0.32,24,Shaper.PLAIN,Color("4b5052"),true)
	for r: float in [0.1,0.2,0.31]:
		for i in 20:
			var a := Vector2.from_angle(i*TAU/20)*r
			var b := Vector2.from_angle((i+1)*TAU/20)*r
			s.tube(c+Vector3(a.x,a.y,-0.035),c+Vector3(b.x,b.y,-0.035),0.007,0.007,4,Shaper.PLAIN,WHITE)
	for i in 8: s.box(0.26,0.25+i*0.075,-0.265,0.46,0.285+i*0.075,-0.25,Shaper.PLAIN,Color("a9aaa4"))
	s.pop()

const WINDOW_DEPTH := 0.62  # 橱窗挑出墙面多少，街道设施.gd 照这个做碰撞

# 一间门面 7 米宽：两扇能看见货架的橱窗、对开玻璃门、弧面布篷、立体招牌和射灯
func _shop(s: Shaper, i: int) -> void:
	var color: Color = [RED,BLUE,TEAL,DARK,Shaper.C.iron,Shaper.C.green][i]
	var frame := Color("39424a")
	var f := -WINDOW_DEPTH
	s.box(-3.46,0,-0.05,3.46,2.76,0.05,Shaper.PAINT,Color("e8dcc4"))
	s.box(-3.5,0,f-0.02,-3.38,2.72,0,Shaper.WALL_TILE,Color("b9ae9d"))
	s.box(3.38,0,f-0.02,3.5,2.72,0,Shaper.WALL_TILE,Color("b9ae9d"))
	for side: float in [-1,1]:
		s.at(side*2.22,0,0)
		# 橱窗：底座、顶、货架，外面一层真玻璃
		s.box(-1.16,0,f,1.16,0.5,0,Shaper.WOOD,color.lerp(Shaper.C.wood_dark,0.45))
		for x: float in [-0.76,0,0.76]:
			for q in [[x-0.31,0.09,x+0.31,0.12],[x-0.31,0.38,x+0.31,0.41],[x-0.31,0.12,x-0.28,0.38],[x+0.28,0.12,x+0.31,0.38]]:
				s.box(q[0],q[1],f-0.025,q[2],q[3],f,Shaper.GLOSS,color)
		s.box(-1.2,0.5,f-0.05,1.2,0.56,0,Shaper.GLOSS,frame)
		s.box(-1.16,2.4,f,1.16,2.72,0,Shaper.GLOSS,color)
		s.box(-0.9,2.37,f+0.12,0.9,2.4,f+0.2,Shaper.PLAIN,Color("fff3d6"))
		for y: float in [1.14,1.74]:
			s.box(-1.08,y,-0.36,1.08,y+0.035,-0.05,Shaper.WOOD,Shaper.C.wood_light)
			for x: float in [-1.0,0,1.0]: s.box(x-0.015,y-0.16,-0.3,x+0.015,y,-0.05,METAL,DARK)
		for row in 3: _goods(s,i,0.56 if row==0 else [1.175,1.775][row-1],row)
		s.glass(Vector3(-1.12,0.56,f),Vector3(1.12,0.56,f),Vector3(1.12,2.4,f),Vector3(-1.12,2.4,f),Vector3.FORWARD)
		for x: float in [-1.16,-0.03,1.1]: s.box(x,0.56,f-0.03,x+0.06,2.4,f+0.03,Shaper.GLOSS,frame)
		s.box(-1.16,2.08,f-0.025,1.16,2.12,f+0.02,Shaper.GLOSS,frame)
		for x: float in [-1.14,1.14]:
			s.glass(Vector3(x,0.56,f),Vector3(x,0.56,0),Vector3(x,2.4,0),Vector3(x,2.4,f),Vector3(signf(x),0,0))
		# 贴在玻璃上的营业牌
		s.box(-0.5,1.28,f-0.045,0.5,1.72,f-0.03,Shaper.PLAIN,color)
		for q in [[-0.5,1.28,0.5,1.3],[-0.5,1.7,0.5,1.72],[-0.5,1.3,-0.48,1.7],[0.48,1.3,0.5,1.7]]:
			s.box(q[0],q[1],f-0.052,q[2],q[3],f-0.045,Shaper.PLAIN,GOLD)
		s.pop()
		# 对开门：木框、玻璃、踢脚铜板、长把手
		var a := side*0.5
		s.box(a-0.47,0.1,-0.14,a+0.47,2.3,-0.05,Shaper.PLAIN,Color("23323b"))
		for q in [[a-0.48,0.1,a-0.38,2.3],[a+0.38,0.1,a+0.48,2.3],[a-0.38,2.17,a+0.38,2.3],[a-0.38,0.1,a+0.38,0.34],[a-0.38,1.0,a+0.38,1.07]]:
			s.box(q[0],q[1],-0.2,q[2],q[3],-0.14,Shaper.GLOSS,color)
		s.box(a-0.34,0.13,-0.21,a+0.34,0.3,-0.2,Shaper.CHROME,Color("b89a5a"))
		var h := side*0.12
		s.path([Vector3(h,0.86,-0.2),Vector3(h,0.86,-0.27),Vector3(h,1.5,-0.27),Vector3(h,1.5,-0.2)],0.018,10,Shaper.CHROME,Color("c9ad6c"))
		s.box(side*1.02-0.05,0,f,side*1.02+0.05,2.72,0,Shaper.GLOSS,color)
	s.box(-1.0,2.3,-0.2,1.0,2.4,-0.05,Shaper.GLOSS,color)
	s.box(-0.95,2.4,-0.12,0.95,2.7,-0.05,Shaper.PLAIN,Color("ffe9bd"))
	s.box(-1.05,0,-0.95,1.05,0.1,-0.05,Shaper.CONCRETE,Color("aaa397"))
	s.box(-0.72,0.1,-0.85,0.72,0.118,-0.25,Shaper.CLOTH,Color("5a4038"))
	# 弧面布篷，前沿剪成一片片圆边
	var n := 18
	for j in n:
		var x0 := lerpf(-3.5,3.5,float(j)/n)
		var x1 := lerpf(-3.5,3.5,float(j+1)/n)
		var cloth := WHITE if j%2 else color
		for m in 6:
			var a := m*PI/12
			var b := (m+1)*PI/12
			var p := Vector3(0,2.2+cos(a)*0.55,-0.5-sin(a)*0.8)
			var q := Vector3(0,2.2+cos(b)*0.55,-0.5-sin(b)*0.8)
			var na := Vector3(0,cos(a),-sin(a))
			var nb := Vector3(0,cos(b),-sin(b))
			s.patch(p+Vector3.RIGHT*x0,p+Vector3.RIGHT*x1,q+Vector3.RIGHT*x1,q+Vector3.RIGHT*x0,na,na,nb,nb,cloth,Shaper.CLOTH)
		for m in 6:
			var u0 := lerpf(x0,x1,m/6.0)
			var u1 := lerpf(x0,x1,(m+1)/6.0)
			s.quad(Vector3(u0,2.2,-1.3),Vector3(u1,2.2,-1.3),Vector3(u1,2.09-0.07*sin((m+1)*PI/6),-1.31),Vector3(u0,2.09-0.07*sin(m*PI/6),-1.31),Vector3.FORWARD,Shaper.CLOTH,cloth)
	for x: float in [-3.46,-1.1,1.1,3.46]:
		s.tube(Vector3(x,2.18,-0.02),Vector3(x,2.2,-1.28),0.018,0.018,8,METAL,DARK)
		s.tube(Vector3(x,1.75,-0.62),Vector3(x,2.19,-1.2),0.013,0.013,6,METAL,DARK)
	s.tube(Vector3(-3.48,2.2,-1.28),Vector3(3.48,2.2,-1.28),0.02,0.02,8,METAL,DARK)
	# 立体招牌：底板、四周线框、上檐和三盏射灯
	s.box(-3.5,2.74,-0.36,3.5,3.74,0,Shaper.GLOSS,color)
	for q in [[-3.54,2.74,3.54,2.82],[-3.54,3.62,3.54,3.7],[-3.54,2.82,-3.46,3.62],[3.46,2.82,3.54,3.62]]:
		s.box(q[0],q[1],-0.42,q[2],q[3],-0.34,Shaper.GLOSS,GOLD if i!=0 else Color("f0d9a0"))
	s.box(-3.6,3.7,-0.52,3.6,3.79,0.02,METAL,DARK)
	for x: float in [-2.4,0,2.4]:
		s.path([Vector3(x,3.79,-0.3),Vector3(x,3.98,-0.42),Vector3(x,4.0,-0.7),Vector3(x,3.93,-0.86)],0.016,8,METAL,DARK)
		s.tube(Vector3(x,3.95,-0.84),Vector3(x,3.82,-0.76),0.04,0.11,14,METAL,DARK,true,Shaper.PLAIN,Color("fff3d6"))

# 橱窗里一排货：书、瓶子、盒子、饼，按铺子卖什么摆。y 是这一层的台面
func _goods(s: Shaper,i: int,y: float,row: int) -> void:
	var tints := [RED,GOLD,TEAL,BLUE,Color("d9793b"),Color("e8dfc8"),Color("7a9a4a")]
	var x := -1.0
	var k := row*5+i
	while x<0.98:
		var c := s.vary(tints[k%tints.size()],0.12)
		var o := Vector3(x,y,-0.2)
		match i:
			0:  # 蒸笼
				for m in 3: s.tube(o+Vector3(0.14,m*0.1,0),o+Vector3(0.14,m*0.1+0.09,0),0.135,0.135,14,Shaper.WOOD,Shaper.C.wood_light,true)
				s.lathe(o+Vector3(0.14,0.29,0),[[0.14,0],[0.1,0.05],[0.02,0.08]],14,Shaper.WOOD,Shaper.C.wood_light)
				x += 0.36
			3:  # 书
				var h := s.rnd(0.27,0.38)
				var w := s.rnd(0.035,0.075)
				s.box(x,y,-0.3,x+w,y+h,-0.1,Shaper.PLAIN,c)
				s.box(x-0.001,y+h*0.7,-0.302,x+w+0.001,y+h*0.76,-0.3,Shaper.PLAIN,GOLD)
				x += w+0.006
			4:  # 焙子，叠着放
				for m in 4: s.ell(o+Vector3(0.12,0.03+m*0.052,0),Vector3(0.12,0.032,0.12),14,5,Shaper.PLAIN,s.vary(Color("c98f4e"),0.12))
				x += 0.29
			5:  # 药盒
				s.box(x,y,-0.3,x+0.15,y+0.24,-0.12,Shaper.PLAIN,WHITE)
				s.box(x,y+0.15,-0.303,x+0.15,y+0.2,-0.3,Shaper.PLAIN,c)
				s.box(x+0.055,y+0.03,-0.303,x+0.095,y+0.12,-0.3,Shaper.PLAIN,Shaper.C.green)
				x += 0.18
			_:  # 瓶子、奶罐
				s.lathe(o+Vector3(0.06,0,0),[[0.052,0],[0.056,0.02],[0.056,0.19],[0.024,0.26],[0.024,0.31],[0.001,0.31]],12,Shaper.GLOSS,c)
				s.tube(o+Vector3(0.06,0.07,0),o+Vector3(0.06,0.16,0),0.058,0.058,12,Shaper.PLAIN,WHITE)
				x += 0.135
		k += 1

## rolling 时把轮子的轴心记进 UV2，跟着街车着色器转；曲柄和脚撑另算
func _bike(s: Shaper, motor: bool, rolling := false, color := Color(0,0,0,0)) -> void:
	if color.a==0: color = TEAL if motor else GOLD
	var tire := 0.044 if motor else 0.027
	var r := 0.33-tire
	var axle := Vector3.BACK
	var steel := Shaper.C.steel
	for x: float in [-0.55,0.55]:
		var c := Vector3(x,0.33,0)
		var arch := []
		var first: int = s._surface(Shaper.PLAIN).s.size()
		for i in 24:
			var a := Vector2.from_angle(i*TAU/24)
			var b := Vector2.from_angle((i+1)*TAU/24)
			var v := Vector3(a.x,a.y,0)
			var u := Vector3(b.x,b.y,0)
			s.tube(c+v*r,c+u*r,tire,tire,6,Shaper.PLAIN,DARK)
			s.tube(c+v*(r-tire),c+u*(r-tire),0.012,0.012,5,Shaper.GLOSS,steel)
			if i%2==0: s.tube(c+axle*(0.02 if i%4 else -0.02),c+v*(r-tire),0.005,0.005,4,Shaper.GLOSS,steel)
			if i in range(1,13): arch.append(c+v*0.36)
		if rolling:
			var marks: PackedVector2Array = s.surf.solid.s
			for i in range(first,marks.size()): marks[i] = Vector2(0.33,-x)
			s.surf.solid.s = marks
		s.path(arch,0.023,6,Shaper.GLOSS,color)
		var hub := 0.115 if motor and x<0 else 0.036
		s.tube(c-axle*0.077,c+axle*0.077,hub,hub,12,METAL,DARK,true,METAL,steel)
		for k: float in [-1,1]:
			var p := c+axle*k*0.061
			s.tube(p,Vector3(0.39 if x>0 else -0.19,0.78,0),0.023,0.022,6,Shaper.GLOSS,color)
			if x<0: s.tube(p,Vector3(0,0.31,0),0.022,0.023,6,Shaper.GLOSS,color)
	s.tube(Vector3.UP*0.31,Vector3(-0.22,0.89,0),0.037,0.028,8,Shaper.GLOSS,color)
	s.tube(Vector3.UP*0.31,Vector3(0.4,0.76,0),0.044,0.044,8,Shaper.GLOSS,color)
	s.tube(Vector3(0.4,0.73,0),Vector3(0.34,1.04,0),0.034,0.022,8,METAL,DARK)
	s.tube(Vector3(0.34,1.04,-0.26),Vector3(0.34,1.04,0.26),0.017,0.017,8,METAL,steel)
	s.ell(Vector3(-0.23,0.9,0),Vector3(0.15,0.053,0.109),12,6,Shaper.PLAIN,DARK)
	for k: float in [-1,1]:
		s.tube(Vector3(0.34,1.04,k*0.15),Vector3(0.31,1.04,k*0.28),0.026,0.026,8,Shaper.PLAIN,DARK,true)
		if not rolling: s.tube(Vector3(0,0.31,k*0.072),Vector3(k*0.11,0.31+k*0.07,k*0.072),0.016,0.016,6,METAL,steel)
		if not rolling: s.box(k*0.11-0.036,0.29+k*0.07,k*0.12-0.06,k*0.11+0.036,0.33+k*0.07,k*0.12+0.06,METAL,DARK)
		for x: float in [0.44,0.69]:
			s.tube(Vector3(x,0.74,k*0.12),Vector3(x,0.96,k*0.15),0.009,0.009,5,METAL,DARK)
	for i in 4:
		var z := 0.12+i*0.01
		var y := 0.74+i*0.073
		s.path([Vector3(0.44,y,-z),Vector3(0.69,y,-z),Vector3(0.69,y,z),Vector3(0.44,y,z),Vector3(0.44,y,-z)],0.009,5,METAL,DARK)
	s.box(0.395,0.72,-0.125,0.7,0.74,0.125,METAL,DARK)
	s.tube(Vector3(0,0.31,-0.075),Vector3(0,0.31,0.075),0.087,0.087,16,METAL,DARK,true,METAL,steel)
	if not rolling: s.tube(Vector3(-0.07,0.31,0),Vector3(-0.22,0.008,0.2),0.013,0.013,5,METAL,DARK)
	if motor:
		s.box(-0.2,0.33,-0.11,0.09,0.66,0.11,Shaper.GLOSS,color)
		s.box(-0.21,0.64,-0.12,0.1,0.69,0.12,Shaper.PLAIN,DARK)
		s.ell(Vector3(-0.53,0.78,0),Vector3(0.18,0.056,0.115),12,5,Shaper.PLAIN,DARK)
		s.tube(Vector3(-0.55,0.33,0.07),Vector3(-0.55,0.75,0.07),0.019,0.019,6,METAL,DARK)
		s.tube(Vector3(0.69,0.84,0),Vector3(0.74,0.84,0),0.065,0.057,10,METAL,DARK,true,Shaper.GLOSS,WHITE)
	else:
		s.tube(Vector3(-0.18,0.75,0),Vector3(0.41,0.72,0),0.026,0.026,6,Shaper.GLOSS,color)
		for h in [0.245,0.375]: s.tube(Vector3(0,h,-0.06),Vector3(-0.55,0.33+(h-0.31)*0.45,-0.06),0.008,0.008,5,METAL,DARK)
