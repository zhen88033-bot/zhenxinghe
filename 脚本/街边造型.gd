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
		"商铺":
			s.box(-7,-0.12,0,7,3.83,5,Shaper.BRICK,Color("c7b395"))
			s.box(-7.12,3.82,-0.43,7.12,4.06,5.12,METAL,DARK)
			s.box(-6,4.06,1,-4,4.78,2.6,METAL,Shaper.C.alu)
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

func _shop(s: Shaper, i: int) -> void:
	var color: Color = [RED,BLUE,TEAL,DARK,Shaper.C.iron,Shaper.C.green][i]
	s.box(-3.46,0,-0.14,3.46,2.76,0.06,METAL,GLASS)
	for x in [-3.44,-1.04,0,1.04,3.44]:
		s.box(x-0.045,0,-0.19,x+0.045,2.73,-0.14,METAL,Shaper.C.alu)
	for side in [-1,1]:
		s.box(side*2.2-1.14,0,-0.22,side*2.2+1.14,0.42,0,METAL,color)
		s.box(side*0.12-0.03,0.92,-0.25,side*0.12+0.03,1.46,-0.19,METAL,WHITE)
		s.box(side*2.2-0.57,0.89,-0.16,side*2.2+0.57,2.15,-0.14,METAL,color)
	s.box(-3.5,2.71,-0.36,3.5,3.74,0,METAL,color)
	for j in 14:
		var x := -3.5+j*0.5
		var cloth := WHITE if j%2 else color
		s.quad(Vector3(x,2.41,-0.98),Vector3(x+0.5,2.41,-0.98),Vector3(x+0.5,2.73,-0.2),Vector3(x,2.73,-0.2),Vector3(0,0.78,-0.32).normalized(),Shaper.CLOTH,cloth)
		s.box(x,2.29,-0.99,x+0.5,2.42,-0.96,Shaper.CLOTH,cloth)
	for x in [-3.4,-1.06,1.06,3.4]:
		s.tube(Vector3(x,2.02,-0.16),Vector3(x,2.4,-0.95),0.023,0.023,6,METAL,DARK)
	for y in [2.2,2.67,3.74]:
		s.box(-3.46,y,-0.37,3.46,y+0.048,-0.14,METAL,Shaper.C.alu)
	for x in [-2.2,2.2]:
		for j in 2:
			s.box(x-0.43,1.04+j*0.9,-0.17,x+0.43-j*0.09,1.09+j*0.9,-0.159,Shaper.PLAIN,WHITE)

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
