extends RefCounted
## 物业/园林的近景陈设：复用城市实体材质，所有构件都在现实尺度内。
const DARK := Color("343d40")
const STEEL := Color("b3bbb9")
const TIMBER := Color("8a795f")
const GREEN := Color("396a50")
const SOIL := Color("614333")

static func booth(s: Shaper,park: bool) -> void:
	var theme := Color("386b55") if park else Color("3c6177")
	var trim := theme.darkened(0.35)
	var wall := Color("d6d4c8") if park else Color("e1ddd2")
	# 下缘踢脚、背板拼缝、檐下梁与檐口收边，三面保持原来的开敞动线。
	s.solid_box(-1.33,0.04,-1.90,1.33,2.37,-1.76,Shaper.PLASTER,wall)
	s.box(-1.33,0.04,-1.76,1.33,0.24,-1.73,Shaper.TERRAZZO,Color("7f817d"))
	for x: float in [-1.31,0.0,1.31]:
		s.box(x-0.009,0.25,-1.76,x+0.009,2.36,-1.745,Shaper.METAL,STEEL)
	s.solid_box(-1.43,2.37,-1.98,1.43,2.57,0.23,Shaper.METAL,theme)
	# 小斜屋面：沿深度排列的肋条、雨檐与向后出水的落水管。
	for i in 17:
		var x := -1.43+i*0.17875
		s.tube(Vector3(x,2.579,0.245),Vector3(x,2.63,-1.98),0.018,0.018,6,Shaper.METAL,theme.lightened(0.18))
	s.box(-1.46,2.35,0.23,1.46,2.59,0.275,Shaper.PAINT,trim)
	s.box(-1.46,2.35,-2.02,1.46,2.57,-1.98,Shaper.METAL,trim)
	s.path([Vector3(1.34,2.5,-2.0),Vector3(1.36,1.88,-1.97),Vector3(1.36,0.2,-1.97)],0.027,8,Shaper.SATIN_STEEL,STEEL)
	for x: float in [-1.27,1.27]:
		s.solid_box(x-0.045,0,-0.03,x+0.045,2.37,0.06,Shaper.METAL,trim)
		s.box(x-0.085,0.04,-0.075,x+0.085,0.12,0.10,Shaper.METAL,DARK)
		s.path([Vector3(x,2.13,0.0),Vector3(x,2.36,-0.38)],0.025,6,Shaper.METAL,trim)
		s.box(x-0.05,2.31,-1.76,x+0.05,2.37,0.05,Shaper.METAL,trim)
	s.box(-1.02,2.10,0.1,1.02,2.26,0.22,Shaper.PAINT,Color("edf1e7"))
	s.box(-1.04,2.085,0.10,1.04,2.102,0.224,Shaper.SATIN_STEEL,STEEL)
	# 值班桌：钢架、抽屉、包边、记事本、杯子；桌面仍留给对话。
	s.solid_box(-0.53,0.05,-0.91,0.29,0.76,-0.45,Shaper.VENEER,TIMBER)
	s.box(-0.56,0.76,-0.96,0.32,0.81,-0.42,Shaper.BOARD,Color("d0b895"))
	s.box(-0.56,0.762,-0.428,0.32,0.805,-0.415,Shaper.SATIN_STEEL,STEEL)
	for y: float in [0.27,0.48,0.66]:
		s.box(-0.51,y,-0.451,-0.15,y+0.12,-0.440,Shaper.VENEER,TIMBER.lightened(0.1))
		s.path([Vector3(-0.42,y+0.065,-0.441),Vector3(-0.42,y+0.065,-0.415),Vector3(-0.24,y+0.065,-0.415),Vector3(-0.24,y+0.065,-0.441)],0.008,5,Shaper.CHROME,STEEL)
	s.box(-0.41,0.812,-0.79,-0.17,0.835,-0.60,Shaper.PLAIN,Color("2e5562"))
	s.box(-0.398,0.835,-0.78,-0.18,0.839,-0.61,Shaper.PLAIN,Color("e8e4d8"))
	for i in 5: s.box(-0.382,0.84,-0.765+i*0.027,-0.196,0.841,-0.763+i*0.027,Shaper.PLAIN,Color("81919a"))
	s.tube(Vector3(-0.38,0.843,-0.69),Vector3(-0.21,0.847,-0.71),0.006,0.006,8,Shaper.PAINT,DARK)
	s.lathe(Vector3(0.18,0.812,-0.73),[[0.044,0],[0.053,0.09],[0.051,0.10],[0.046,0.10],[0.045,0.008],[0.0,0.008]],14,Shaper.CERAMIC,Color("ddd8c9"))
	# 更衣柜：真实钢制柜门分割、把手、透气栅。
	s.solid_box(0.75,0.04,-1.64,1.23,1.83,-0.65,Shaper.METAL,Color("829d9a") if park else Color("9aadb6"))
	s.box(0.765,0.10,-0.65,1.215,1.79,-0.638,Shaper.PAINT,Color("7b9690") if park else Color("a7b6bf"))
	s.box(0.765,0.94,-0.637,1.215,0.95,-0.627,Shaper.PLAIN,DARK)
	for y: float in [0.4,1.22]:
		s.box(0.80,y,-0.637,0.85,y+0.1,-0.611,Shaper.SATIN_STEEL,STEEL)
		for n in 6: s.box(0.9,y+0.22+n*0.021,-0.638,1.145,y+0.23+n*0.021,-0.628,Shaper.PLAIN,DARK)
	# 灯带外壳，真实光源独立于网格；没有视觉交互碰撞。
	s.box(-0.58,2.326,-0.85,0.58,2.37,-0.74,Shaper.PAINT,STEEL)

static func paving(s: Shaper,park: bool,w: float,z: float) -> void:
	s.solid_box(-w,-0.08,-z,w,0.02,z,Shaper.SLAB,Color("b8b5a7") if park else Color("aaa9a4"))
	# 防滑沟缝与标识边线：只改变表层，不增加会绊倒人的碰撞。
	var nx := ceili(w*2/0.60)
	var nz := ceili(z*2/0.45)
	for i in range(1,nx):
		var x := lerpf(-w,w,float(i)/nx)
		s.box(x-0.004,0.021,-z,x+0.004,0.022,z,Shaper.PLAIN,Color("888579"))
	for i in range(1,nz):
		var zz := lerpf(-z,z,float(i)/nz)
		s.box(-w,0.023,zz-0.004,w,0.024,zz+0.004,Shaper.PLAIN,Color("888579"))
	if park:
		for x: float in [-w+0.14,w-0.14]:
			s.box(x-0.045,0.025,-z,x+0.045,0.027,z,Shaper.KERB,Color("c9bda7"))
		# 中央通道仍留 2.4 米；花床与水池各有分区。
		for x: float in [-1.26,1.26]:
			s.box(x-0.012,0.026,0.5,x+0.012,0.028,z-0.25,Shaper.PAINT,Color("ded5a7"))
	else:
		s.box(-0.31,0.025,z-0.22,0.31,0.027,z-0.16,Shaper.PAINT,Color("dad0a5"))

static func garden_detail(s: Shaper) -> void:
	# 靠后边的一组园艺托盘及卷管，不挤进可操作的路径。
	for j in 2:
		var x := -1.2+j*1.0
		s.box(x-0.38,0.04,-4.09,x+0.38,0.12,-3.52,Shaper.WOOD,TIMBER)
		for k in 3:
			s.box(x-0.34+k*0.27,0.12,-4.04,x-0.11+k*0.27,0.15,-3.56,Shaper.PLANK,TIMBER.lightened(0.14))
		for i in 3:
			var p := Vector3(x-0.25+i*0.25,0.15,-3.82)
			s.lathe(p,[[0.075,0.0],[0.095,0.18],[0.091,0.195],[0.073,0.195],[0.068,0.025]],10,Shaper.CERAMIC,Color("a37557"))
			s.box(p.x-0.061,p.y+0.164,p.z-0.061,p.x+0.061,p.y+0.169,p.z+0.061,Shaper.SOIL,SOIL)
			for n in 4: s.leaf(p+Vector3.UP*0.17,Vector3(cos(n*PI/2),0.8,sin(n*PI/2)),0.14,0.08,GREEN.lightened(0.16),0.08)
	# 后角卷好的浇水管和墙面标色阀，三圈一体网格。
	var center := Vector3(4.12,0.40,-3.62)
	s.box(3.84,0.02,-3.95,4.4,0.12,-3.28,Shaper.METAL,DARK)
	for k in 3:
		var line: Array[Vector3] = []
		for n in 25:
			var a := n*TAU/24.0
			line.append(center+Vector3(cos(a)*(0.22+k*0.04),sin(a)*(0.22+k*0.04),0.018*k))
		s.path(line,0.018,6,Shaper.PAINT,Color("608449"))
	s.tube(center+Vector3(0.28,0,0),center+Vector3(0.43,-0.12,0.07),0.028,0.022,8,Shaper.SATIN_STEEL,STEEL)

static func flower(s: Shaper,p: Vector3,c: Color,healthy: bool,seed: int) -> void:
	var h := (0.20+(seed%3)*0.033) if healthy else (0.13+(seed%3)*0.02)
	var top := p+Vector3(0.015 if healthy else 0.09,h,0.018*sin(seed))
	var mid := p.lerp(top,0.50)+Vector3(0.015,0,0)
	s.path([p,mid,top],0.009,6,Shaper.PLAIN,Color("588047") if healthy else Color("8c8453"))
	for i in 3:
		var a := i*2.4+seed
		var root := p.lerp(top,0.24+i*0.18)
		s.leaf(root,Vector3(cos(a),0.38 if healthy else -0.15,sin(a)),0.13 if healthy else 0.08,0.058,s.vary(Color("668a50") if healthy else Color("96844d"),0.12),0.2)
	# 花心 + 六瓣，瓣片各有实际弧度而非单色球。
	for i in 6:
		var a := i*TAU/6.0+seed
		var d := Vector3(cos(a),0.15 if healthy else -0.4,sin(a))
		s.ell(top+d*(0.057 if healthy else 0.032),Vector3(0.044,0.018,0.039) if healthy else Vector3(0.024,0.014,0.021),8,5,Shaper.PLAIN,s.vary(c if healthy else Color("a39765"),0.13))
	s.ell(top+Vector3.UP*0.018,Vector3(0.035,0.022,0.034) if healthy else Vector3(0.020,0.015,0.020),9,5,Shaper.PLAIN,Color("b58432") if healthy else Color("887242"))

static func bush(s: Shaper,x: float,index: int,high := false) -> void:
	var p := Vector3(x,0.05,0)
	var h := 1.27+(index%3)*0.045 if high else 0.80
	s.tube(p,p+Vector3.UP*h,0.025,0.014,7,Shaper.BARK,TIMBER)
	# 每株的分枝与稠叶分层组合，一枝一簇，不是一个圆球。
	for i in (7 if high else 10):
		var a := i*2.399+index*0.83
		var y := h*(0.42+i*0.05) if not high else h*(0.76+i*0.025)
		var d := Vector3(cos(a),0,sin(a))
		var start := p+Vector3.UP*y
		var end := start+d*(0.13 if high else 0.20)+Vector3.UP*0.04
		s.tube(start,end,0.007,0.004,5,Shaper.BARK,TIMBER)
		for k in 4:
			var ray := d.rotated(Vector3.UP,(k-1.5)*0.45)
			s.leaf(start.lerp(end,0.4+k*0.15),ray+Vector3.UP*(0.25+(k%2)*0.2),0.13,0.065,s.vary(Color("537c45"),0.19),0.22)
		s.ell(end,Vector3(0.13,0.08,0.12),9,6,Shaper.LEAF,s.vary(Color("4b7442"),0.14))

## 物业/园林不同的室内情境，不侵占班房对话的实体空间。
static func context(s: Shaper,park: bool) -> void:
	# 领班一直在坐姿，补齐座椅和后背钢架，让坐姿有对应实体。
	var x := -0.13
	var z := -1.29
	s.box(x-0.23,0.40,z-0.22,x+0.23,0.46,z+0.22,Shaper.CLOTH,Color("48605c") if park else Color("486477"))
	for a: float in [-0.19,0.19]:
		for b: float in [-0.18,0.18]:
			s.tube(Vector3(x+a,0.03,z+b),Vector3(x+a,0.42,z+b),0.021,0.021,8,Shaper.SATIN_STEEL,STEEL)
		s.tube(Vector3(x+a,0.43,z-0.19),Vector3(x+a,0.90,z-0.19),0.023,0.023,8,Shaper.METAL,DARK)
	s.box(x-0.21,0.68,z-0.23,x+0.21,0.96,z-0.18,Shaper.CLOTH,Color("374f4c") if park else Color("3b5264"))
	# 背墙中部，地图/作业计划板留在红纸、柜门之间。
	s.box(-0.37,1.17,-1.754,0.58,1.81,-1.716,Shaper.VENEER,TIMBER)
	s.box(-0.34,1.20,-1.715,0.55,1.78,-1.709,Shaper.PLAIN,Color("d4d6c4"))
	for j in 3:
		var y := 1.23+j*0.15
		s.box(-0.30,y,-1.708,0.51,y+0.008,-1.705,Shaper.PLAIN,Color("a4ac9b"))
		for i in 3:
			var xx := -0.27+i*0.268
			s.box(xx,y+0.024,-1.708,xx+0.015,y+0.095,-1.704,Shaper.PAINT,Color("6d9671") if park else Color("627e8c"))
	# 台面左侧一本实际翻开的值班记录，右侧保持杯子与对话距离。
	for side: float in [-1,1]:
		var xx := -0.02+side*0.09
		s.box(xx-0.087,0.812,-0.80,xx+0.087,0.825,-0.60,Shaper.PLAIN,Color("e1dfce"))
		for i in 5: s.box(xx-0.071,0.827,-0.78+i*0.033,xx+0.064,0.828,-0.777+i*0.033,Shaper.PLAIN,Color("a3a59a"))
	s.tube(Vector3(-0.02,0.826,-0.802),Vector3(-0.02,0.826,-0.60),0.006,0.006,6,Shaper.PLAIN,TIMBER)
	s.tube(Vector3(0.03,0.83,-0.74),Vector3(0.12,0.835,-0.67),0.004,0.004,6,Shaper.PAINT,DARK)
	# 物业钥匙排、园林挂手套和剪具，沿背板与立柜保持净空。
	for i in 3:
		var xx := -1.18+i*0.20
		s.path([Vector3(xx,1.02,-1.73),Vector3(xx,1.02,-1.67),Vector3(xx,1.08,-1.67)],0.009,6,Shaper.CHROME,STEEL)
		if park:
			s.ell(Vector3(xx,0.92,-1.66),Vector3(0.06,0.08,0.023),9,6,Shaper.CLOTH,Color("8a9a5d"))
			for k in 4: s.tube(Vector3(xx-0.036+k*0.024,0.93,-1.66),Vector3(xx-0.037+k*0.025,0.99,-1.655),0.013,0.012,6,Shaper.CLOTH,Color("8a9a5d"))
		else:
			var ring: Array[Vector3] = []
			for k in 13: ring.append(Vector3(xx+0.035*cos(k*TAU/12.0),1.00+0.035*sin(k*TAU/12.0),-1.66))
			s.path(ring,0.0037,6,Shaper.CHROME,STEEL)
			s.box(xx-0.016,0.87,-1.674,xx+0.016,0.95,-1.664,Shaper.SATIN_STEEL,STEEL)
			s.box(xx-0.021,0.87,-1.675,xx+0.015,0.89,-1.663,Shaper.METAL,STEEL)

static func property_tool(s: Shaper,i: int) -> void:
	match i:
		0:
			# 灯泡纸盒与可辨识的螺口/磨砂罩。
			s.box(-0.19,0,-0.125,-0.015,0.22,0.125,Shaper.PLAIN,Color("d5b17b"))
			for z: float in [-0.126,0.126]:
				s.box(-0.18,0.04,z-0.001,-0.024,0.075,z+0.001,Shaper.PLAIN,Color("eee6d1"))
				s.box(-0.18,0.09,z-0.001,-0.13,0.18,z+0.001,Shaper.PAINT,Color("607e93"))
			s.lathe(Vector3(0.095,0.01,0),[[0.03,0],[0.031,0.05],[0.046,0.08],[0.058,0.13],[0.045,0.17],[0,0.19]],18,Shaper.FROST,Color("e7e8e0"))
			for j in 5:
				s.tube(Vector3(0.095,0.012+j*0.007,0),Vector3(0.095,0.017+j*0.007,0),0.032,0.032,12,Shaper.SATIN_STEEL,STEEL)
			s.box(0.02,0.0,-0.09,0.18,0.012,0.09,Shaper.PLAIN,Color("c9b286"))
		1:
			# 绝缘外壳、液晶刻度、转钮、探头与卷线，单独对应门禁检测工单。
			s.box(-0.09,0,-0.125,0.09,0.055,0.125,Shaper.PAINT,Color("d2a039"))
			s.box(-0.075,0.055,-0.11,0.075,0.071,0.11,Shaper.GLOSS,DARK)
			s.box(-0.057,0.072,-0.097,0.057,0.077,-0.025,Shaper.SCREEN,Color("a9c9a8"))
			for j in 4: s.box(-0.044+j*0.023,0.079,-0.082,-0.026+j*0.023,0.08,-0.047,Shaper.PLAIN,Color("617c69"))
			s.tube(Vector3(0,0.07,0.045),Vector3(0,0.085,0.045),0.034,0.034,14,Shaper.PAINT,Color("656d69"),true)
			for side: float in [-1,1]:
				var c := Color("b34438") if side>0 else DARK
				s.path([Vector3(side*0.047,0.04,0.125),Vector3(side*0.15,0.03,0.15),Vector3(side*0.18,0.04,-0.07),Vector3(side*0.11,0.035,-0.14)],0.006,6,Shaper.CLOTH,c)
				s.tube(Vector3(side*0.11,0.036,-0.13),Vector3(side*0.11,0.036,0.03),0.012,0.012,8,Shaper.PAINT,c)
				s.tube(Vector3(side*0.11,0.036,0.03),Vector3(side*0.11,0.036,0.07),0.004,0.001,6,Shaper.CHROME,STEEL)
		2:
			# 巡检夹板、表格、金属夹与签字笔。
			s.box(-0.15,0,-0.19,0.15,0.022,0.19,Shaper.VENEER,TIMBER)
			s.box(-0.137,0.023,-0.17,0.137,0.032,0.17,Shaper.PLAIN,Color("e9e6d9"))
			s.box(-0.072,0.031,-0.177,0.072,0.054,-0.141,Shaper.SATIN_STEEL,STEEL)
			for j in 7:
				s.box(-0.113,0.033,-0.107+j*0.035,0.112,0.035,-0.103+j*0.035,Shaper.PLAIN,Color("9ca6a1"))
			for xx: float in [-0.025,0.062]:
				s.box(xx,0.034,-0.107,xx+0.003,0.036,0.146,Shaper.PLAIN,Color("9ca6a1"))
			s.tube(Vector3(0.083,0.041,-0.07),Vector3(0.12,0.041,0.11),0.006,0.006,8,Shaper.PAINT,Color("315676"),true)

## 养护区边缘随游戏季度切换的非任务植被。只搭一套可见的合批网格。
static func seasonal_border(s: Shaper,quarter: int) -> void:
	for side: float in [-1,1]:
		for n in 5:
			var z := -2.8+n*1.35
			var x := side*(4.43+0.06*cos(n*2.4))
			var p := Vector3(x,0.036,z)
			s.ell(p,Vector3(0.18,0.014,0.29),11,5,Shaper.SOIL,Color("957c65") if quarter==3 else SOIL)
			for i in 6:
				var a := n*1.7+i*2.4
				var q := p+Vector3(cos(a)*0.08,0,sin(a)*0.12)
				if quarter==3:
					var top := q+Vector3(cos(a)*0.08,0.10+(i%3)*0.06,sin(a)*0.07)
					s.tube(q,top,0.006,0.003,5,Shaper.BARK,Color("8f7e65"))
					s.ell(top,Vector3(0.015,0.02,0.015),6,5,Shaper.PLAIN,Color("947a54"))
				else:
					var color: Color = [Color("78aa60"),Color("729849"),Color("b3914c")][quarter]
					s.leaf(q,Vector3(cos(a),0.75,sin(a)),0.14+(i%3)*0.03,0.047,s.vary(color,0.17),0.30)
					if quarter==1 and i%2==0:
						flower(s,q,Color("dfbd65") if n%2==0 else Color("c98499"),true,n*6+i)
					elif quarter==2 and i%2==0:
						s.ell(q+Vector3(0.08,0.012,0.09),Vector3(0.036,0.009,0.025),7,5,Shaper.PLAIN,Color("b27f45"))
