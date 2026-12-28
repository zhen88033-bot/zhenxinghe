extends RefCounted
## 各柜台摆件。原点在台面，正面朝 +Z。
const WOOD := Color("c98e56")
const CREAM := Color("fff1cf")
const INK := Color("203745")
const RED := Color("db5146")
const LEAF := Color("638849")
const SKY := Color("63bfc2")
const P := Shaper.PLAIN

static func box(s: Shaper,x: float,y: float,z: float,w: float,h: float,d: float,c: Color) -> void:
	s.box(x-w/2,y,z-d/2,x+w/2,y+h,z+d/2,P,c)

static func jar(s: Shaper,x: float,z: float,r: float,h: float,c: Color) -> void:
	s.tube(Vector3(x,0,z),Vector3(x,h,z),r*0.85,r,16,P,c,true)
	s.tube(Vector3(x,h,z),Vector3(x,h+0.025,z),r,r,16,P,CREAM,true)

static func item(kind: String) -> MeshInstance3D:
	var s := Shaper.quick()
	match kind:
		"零食":
			box(s,0,0,0,.24,.31,.10,Color("b1553c"))
			box(s,0,.04,.054,.19,.22,.012,Color("e7b46b"))
			for x in [-.05,0.0,.05]:box(s,x,.13,.062,.018,.06,.008,CREAM)
		"洗漱包":
			box(s,0,0,0,.30,.17,.20,Color("5d9d91"))
			box(s,0,.015,.105,.25,.12,.014,CREAM)
			box(s,0,.175,0,.27,.015,.024,INK)
		"价签":
			box(s,0,0,0,0.42,0.045,0.24,INK)
			box(s,0,0.04,0,0.03,0.23,0.03,WOOD)
			box(s,0,0.19,0,0.4,0.23,0.035,RED)
			box(s,0,0.21,0.023,0.36,0.19,0.012,CREAM)
			for i in 10: box(s,(i-4.5)*0.029,0.24,0.033,0.01+0.006*(i%2),0.08,0.01,INK)
		"喷壶":
			jar(s,0,0,0.115,0.22,SKY)
			s.tube(Vector3(-0.08,0.08,0),Vector3(-0.28,0.28,0),0.038,0.018,10,P,SKY,true)
			s.tube(Vector3(-0.27,0.27,0),Vector3(-0.31,0.31,0),0.02,0.065,10,P,CREAM,true)
			box(s,0.17,0.06,0,0.03,0.15,0.04,SKY)
			for y in [0.06,0.19]: box(s,0.13,y,0,0.1,0.02,0.04,SKY)
		"果串":
			box(s,0,0,0,0.49,0.09,0.27,WOOD)
			for k in range(-2,3):
				var x := k*0.094
				box(s,x,0.08,0,0.012,0.47,0.012,CREAM)
				for j in 4: s.ell(Vector3(x,0.22+j*0.09,0),Vector3.ONE*0.047,10,6,P,RED if (j+k)%3 else Color("ffb639"))
		"裁尺","钥匙","油枪":
			box(s,0,0,0,0.52,0.08,0.26,INK)
			if kind=="裁尺":
				box(s,0,0.08,0,0.51,0.11,0.05,WOOD)
				for j in 18: box(s,(j-8.5)*0.028,0.09,0.03,0.006,0.033 if j%3 else 0.07,0.01,INK)
			elif kind=="钥匙":
				for j in 3:
					var x := (j-1)*0.15
					s.ell(Vector3(x,0.31,0),Vector3(0.06,0.065,0.017),12,7,P,WOOD)
					box(s,x,0.08,0,0.03,0.23,0.03,WOOD)
					for y in [0.12,0.16]: box(s,x+0.03,y,0,0.05,0.02,0.03,WOOD)
			else:
				box(s,0.06,0.08,0,0.13,0.28,0.08,LEAF)
				box(s,0,0.31,0,0.27,0.1,0.12,LEAF)
				s.tube(Vector3(-0.12,0.36,0),Vector3(-0.26,0.44,0),0.021,0.021,10,P,CREAM,true)
		"鞋":
			for k in [-1,1]:
				var x: float = k*0.12
				s.ell(Vector3(x,0.045,0),Vector3(0.105,0.043,0.19),12,6,P,CREAM)
				s.ell(Vector3(x,0.09,0),Vector3(0.1,0.076,0.18),12,6,P,RED)
				s.ell(Vector3(x,0.145,-0.075),Vector3(0.075,0.038,0.08),12,6,P,INK)
				for j in 3: box(s,x,0.154-j*0.008,j*0.04,0.13,0.01,0.012,CREAM)
		"菜筐","番茄","黄瓜","土豆":
			box(s,0,0,0,0.54,0.06,0.4,WOOD)
			for k in [-1,1]:
				for j in 2:
					box(s,0,0.05+j*0.07,k*0.19,0.54,0.055,0.026,WOOD)
					box(s,k*0.25,0.04+j*0.07,0,0.03,0.065,0.37,WOOD)
			for j in 12:
				var at := Vector3((j%4-1.5)*0.114,0.16+0.02*(j%3),(j/4-1)*0.11)
				s.ell(at,Vector3(0.055,0.055,0.055),9,6,P,LEAF if kind=="黄瓜" else WOOD if kind=="土豆" else RED)
				s.ell(at+Vector3.UP*0.055,Vector3(0.026,0.01,0.024),6,4,P,LEAF)
		"花束":
			jar(s,0,0,0.115,0.22,SKY)
			for j in 9:
				var v := Vector3(sin(j*2.4)*0.15,0.42+j%3*0.055,cos(j*2.4)*0.15)
				s.tube(Vector3(0,0.21,0),v,0.007,0.007,6,P,LEAF)
				for k in 6: s.ell(v+Vector3(cos(k),sin(k),0)*0.035,Vector3.ONE*0.034,7,5,P,[RED,CREAM,Color("ed96b5")][j%3])
				s.ell(v+Vector3.BACK*0.025,Vector3.ONE*0.023,7,4,P,WOOD)
		"猫","狗":
			var fur := WOOD if kind=="猫" else CREAM
			s.ell(Vector3(0,0.16,0),Vector3(0.15,0.18,0.16),14,8,P,fur)
			s.ell(Vector3(0,0.34,0.07),Vector3(0.15,0.13,0.13),14,8,P,fur)
			for k in [-1,1]:
				s.tube(Vector3(k*0.1,0.4,0.06),Vector3(k*0.14,0.53 if kind=="猫" else 0.26,0.08),0.07,0.009,8,P,WOOD)
				s.ell(Vector3(k*0.066,0.36,0.18),Vector3.ONE*0.018,8,5,P,INK)
				s.ell(Vector3(k*0.085,0.04,0.12),Vector3(0.06,0.04,0.09),8,6,P,fur)
			s.ell(Vector3(0,0.31,0.2),Vector3.ONE*0.023,8,5,P,RED)
		"手机","扫码器","广播","账本","处方":
			box(s,0,0,0,0.24,0.32,0.06,INK)
			box(s,0,0.04,0.033,0.21,0.26,0.01,SKY if kind in ["手机","扫码器"] else CREAM)
			for j in 4: box(s,-0.01,0.11+j*0.04,0.04,0.12,0.009,0.01,INK)
		"衣服","书","文具":
			for j in 5:
				box(s,0.02*(j%2),j*0.063,0,0.38,0.06,0.28,[RED,SKY,CREAM,INK,WOOD][j])
				if kind=="书": box(s,0,0.01+j*0.063,0.14,0.33,0.043,0.01,CREAM)
		"秤","收银":
			box(s,0,0,0,0.46,0.13,0.35,INK)
			box(s,0,0.13,0,0.5,0.025,0.36,CREAM)
			box(s,0,0.035,0.18,0.26,0.06,0.01,SKY)
			box(s,0.16,0.14,-0.16,0.04,0.31,0.04,INK)
			box(s,0.08,0.37,-0.16,0.26,0.13,0.05,INK)
			box(s,0.08,0.39,-0.13,0.22,0.09,0.01,SKY)
		"镜片","珠宝":
			box(s,0,0,0,0.48,0.09,0.25,INK)
			for k in [-1,1]: s.ell(Vector3(0.105*k,0.135,0),Vector3(0.10,0.055,0.10),16,8,P,SKY if kind=="镜片" else WOOD)
		_:
			for j in 3:
				jar(s,(j-1)*0.16,0,0.074,0.28+0.06*(j%2),[LEAF,RED,SKY][j])
				box(s,(j-1)*0.16,0.1,0.069,0.09,0.09,0.014,CREAM)
	return s.build(kind)

static func booth(tint: Color) -> MeshInstance3D:
	var s := Shaper.quick()
	s.solid_box(-1.28,0,-0.38,1.28,0.88,0.38,P,tint)
	box(s,0,0.88,0,2.68,0.09,0.86,WOOD)
	for i in 24: box(s,(i-11.5)*0.104,0.08,0.385,0.075,0.53,0.018,tint.lightened(0.13))
	for x in [-1.3,1.3]: box(s,x,0,-0.44,0.06,2.46,0.06,INK)
	for i in 14: box(s,(i-6.5)*0.24,2.43,0,0.242,0.11,1.6,CREAM if i%2 else tint)
	box(s,0,2.05,0.65,3.36,0.39,0.11,tint)
	box(s,0,2.08,0.71,3.26,0.012,0.01,CREAM)
	box(s,0,2.39,0.71,3.26,0.012,0.01,CREAM)
	s.solid_box(-2.53,0,-0.78,-1.95,1.86,-0.26,P,INK)
	box(s,-2.24,0.08,-0.24,0.53,1.75,0.04,tint)
	box(s,-2.06,0.8,-0.2,0.035,0.22,0.05,CREAM)
	for j in 4: box(s,-2.24,1.51+j*0.055,-0.21,0.29,0.018,0.02,INK)
	box(s,-1.66,0,0,0.41,0.42,0.4,WOOD)
	box(s,1.7,0,-0.4,0.055,2,0.055,INK)
	box(s,1.7,0.86,-0.4,1.02,1.24,0.05,WOOD)
	return s.build("柜台与更衣柜")
