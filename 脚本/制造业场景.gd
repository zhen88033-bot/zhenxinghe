extends RefCounted
## 制造业第三轮纯场景美术。沿用厂房、门洞、操作点及原碰撞范围；不创建交互，不改任务或数值。
const Space := preload("res://脚本/制造业空间.gd")
const Entity := preload("res://脚本/制造业实体.gd")
const Art := preload("res://脚本/制造业美术.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const F := 0.06
const H := 7.4
const R := 7.65
const DARK := Color("343e43")
const STEEL := Color("b4bfc1")
const WHITE := Color("e8e9e3")
const WARN := Color("d7a83d")
const PROFILES := {
	"奶":{"wall":Shaper.INDUSTRIAL_PAINT,"upper":Shaper.CORRUGATED,"low":Color("d8e2e3"),"high":Color("e2e8e7"),"inside":Color("e7eeeb"),"floor":Shaper.FLOOR_TILE,"ground":Color("a4babd"),"skirt":Color("80a4b4"),"roof":"洁净","roof_color":Color("8ca6ba"),"day":Color("d3e8f5")},
	"月饼":{"wall":Shaper.BRICK,"upper":Shaper.CORRUGATED,"low":Color("b9a18b"),"high":Color("dfd1b9"),"inside":Color("eee5d6"),"floor":Shaper.FLOOR_TILE,"ground":Color("b7a995"),"skirt":Color("b3a28b"),"roof":"烘焙","roof_color":Color("a89c83"),"day":Color("fbebd6")},
	"毛衣":{"wall":Shaper.BRICK,"upper":Shaper.BRICK,"low":Color("ad8474"),"high":Color("c3a697"),"inside":Color("e8ded7"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("a69d95"),"skirt":Color("998390"),"roof":"天窗","roof_color":Color("8d7a83"),"day":Color("eee0d5")},
	"木板":{"wall":Shaper.CONCRETE,"upper":Shaper.CORRUGATED,"low":Color("b2aa9b"),"high":Color("c2b198"),"inside":Color("e5dcc9"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("a69a82"),"skirt":Color("a18969"),"roof":"坡屋","roof_color":Color("847465"),"day":Color("ffe3bc")},
	"砌块":{"wall":Shaper.CONCRETE,"upper":Shaper.CORRUGATED,"low":Color("939a98"),"high":Color("b8bfbd"),"inside":Color("cfd3cc"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("959d99"),"skirt":Color("899491"),"roof":"重工","roof_color":Color("788783"),"day":Color("e2e5e4")},
	"轴":{"wall":Shaper.BRICK,"upper":Shaper.BRICK,"low":Color("a97e68"),"high":Color("bea08d"),"inside":Color("e0ded0"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("929c92"),"skirt":Color("69887a"),"roof":"坡屋","roof_color":Color("6c7f79"),"day":Color("d8e9e4")},
	"书":{"wall":Shaper.BRICK,"upper":Shaper.CORRUGATED,"low":Color("b7aea0"),"high":Color("d0cbc0"),"inside":Color("e9e5dc"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("a2abb0"),"skirt":Color("899ba7"),"roof":"天窗","roof_color":Color("8d9298"),"day":Color("f7e8d3")},
	"药板":{"wall":Shaper.INDUSTRIAL_PAINT,"upper":Shaper.INDUSTRIAL_PAINT,"low":Color("dce8e5"),"high":Color("e5eeec"),"inside":Color("e6f0e9"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("a2c0bb"),"skirt":Color("80b1a5"),"roof":"洁净","roof_color":Color("9bb8b0"),"day":Color("d5edf5")},
	"电路板":{"wall":Shaper.INDUSTRIAL_PAINT,"upper":Shaper.CORRUGATED,"low":Color("bdcad8"),"high":Color("d1dbe4"),"inside":Color("dce5ed"),"floor":Shaper.INDUSTRIAL_FLOOR,"ground":Color("92a8b8"),"skirt":Color("8297b3"),"roof":"洁净","roof_color":Color("829cc0"),"day":Color("d1e5fd")}
}
static func profile(make: String) -> Dictionary:
	return PROFILES.get(make,PROFILES["奶"])

static func _b(s: Shaper, p: Vector3, dim: Vector3, mat: int, c: Color) -> void:
	Art.b(s,p,dim,mat,c)

static func _tube(s: Shaper, a: Vector3, b: Vector3, r: float, c: Color=STEEL) -> void:
	Art.tube(s,a,b,r,c)

# 斜板实际三维几何：沿用原屋面碰撞，新增屋面轮廓只用于外部造型。
static func _slab(s: Shaper, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, mat := Shaper.CORRUGATED) -> void:
	var off := Vector3(0,0.13,0)
	s.hexa([a-off,b-off,c-off,d-off,a,b,c,d],mat,col)

static func roof(s: Shaper, make: String, tint: Color) -> void:
	var d := profile(make)
	var c: Color = d.roof_color
	match d.roof:
		"坡屋":
			var ridge := 9.3 if make=="轴" else 8.95
			_slab(s,Vector3(-22.25,R+0.04,-49.95),Vector3(22.25,R+0.04,-49.95),Vector3(22.25,ridge,-35),Vector3(-22.25,ridge,-35),c)
			_slab(s,Vector3(-22.25,ridge,-35),Vector3(22.25,ridge,-35),Vector3(22.25,R+0.04,-20.05),Vector3(-22.25,R+0.04,-20.05),c)
			for x: float in [-22.16,22.16]:
				for q in [[-49.95,-35.0,R+0.04,ridge],[-35.0,-20.05,ridge,R+0.04]]:
					s.hexa([Vector3(x-0.07,R,q[0]),Vector3(x+0.07,R,q[0]),Vector3(x+0.07,R,q[1]),Vector3(x-0.07,R,q[1]),Vector3(x-0.07,q[2],q[0]),Vector3(x+0.07,q[2],q[0]),Vector3(x+0.07,q[3],q[1]),Vector3(x-0.07,q[3],q[1])],d.upper,d.high)
			_tube(s,Vector3(-22.4,ridge,-35),Vector3(22.4,ridge,-35),0.12,c.darkened(0.2))
			for i in 32:
				var x := -21.65+i*1.38
				_tube(s,Vector3(x,R+0.08,-49.9),Vector3(x,ridge+0.04,-35),0.032,c.darkened(0.12))
				_tube(s,Vector3(x,ridge+0.04,-35),Vector3(x,R+0.08,-20.1),0.032,c.darkened(0.12))
			for k in 4: _vent(s,Vector3(-16+k*10.7,ridge+0.02,-35),0.54,0.88,c)
		"天窗":
			# 北向高窗式锯齿监视屋顶，坡面和立窗体块分明。
			for i in 5:
				var x := -20.9+i*8.4
				var hi := 9.35 if make=="毛衣" else 8.93
				var x1 := x+6.15
				s.hexa([Vector3(x,R,-48.7),Vector3(x1,R,-48.7),Vector3(x1,R,-21.3),Vector3(x,R,-21.3),Vector3(x,R+0.03,-48.7),Vector3(x1,hi,-48.7),Vector3(x1,hi,-21.3),Vector3(x,R+0.03,-21.3)],Shaper.CORRUGATED,c)
				_b(s,Vector3(x1+0.035,(R+hi)/2,-35),Vector3(0.074,hi-R-0.15,26.96),Shaper.FROST,Color("c4d5d9"))
				for k in 14:
					_b(s,Vector3(x1+0.084,(R+hi)/2,-48.3+k*2.04),Vector3(0.05,hi-R,0.06),Shaper.METAL,DARK)
				for y: float in [R+0.04,hi-0.03]:
					_b(s,Vector3(x1+0.08,y,-35),Vector3(0.07,0.09,27.4),Shaper.METAL,STEEL)
				_tube(s,Vector3(x1,hi,-48.8),Vector3(x1,hi,-21.2),0.075,c.darkened(0.22))
		"重工":
			for i in 3:
				var x := -13.5+i*13.5
				_b(s,Vector3(x,R+0.53,-38.4),Vector3(7.3,1.05,7.6),Shaper.CORRUGATED,c)
				_slab(s,Vector3(x-3.8,R+1.10,-42.45),Vector3(x+3.8,R+1.10,-42.45),Vector3(x+3.8,R+1.48,-34.55),Vector3(x-3.8,R+1.48,-34.55),c.darkened(0.1))
				for z: float in [-40.8,-36.8]: _vent(s,Vector3(x,R+1.42,z),0.57,1.18,c)
			for k in 5:
				_b(s,Vector3(-18+k*8.7,R+0.09,-27),Vector3(1.75,0.18,6.8),Shaper.FROST,Color("c8d1ce"))
		"烘焙":
			for i in 3:
				var x := -15+i*14.5
				_b(s,Vector3(x,R+0.72,-43.5),Vector3(3.1,1.42,3.4),Shaper.INDUSTRIAL_STEEL,STEEL)
				for j in 2: _vent(s,Vector3(x-0.7+j*1.4,R+1.43,-43.5),0.48,1.62,c)
				_b(s,Vector3(x,R+0.25,-33.5),Vector3(6.2,0.48,7.1),Shaper.FROST,Color("e6d9be"))
			_b(s,Vector3(0,R+0.47,-27.1),Vector3(25.5,0.94,1.2),Shaper.INDUSTRIAL_STEEL,STEEL)
		_:
			# 乳品、制药和电子厂的洁净型平屋顶、成组的空调/送风箱与采光带。
			for i in 3:
				var x := -14.5+i*14.5
				_b(s,Vector3(x,R+0.69,-44.25),Vector3(5.1,1.36,4.0),Shaper.INDUSTRIAL_PAINT,c.lightened(0.36))
				for k in 3:
					_b(s,Vector3(x-1.58+k*1.58,R+1.4,-44.25),Vector3(1.25,0.12,2.55),Shaper.METAL,DARK)
					for n in 9: _b(s,Vector3(x-1.58+k*1.58-0.51+n*0.127,R+1.47,-44.25),Vector3(0.042,0.035,2.45),Shaper.INDUSTRIAL_STEEL,STEEL)
				for j in 2:
					_b(s,Vector3(x-1.15+j*2.3,R+0.7,-42.18),Vector3(2.05,1.04,0.12),Shaper.INDUSTRIAL_STEEL,STEEL)
					for n in 8: _b(s,Vector3(x-1.15+j*2.3,R+0.37+n*0.09,-42.1),Vector3(1.83,0.03,0.045),Shaper.METAL,DARK)
				_b(s,Vector3(x,R+0.16,-33),Vector3(3.9,0.31,13.6),Shaper.FROST,Color("d7e8ee"))
				for zz: float in [-39.7,-26.3]: _b(s,Vector3(x,R+0.32,zz),Vector3(4.0,0.075,0.13),Shaper.INDUSTRIAL_STEEL,STEEL)
			_b(s,Vector3(0,R+0.43,-41.2),Vector3(34,0.84,0.9),Shaper.INDUSTRIAL_STEEL,STEEL)
			for x: float in [-14.5,0,14.5]: _b(s,Vector3(x,R+0.43,-42.65),Vector3(0.9,0.8,2.0),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 实际檐沟、屋顶检修边框、雨落管，保持建筑入口和窗洞。
	for z: float in [-50.18,-19.82]:
		_b(s,Vector3(0,R-0.12,z),Vector3(44.5,0.14,0.22),Shaper.METAL,DARK)
		for x: float in [-21.95,21.95]:
			s.path([Vector3(x,R-0.15,z),Vector3(x,R-0.15,z+(0.14 if z>-35 else -0.14)),Vector3(x,0.45,z+(0.14 if z>-35 else -0.14))],0.07,10,Shaper.METAL,STEEL)

static func _vent(s: Shaper, at: Vector3, rad: float, tall: float, c: Color) -> void:
	s.lathe(at,[[rad*0.85,0],[rad,0.15],[rad*0.72,tall*0.55],[rad*1.10,tall*0.70],[rad*0.82,tall*0.87],[0,tall]],20,Shaper.INDUSTRIAL_STEEL,STEEL)
	for k in 7:
		var a := k*TAU/7
		_tube(s,at+Vector3(cos(a)*rad*0.77,0.2,sin(a)*rad*0.77),at+Vector3(cos(a)*rad*0.77,tall*0.55,sin(a)*rad*0.77),0.025,c.darkened(0.15))

static func facade(s: Shaper, p: Dictionary) -> void:
	_yard_ground(s,p)
	Space.facade(s,p,profile(p.make))
	var d := profile(p.make)
	var tint: Color = p.tint
	# 基座按门洞切断；墙面竖向接缝在窗与门之间，保留原厂房撞墙和进出关系。
	for q in [[-21.9,-3.2],[-0.8,12.0],[13.3,21.9]]:
		_b(s,Vector3((q[0]+q[1])*0.5,F+0.18,-19.72),Vector3(q[1]-q[0],0.35,0.15),Shaper.CONCRETE,d.low.darkened(0.18))
	for z: float in [-47.5,-42.5,-37.5,-32.5,-27.5,-22.5]:
		if z<-44 or z>-40:
			_b(s,Vector3(22.19,F+0.16,z),Vector3(0.11,0.3,4.62),Shaper.CONCRETE,d.low.darkened(0.15))
		_b(s,Vector3(-22.19,F+0.16,z),Vector3(0.11,0.3,4.62),Shaper.CONCRETE,d.low.darkened(0.15))
	# 现代面板厂与砖墙厂的立面分缝不同，不用同一套颜色糊满整面墙。
	for k in 9:
		var x := -20.6+k*4.7
		_b(s,Vector3(x+1.5,4.39,-19.69),Vector3(3.28,0.14,0.14),Shaper.INDUSTRIAL_STEEL,STEEL)
		_b(s,Vector3(x+1.5,6.26,-19.70),Vector3(3.28,0.17,0.15),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.30))
		if p.make in ["奶","药板","电路板"]:
			_b(s,Vector3(x-0.35,5.34,-19.75),Vector3(0.07,2.18,0.05),Shaper.METAL,d.low.darkened(0.15))
		else:
			_b(s,Vector3(x-0.25,5.34,-19.72),Vector3(0.18,2.22,0.10),d.wall,d.low.darkened(0.15))
	# 侧墙设备只贴合既有墙面；实体车棚及原货车路线不移动。
	for z: float in [-25.2,-28.5]:
		_b(s,Vector3(22.25,2.65,z),Vector3(0.19,1.1,1.77),Shaper.INDUSTRIAL_STEEL,STEEL)
		_b(s,Vector3(22.365,2.65,z),Vector3(0.04,0.88,1.52),Shaper.METAL,DARK)
		for i in 9: _b(s,Vector3(22.40,2.24+i*0.105,z),Vector3(0.045,0.035,1.44),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 新的装饰挡雨边与原周转棚的金属立柱合在一起，没有增加地面碰撞。
	_b(s,Vector3(27.8,2.84,-19.52),Vector3(4.84,0.11,0.15),Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [25.62,29.98]:
		_tube(s,Vector3(x,2.72,-19.80),Vector3(x,2.1,-20.42),0.04,tint.darkened(0.22))
		_tube(s,Vector3(x,2.73,-24.4),Vector3(x,2.1,-23.78),0.04,tint.darkened(0.22))
	# 小型职工门厅细部：灯壳、框和雨棚面板都位于原门上方。
	for x: float in [-3.45,-0.55]:
		_b(s,Vector3(x,2.94,-19.68),Vector3(0.31,0.19,0.14),Shaper.INDUSTRIAL_PAINT,DARK)
		Parts.lit(s,x-0.11,2.83,-19.74,x+0.11,2.86,-19.52,Color("ffe9c8"),1.15)
	_b(s,Vector3(-2.0,3.16,-17.52),Vector3(4.90,0.14,0.16),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.15))

static func interior(s: Shaper, p: Dictionary) -> void:
	var make: String = p.make
	var tint: Color = p.tint
	var d := profile(make)
	var skirt: Color = d.skirt
	# 统一的房型不等于统一的内壁材质。低墙裙、门洞包边与壁挂管线全部贴墙。
	_b(s,Vector3(-21.80,0.73,-38.1),Vector3(0.09,1.22,23.2),Shaper.WALL_TILE if make in ["奶","药板","月饼","电路板"] else Shaper.INDUSTRIAL_PAINT,skirt)
	_b(s,Vector3(-6.9,0.73,-49.81),Vector3(29.55,1.22,0.10),Shaper.WALL_TILE if make in ["奶","药板","月饼","电路板"] else Shaper.INDUSTRIAL_PAINT,skirt)
	for x: float in [-21.76,7.56]:
		_b(s,Vector3(x,1.38,-38.15),Vector3(0.08,0.08,22.9),Shaper.INDUSTRIAL_STEEL,STEEL)
	_b(s,Vector3(-6.9,1.38,-49.72),Vector3(29.5,0.08,0.08),Shaper.INDUSTRIAL_STEEL,STEEL)
	for k in 11:
		var z := -48.7+k*2.16
		_b(s,Vector3(-21.745,0.77,z),Vector3(0.025,1.07,0.035),Shaper.METAL,skirt.darkened(0.22))
		# 不凹陷、不挡路的实景地面排水篦。
		if k%2==0:
			for j in 6: _b(s,Vector3(-21.15,F+0.024,z-0.16+j*0.055),Vector3(0.25,0.012,0.029),Shaper.METAL,DARK)
	# 墙边电缆/阀箱有铰链、门缝、立管，不加交互或碰撞。
	for z: float in [-29.0,-35.3,-44.8]:
		_b(s,Vector3(-21.65,2.08,z),Vector3(0.22,0.78,0.72),Shaper.INDUSTRIAL_PAINT,d.inside.darkened(0.18))
		_b(s,Vector3(-21.518,2.08,z),Vector3(0.035,0.66,0.59),Shaper.INDUSTRIAL_STEEL,STEEL)
		_b(s,Vector3(-21.49,2.08,z+0.19),Vector3(0.07,0.18,0.035),Shaper.METAL,DARK)
		_tube(s,Vector3(-21.67,2.5,z),Vector3(-21.67,4.5,z),0.035)
		for h: float in [1.8,2.37]: _b(s,Vector3(-21.48,h,z-0.22),Vector3(0.035,0.10,0.055),Shaper.METAL,DARK)
	# 工作线旁目的明确的可视标记；制造区中央保留完整通行净空。
	for k in 15:
		var x := -18.5+k*1.58
		_b(s,Vector3(x,F+0.022,-32.05),Vector3(0.57,0.012,0.11),Shaper.INDUSTRIAL_PAINT,Color("e3e6de"))
		if make in ["木板","砌块","轴"]:
			_b(s,Vector3(x+0.16,F+0.024,-33.0),Vector3(0.32,0.006,0.025),Shaper.PLAIN,d.ground.darkened(0.25))
	# 上方设备分区：不同生产行业使用不同管道与吊装轮廓。
	match make:
		"奶","药板":
			for z: float in [-38.4,-45.7]:
				_tube(s,Vector3(-21.25,5.68,z),Vector3(7.3,5.68,z),0.19,STEEL)
				_tube(s,Vector3(-21.25,5.34,z),Vector3(7.3,5.34,z),0.095,tint.lightened(0.16))
				for x: float in [-19,-13,-7,-1,5]:
					_tube(s,Vector3(x,5.91,z),Vector3(x,6.94,z),0.022,DARK)
			s.path([Vector3(-21.25,5.68,-38.4),Vector3(-20.7,5.68,-38.4),Vector3(-20.7,4.85,-38.4),Vector3(-20.7,4.85,-31)],0.13,12,Shaper.CHROME,STEEL)
			if make=="药板":
				for x: float in [-19,-11,-3,12,18]:
					_b(s,Vector3(x,6.97,-38.7),Vector3(4.6,0.10,15.2),Shaper.INDUSTRIAL_PAINT,Color("e6efeb"))
		"月饼","木板":
			for z: float in [-39.0,-45.5]:
				_b(s,Vector3(-6.6,5.9,z),Vector3(27.8,0.55,0.7),Shaper.INDUSTRIAL_STEEL,STEEL)
				for i in 9:
					var x := -19.5+i*3.2
					_b(s,Vector3(x,5.88,z),Vector3(0.09,0.67,0.78),Shaper.METAL,DARK)
					_tube(s,Vector3(x,6.22,z),Vector3(x,7.0,z),0.03)
			var dc := Color("bc814a") if make=="木板" else STEEL
			s.path([Vector3(-17,5.89,-45.5),Vector3(-17,5.12,-45.5),Vector3(-12,5.12,-45.5),Vector3(-12,4.63,-47.2)],0.21,14,Shaper.METAL,dc)
		"毛衣","书","电路板":
			for z: float in [-36.4,-44.5]:
				_b(s,Vector3(-6.75,6.03,z),Vector3(28.75,0.17,0.66),Shaper.METAL,DARK)
				for i in 18:
					var x := -20.4+i*1.55
					_b(s,Vector3(x,5.94,z),Vector3(0.07,0.08,0.63),Shaper.INDUSTRIAL_STEEL,STEEL)
					_tube(s,Vector3(x,6.16,z-0.23),Vector3(x,6.93,z-0.23),0.018)
				for i in 3:
					_tube(s,Vector3(-20.9,6.14,z-0.19+i*0.18),Vector3(7.6,6.14,z-0.19+i*0.18),0.031,[tint,Color("d0a44c"),Color("839ba7")][i])
			if make=="电路板":
				for x: float in [-18,-10,-2,12,18]:
					_b(s,Vector3(x,6.98,-38.6),Vector3(4.1,0.10,17.5),Shaper.INDUSTRIAL_PAINT,Color("e1e6eb"))
		"砌块","轴":
			for z: float in [-27.45,-49.0]:
				_b(s,Vector3(-6.6,5.65,z),Vector3(28.7,0.35,0.43),Shaper.INDUSTRIAL_PAINT,WARN if make=="轴" else Color("6c7c7d"))
				for i in 10:
					var x := -20.5+i*3.15
					_b(s,Vector3(x,5.65,z+0.25),Vector3(0.30,0.26,0.05),Shaper.INDUSTRIAL_PAINT,DARK)
			for x: float in [-18,-10,-2,12,18]:
				_tube(s,Vector3(x,6.86,-47.9),Vector3(x,5.8,-43.1),0.05,STEEL)
	# 北面墙脚、楼架下的实物背景，靠背布置而非塞进叉车车道。
	_fit_out(s,tint)
	_machine_skin(s,make,tint)
	_rear_station(s,p)
	_warehouse_detail(s,p)
	Entity.stations(s,make,tint)
	Entity.main_machine(s,make,tint)
	Entity.shelf_goods(s,make,tint)
	Space.zones(s,make,d)
	Space.processing(s,make,tint)
	Space.storage(s,make,tint)

static func _machine_skin(s: Shaper, make: String, tint: Color) -> void:
	# 主机上半部的实际罩壳、铆钉、视窗和检修栅；不盖表盘、按钮或下方四个交互嘴。
	var z := -30.03
	for x: float in [-14.05,-10.72]:
		for y: float in [2.04,2.71]: _b(s,Vector3(x,y,z),Vector3(0.055,0.055,0.025),Shaper.CHROME,STEEL)
	match make:
		"奶","药板":
			for i in 3:
				var x := -13.55+i*1.15
				_b(s,Vector3(x,2.36,z),Vector3(0.88,0.34,0.05),Shaper.INDUSTRIAL_STEEL,STEEL)
				_b(s,Vector3(x,2.36,z+0.032),Vector3(0.75,0.25,0.015),Shaper.FROST,Color("b2cdd1"))
			for x: float in [-14.45,-10.32]:
				s.path([Vector3(x,2.10,-31.5),Vector3(x,3.05,-31.5),Vector3(x,3.05,-31.03)],0.045,10,Shaper.CHROME,STEEL)
		"月饼":
			for i in 3:
				var x := -13.55+i*1.15
				_b(s,Vector3(x,2.38,z),Vector3(0.88,0.42,0.045),Shaper.INDUSTRIAL_STEEL,DARK)
				_b(s,Vector3(x,2.38,z+0.033),Vector3(0.64,0.27,0.013),Shaper.GLOSS,Color("794f36"))
				for q in [-0.24,0.24]: _tube(s,Vector3(x+q,2.18,z+0.06),Vector3(x+q,2.57,z+0.06),0.018,STEEL)
		"毛衣":
			for i in 7:
				var x := -14.05+i*0.53
				s.lathe(Vector3(x,2.80,-31.41),[[0.13,0],[0.10,0.30],[0.05,0.33],[0,0.33]],16,Shaper.WOOL,[tint,Color("dcd1b5"),Color("81969c")][i%3])
			for i in 7: _b(s,Vector3(-14.05+i*0.53,2.35,z),Vector3(0.37,0.28,0.04),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.32))
		"木板":
			_b(s,Vector3(-12.4,2.36,z),Vector3(3.3,0.42,0.08),Shaper.INDUSTRIAL_PAINT,WARN)
			for i in 11: _b(s,Vector3(-13.9+i*0.30,2.36,z+0.052),Vector3(0.12,0.30,0.022),Shaper.METAL,DARK)
			s.path([Vector3(-12.4,2.85,-31.3),Vector3(-12.4,3.75,-31.3),Vector3(-10.8,3.75,-31.3)],0.17,12,Shaper.METAL,Color("ac906e"))
		"砌块":
			for x: float in [-13.95,-13.05,-12.15,-11.25]:
				_b(s,Vector3(x,2.35,z),Vector3(0.14,0.47,0.14),Shaper.METAL,tint.darkened(0.3))
				for y: float in [2.16,2.55]: _b(s,Vector3(x,y,z+0.08),Vector3(0.07,0.065,0.023),Shaper.CHROME,STEEL)
			_b(s,Vector3(-12.4,2.70,z),Vector3(3.37,0.10,0.10),Shaper.METAL,DARK)
		"轴":
			_b(s,Vector3(-12.4,2.37,z),Vector3(3.35,0.43,0.09),Shaper.INDUSTRIAL_PAINT,DARK)
			for x: float in [-13.6,-12.4,-11.2]:
				_b(s,Vector3(x,2.37,z+0.055),Vector3(0.86,0.31,0.02),Shaper.METAL,tint.lightened(0.28))
				for q: float in [-0.26,0.26]: _b(s,Vector3(x+q,2.37,z+0.072),Vector3(0.025,0.24,0.012),Shaper.METAL,DARK)
		"书":
			for i in 4:
				var x := -13.78+i*0.89
				var c: Color = [Color("42a5bd"),Color("b44d79"),Color("ddc252"),DARK][i]
				_b(s,Vector3(x,2.36,z),Vector3(0.72,0.32,0.05),Shaper.INDUSTRIAL_PAINT,c)
				_tube(s,Vector3(x-0.28,2.70,z-0.16),Vector3(x+0.28,2.70,z-0.16),0.065,STEEL)
		"电路板":
			for i in 3:
				var x := -13.56+i*1.15
				_b(s,Vector3(x,2.37,z),Vector3(0.93,0.42,0.05),Shaper.INDUSTRIAL_STEEL,STEEL)
				_b(s,Vector3(x,2.38,z+0.035),Vector3(0.79,0.30,0.012),Shaper.SCREEN,Color("466b85"))
				for k in 3: _b(s,Vector3(x-0.28+k*0.28,2.13,z+0.04),Vector3(0.095,0.04,0.026),Shaper.GLOSS,[Color("64ad7b"),Color("d8b350"),Color("8da8c7")][k])
	# 背墙上靠原大件的挂板/物料轮廓；远处不再只有空白横纹。
	if make in ["木板","毛衣","书","轴","电路板"]:
		for k in 5:
			var x := 0.5+k*1.36
			var c: Color = tint.lightened(0.3 if k%2 else 0.12)
			_b(s,Vector3(x,3.22,-49.72),Vector3(1.14,0.74,0.10),Shaper.INDUSTRIAL_PAINT,c)
			if make=="木板":
				for i in 4: _b(s,Vector3(x-0.42+i*0.28,3.22,-49.65),Vector3(0.22,0.60,0.055),Shaper.WOOD,Color("b78e5f").darkened(i*0.12))
			elif make=="毛衣":
				for i in 3: _b(s,Vector3(x-0.32+i*0.32,3.22,-49.63),Vector3(0.27,0.58,0.04),Shaper.WOOL,[Color("a56858"),Color("dfd4be"),Color("7994a2")][i])
			elif make=="轴":
				for i in 4: _tube(s,Vector3(x-0.39+i*0.26,3.0,-49.63),Vector3(x-0.39+i*0.26,3.45,-49.63),0.035,STEEL)
			else:
				for i in 4: _b(s,Vector3(x-0.39+i*0.26,3.22,-49.64),Vector3(0.18,0.48,0.05),Shaper.PLAIN,c.darkened(i*0.08))

static func _warehouse_detail(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	for z: float in [-49.7,-28.0]:
		for i in 4:
			var x := 10.25+i*2.82
			_b(s,Vector3(x,3.88,z+0.55),Vector3(2.36,0.38,0.08),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.25))
			_b(s,Vector3(x,3.88,z+0.55),Vector3(2.41,0.43,0.055),Shaper.METAL,DARK)
			# 原货架的立柱上安全护脚、货位条，货叉路线保持原样。
			_b(s,Vector3(x-1.12,0.42,z+0.04),Vector3(0.17,0.65,0.14),Shaper.INDUSTRIAL_PAINT,WARN)
	# 装车口上方的安全门楣、卷帘导轨细部，不进入开口。
	for z: float in [-44.22,-39.78]:
		_b(s,Vector3(21.73,1.73,z),Vector3(0.20,3.28,0.16),Shaper.INDUSTRIAL_STEEL,STEEL)
	_b(s,Vector3(21.73,3.45,-42.0),Vector3(0.21,0.20,4.50),Shaper.INDUSTRIAL_PAINT,tint)
	for k in 7: _b(s,Vector3(21.60,3.45,-44.0+k*0.63),Vector3(0.035,0.14,0.32),Shaper.INDUSTRIAL_PAINT,WARN)

## C11 月下老街的纯装饰：榫卯梁、织物案垫、墙面木饰及灯罩。
static func craft(s: Shaper) -> void:
	var wood := Color("725039")
	var dark := Color("483226")
	var red := Color("8f3e32")
	var gold := Color("c99a58")
	# 原入口四柱不变，新增雕花边框、水平檐牙和压条，门洞不加碰撞。
	for x: float in [-5.07,-2.07,2.07,5.07]:
		_b(s,Vector3(x,3.25,5.22),Vector3(0.42,0.18,0.27),Shaper.WOOD,dark)
		_b(s,Vector3(x,0.28,5.16),Vector3(0.42,0.23,0.40),Shaper.CONCRETE,Color("8c8174"))
	for x in 18:
		_b(s,Vector3(-5.14+x*0.60,3.12,5.24),Vector3(0.29,0.12,0.20),Shaper.WOOD,red)
	_b(s,Vector3(0,4.23,5.22),Vector3(10.68,0.14,0.35),Shaper.WOOD,dark)
	_b(s,Vector3(0,3.36,5.27),Vector3(6.65,0.08,0.10),Shaper.WOOD,gold)
	# 大厅走道地毯真正跟随原地面，没有抬高碰撞面。
	_b(s,Vector3(0,0.12,1.96),Vector3(3.6,0.014,4.1),Shaper.RUG,Color("875347"))
	for x: float in [-1.69,1.69]:
		_b(s,Vector3(x,0.13,1.96),Vector3(0.15,0.01,3.94),Shaper.RUG,gold)
	for z: float in [0.05,3.87]:
		_b(s,Vector3(0,0.13,z),Vector3(3.38,0.01,0.15),Shaper.RUG,gold)
	for k in 7:
		var z := 0.34+k*0.53
		for x: float in [-0.7,0.7]:
			_b(s,Vector3(x,0.133,z),Vector3(0.36,0.007,0.13),Shaper.RUG,Color("b89467"))
	# 梁下纹饰及屋架斜撑，全部高于2.7米；三张案子的可达性不变。
	for z: float in [-4.8,-1.5,1.8,4.1]:
		for x: float in [-4.92,4.92]:
			_tube(s,Vector3(x,2.78,z),Vector3(x*0.86,3.09,z),0.075,wood)
		for x in 12: _b(s,Vector3(-4.95+x*0.9,2.98,z+0.13),Vector3(0.20,0.10,0.13),Shaper.WOOD,gold.darkened(0.22))
	# 灯笼内的暖光玻璃与壳，真实灯源由手作坊原有灯控制。
	for x: float in [-3.4,0,3.4]:
		_tube(s,Vector3(x,3.18,-2.75),Vector3(x,2.86,-2.75),0.014,DARK)
		s.lathe(Vector3(x,2.63,-2.75),[[0.31,0],[0.27,0.08],[0.16,0.21],[0.07,0.24]],20,Shaper.WOOD,wood)
		Parts.lit(s,x-0.19,2.61,-2.94,x+0.19,2.64,-2.56,Color("ffdca4"),1.35)
	# 古朴的背墙挂板边框，使各工作案子不像一排裸箱。
	for x: float in [-3.4,0,3.4]:
		for ax: float in [-1.19,1.19]: _b(s,Vector3(x+ax,1.82,-5.74),Vector3(0.09,0.99,0.08),Shaper.WOOD,dark)
		for yy: float in [1.31,2.31]: _b(s,Vector3(x,yy,-5.74),Vector3(2.46,0.09,0.08),Shaper.WOOD,dark)
	Space.craft(s)

## 厂院空地的材料分区与车棚环境。只在原有车道上贴地画线，不新增路口/车辆/交互。
static func _yard_ground(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	# 真正的行人铺装与装卸地坪材质区分，原碰撞底板仍由厂房负责。
	s.box(-5.9,F+0.007,-17.1,-4.05,F+0.014,-1.3,Shaper.PAVE,Color("a5a5a1"))
	s.box(23.0,F+0.007,-49.6,39.1,F+0.014,-35.0,Shaper.CONCRETE,Color("848d8f"))
	for i in 8:
		var z := -34.45-i*1.88
		_b(s,Vector3(39.15,F+0.024,z),Vector3(0.14,0.015,0.90),Shaper.INDUSTRIAL_PAINT,WARN)
	for j in 10:
		var x := -4.8+j*0.96
		_b(s,Vector3(x,F+0.023,-17.0),Vector3(0.60,0.013,1.55),Shaper.INDUSTRIAL_PAINT,Color("eeece1"))
	# 职工车棚地面停车轮廓和原有墙角附近的小型物料箱。
	for i in 5:
		var x := -24.5+i*2.25
		_b(s,Vector3(x,F+0.02,-10.0),Vector3(0.08,0.017,3.8),Shaper.INDUSTRIAL_PAINT,Color("dedfd7"))
	_b(s,Vector3(-19.95,F+0.02,-11.86),Vector3(9.25,0.016,0.09),Shaper.INDUSTRIAL_PAINT,Color("dedfd7"))
	_b(s,Vector3(-19.95,F+0.02,-8.13),Vector3(9.25,0.016,0.09),Shaper.INDUSTRIAL_PAINT,Color("dedfd7"))
	# 新增的是门口边缘低矮绿化与垃圾收纳组，保留大门净空。
	for x: float in [-12.4,-8.7]:
		_b(s,Vector3(x,F+0.25,-18.2),Vector3(2.5,0.50,0.75),Shaper.CONCRETE,Color("9d9e92"))
		s.col(x-1.24,F,-18.58,x+1.24,F+0.5,-17.82)
		_b(s,Vector3(x,F+0.49,-18.2),Vector3(2.29,0.028,0.60),Shaper.SOIL,Color("817056"))
		if p.make in ["砌块","轴"]:
			for k in 5:
				s.ell(Vector3(x-0.89+k*0.44,F+0.57,-18.20),Vector3(0.19,0.16,0.20),8,5,Shaper.LEAF,Color("7a8862"))
		else:
			for k in 5:
				s.ell(Vector3(x-0.9+k*0.45,F+0.76,-18.2),Vector3(0.24,0.28+0.05*(k%2),0.29),10,6,Shaper.LEAF,Color("678859").lightened(0.04*(k%3)))
	# 车棚就地添加细支撑和反光条，高度远离行人净空。
	for k in 5:
		var x := -25+k*2.4
		_b(s,Vector3(x+0.03,0.45,-14.09),Vector3(0.13,0.63,0.13),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.15))
		_b(s,Vector3(x+0.03,0.60,-14.0),Vector3(0.14,0.14,0.035),Shaper.INDUSTRIAL_PAINT,WARN)
		_tube(s,Vector3(x,2.09,-14.09),Vector3(x+0.45,2.30,-14.09),0.025,DARK)

## 新增西北角纯装饰设备：每家形体不同；尺寸限制在原有无工作点的墙角。
static func _rear_station(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	s.at(-20.26,F,-47.98)
	_b(s,Vector3(0,0.12,0),Vector3(2.12,0.24,2.35),Shaper.INDUSTRIAL_PAINT,DARK)
	# 统一底座上各自造型，机台和可玩合装/抽检工位保持原位置。
	match p.make:
		"奶":
			for xx: float in [-0.48,0.48]:
				s.lathe(Vector3(xx,0.28,0),[[0.26,0],[0.37,0.22],[0.37,1.27],[0.29,1.46],[0.10,1.55],[0.10,1.65],[0,1.65]],22,Shaper.INDUSTRIAL_STEEL,STEEL)
				for y: float in [0.65,1.38]: s.lathe(Vector3(xx,y,0),[[0.38,0],[0.38,0.04]],22,Shaper.CHROME,STEEL)
				_tube(s,Vector3(xx,0.70,0.35),Vector3(xx,0.70,0.82),0.055,STEEL)
			s.path([Vector3(-0.48,1.93,0),Vector3(-0.48,2.15,0),Vector3(0.48,2.15,0),Vector3(0.48,1.93,0)],0.075,12,Shaper.CHROME,STEEL)
			_b(s,Vector3(0,0.59,0.86),Vector3(1.7,0.42,0.24),Shaper.INDUSTRIAL_PAINT,tint)
		"月饼":
			_b(s,Vector3(0,0.60,0),Vector3(1.89,0.72,1.88),Shaper.INDUSTRIAL_STEEL,STEEL)
			s.lathe(Vector3(0,0.96,0.05),[[0.34,0],[0.60,0.20],[0.73,0.55],[0.73,0.60],[0.66,0.60]],26,Shaper.INDUSTRIAL_STEEL,STEEL)
			_b(s,Vector3(0,1.72,-0.56),Vector3(1.54,0.34,0.61),Shaper.INDUSTRIAL_PAINT,tint)
			for x: float in [-0.67,0.67]: _tube(s,Vector3(x,0.96,-0.55),Vector3(x,1.72,-0.55),0.07)
			for i in 4: _b(s,Vector3(-0.6+i*0.4,0.59,0.95),Vector3(0.27,0.17,0.04),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.2))
		"毛衣":
			for x: float in [-0.99,0.99]:
				for z: float in [-1.06,1.06]: _b(s,Vector3(x,1.37,z),Vector3(0.10,2.74,0.10),Shaper.METAL,DARK)
			for y: float in [0.39,1.17,1.95]:
				_b(s,Vector3(0,y,0),Vector3(1.98,0.08,2.06),Shaper.METAL,STEEL)
				for i in 4:
					for j in 2:
						var c: Color = [Color("b7796f"),Color("dcd2bc"),Color("708d9d"),Color("bca680")][(i+j+int(y))%4]
						s.lathe(Vector3(-0.73+i*0.49,y+0.05,-0.53+j*1.05),[[0.18,0],[0.21,0.06],[0.15,0.45],[0.06,0.49],[0,0.49]],14,Shaper.WOOL,c)
		"木板":
			for k in 8:
				_b(s,Vector3(0,0.31+k*0.095,-0.34),Vector3(1.89,0.076,1.38),Shaper.PLANK,Color("c19a66").darkened(k*0.03))
			_b(s,Vector3(0,1.58,-0.88),Vector3(1.92,1.25,0.22),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.18))
			for i in 5:
				_tube(s,Vector3(-0.77+i*0.38,1.12,-0.75),Vector3(-0.77+i*0.38,2.0,-0.75),0.036,STEEL)
		"砌块":
			for i in 3:
				for j in 4:
					_b(s,Vector3(-0.63+i*0.63,0.38+j*0.31,-0.10),Vector3(0.55,0.28,1.86),Shaper.CONCRETE,Color("9ea6a2").darkened(j*0.045))
					_b(s,Vector3(-0.63+i*0.63,0.38+j*0.31,0.86),Vector3(0.28,0.13,0.025),Shaper.PLAIN,DARK)
			for x: float in [-0.92,0.92]: _b(s,Vector3(x,1.62,-0.1),Vector3(0.08,0.10,2.0),Shaper.INDUSTRIAL_PAINT,WARN)
		"轴":
			_b(s,Vector3(-0.57,1.17,-0.08),Vector3(0.91,2.1,2.06),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.15))
			for i in 5:
				_b(s,Vector3(-0.06,0.49+i*0.31,-0.08),Vector3(0.08,0.26,1.91),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.12))
				_tube(s,Vector3(0.015,0.49+i*0.31,-0.41),Vector3(0.015,0.49+i*0.31,0.24),0.031,STEEL)
			for k in 5: _tube(s,Vector3(0.52,0.44+k*0.28,-0.86),Vector3(0.52,0.44+k*0.28,0.86),0.1,STEEL)
		"书":
			for x: float in [-0.95,0.95]:
				_b(s,Vector3(x,1.35,0),Vector3(0.13,2.6,2.08),Shaper.INDUSTRIAL_PAINT,tint)
			for y: float in [0.53,1.23,1.93]:
				_b(s,Vector3(0,y-0.27,0),Vector3(1.83,0.08,2.0),Shaper.METAL,DARK)
				for x: float in [-0.48,0.48]:
					_tube(s,Vector3(x,y,-0.81),Vector3(x,y,0.81),0.28,Color("e9e2c9"))
					_tube(s,Vector3(x,y,-0.82),Vector3(x,y,0.82),0.095,Color("baaa91"))
		"药板","电路板":
			for x: float in [-0.94,0.94]:
				_b(s,Vector3(x,1.3,0),Vector3(0.12,2.48,2.13),Shaper.INDUSTRIAL_STEEL,STEEL)
			_b(s,Vector3(0,2.51,0),Vector3(1.94,0.13,2.14),Shaper.INDUSTRIAL_STEEL,STEEL)
			for y: float in [0.43,1.10,1.77]:
				_b(s,Vector3(0,y,0),Vector3(1.94,0.07,2.05),Shaper.INDUSTRIAL_STEEL,STEEL)
				for i in 3:
					for j in 2:
						_b(s,Vector3(-0.60+i*0.6,y+0.17,-0.53+j*1.05),Vector3(0.52,0.25,0.87),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.16*(j+1)))
						_b(s,Vector3(-0.60+i*0.6,y+0.20,-0.09+j*1.05),Vector3(0.27,0.09,0.025),Shaper.PLAIN,WHITE)
	s.pop()
	s.col(-21.32,F,-49.15,-19.2,2.48,-46.80)

# 与门洞、叉车和上料点错开，吊牌只占上方净空。
const ZONES := [-17.5,-9.2,-1.2]

static func _fit_out(s: Shaper, tint: Color) -> void:
	var enamel := DARK.lerp(tint,0.32)
	for x: float in ZONES:
		for dx: float in [-1.22,1.22]:
			_tube(s,Vector3(x+dx,4.51,-33.82),Vector3(x+dx,7.4,-33.82),0.022,DARK)
		Entity.bevel(s,Vector3(x,4.12,-33.82),Vector3(3.24,0.87,0.16),0.05,Shaper.INDUSTRIAL_PAINT,enamel)
		_b(s,Vector3(x-1.46,4.12,-33.73),Vector3(0.09,0.70,0.02),Shaper.INDUSTRIAL_PAINT,WARN)
	_b(s,Vector3(-7,3.25,-49.66),Vector3(7.4,1.07,0.15),Shaper.INDUSTRIAL_PAINT,enamel)
	_b(s,Vector3(21.68,4.14,-42),Vector3(0.24,0.92,4.54),Shaper.INDUSTRIAL_PAINT,enamel)
	# 高窗内侧压条、窗台和立梃。
	for k in 9:
		var x := -19.1+k*4.7
		_b(s,Vector3(x,4.46,-49.76),Vector3(3.19,0.10,0.30),Shaper.INDUSTRIAL_STEEL,STEEL)
		for dx: float in [-1.49,0,1.49]:
			_b(s,Vector3(x+dx,5.36,-49.85),Vector3(0.068,1.76,0.12),Shaper.METAL,DARK)
		_b(s,Vector3(x,5.75,-49.83),Vector3(3.03,0.058,0.12),Shaper.METAL,DARK)
	# 主机前沿挑臂灯罩，避开控制器和喷嘴。
	for x: float in [-13.33,-11.47]:
		_tube(s,Vector3(x,2.76,-30.38),Vector3(x,3.34,-29.58),0.035,DARK)
	_b(s,Vector3(-12.4,3.33,-29.58),Vector3(2.22,0.11,0.31),Shaper.INDUSTRIAL_PAINT,enamel)
	# 铆接的侧梁和横撑，设备底脚留在原有线体宽度内。
	for side: float in [-1,1]:
		for i in 12:
			var x := -18.0+i*2.0
			Entity.bevel(s,Vector3(x,0.838,-31+side*0.444),Vector3(1.97,0.115,0.035),0.01,Shaper.INDUSTRIAL_PAINT,enamel)
			for dx: float in [-0.86,0.86]:
				_b(s,Vector3(x+dx,0.84,-31+side*0.467),Vector3(0.052,0.052,0.018),Shaper.INDUSTRIAL_STEEL,STEEL)
		for i in 13:
			var x := -18.7+i*1.95
			var z := -31.04+side*0.36
			_b(s,Vector3(x,0.11,z),Vector3(0.21,0.08,0.16),Shaper.METAL,DARK)
			_b(s,Vector3(x,0.34,z),Vector3(0.105,0.38,0.1),Shaper.INDUSTRIAL_PAINT,tint)
			_tube(s,Vector3(x,0.5,z),Vector3(x+(-0.29 if i==12 else 0.29),0.81,z),0.026)
	# 装车口两侧防撞护条。
	for z: float in [-44.25,-39.75]:
		_b(s,Vector3(21.61,0.84,z),Vector3(0.18,1.52,0.35),Shaper.INDUSTRIAL_PAINT,DARK)
		for i in 4:
			_b(s,Vector3(21.51,0.26+i*0.37,z),Vector3(0.026,0.19,0.35),Shaper.INDUSTRIAL_PAINT,WARN)

static func _surface(root: Node3D, title: String, at: Vector3, size: Vector2, shader: Shader) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := ShaderMaterial.new()
	mat.shader = shader
	plane.material = mat
	mi.mesh = plane
	mi.name = title
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mat

static func surfaces(root: Node3D, make: String, line: float, top: float) -> ShaderMaterial:
	var d := profile(make)
	var floor_mat := _surface(root,"分区地坪",Vector3(0,F+0.008,-38),Vector2(43.8,23.8),preload("res://着色器/制造业地坪.gdshader"))
	floor_mat.set_shader_parameter("base",d.ground.darkened(0.15 if Space.heavy(make) else 0.10))
	floor_mat.set_shader_parameter("tiled",d.floor==Shaper.FLOOR_TILE)
	floor_mat.set_shader_parameter("lane",Color("346a65").lerp(d.skirt,0.27))
	var belt := _surface(root,"输送带面",Vector3(-7,top,line),Vector2(24,0.72),preload("res://着色器/制造业输送带.gdshader"))
	belt.set_shader_parameter("rubber",Color("394549") if make in ["砌块","轴","木板"] else Color("508883").lerp(d.skirt,0.4))
	return belt

# 直接沿发车路径铺路，转角用相邻法向的角平分线拼接。末端在院墙内收口。
static func freight_lane(s: Shaper, route: Array, tint: Color) -> void:
	var points: Array[Vector3] = []
	points.append(Vector3(23.0,F+0.027,-42))
	for at: Vector3 in route:
		points.append(Vector3(at.x,F+0.027,minf(at.z,-1.25)))
	var edges: Array[Vector3] = []
	for i in points.size():
		var incoming := points[maxi(0,i-1)].direction_to(points[i]).cross(Vector3.UP)
		var outgoing := points[i].direction_to(points[mini(i+1,points.size()-1)]).cross(Vector3.UP)
		var edge := (incoming+outgoing).normalized()
		edges.append(edge/maxf(edge.dot(incoming),edge.dot(outgoing)))
	for i in points.size()-1:
		var a := points[i]
		var b := points[i+1]
		for band in [[-2.86,2.86,Color("626a6d")],[-2.73,-2.60,WARN],[2.60,2.73,WARN],[-1.04,-0.72,Color("555d60")],[0.72,1.04,Color("555d60")]]:
			var lift := Vector3.UP*(0.0 if band[0]==-2.86 else 0.006)
			s.quad(a+edges[i]*band[0]+lift,b+edges[i+1]*band[0]+lift,b+edges[i+1]*band[1]+lift,a+edges[i]*band[1]+lift,Vector3.UP,Shaper.INDUSTRIAL_ASPHALT if band[0]==-2.86 else Shaper.INDUSTRIAL_PAINT,band[2])
		var count := floori(a.distance_to(b)/7.0)
		for j in count:
			var ahead := a.direction_to(b)
			var side := ahead.cross(Vector3.UP)
			var mid := a.lerp(b,(j+0.5)/count)+Vector3.UP*0.012
			for sign_: float in [-1,1]:
				var wing := mid+side*sign_*0.85-ahead*0.52
				s.quad(mid,wing,wing-ahead*0.24,mid-ahead*0.24,Vector3.UP,Shaper.INDUSTRIAL_PAINT,WHITE)
	# 货台外侧立面，钢架斜撑全部在车厢上方。
	var enamel := DARK.lerp(tint,0.52)
	_b(s,Vector3(22.23,5.52,-42),Vector3(0.24,2.14,7.08),Shaper.INDUSTRIAL_PAINT,enamel)
	for y: float in [4.49,6.55]:
		_b(s,Vector3(22.38,y,-42),Vector3(0.07,0.09,7.08),Shaper.INDUSTRIAL_PAINT,WARN)
	for z: float in [-44.48,-39.52]:
		_b(s,Vector3(22.27,1.88,z),Vector3(0.27,3.6,0.32),Shaper.METAL,DARK)
		for i in 5:
			_b(s,Vector3(22.42,0.34+i*0.48,z),Vector3(0.05,0.24,0.32),Shaper.INDUSTRIAL_PAINT,WARN)
	_b(s,Vector3(25.02,3.75,-42),Vector3(0.14,0.32,5.24),Shaper.METAL,DARK)
	for k in 9:
		_b(s,Vector3(25.10,3.75,-44.32+k*0.58),Vector3(0.025,0.23,0.30),Shaper.INDUSTRIAL_PAINT,WARN)
	# 门廊发光字底板、办公室小雨篷、沿墙的职工步道。
	_b(s,Vector3(-2,3.22,-17.41),Vector3(4.94,0.71,0.19),Shaper.INDUSTRIAL_PAINT,enamel)
	_b(s,Vector3(12.65,2.95,-19.18),Vector3(2.92,0.19,1.53),Shaper.INDUSTRIAL_PAINT,tint)
	_b(s,Vector3(12.65,2.95,-18.4),Vector3(2.96,0.54,0.12),Shaper.INDUSTRIAL_PAINT,enamel)
	for x: float in [11.42,13.88]:
		_tube(s,Vector3(x,3.53,-19.85),Vector3(x,3.02,-18.56),0.033)
	s.box(0.65,F+0.006,-19.64,20.86,F+0.015,-17.94,Shaper.PAVE,Color("9d9991"))
	for i in 6:
		var x := 2.1+i*1.33
		_b(s,Vector3(x,1.98,-19.74),Vector3(1.22,1.61,0.12),Shaper.CORRUGATED,enamel)
		for j in 7:
			_b(s,Vector3(x,1.32+j*0.22,-19.61),Vector3(1.17,0.055,0.18),Shaper.INDUSTRIAL_STEEL,STEEL)
