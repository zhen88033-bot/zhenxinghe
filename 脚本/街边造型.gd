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

func model(key: String) -> Mesh:
	if cache.has(key): return cache[key]
	var s := Shaper.new()
	match key:
		"商铺": _pavilion(s)
		"步道":
			s.box(0,-0.16,0,1,0.058,4.4,Shaper.PAVE,Color("aaa397"))
			s.box(0,-0.1,0,1,0.075,0.21,Shaper.CONCRETE,WHITE)
			s.box(0,0.058,1.66,1,0.065,2.06,Shaper.PLAIN,GOLD)
			for i in 4:
				var z := 1.69+i*0.1
				s.box(0,0.065,z,1,0.078,z+0.04,Shaper.PLAIN,Color("ffcf61"))
			for z in [0.25,1.52,2.16,4.18]:
				s.box(0,0.057,z,1,0.063,z+0.085,Shaper.CONCRETE,Color("666865"))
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
			s.box(-0.055,0,0,0.055,3.5,0.11,METAL,Shaper.C.alu)
			s.box(-1.94,2.36,-0.1,1.94,3.6,0,METAL,WHITE)
			s.box(-1.89,2.41,-0.12,1.89,3.55,-0.1,METAL,BLUE)
		"信号":
			s.box(-0.09,0,-0.09,0.09,6.3,0.09,METAL,Shaper.C.steel)
			s.box(-0.08,6.1,-4.8,0.08,6.27,0,METAL,Shaper.C.alu)
			s.box(-0.22,5.24,-4.83,0.05,6.13,-2.11,METAL,DARK)
			for i in 3:
				var p := Vector3(-0.22,5.68,-4.52+i*0.49)
				s.tube(p,p-Vector3.RIGHT*0.04,0.2,0.2,18,METAL,Color("101319"),true)
		"停车位":
			for z in [-1.14,1.14]: s.box(-3,0,z-0.045,3,0.02,z+0.045,Shaper.PLAIN,WHITE)
			for x in [-3,3]: s.box(x-0.045,0,-1.14,x+0.045,0.02,1.14,Shaper.PLAIN,WHITE)
		"出租车","轿车":
			cache[key] = preload("res://脚本/街景造型.gd").car(Color("19a792") if key=="出租车" else Color("dadbdc"),false)
			return cache[key]
		"顶灯":
			s.box(-0.36,0,-0.12,0.36,0.24,0.12,METAL,GOLD)
		"单车","电动车": _bike(s,key=="电动车")
		"小区": _gate(s)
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
			s.box(-0.61,0,-0.31,0.61,1.5,0.31,METAL,Color("859695"))
			s.box(-0.65,1.5,-0.35,0.65,1.57,0.35,METAL,DARK)
			for i in 6: s.box(-0.45,0.22+i*0.06,-0.33,0.45,0.24+i*0.06,-0.31,METAL,DARK)
			s.box(-0.18,0.92,-0.33,0.18,1.21,-0.31,METAL,GOLD)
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
			s.ell(Vector3.UP*1.18,Vector3(0.25,0.12,0.21),12,5,METAL,green)
			s.box(-0.16,0.96,-0.225,0.16,1.0,-0.21,METAL,DARK)
			s.box(-0.2,0.5,-0.218,0.2,0.78,-0.21,METAL,GOLD)
		"报刊亭":
			var green := Color("2a6d55")
			s.box(-1.2,0,-0.8,1.2,2.3,0.8,METAL,green)
			s.box(-1.1,0.9,-0.82,1.1,2.0,-0.8,METAL,GLASS)
			s.box(-1.35,2.3,-1.05,1.35,2.45,0.95,METAL,DARK)
			s.box(-1.12,0.86,-1.1,1.12,0.92,-0.8,METAL,Shaper.C.alu)
			for i in 6:
				var x := -1.0+i*0.36
				s.box(x,0.92,-1.04,x+0.3,1.3,-1.0,Shaper.PLAIN,[RED,WHITE,BLUE,GOLD,WHITE,TEAL][i])
		"灯箱":
			s.box(-0.06,0,-0.06,0.06,0.4,0.06,METAL,Shaper.C.steel)
			s.box(-0.68,0.4,-0.1,0.68,2.4,0.1,METAL,Shaper.C.alu)
			s.box(-0.6,0.5,-0.11,0.6,2.3,-0.1,Shaper.PLAIN,WHITE)
			s.box(-0.6,0.5,0.1,0.6,2.3,0.11,Shaper.PLAIN,WHITE)
			s.box(-0.6,0.5,-0.115,0.6,0.95,-0.11,Shaper.PLAIN,TEAL)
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

# 独立的一层铺房：砖墙、墙角石、挑檐、女儿墙、侧窗、后门、水管和屋顶设备
func _pavilion(s: Shaper) -> void:
	var brick := Color("c7b395")
	var stone := Color("a59c8d")
	s.box(-7,-0.12,0,7,3.83,5,Shaper.BRICK,brick)
	s.box(-7.08,-0.12,-0.04,7.08,0.34,5.08,Shaper.CONCRETE,stone)
	for x: float in [-6.93,6.93]:
		for i in 9:  # 墙角一长一短咬合的石块
			var l := 0.42 if i%2 else 0.27
			for z: float in [0.0,5.0]:
				s.box(x-0.13,0.36+i*0.385,z-(0.05 if z<1 else l),x+0.13,0.71+i*0.385,z+(l if z<1 else 0.05),Shaper.CONCRETE,stone)
	# 檐口三层线脚，上面是女儿墙和铁皮压顶
	for q in [[3.6,3.7,0.08],[3.7,3.82,0.17],[3.82,3.98,0.3]]:
		s.box(-7-q[2],q[0],-q[2]-0.13,7+q[2],q[1],5+q[2],Shaper.CONCRETE,Color("ded5c6"))
	for q in [[-7.1,-0.2,7.1,0.0],[-7.1,4.9,7.1,5.1],[-7.1,0.0,-6.9,4.9],[6.9,0.0,7.1,4.9]]:
		s.box(q[0],3.98,q[1],q[2],4.42,q[3],Shaper.BRICK,brick)
		s.box(q[0]-0.05,4.42,q[1]-0.05,q[2]+0.05,4.48,q[3]+0.05,METAL,DARK)
	for k: float in [-1,1]:
		s.at(k*7,0,2.6,k*PI/2)
		s.box(-0.85,1.05,0,0.85,2.45,0.03,Shaper.GLOSS,Color("2c3d49"))
		for q in [[-0.95,0.95,-0.85,2.55],[0.85,0.95,0.95,2.55],[-0.95,2.45,0.95,2.57],[-1.05,0.9,1.05,1.05]]:
			s.box(q[0],q[1],0,q[2],q[3],0.14,Shaper.CONCRETE,Color("ded5c6"))
		for x: float in [-0.85,-0.02,0.8]: s.box(x,1.05,0.03,x+0.05,2.45,0.07,Shaper.GLOSS,Shaper.C.alu)
		for i in 9: s.tube(Vector3(-0.8+i*0.2,1.05,0.12),Vector3(-0.8+i*0.2,2.45,0.12),0.009,0.009,5,METAL,DARK)
		s.tube(Vector3(-2.0,0.1,0.1),Vector3(-2.0,3.65,0.1),0.055,0.055,10,Shaper.PLAIN,Color("b9b8b0"))
		for y in [0.5,1.9,3.2]: s.tube(Vector3(-2.0,y,0.1),Vector3(-2.0,y+0.06,0.1),0.07,0.07,10,METAL,Shaper.C.steel,true)
		s.pop()
	s.at(-3.2,0,5,0)
	s.box(-0.55,0,0,0.55,2.2,0.06,METAL,Color("4f6470"))
	s.box(-0.65,2.2,0,0.65,2.3,0.5,Shaper.CONCRETE,stone)
	s.tube(Vector3(0.38,1.05,0.06),Vector3(0.38,1.05,0.13),0.035,0.035,10,Shaper.CHROME,Shaper.C.steel,true)
	s.pop()
	for x: float in [-5.0,-3.4]: _outdoor_unit(s,Vector3(x,3.9,1.7))
	s.path([Vector3(-4.5,4.05,2.1),Vector3(-4.5,4.05,3.6),Vector3(-1.2,4.05,3.6),Vector3(-1.2,3.9,4.2)],0.04,8,Shaper.PLAIN,WHITE)
	s.tube(Vector3(4.6,3.85,3.3),Vector3(4.6,4.75,3.3),0.17,0.17,14,Shaper.CHROME,Shaper.C.alu)
	s.lathe(Vector3(4.6,4.75,3.3),[[0.18,0],[0.33,0.06],[0.33,0.14],[0.01,0.36]],14,Shaper.CHROME,Shaper.C.alu)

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

func _gate(s: Shaper) -> void:
	for side in [-1,1]:
		var x: float = side*5.6
		s.box(x-2.6,0,0,x+2.6,0.58,0.28,Shaper.BRICK,Shaper.C.brick)
		for i in 21: s.box(x-2.5+i*0.25,0.58,0.1,x-2.46+i*0.25,1.74,0.16,METAL,DARK)
		s.box(x-2.6,1.5,0.08,x+2.6,1.58,0.18,METAL,DARK)
		s.box(side*3-0.29,0,-0.2,side*3+0.29,2.45,0.44,Shaper.CONCRETE,Shaper.C.conc)
	s.box(3.36,0,0.4,5.6,2.64,2.6,METAL,WHITE)
	s.box(3.44,1.04,0.36,5.52,2.22,0.4,METAL,GLASS)
	s.box(3.14,2.56,0.16,5.82,2.91,2.84,METAL,BLUE)
	s.box(-2.74,0,0,-2.27,1.16,0.42,METAL,GOLD)
	for i in 12: s.box(-2.5+i*0.42,1,0,-2.08+i*0.42,1.14,0.12,METAL,RED if i%2 else WHITE)

func _bike(s: Shaper, motor: bool) -> void:
	var color := TEAL if motor else GOLD
	var tire := 0.044 if motor else 0.027
	var r := 0.33-tire
	var axle := Vector3.BACK
	var steel := Shaper.C.steel
	for x: float in [-0.55,0.55]:
		var c := Vector3(x,0.33,0)
		var arch := []
		for i in 24:
			var a := Vector2.from_angle(i*TAU/24)
			var b := Vector2.from_angle((i+1)*TAU/24)
			var v := Vector3(a.x,a.y,0)
			var u := Vector3(b.x,b.y,0)
			s.tube(c+v*r,c+u*r,tire,tire,6,Shaper.PLAIN,DARK)
			s.tube(c+v*(r-tire),c+u*(r-tire),0.012,0.012,5,Shaper.GLOSS,steel)
			if i%2==0: s.tube(c+axle*(0.02 if i%4 else -0.02),c+v*(r-tire),0.005,0.005,4,Shaper.GLOSS,steel)
			if i in range(1,13): arch.append(c+v*0.36)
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
		s.tube(Vector3(0,0.31,k*0.072),Vector3(k*0.11,0.31+k*0.07,k*0.072),0.016,0.016,6,METAL,steel)
		s.box(k*0.11-0.036,0.29+k*0.07,k*0.12-0.06,k*0.11+0.036,0.33+k*0.07,k*0.12+0.06,METAL,DARK)
		for x: float in [0.44,0.69]:
			s.tube(Vector3(x,0.74,k*0.12),Vector3(x,0.96,k*0.15),0.009,0.009,5,METAL,DARK)
	for i in 4:
		var z := 0.12+i*0.01
		var y := 0.74+i*0.073
		s.path([Vector3(0.44,y,-z),Vector3(0.69,y,-z),Vector3(0.69,y,z),Vector3(0.44,y,z),Vector3(0.44,y,-z)],0.009,5,METAL,DARK)
	s.box(0.395,0.72,-0.125,0.7,0.74,0.125,METAL,DARK)
	s.tube(Vector3(0,0.31,-0.075),Vector3(0,0.31,0.075),0.087,0.087,16,METAL,DARK,true,METAL,steel)
	s.tube(Vector3(-0.07,0.31,0),Vector3(-0.22,0.008,0.2),0.013,0.013,5,METAL,DARK)
	if motor:
		s.box(-0.2,0.33,-0.11,0.09,0.66,0.11,Shaper.GLOSS,color)
		s.box(-0.21,0.64,-0.12,0.1,0.69,0.12,Shaper.PLAIN,DARK)
		s.ell(Vector3(-0.53,0.78,0),Vector3(0.18,0.056,0.115),12,5,Shaper.PLAIN,DARK)
		s.tube(Vector3(-0.55,0.33,0.07),Vector3(-0.55,0.75,0.07),0.019,0.019,6,METAL,DARK)
		s.tube(Vector3(0.69,0.84,0),Vector3(0.74,0.84,0),0.065,0.057,10,METAL,DARK,true,Shaper.GLOSS,WHITE)
	else:
		s.tube(Vector3(-0.18,0.75,0),Vector3(0.41,0.72,0),0.026,0.026,6,Shaper.GLOSS,color)
		for h in [0.245,0.375]: s.tube(Vector3(0,h,-0.06),Vector3(-0.55,0.33+(h-0.31)*0.45,-0.06),0.008,0.008,5,METAL,DARK)
