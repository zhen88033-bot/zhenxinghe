extends RefCounted
## 走近才挂上去的楼房零件：窗套、封阳台、空调外机、防盗网、单元门、临街铺面……
## 都按标准开间画，单位是米，贴墙的一面在 z=0，+Z 朝外；摆的时候再按实际开间略微拉伸。
const TRIM := Color("dfd6c5")
const DARK := Color("3d464d")
const ALU := Color("c4c8ca")
const WHITE := Color("e6e4dc")
const STEEL := Color("9aa0a4")
const GAS := Color("d9a92e")     # 燃气管刷的黄漆
const SLIM := Color("4a5258")    # 新楼的深灰铝框
const SIZE := {"窗":Vector2(2.04,1.51),"窗简":Vector2(2.04,1.51),"窗窄":Vector2(0.95,1.51),"防盗网":Vector2(2.04,1.51),"底层大窗":Vector2(3.2,1.62),"大窗":Vector2(3.2,1.62),
	"阳台":Vector2(3.4,2.9),"阳台简":Vector2(3.4,2.9),"铺面":Vector2(4.2,3.6),
	"商场橱窗":Vector2(8,5.2),"商场柱":Vector2(1,5.2),"广告框":Vector2(10,12),"带窗":Vector2(3.9,3.6),"遮雨棚":Vector2(2.04,1.51),
	"窗现代":Vector2(2.04,1.51),"窗现简":Vector2(2.04,1.51),"飘窗":Vector2(2.04,1.51),"阳台现代":Vector2(3.4,2.9),"开启扇":Vector2(1.6,3.7)}
const BAY := 1.1       # 封阳台挑出去多少，与 楼房.gdshader 一致
const SHOPFRONTS := 8  # 铺面有几种
const DOORS := [0.0,-1.15,1.15,0.0,-1.15,1.15,0.0,-1.15, 0.0,0.0,0.0,0.0,0.0,0.0]   # 后六间是橱窗挑出来的老字号，见 街边造型.gd 的 SHOPS
const Street := preload("res://脚本/街边造型.gd")
var cache := {}

func model(key: String) -> Mesh:
	if cache.has(key): return cache[key]
	var s := Shaper.new(absi(hash(key)))
	match key:
		"压顶": _b(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.CONCRETE,TRIM)
		"腰线": _b(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.CONCRETE,Color("907765"))
		"金属": _b(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.METAL,Color("44525b"))
		"檐口": _cornice(s)
		"窗": _window(s,2.04,1.51,true)
		"窗窄": _window(s,0.95,1.51,false)
		"窗简":
			_b(s,-1.1,-0.85,0,1.1,-0.755,0.17,Shaper.CONCRETE,TRIM)
			_b(s,-1.1,0.755,0,1.1,0.84,0.1,Shaper.CONCRETE,TRIM)
			for x in [-1.02,-0.02,0.98]: _b(s,x,-0.755,0,x+0.045,0.755,0.05,Shaper.GLOSS,ALU)
		"防盗网": _grille(s,2.2,1.62,0.42)
		"大窗": _window(s,3.2,1.62,true)
		"底层大窗":
			_window(s,3.2,1.62,true)
			_grille(s,3.24,1.66,0.3)
		"阳台": _balcony(s,true)
		"阳台简": _balcony(s,false)
		"晾衣": _laundry(s)
		"阳台花槽": _planter(s)
		"空调": _aircon(s)
		"水管":
			s.tube(Vector3(0,0,0.09),Vector3(0,1,0.09),0.055,0.055,8,Shaper.PLAIN,Color("b9b8b0"))
		"管箍":
			s.tube(Vector3(0,-0.04,0.09),Vector3(0,0.04,0.09),0.072,0.072,8,Shaper.METAL,STEEL,true)
			s.box(-0.02,-0.03,0,0.02,0.03,0.08,Shaper.METAL,STEEL)
		"单元门": _entrance(s)
		"太阳能": _solar(s)
		"通风帽":
			s.tube(Vector3.ZERO,Vector3.UP*0.8,0.09,0.09,8,Shaper.METAL,STEEL)
			s.lathe(Vector3.UP*0.8,[[0.1,0],[0.2,0.08],[0.23,0.2],[0.17,0.34],[0.01,0.42]],12,Shaper.METAL,STEEL)
			s.box(-0.2,0,-0.2,0.2,0.16,0.2,Shaper.CONCRETE,Color("9c978c"))
		"冷却塔": _cooler(s)
		"屋脊":
			s.tube(Vector3(-0.5,0,0),Vector3(0.5,0,0),0.12,0.12,8,Shaper.PLAIN,Color("6b4a3c"),true)
		"烟囱":
			s.box(-0.24,-0.6,-0.24,0.24,1.0,0.24,Shaper.BRICK,Shaper.C.brick2)
			s.box(-0.3,1.0,-0.3,0.3,1.08,0.3,Shaper.CONCRETE,Shaper.C.conc)
			for x in [-0.22,0.16]:
				for z in [-0.22,0.16]: s.box(x,1.08,z,x+0.06,1.26,z+0.06,Shaper.BRICK,Shaper.C.brick2)
			s.box(-0.3,1.26,-0.3,0.3,1.32,0.3,Shaper.CONCRETE,Shaper.C.conc)
		"院门": _cottage_door(s)
		"金属亮": _b(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.GLOSS,Color("d3d6d6"))
		"木片": _b(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.WOOD,Color("9a6a42"))
		"灯带": lit(s,-0.5,-0.5,-0.5,0.5,0.5,0.5,Color("ffd9a0"),1.6)
		"商场橱窗": _mall_window(s)
		"商场柱": _mall_pier(s)
		"广告框": _billboard(s)
		"带窗": _ribbon(s)
		"遮雨棚": _rain_hood(s)
		"花架": _flower_shelf(s)
		"采光顶": _skylight(s)
		"石柱脚": _pilaster(s)
		"窗现代": _window_slim(s,true)
		"窗现简": _window_slim(s,false)
		"飘窗": _bay_window(s)
		"阳台现代": _balcony_slim(s)
		"空调位": _ac_box(s)
		"散水": _apron(s)
		"燃气横管": s.tube(Vector3(-0.5,0,0.09),Vector3(0.5,0,0.09),0.03,0.03,8,Shaper.GLOSS,GAS)
		"燃气立管": s.tube(Vector3(0,0,0.07),Vector3(0,1,0.07),0.02,0.02,6,Shaper.GLOSS,GAS)
		"燃气支管": _gas_tee(s)
		"避雷带": _lightning(s)
		"机房门": _roof_door(s)
		"卫星锅": _dish(s)
		"壁柱":  # 裙楼楼上开间之间的扁柱，高 1 米，按层数拉伸
			_b(s,-0.24,0,0,0.24,1,0.1,Shaper.CONCRETE,Color("d2c8b6"))
			_b(s,-0.15,0,0,0.15,1,0.145,Shaper.CONCRETE,TRIM)
		"柱头":
			for q in [[0.0,0.1,0.3,0.17],[0.1,0.16,0.35,0.22],[0.16,0.3,0.31,0.19]]: _b(s,-q[2],q[0],0,q[2],q[1],q[3],Shaper.CONCRETE,TRIM)
		"遮阳板": _sunshade(s)
		"树池": _tree_pit(s)
		"道旗": _banner(s)
		"开启扇": _vent(s)
		"擦窗机": _cradle(s)
		"转角石左","转角石右":  # 一层高的五块，原点在墙角，往墙里收。镜像不能靠负缩放，面会翻过去
			var k := 1.0 if key=="转角石左" else -1.0
			for i in 5:
				var l := k*(0.62 if i%2 else 0.4)
				_b(s,minf(-k*0.09,l),0.02+i*0.58,0,maxf(-k*0.09,l),0.56+i*0.58,0.09,Shaper.CONCRETE,Color("cfc5b3"))
		"果摊","米袋","花桶","餐桌","蒸笼","转灯","药柜","广告牌": _goods(s,key)
		"门扇": _leaves(s,0)
		"实墙": _blank(s)
		"外摆": return Street.new().model(key)
		_:
			var i := int(key.trim_prefix("开铺").trim_prefix("铺面"))
			if i<SHOPFRONTS: _shopfront(s,i,key.begins_with("开铺"))
			else:
				s.at(0,0,0,PI)   # 街边的造型朝 -Z
				Street.new().shop(s,i-SHOPFRONTS)
				s.pop()
	cache[key] = s.mesh()
	return cache[key]

# 贴墙的方块，背面看不见就不画
func _b(s: Shaper,x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,mat: int,c: Color) -> void:
	if z0==0.0: s.box(x0,y0,z0,x1,y1,z1,mat,c,{nz=null})
	else: s.box(x0,y0,z0,x1,y1,z1,mat,c)

# 檐口断面一层层挑出来。沿 X 拉伸到墙长，y=0 是屋面
func _cornice(s: Shaper) -> void:
	for q in [[-0.62,-0.50,0.07],[-0.50,-0.38,0.13],[-0.38,-0.14,0.2],[-0.14,0.0,0.3]]:
		_b(s,-0.5,q[0],0,0.5,q[1],q[2],Shaper.CONCRETE,TRIM)
	s.box(-0.5,0.8,-0.27,0.5,0.92,0.07,Shaper.CONCRETE,TRIM)

func _window(s: Shaper,w: float,h: float,double: bool) -> void:
	var x := w/2
	var y := h/2
	# 窗套比墙面高出一截，玻璃就陷在里面
	for k: float in [-1,1]:
		var a := k*x
		_b(s,minf(a,a+k*0.1),-y,0,maxf(a,a+k*0.1),y+0.1,0.12,Shaper.CONCRETE,TRIM)
		_b(s,minf(a,a-k*0.05),-y,0,maxf(a,a-k*0.05),y,0.055,Shaper.GLOSS,ALU)
	_b(s,-x-0.1,y,0,x+0.1,y+0.1,0.12,Shaper.CONCRETE,TRIM)
	_b(s,-x-0.14,y+0.1,0,x+0.14,y+0.16,0.18,Shaper.CONCRETE,TRIM)
	# 窗台往外斜，下面留一道滴水
	s.hexa([Vector3(-x-0.15,-y-0.1,0),Vector3(x+0.15,-y-0.1,0),Vector3(x+0.15,-y-0.1,0.21),Vector3(-x-0.15,-y-0.1,0.21),
		Vector3(-x-0.15,-y,0),Vector3(x+0.15,-y,0),Vector3(x+0.15,-y-0.035,0.21),Vector3(-x-0.15,-y-0.035,0.21)],Shaper.CONCRETE,TRIM)
	_b(s,-x-0.1,-y-0.15,0,x+0.1,-y-0.1,0.12,Shaper.CONCRETE,TRIM)
	for q in [-y,y-0.05,y*0.45]: _b(s,-x,q,0,x,q+0.05,0.05,Shaper.GLOSS,ALU)
	if double:
		_b(s,-0.035,-y,0,0.035,y,0.07,Shaper.GLOSS,ALU)
		for k: float in [-1,1]:  # 推拉扇的边框和把手
			_b(s,k*0.07-0.02,-y+0.05,0,k*0.07+0.02,y*0.45,0.04,Shaper.GLOSS,ALU)
			s.box(k*0.07-0.012,-0.16,0.04,k*0.07+0.012,0.02,0.065,Shaper.PLAIN,DARK)

func _grille(s: Shaper,w: float,h: float,d: float) -> void:
	var x := w/2
	var y := h/2
	var n := roundi(w/0.15)
	for i in n+1:
		var a := lerpf(-x,x,float(i)/n)
		s.tube(Vector3(a,-y,d),Vector3(a,y,d),0.01,0.01,4,Shaper.CHROME,STEEL)
	for q: float in [-y,0,y]:
		s.box(-x,q-0.014,d-0.016,x,q+0.014,d+0.016,Shaper.CHROME,STEEL)
		for k: float in [-x,x]: s.box(k-0.014,q-0.014,0,k+0.014,q+0.014,d,Shaper.CHROME,STEEL)
	for k: float in [-x,x]:
		for i in range(1,3): s.tube(Vector3(k,-y,d*i/3),Vector3(k,y,d*i/3),0.01,0.01,4,Shaper.CHROME,STEEL)
	for i in 4: s.box(-x,-y-0.01,d*(i+0.5)/4-0.012,x,-y+0.01,d*(i+0.5)/4+0.012,Shaper.CHROME,STEEL)

# 一层封阳台。原点在这一层楼板处、墙面上；盒子本身由 楼房.gdshader 从墙里挑出来
func _balcony(s: Shaper,fine: bool) -> void:
	var w := 1.7
	var z := BAY
	_b(s,-w-0.05,-0.12,0,w+0.05,0.06,z+0.07,Shaper.CONCRETE,TRIM)
	_b(s,-w-0.03,0.9,0,w+0.03,0.985,z+0.06,Shaper.CONCRETE,TRIM)
	_b(s,-w-0.03,2.6,0,w+0.03,2.68,z+0.06,Shaper.CONCRETE,TRIM)
	for i in 4:
		var x := lerpf(-w+0.03,w-0.03,i/3.0)
		s.box(x-0.03,0.985,z,x+0.03,2.6,z+0.05,Shaper.GLOSS,ALU)
	if not fine: return
	s.box(-w,2.12,z,w,2.17,z+0.045,Shaper.GLOSS,ALU)
	for i in 3:  # 栏板上的线脚
		var a := lerpf(-w,w,i/3.0)+0.1
		var b := lerpf(-w,w,(i+1)/3.0)-0.1
		for q in [[a,0.18,b,0.22],[a,0.74,b,0.78],[a,0.22,a+0.04,0.74],[b-0.04,0.22,b,0.74]]:
			s.box(q[0],q[1],z,q[2],q[3],z+0.03,Shaper.CONCRETE,TRIM)
		s.box((a+b)/2-0.02,0.985,z,(a+b)/2+0.02,2.12,z+0.035,Shaper.GLOSS,ALU)
	for k: float in [-1,1]:
		var x := k*w
		for q: float in [0.06,z/2,z-0.05]:
			s.box(x-0.03,0.985,q-0.02,x+0.03,2.6,q+0.03,Shaper.GLOSS,ALU)
		s.box(x-0.025,2.12,0,x+0.025,2.17,z,Shaper.GLOSS,ALU)

func _planter(s: Shaper) -> void:
	for x: float in [-0.57,0.57]:
		s.box(x-.024,-.32,0,x+.024,.02,.09,Shaper.METAL,DARK)
		s.box(x-.024,-.025,.09,x+.024,.02,.43,Shaper.METAL,DARK)
		s.tube(Vector3(x,-.29,.08),Vector3(x,-.02,.39),.017,.017,5,Shaper.METAL,DARK)
	s.box(-.79,.02,.11,.79,.24,.41,Shaper.PLAIN,Color("a45135"))
	s.box(-.81,.21,.095,.81,.26,.425,Shaper.PLAIN,Color("c57951"))
	s.box(-.76,.26,.13,.76,.27,.39,Shaper.PLAIN,Color("493627"))
	for i in 7:
		var p := Vector3(-.66+.22*i,.27,.26)
		for j in 8:
			var dir := Vector3(s.rnd(-1,1),s.rnd(.22,1.2),s.rnd(-.38,1))
			s.leaf(p,dir,s.rnd(.19,.42),.095,s.vary(Color("608338"),.32),.28,1)
		if i%2==0:
			s.tube(p,p+Vector3(.03,.21,.06),.008,.008,4,Shaper.PLAIN,Color("497034"))
			s.ell(p+Vector3(.03,.21,.06),Vector3(.075,.056,.065),5,3,Shaper.PLAIN,Color("e45f51"))

func _laundry(s: Shaper) -> void:
	for x: float in [-1.35,1.35]: s.tube(Vector3(x,0,-0.1),Vector3(x,0.05,0.62),0.014,0.014,5,Shaper.CHROME,STEEL)
	for z: float in [0.34,0.6]: s.tube(Vector3(-1.5,0.05,z),Vector3(1.5,0.05,z),0.012,0.012,6,Shaper.CHROME,STEEL)
	var tints := [Color("c94f45"),Color("e9e5da"),Color("4a6f9e"),Color("e2b65a"),Color("6d8f77")]
	for i in 5:
		var x := -1.1+i*0.52
		var z := 0.6 if i%2 else 0.34
		var c: Color = tints[i]
		s.quad(Vector3(x-0.2,0.03,z),Vector3(x+0.2,0.03,z),Vector3(x+0.22,-0.62-i%3*0.1,z+0.04),Vector3(x-0.22,-0.62-i%3*0.1,z+0.04),Vector3.BACK,Shaper.CLOTH,c,PackedVector2Array(),0.3)
		if i%2:
			for k: float in [-1,1]:
				s.quad(Vector3(x+k*0.2,0.02,z),Vector3(x+k*0.4,-0.14,z),Vector3(x+k*0.35,-0.27,z),Vector3(x+k*0.2,-0.17,z),Vector3.BACK,Shaper.CLOTH,c)

func _aircon(s: Shaper) -> void:
	var c := Color("dcdbd3")
	s.box(-0.4,0.06,0.1,0.4,0.62,0.42,Shaper.GLOSS,c)
	s.box(-0.42,0.6,0.08,0.42,0.64,0.44,Shaper.GLOSS,c)
	var o := Vector3(-0.1,0.34,0.42)
	s.tube(o,o+Vector3.BACK*0.02,0.235,0.225,20,Shaper.PLAIN,Color("4b5052"),true)
	for r: float in [0.09,0.16,0.23]:
		for i in 16:
			var a := i*TAU/16
			var b := a+TAU/16
			s.tube(o+Vector3(cos(a)*r,sin(a)*r,0.035),o+Vector3(cos(b)*r,sin(b)*r,0.035),0.006,0.006,4,Shaper.PLAIN,c)
	for i in 8:
		var a := i*TAU/8
		s.tube(o+Vector3(cos(a)*0.04,sin(a)*0.04,0.035),o+Vector3(cos(a)*0.24,sin(a)*0.24,0.035),0.006,0.006,4,Shaper.PLAIN,c)
	for i in 7: s.box(0.2,0.14+i*0.06,0.42,0.36,0.165+i*0.06,0.43,Shaper.PLAIN,Color("a9aaa4"))
	for x: float in [-0.3,0.3]:
		s.box(x-0.02,0.02,0,x+0.02,0.06,0.46,Shaper.METAL,DARK)
		s.box(x-0.02,-0.26,0,x+0.02,0.06,0.03,Shaper.METAL,DARK)
		s.tube(Vector3(x,-0.24,0.02),Vector3(x,0.03,0.42),0.014,0.014,5,Shaper.METAL,DARK)
	s.path([Vector3(0.4,0.2,0.2),Vector3(0.5,0.2,0.16),Vector3(0.52,0.5,0.06),Vector3(0.5,0.95,0.02)],0.022,6,Shaper.PLAIN,WHITE)

func _entrance(s: Shaper) -> void:
	_b(s,-1.72,0,0,1.72,2.95,0.16,Shaper.CONCRETE,Color("b7ada0"))
	for i in 2: s.box(-1.35-i*0.15,0,0.1,1.35+i*0.15,0.3-i*0.15,1.25+i*0.32,Shaper.CONCRETE,Color("a5a097"))
	for k: float in [-1,1]:
		s.box(k*1.15-0.12,0.3,0.1,k*1.15+0.12,2.75,0.34,Shaper.WALL_TILE,Color("8c6a56"))
		s.tube(Vector3(k*1.18,0.3,1.12),Vector3(k*1.18,2.75,1.12),0.045,0.045,10,Shaper.CHROME,STEEL)
		s.path([Vector3(k*1.34,0.06,1.5),Vector3(k*1.34,1.05,1.45),Vector3(k*1.34,1.2,0.3)],0.024,8,Shaper.CHROME,STEEL)
		# 对开门：框、上下玻璃、横杠
		s.box(minf(k*0.03,k*1.0),0.3,0.16,maxf(k*0.03,k*1.0),2.5,0.2,Shaper.GLOSS,Color("3b4f49"))
		s.box(k*0.52-0.34,1.35,0.2,k*0.52+0.34,2.3,0.215,Shaper.GLOSS,Color("22313a"))
		for i in 3: s.box(k*0.52-0.38,0.42+i*0.28,0.2,k*0.52+0.38,0.64+i*0.28,0.225,Shaper.GLOSS,Color("496159"))
		s.path([Vector3(k*0.12,1.0,0.2),Vector3(k*0.12,1.0,0.27),Vector3(k*0.12,1.5,0.27),Vector3(k*0.12,1.5,0.2)],0.014,6,Shaper.CHROME,STEEL)
	s.box(-1.6,2.75,0.1,1.6,2.9,1.4,Shaper.CONCRETE,TRIM)
	s.box(-1.66,2.9,0.1,1.66,2.98,1.46,Shaper.CONCRETE,TRIM)
	s.box(-1.62,2.66,1.36,1.62,2.75,1.42,Shaper.METAL,DARK)
	s.box(-0.35,2.53,0.16,0.35,2.72,0.2,Shaper.PLAIN,Color("274f86"))
	s.ell(Vector3(0,2.72,0.8),Vector3(0.14,0.07,0.14),12,4,Shaper.PLAIN,WHITE)
	s.box(1.32,1.45,0.16,1.5,1.85,0.2,Shaper.GLOSS,DARK)
	for i in 4: s.box(1.36,1.5+i*0.07,0.2,1.46,1.54+i*0.07,0.207,Shaper.PLAIN,ALU)
	for i in 4:  # 信报箱
		for j in 3: s.box(-1.62+j*0.13,1.1+i*0.2,0.16,-1.51+j*0.13,1.28+i*0.2,0.25,Shaper.GLOSS,Color("3f7566"))

func _solar(s: Shaper) -> void:
	var a := Vector3(0,0.25,0.75)
	var b := Vector3(0,1.35,-0.35)
	var n := Vector3(0,0.707,0.707)
	for i in 14:
		var x := Vector3.RIGHT*(-0.78+i*0.12)
		s.tube(a+x,b+x,0.028,0.028,7,Shaper.GLOSS,Color("1f2a4a"))
	s.quad(a+Vector3(-0.85,0,0)-n*0.06,a+Vector3(0.85,0,0)-n*0.06,b+Vector3(0.85,0,0)-n*0.06,b+Vector3(-0.85,0,0)-n*0.06,n,Shaper.CHROME,ALU)
	s.tube(Vector3(-0.95,1.45,-0.45),Vector3(0.95,1.45,-0.45),0.22,0.22,18,Shaper.CHROME,ALU,true)
	for k: float in [-0.8,0.8]:
		s.tube(Vector3(k,0,0.8),Vector3(k,1.3,-0.42),0.018,0.018,5,Shaper.METAL,STEEL)
		s.tube(Vector3(k,0,-0.6),Vector3(k,1.3,-0.5),0.018,0.018,5,Shaper.METAL,STEEL)
		s.tube(Vector3(k,0.05,-0.6),Vector3(k,0.05,0.8),0.018,0.018,5,Shaper.METAL,STEEL)
	s.path([Vector3(0.95,1.45,-0.45),Vector3(1.05,1.4,-0.45),Vector3(1.05,0.05,-0.6)],0.02,6,Shaper.PLAIN,WHITE)

func _cooler(s: Shaper) -> void:
	s.box(-1.3,0.25,-1.3,1.3,2.0,1.3,Shaper.GLOSS,Color("c9ced0"))
	for k: float in [-1,1]:
		for i in 9:
			s.box(-1.2,0.4+i*0.13,k*1.33-0.03,1.2,0.44+i*0.13,k*1.33+0.03,Shaper.METAL,DARK)
			s.box(k*1.33-0.03,0.4+i*0.13,-1.2,k*1.33+0.03,0.44+i*0.13,1.2,Shaper.METAL,DARK)
		for j: float in [-1,1]: s.box(k*1.1-0.1,0,j*1.1-0.1,k*1.1+0.1,0.25,j*1.1+0.1,Shaper.CONCRETE,Color("9c978c"))
	s.lathe(Vector3.UP*2.0,[[1.05,0],[0.98,0.2],[1.02,0.5]],24,Shaper.GLOSS,Color("b9c0c3"))
	for i in 6:
		s.at(0,2.35,0,i*PI/3)
		s.hexa([Vector3(0.1,0,-0.1),Vector3(0.92,0,-0.14),Vector3(0.92,0.05,0.14),Vector3(0.1,0.05,0.1),Vector3(0.1,0.03,-0.1),Vector3(0.92,0.03,-0.14),Vector3(0.92,0.08,0.14),Vector3(0.1,0.08,0.1)],Shaper.METAL,DARK)
		s.pop()

func _cottage_door(s: Shaper) -> void:
	_b(s,-0.62,0,0,0.62,2.35,0.09,Shaper.CONCRETE,TRIM)
	_b(s,-0.5,0.08,0,0.5,2.2,0.13,Shaper.PLANK,Color("7c3a2c"))
	s.box(-0.75,2.35,0,0.75,2.44,0.62,Shaper.CONCRETE,TRIM)
	s.box(-0.8,0,0,0.8,0.1,0.6,Shaper.CONCRETE,Color("a5a097"))
	s.tube(Vector3(0.36,1.1,0.13),Vector3(0.36,1.1,0.18),0.035,0.035,10,Shaper.CHROME,STEEL,true)
	for k: float in [-0.56,0.56]: s.box(k-0.055,0.35,0.09,k+0.055,2.1,0.1,Shaper.PLAIN,Color("b92f24"))

# 临街铺面，一个开间 4.2 米、层高 3.6 米：柱子、台阶、玻璃门、橱窗分格、雨篷、招牌和射灯
func _leaves(s: Shaper,door: float) -> void:
	for k: float in [-1,1]:
		var a := door+k*0.78
		var b := door+k*0.03
		for x: float in [b,door+k*0.68]: _b(s,minf(x,x+k*0.05),0.12,0,maxf(x,x+k*0.05),2.14,0.12,Shaper.GLOSS,DARK)
		for y in [0.12,2.09]: _b(s,minf(b,a),y,0,maxf(b,a),y+(0.16 if y<1 else 0.05),0.12,Shaper.GLOSS,DARK)
		s.path([Vector3(door+k*0.13,0.85,0.12),Vector3(door+k*0.13,0.85,0.19),Vector3(door+k*0.13,1.45,0.19),Vector3(door+k*0.13,1.45,0.12)],0.016,8,Shaper.CHROME,STEEL)
	# 门口的小零件：营业牌、推拉牌、门底踢板、地弹簧、电表箱
	for k: float in [-1,1]:
		s.box(door+k*0.4-0.24,0.28,0.1,door+k*0.4+0.24,0.44,0.125,Shaper.CHROME,STEEL)
		s.box(door+k*0.36-0.05,1.2,0,door+k*0.36+0.05,1.3,0.02,Shaper.PLAIN,WHITE)
		s.tube(Vector3(door+k*0.74,2.12,0.1),Vector3(door+k*0.74,2.2,0.1),0.025,0.025,8,Shaper.CHROME,STEEL,true)
	s.box(door+0.2,1.62,0,door+0.56,1.86,0.03,Shaper.PLAIN,Color("a8322a"))
	s.box(door+0.23,1.65,0.03,door+0.53,1.83,0.034,Shaper.PLAIN,WHITE)

## 开不了店的那一间：抹灰的实墙、石头勒脚、一扇高处的百叶
func _blank(s: Shaper) -> void:
	_b(s,-2.1,0,0,2.1,3.46,0.07,Shaper.CONCRETE,Color("c9c0b0"))
	_b(s,-2.1,0,0,2.1,0.46,0.12,Shaper.CONCRETE,Color("8f8a81"))
	_b(s,-2.1,3.38,0,2.1,3.48,0.14,Shaper.CONCRETE,TRIM)
	_b(s,-0.55,2.3,0,0.55,2.9,0.1,Shaper.METAL,DARK)
	for j in 6: s.box(-0.5,2.34+j*0.09,0.1,0.5,2.39+j*0.09,0.13,Shaper.METAL,STEEL)

func _shopfront(s: Shaper,i: int,separate := false) -> void:
	var accent: Color = [Color("a63a2c"),Color("2f5b86"),Color("3f7566"),Color("4a4038"),Color("7a4a2c"),Color("2e3338"),Color("8c3b46"),Color("5b6b4a")][i]
	for k: float in [-1,1]:
		s.box(k*2.1-0.13,0,0,k*2.1+0.13,2.5,0.2,Shaper.WALL_TILE,Color("bdb3a4"))
		s.box(k*2.1-0.16,0,0,k*2.1+0.16,0.28,0.25,Shaper.CONCRETE,Color("8f8a81"))
	var door: float = DOORS[i]
	var timber := i in [4,7]  # 木门脸
	var frame := Shaper.WOOD if timber else Shaper.GLOSS
	var bar := accent.lightened(0.12) if timber else (DARK if i in [3,5] else ALU)
	# 橱窗：下面一截踢脚，竖梃、横梃
	for q in [[-1.95,door-0.8],[door+0.8,1.95]]:
		if q[1]-q[0]<0.2: continue
		if separate: s.glass(Vector3(q[0],0.48,0.012),Vector3(q[1],0.48,0.012),Vector3(q[1],2.35,0.012),Vector3(q[0],2.35,0.012),Vector3.BACK)
		_b(s,q[0],0,0,q[1],0.42,0.14,Shaper.WOOD if timber else Shaper.WALL_TILE,accent)
		_b(s,q[0],0,0,q[1],0.07,0.17,Shaper.METAL,DARK)
		_b(s,q[0],0.42,0,q[1],0.48,0.2,frame,bar)
		_b(s,q[0],2.02,0,q[1],2.07,0.1,frame,bar)
		_b(s,q[0],2.36,0,q[1],2.42,0.1,frame,bar)
		var n := maxi(1,roundi((q[1]-q[0])/0.95))
		for j in n+1:
			var x := lerpf(q[0]+0.025,q[1]-0.025,float(j)/n)
			_b(s,x-0.025,0.48,0,x+0.025,2.38,0.1,frame,bar)
		for j in n if timber or i==6 else 0:  # 裙板上的线框
			var x0 := lerpf(q[0],q[1],float(j)/n)+0.08
			var x1 := lerpf(q[0],q[1],float(j+1)/n)-0.08
			for m in [[x0,0.1,x1,0.13],[x0,0.35,x1,0.38],[x0,0.13,x0+0.03,0.35],[x1-0.03,0.13,x1,0.35]]: s.box(m[0],m[1],0.14,m[2],m[3],0.165,frame,accent.lightened(0.25))
		for x: float in [q[0]+0.03,q[1]-0.06]: _b(s,x,2.07,0,x+0.03,2.36,0.13,frame,bar)
		for j in n:  # 贴在玻璃上的海报
			if (i+j)%2: continue
			var x := lerpf(q[0],q[1],(j+0.5)/n)
			_poster(s,x,i+j,accent)
	# 对开玻璃门
	if not separate: _leaves(s,door)
	for k: float in [-1,1]:
		var a := door+k*0.78
		_b(s,minf(a,a-k*0.06),0.1,0,maxf(a,a-k*0.06),2.4,0.16,Shaper.GLOSS,DARK)

	_b(s,door-0.8,2.34,0,door+0.8,2.4,0.16,Shaper.GLOSS,DARK)
	s.box(door-0.95,0,0,door+0.95,0.1,0.7,Shaper.CONCRETE,Color("a5a097"))
	s.box(door-0.6,0.1,0.12,door+0.6,0.115,0.6,Shaper.PLAIN,accent.darkened(0.3))
	s.box(1.99,1.35,0.2,2.17,1.75,0.27,Shaper.GLOSS,Color("a9aea9"))
	s.tube(Vector3(2.08,1.75,0.23),Vector3(2.08,2.5,0.23),0.016,0.016,6,Shaper.PLAIN,WHITE)
	# 雨篷：弧面布篷、玻璃挑檐、平的铝板檐、外卷的斜布篷
	if i in [0,6]:
		var n := 14
		for j in n:
			var x0 := lerpf(-2.0,2.0,float(j)/n)
			var x1 := lerpf(-2.0,2.0,float(j+1)/n)
			var c := WHITE if j%2 else accent
			for m in 5:
				var a := m*PI/10
				var b := (m+1)*PI/10
				var p := Vector3(0,1.98+cos(a)*0.5,0.26+sin(a)*0.95)
				var q := Vector3(0,1.98+cos(b)*0.5,0.26+sin(b)*0.95)
				s.patch(p+Vector3.RIGHT*x0,p+Vector3.RIGHT*x1,q+Vector3.RIGHT*x1,q+Vector3.RIGHT*x0,Vector3(0,cos(a),sin(a)),Vector3(0,cos(a),sin(a)),Vector3(0,cos(b),sin(b)),Vector3(0,cos(b),sin(b)),c,Shaper.CLOTH)
			var m := (x0+x1)/2
			s.quad(Vector3(x0,1.98,1.21),Vector3(x1,1.98,1.21),Vector3(x1-0.03,1.84,1.21),Vector3(x0+0.03,1.84,1.21),Vector3.BACK,Shaper.CLOTH,c)
			s.quad(Vector3(x0+0.03,1.84,1.21),Vector3(x1-0.03,1.84,1.21),Vector3(m+0.05,1.79,1.21),Vector3(m-0.05,1.79,1.21),Vector3.BACK,Shaper.CLOTH,c)
		for x in [-1.98,0,1.98]: s.tube(Vector3(x,1.95,0.05),Vector3(x,1.98,1.2),0.016,0.016,6,Shaper.METAL,DARK)
	elif i in [2,4]: _roller(s,accent)
	elif i in [5,7]:
		s.box(-2.04,2.4,0.05,2.04,2.5,0.75,Shaper.GLOSS,bar)
		s.box(-2.04,2.36,0.71,2.04,2.54,0.78,Shaper.GLOSS,accent)
		for x: float in [-1.5,-0.5,0.5,1.5]: s.tube(Vector3(x,2.395,0.42),Vector3(x,2.4,0.42),0.055,0.055,12,Shaper.GLOSS,Color("fff1d2"),true)
	else:
		s.box(-2.0,2.44,0.05,2.0,2.48,1.1,Shaper.GLOSS,Color("6d8792"))
		s.box(-2.02,2.41,1.08,2.02,2.51,1.13,Shaper.METAL,DARK)
		for x in [-1.9,-0.65,0.65,1.9]:
			s.box(x-0.025,2.36,0,x+0.025,2.44,1.08,Shaper.METAL,DARK)
			s.tube(Vector3(x,3.05,0.27),Vector3(x,2.5,0.95),0.012,0.012,6,Shaper.CHROME,STEEL)
	# 真开着店的那几间，招牌由 招牌.gd 另挂；别的三面只有一圈框，面上的颜色由 楼房.gdshader 画，门头比墙凸出 0.28
	if separate: return
	for y in [2.5,3.4]: s.box(-2.06,y,0.2,2.06,y+0.05,0.34,Shaper.GLOSS,ALU)
	for x in [-2.06,2.01]: s.box(x,2.5,0.2,x+0.05,3.45,0.34,Shaper.GLOSS,ALU)
	for x in [-1.4,0,1.4]:
		s.path([Vector3(x,3.45,0.28),Vector3(x,3.62,0.4),Vector3(x,3.62,0.72),Vector3(x,3.55,0.78)],0.013,6,Shaper.METAL,DARK)
		s.tube(Vector3(x,3.56,0.77),Vector3(x,3.46,0.7),0.035,0.085,10,Shaper.METAL,DARK,true,Shaper.PLAIN,WHITE)


# ───────── 店铺零件 ─────────
# 玻璃上的海报：色底、一团主图、标题和价签
func _poster(s: Shaper,x: float,n: int,accent: Color) -> void:
	var c: Color = [accent,Color("d8a13a"),Color("3f7566"),Color("b8483a")][n%4]
	s.box(x-0.28,0.92,0,x+0.28,1.72,0.02,Shaper.PLAIN,WHITE)
	s.box(x-0.255,0.945,0.02,x+0.255,1.695,0.025,Shaper.PLAIN,c)
	var o := Vector3(x+0.03,1.4,0.027)
	s.tube(o,o+Vector3.BACK*0.004,0.17,0.17,18,Shaper.PLAIN,WHITE,true)
	s.tube(o+Vector3(-0.03,0.01,0.004),o+Vector3(-0.03,0.01,0.008),0.115,0.115,16,Shaper.PLAIN,c.lightened(0.35),true)
	s.box(x-0.21,1.13,0.025,x+0.21,1.19,0.03,Shaper.PLAIN,WHITE)
	for m in 2: s.box(x-0.21,1.055-m*0.045,0.025,x+0.08+m*0.06,1.08-m*0.045,0.03,Shaper.PLAIN,c.lightened(0.6))
	s.box(x+0.1,0.98,0.025,x+0.23,1.08,0.031,Shaper.PLAIN,Color("f2cf4a"))

# 外卷的斜布篷：卷筒、一块斜布、两根伸缩臂
func _roller(s: Shaper,accent: Color) -> void:
	s.tube(Vector3(-2.0,2.46,0.14),Vector3(2.0,2.46,0.14),0.075,0.075,12,Shaper.GLOSS,WHITE,true)
	var n := 16
	for j in n:
		var a := lerpf(-1.96,1.96,float(j)/n)
		var b := lerpf(-1.96,1.96,float(j+1)/n)
		var c := accent if j%4<3 else WHITE
		s.quad(Vector3(a,2.44,0.18),Vector3(b,2.44,0.18),Vector3(b,2.06,1.3),Vector3(a,2.06,1.3),Vector3(0,0.95,0.32),Shaper.CLOTH,c)
		s.quad(Vector3(a,2.06,1.3),Vector3(b,2.06,1.3),Vector3(b,1.9,1.31),Vector3(a,1.9,1.31),Vector3.BACK,Shaper.CLOTH,c)
	s.tube(Vector3(-1.98,2.05,1.3),Vector3(1.98,2.05,1.3),0.03,0.03,8,Shaper.GLOSS,ALU,true)
	for x: float in [-1.5,1.5]: s.path([Vector3(x,2.3,0.05),Vector3(x*0.62,2.16,0.7),Vector3(x,2.04,1.28)],0.022,8,Shaper.GLOSS,ALU)

## 发光的面。k 是多亮，给负数就只在天黑后亮、白天是深色玻璃（窗户用）；mat 给 Shaper.SCREEN 做灯箱。Shaper.GLOW 看 UV.x 定亮度，方块不带 UV，所以单独画
static func lit(s: Shaper,x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,c: Color,k := 1.5,mat := Shaper.GLOW) -> void:
	var u := Vector2(absf(k),1 if k<0 else 0)
	var uv := PackedVector2Array([u,u,u,u])
	s.quad(Vector3(x0,y0,z1),Vector3(x1,y0,z1),Vector3(x1,y1,z1),Vector3(x0,y1,z1),Vector3.BACK,mat,c,uv)
	s.quad(Vector3(x0,y0,z0),Vector3(x1,y0,z0),Vector3(x1,y1,z0),Vector3(x0,y1,z0),Vector3.FORWARD,mat,c,uv)
	s.quad(Vector3(x0,y0,z0),Vector3(x1,y0,z0),Vector3(x1,y0,z1),Vector3(x0,y0,z1),Vector3.DOWN,mat,c,uv)
	s.quad(Vector3(x0,y1,z0),Vector3(x1,y1,z0),Vector3(x1,y1,z1),Vector3(x0,y1,z1),Vector3.UP,mat,c,uv)
	for x: float in [x0,x1]: s.quad(Vector3(x,y0,z0),Vector3(x,y0,z1),Vector3(x,y1,z1),Vector3(x,y1,z0),Vector3.RIGHT if x==x1 else Vector3.LEFT,mat,c,uv)

## 有厚度的立体字，size 是字高（米）。字体的笔画有自相交，TextMesh 拉不出体，所以用几层字叠出侧边
static func letters(words: String,size: float,color: Color,reach := 900.0) -> Node3D:
	var root := Node3D.new()
	root.name = words
	for i in 5:
		var l := Label3D.new()
		l.font = preload("res://资源/字体.tres")
		l.text = words
		l.font_size = 96
		l.pixel_size = size/96.0
		l.outline_size = 5
		l.modulate = color if i==4 else color.darkened(0.62)
		l.outline_modulate = l.modulate
		l.shaded = i<4
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.position.z = (i-4)*size*0.022
		l.visibility_range_end = reach if i==4 else minf(reach,size*60)
		root.add_child(l)
	return root

func _crate(s: Shaper,x: float,y: float,z: float,c: Color,r: float) -> void:
	s.box(x-0.27,y,z-0.2,x+0.27,y+0.05,z+0.2,Shaper.WOOD,Color("a9814f"))
	for k: float in [-0.2,0.18]: s.box(x-0.27,y,z+k,x+0.27,y+0.17,z+k+0.02,Shaper.WOOD,Color("b98e58"))
	for k: float in [-0.27,0.25]: s.box(x+k,y,z-0.2,x+k+0.02,y+0.17,z+0.2,Shaper.WOOD,Color("b98e58"))
	var nx := floori(0.5/(r*2))
	var nz := floori(0.36/(r*2))
	for i in nx:
		for j in nz:
			var p := Vector3(x+(i-(nx-1)/2.0)*r*2.02,y+0.13+s.rnd(0,0.03),z+(j-(nz-1)/2.0)*r*2.02)
			# 箱口以下看不见，只做上半个果子。
			s.lathe(p,[[r,-0.008],[r*0.8,r*0.65],[0,r]],5,Shaper.GLOSS,s.vary(c,0.15))

# 店门口摆的东西。原点在墙根，占门脸一侧一米多宽
func _goods(s: Shaper,key: String) -> void:
	match key:
		"果摊":
			var tints := [Color("c43a2b"),Color("e08a2a"),Color("7fa03c"),Color("d9b53a"),Color("8a3350"),Color("4f8a3c")]
			for row in 3:
				for i in 2: _crate(s,(i-0.5)*0.58,0.32+(2-row)*0.24,0.34+row*0.36,tints[(row*2+i)%6],0.05 if (row+i)%2 else 0.04)
				s.box(-0.6,0,0.14+row*0.36,0.6,0.32+(2-row)*0.24,0.54+row*0.36,Shaper.WOOD,Color("7d5c3a"))
			for i in 2:
				s.box(-0.42+i*0.6,0.55,1.27,-0.2+i*0.6,0.68,1.28,Shaper.PLAIN,Color("f2cf4a"))
		"米袋":
			for q in [[-0.32,0,0.4],[0.32,0,0.42],[-0.3,0.2,0.4],[0.32,0.2,0.4],[0.0,0.4,0.38]]:
				s.ell(Vector3(q[0],q[1]+0.12,q[2]),Vector3(0.31,0.13,0.2),12,7,Shaper.CLOTH,s.vary(Color("e4dcc4"),0.08))
				s.box(q[0]-0.12,q[1]+0.2,q[2]-0.08,q[0]+0.12,q[1]+0.252,q[2]+0.1,Shaper.PLAIN,Color("b8483a"))
			for i in 3: s.tube(Vector3(-0.35+i*0.24,0,0.86),Vector3(-0.35+i*0.24,0.3,0.86),0.09,0.09,12,Shaper.GLOSS,Color("e0b23c"),true)
		"花桶":
			for i in 5:
				var o := Vector3(-0.48+i*0.24,0,0.35+(i%2)*0.34)
				s.tube(o,o+Vector3.UP*0.3,0.09,0.12,12,Shaper.METAL,Color("8d9a9c"),true)
				var c: Color = [Color("d8456a"),Color("f0e6d8"),Color("e9b73c"),Color("c23a3a"),Color("9a6ab0")][i]
				for k in 9:
					var p := o+Vector3(s.rnd(-0.13,0.13),s.rnd(0.5,0.72),s.rnd(-0.13,0.13))
					s.tube(o+Vector3.UP*0.28,p,0.006,0.005,4,Shaper.PLAIN,Color("4c7a3f"))
					s.lathe(p,[[0,-0.045],[0.057,0.012],[0.015,0.046]],6,Shaper.PLAIN,s.vary(c,0.12))
					s.leaf(p-Vector3.UP*0.14,Vector3(s.rnd(-1,1),0.4,s.rnd(-1,1)),0.16,0.05,Color("4c7a3f"),0.1,1)
		"餐桌":
			s.tube(Vector3(0,0.7,0.62),Vector3(0,0.74,0.62),0.33,0.33,24,Shaper.WOOD,Color("9c6e44"),true)
			s.tube(Vector3(0,0.02,0.62),Vector3(0,0.7,0.62),0.03,0.03,10,Shaper.METAL,DARK)
			s.tube(Vector3(0,0,0.62),Vector3(0,0.025,0.62),0.2,0.2,18,Shaper.METAL,DARK,true)
			for k: float in [-1,1]:
				var x := k*0.56
				s.box(x-0.18,0.43,0.44,x+0.18,0.46,0.8,Shaper.WOOD,Color("b98e58"))
				s.box(minf(x+k*0.15,x+k*0.18),0.6,0.44,maxf(x+k*0.15,x+k*0.18),0.84,0.8,Shaper.WOOD,Color("b98e58"))
				for q in [[-0.16,0.46],[0.16,0.46],[-0.16,0.78],[0.16,0.78]]: s.tube(Vector3(x+q[0],0,q[1]),Vector3(x+q[0],0.84 if q[0]*k>0 else 0.43,q[1]),0.012,0.012,6,Shaper.METAL,DARK)
			s.lathe(Vector3(0.08,0.74,0.56),[[0.025,0],[0.04,0.08],[0.045,0.1]],12,Shaper.GLOSS,WHITE)
			s.lathe(Vector3(-0.1,0.74,0.68),[[0.03,0],[0.032,0.12],[0.012,0.16],[0.012,0.19]],10,Shaper.GLOSS,Color("7d3023"))
		"蒸笼":
			s.box(-0.5,0,0.2,0.5,0.72,0.8,Shaper.CHROME,STEEL)
			s.box(-0.54,0.72,0.16,0.54,0.76,0.84,Shaper.CHROME,ALU)
			s.box(-0.3,0.18,0.8,0.3,0.5,0.81,Shaper.PLAIN,Color("33383b"))
			for k: float in [-0.25,0.25]:
				for i in 4:
					s.tube(Vector3(k,0.76+i*0.13,0.5),Vector3(k,0.88+i*0.13,0.5),0.22,0.22,20,Shaper.WOOD,Color("c49a5e"))
					s.tube(Vector3(k,0.865+i*0.13,0.5),Vector3(k,0.89+i*0.13,0.5),0.228,0.228,20,Shaper.WOOD,Color("a67a42"),true)
				s.lathe(Vector3(k,1.28,0.5),[[0.225,0],[0.2,0.05],[0.03,0.1],[0.03,0.13],[0.001,0.14]],18,Shaper.WOOD,Color("c49a5e"))
		"转灯":
			s.box(-0.06,1.5,0,0.06,2.2,0.08,Shaper.CHROME,STEEL)
			for y: float in [1.42,2.2]: s.lathe(Vector3(0,y,0.18),[[0.001,0],[0.11,0.02],[0.12,0.07],[0.001,0.1]],16,Shaper.CHROME,ALU)
			var n := 18
			for j in 10:  # 红白蓝斜条
				for i in n:
					var a := i*TAU/n
					var b := (i+1)*TAU/n
					var y0 := 1.5+j*0.07
					var u := Vector3(cos(a),0,sin(a))
					var v := Vector3(cos(b),0,sin(b))
					var c: Color = [Color("c93a34"),WHITE,Color("3560a8"),WHITE][((i+j*2)/3)%4]
					s.patch(Vector3(0,y0,0.18)+u*0.09,Vector3(0,y0,0.18)+v*0.09,Vector3(0,y0+0.07,0.18)+v*0.09,Vector3(0,y0+0.07,0.18)+u*0.09,u,v,v,u,c,Shaper.GLOSS)
		"药柜":
			s.box(-0.42,0,0.12,0.42,1.75,0.62,Shaper.GLOSS,WHITE)
			s.box(-0.36,0.62,0.62,0.36,1.55,0.63,Shaper.GLOSS,Color("27363a"))
			for j in 4:
				for i in 6: s.box(-0.32+i*0.11,0.66+j*0.22,0.63,-0.24+i*0.11,0.82+j*0.22,0.65,Shaper.PLAIN,[Color("3f8f6a"),WHITE,Color("d8a13a"),Color("5a86b8")][(i+j)%4])
			s.box(-0.2,0.24,0.62,0.2,0.42,0.635,Shaper.PLAIN,DARK)
			s.box(-0.42,1.58,0.62,0.42,1.73,0.64,Shaper.PLAIN,Color("2f8a5a"))
		"广告牌":
			for k: float in [-1,1]:
				s.push(Transform3D(Basis(Vector3.RIGHT,-k*0.16),Vector3(0,0,0.62+k*0.2)))
				s.box(-0.3,0,-0.015,0.3,1.0,0.015,Shaper.WOOD,Color("6b4a30"))
				s.box(-0.26,0.14,-0.02,0.26,0.95,0.02,Shaper.PLAIN,Color("2f3b36"))
				for m in 5: s.box(-0.2,0.8-m*0.12,-0.024,0.2-m%3*0.08,0.835-m*0.12,0.024,Shaper.PLAIN,[Color("f2cf4a"),WHITE][mini(m,1)])
				s.pop()

# ───────── 商场 ─────────
# 八米一跨的通高橱窗。玻璃和里面的店由 楼房.gdshader 画，这里是框、台面、门头灯箱
func _mall_window(s: Shaper) -> void:
	var steel := Color("2f3439")
	_b(s,-4,0,0,4,0.36,0.16,Shaper.QUARTZ,Color("4a4745"))
	_b(s,-3.9,0.36,0,3.9,0.42,0.22,Shaper.CHROME,ALU)
	for x: float in [-3.86,-1.93,0,1.93,3.86]: _b(s,x-0.035,0.42,0,x+0.035,4.16,0.12,Shaper.METAL,steel)
	_b(s,-3.9,3.02,0,3.9,3.08,0.1,Shaper.METAL,steel)
	# 店招灯箱：黑底铝框，下沿一条洗墙灯
	_b(s,-3.7,3.3,0,3.7,4.05,0.26,Shaper.METAL,Color("202326"))
	for y: float in [3.26,4.05]: _b(s,-3.74,y,0,3.74,y+0.045,0.3,Shaper.CHROME,ALU)
	for x: float in [-3.74,3.7]: _b(s,x,3.3,0,x+0.045,4.05,0.3,Shaper.CHROME,ALU)
	lit(s,-3.6,3.2,0.12,3.6,3.25,0.22,Color("ffdca6"),1.8)
	# 橱窗里靠前的展台和模特
	for i in 3:
		var x := -2.9+i*1.93
		if i==1: x = 2.9
		s.box(x-0.5,0.42,0.005,x+0.5,0.47,0.1,Shaper.QUARTZ,WHITE)
	_b(s,-4,4.16,0,4,4.24,0.2,Shaper.METAL,steel)

func _mall_pier(s: Shaper) -> void:
	_b(s,-0.5,0,0,0.5,5.2,0.42,Shaper.QUARTZ,Color("b9b0a3"))
	_b(s,-0.56,0,0,0.56,0.5,0.5,Shaper.QUARTZ,Color("5a5552"))
	for i in 5: _b(s,-0.505,1.3+i*0.78,0,0.505,1.316+i*0.78,0.426,Shaper.METAL,Color("6d675f"))
	for x: float in [-0.5,0.46]: _b(s,x,0.5,0,x+0.04,5.2,0.45,Shaper.CHROME,ALU)
	s.box(-0.09,2.5,0.42,0.09,3.1,0.52,Shaper.METAL,DARK)  # 壁灯
	lit(s,-0.07,2.45,0.44,0.07,2.5,0.5,Color("ffdca6"),2.0)
	lit(s,-0.07,3.1,0.44,0.07,3.14,0.5,Color("ffdca6"),2.0)

# 大幅广告的铝框和上下两排射灯，画面由 楼房.gdshader 画
func _billboard(s: Shaper) -> void:
	for x: float in [-5.0,4.82]: _b(s,x,-6,0,x+0.18,6,0.32,Shaper.GLOSS,ALU)
	for y: float in [-6.0,5.82]: _b(s,-5,y,0,5,y+0.18,0.32,Shaper.GLOSS,ALU)
	for x: float in [-4.84,4.76]: _b(s,x,-5.82,0,x+0.08,5.82,0.18,Shaper.METAL,DARK)
	for y: float in [-5.84,5.76]: _b(s,-4.82,y,0,4.82,y+0.08,0.18,Shaper.METAL,DARK)
	for i in 5:
		var x := -4+i*2.0
		s.path([Vector3(x,-6,0.2),Vector3(x,-6.15,0.7),Vector3(x,-6.1,1.05)],0.03,6,Shaper.METAL,DARK)
		s.box(x-0.22,-6.14,0.95,x+0.22,-6.0,1.2,Shaper.METAL,DARK)
		lit(s,x-0.2,-6.0,0.97,x+0.2,-5.985,1.18,Color("fff0cf"),2.5)

func _skylight(s: Shaper) -> void:
	s.box(-6,0,-3,6,0.7,3,Shaper.CONCRETE,Color("a5a097"))
	for i in 8:
		var x0 := -5.8+i*1.45
		for k: float in [-1,1]:
			s.quad(Vector3(x0+0.05,0.7,k*2.8),Vector3(x0+1.4,0.7,k*2.8),Vector3(x0+1.4,2.2,0),Vector3(x0+0.05,2.2,0),Vector3(0,0.88,k*0.47),Shaper.GLOSS,Color("7d98a6"))
	for i in 9:
		var x := -5.8+i*1.45
		for k: float in [-1,1]: s.tube(Vector3(x,0.72,k*2.82),Vector3(x,2.24,0),0.05,0.05,6,Shaper.GLOSS,WHITE)
	s.tube(Vector3(-5.8,2.24,0),Vector3(5.8,2.24,0),0.07,0.07,8,Shaper.GLOSS,WHITE,true)
	for x: float in [-5.8,5.8]: s.quad(Vector3(x,0.7,-2.8),Vector3(x,0.7,2.8),Vector3(x,2.2,0),Vector3(x,2.2,0),Vector3(signf(x),0,0),Shaper.GLOSS,Color("7d98a6"))

# ───────── 医院、住宅 ─────────
# 医院的带形窗：窗洞由着色器画在正中（宽 0.6、高 0.52），窗与窗之间补深色铝板，上下两道通长的白色遮阳板
func _ribbon(s: Shaper) -> void:
	var h := 0.94    # 半个窗高
	for k: float in [-1,1]:
		_b(s,minf(k*1.17,k*1.95),-h,0,maxf(k*1.17,k*1.95),h,0.06,Shaper.GLOSS,Color("56676f"))
		_b(s,k*1.17-0.035,-h,0,k*1.17+0.035,h,0.12,Shaper.GLOSS,WHITE)
		_b(s,k*0.4-0.02,-h,0,k*0.4+0.02,h,0.07,Shaper.GLOSS,ALU)
		for i in 3: _b(s,k*1.56-0.3,-0.5+i*0.5,0,k*1.56+0.3,-0.485+i*0.5,0.075,Shaper.METAL,DARK)
	_b(s,-1.17,h*0.42,0,1.17,h*0.42+0.045,0.07,Shaper.GLOSS,ALU)
	s.box(0.36,-0.2,0.06,0.39,0.02,0.1,Shaper.PLAIN,DARK)
	_b(s,-1.96,h,0,1.96,h+0.09,0.42,Shaper.GLOSS,WHITE)
	_b(s,-1.96,-h-0.12,0,1.96,-h,0.2,Shaper.GLOSS,WHITE)
	_b(s,-1.96,-h-0.18,0,1.96,-h-0.12,0.08,Shaper.METAL,DARK)

func _rain_hood(s: Shaper) -> void:
	var c := Color("6f9a8c")
	for i in 8:
		var a := -1.15+i*0.2875
		s.quad(Vector3(a,1.05,0.02),Vector3(a+0.2875,1.05,0.02),Vector3(a+0.2875,0.82,0.72),Vector3(a,0.82,0.72),Vector3(0,0.95,0.31),Shaper.GLOSS,c if i%2 else c.lightened(0.12))
	s.box(-1.16,0.79,0.7,1.16,0.84,0.73,Shaper.GLOSS,ALU)
	for x: float in [-1.12,0,1.12]:
		s.tube(Vector3(x,1.03,0.02),Vector3(x,0.81,0.7),0.012,0.012,5,Shaper.CHROME,STEEL)
		s.tube(Vector3(x,0.72,0.02),Vector3(x,0.84,0.6),0.01,0.01,5,Shaper.CHROME,STEEL)

func _flower_shelf(s: Shaper) -> void:
	for z: float in [0.06,0.2,0.34]: s.tube(Vector3(-0.95,-0.85,z),Vector3(0.95,-0.85,z),0.01,0.01,5,Shaper.METAL,DARK)
	s.path([Vector3(-0.95,-0.62,0.02),Vector3(-0.95,-0.62,0.36),Vector3(0.95,-0.62,0.36),Vector3(0.95,-0.62,0.02)],0.01,5,Shaper.METAL,DARK)
	for x: float in [-0.95,-0.32,0.32,0.95]: s.path([Vector3(x,-0.62,0.36),Vector3(x,-0.86,0.36),Vector3(x,-0.86,0.02)],0.01,5,Shaper.METAL,DARK)
	for i in 4:
		var o := Vector3(-0.7+i*0.46,-0.84,0.2)
		s.lathe(o,[[0.06,0],[0.09,0.16],[0.1,0.17],[0.08,0.17]],10,Shaper.PLAIN,Color("a8583a") if i%2 else WHITE)
		for k in 12: s.leaf(o+Vector3.UP*0.15,Vector3(s.rnd(-1,1),s.rnd(0.3,1.3),s.rnd(-1,1)),s.rnd(0.14,0.26),0.06,s.vary(Shaper.C.leaf,0.25),0.2,1)
		if i%2: for k in 4: s.ell(o+Vector3(s.rnd(-0.09,0.09),s.rnd(0.26,0.34),s.rnd(-0.09,0.09)),Vector3.ONE*0.03,6,4,Shaper.PLAIN,Color("d8456a"))

# 高层底下两三层石材外面的壁柱，高 1 米，按层数拉伸
func _pilaster(s: Shaper) -> void:
	_b(s,-0.28,0,0,0.28,1,0.18,Shaper.CONCRETE,Color("b3a894"))
	_b(s,-0.2,0,0,0.2,1,0.23,Shaper.CONCRETE,Color("beb4a1"))

# ───────── 高层的现代立面 ─────────
# 细铝框的窗：一圈薄边、左边一扇平开、右边固定，外头两道护栏
func _window_slim(s: Shaper,fine: bool) -> void:
	var x := 1.02
	var y := 0.755
	for k: float in [-1,1]: _b(s,minf(k*x,k*(x+0.06)),-y,0,maxf(k*x,k*(x+0.06)),y,0.09,Shaper.GLOSS,SLIM)
	_b(s,-x-0.06,y,0,x+0.06,y+0.06,0.13,Shaper.GLOSS,SLIM)
	_b(s,-x-0.1,-y-0.08,0,x+0.1,-y,0.16,Shaper.CONCRETE,Color("c9c4b8"))
	_b(s,-0.03,-y,0,0.03,y,0.06,Shaper.GLOSS,SLIM)
	if not fine: return
	_b(s,-x-0.1,-y-0.1,0,x+0.1,-y-0.08,0.13,Shaper.METAL,DARK)  # 滴水
	for q: float in [-y,y-0.045]: _b(s,-x,q,0,x,q+0.045,0.05,Shaper.GLOSS,SLIM)
	for a: float in [-x,-0.075]: _b(s,a,-y+0.045,0,a+0.045,y-0.045,0.045,Shaper.GLOSS,SLIM)
	_b(s,0.03,0.28,0,x,0.325,0.05,Shaper.GLOSS,SLIM)
	s.box(-0.1,-0.12,0.045,-0.075,0.06,0.08,Shaper.PLAIN,ALU)
	for q: float in [-0.42,-0.2]: s.tube(Vector3(-x,q,0.12),Vector3(x,q,0.12),0.012,0.012,6,Shaper.CHROME,STEEL)
	for k: float in [-1,1]: s.box(k*x-0.015,-0.46,0.05,k*x+0.015,-0.16,0.135,Shaper.CHROME,STEEL)

# 飘窗：挑出半米的玻璃盒子，上下两块板
func _bay_window(s: Shaper) -> void:
	var x := 1.08
	var y := 0.8
	var z := 0.52
	for k: float in [-1,1]:
		_b(s,-x-0.08,minf(k*y,k*(y+0.13)),0,x+0.08,maxf(k*y,k*(y+0.13)),z+0.08,Shaper.CONCRETE,Color("ddd8cc"))
		_b(s,-x-0.1,k*(y+0.13)-0.015,0,x+0.1,k*(y+0.13)+0.015,z+0.1,Shaper.METAL,DARK)
		s.box(k*x-0.035,-y,z-0.07,k*x+0.035,y,z,Shaper.GLOSS,SLIM)
		_b(s,k*x-0.03,-y,0,k*x+0.03,y,0.05,Shaper.GLOSS,SLIM)
		s.box(k*0.4-0.022,-y,z-0.05,k*0.4+0.022,y,z,Shaper.GLOSS,SLIM)
		for q: float in [-y,y-0.045]:
			s.box(k*x-0.025,q,0.05,k*x+0.025,q+0.045,z-0.07,Shaper.GLOSS,SLIM)
		s.glass(Vector3(k*x,-y,0),Vector3(k*x,-y,z-0.02),Vector3(k*x,y,z-0.02),Vector3(k*x,y,0),Vector3(k,0,0))
	for q: float in [-y,y-0.045,-0.3]: s.box(-x,q,z-0.055,x,q+0.045,z-0.005,Shaper.GLOSS,SLIM)
	s.glass(Vector3(-x,-y,z-0.025),Vector3(x,-y,z-0.025),Vector3(x,y,z-0.025),Vector3(-x,y,z-0.025),Vector3.BACK)
	s.box(-0.95,-y,0.04,-0.35,-y+0.09,0.44,Shaper.CLOTH,Color("b9a98c"))  # 窗台上的坐垫

# 高层的封阳台：楼板边、深灰细框、栏板外面一层横百叶
func _balcony_slim(s: Shaper) -> void:
	var w := 1.7
	var z := BAY
	_b(s,-w-0.05,-0.14,0,w+0.05,0.1,z+0.08,Shaper.CONCRETE,Color("ddd8cc"))
	_b(s,-w-0.03,2.62,0,w+0.03,2.7,z+0.06,Shaper.GLOSS,SLIM)
	_b(s,-w-0.03,0.93,0,w+0.03,0.99,z+0.07,Shaper.GLOSS,SLIM)
	for i in 6: s.box(-w+0.04,0.16+i*0.125,z,w-0.04,0.225+i*0.125,z+0.035,Shaper.GLOSS,Color("8d9498"))
	for i in 5:
		var x := lerpf(-w+0.025,w-0.025,i/4.0)
		s.box(x-0.025,0.1,z,x+0.025,2.62,z+0.05,Shaper.GLOSS,SLIM)
	s.box(-w,2.1,z,w,2.14,z+0.045,Shaper.GLOSS,SLIM)
	for k: float in [-1,1]: for q: float in [0.05,z/2]:
		s.box(k*w-0.03,0.99,q-0.02,k*w+0.03,2.62,q+0.02,Shaper.GLOSS,SLIM)

# 空调机位：小挑板上罩一圈百叶，外机藏在里头
func _ac_box(s: Shaper) -> void:
	var c := Color("c3c7c8")
	_b(s,-0.4,-0.1,0,0.4,-0.02,0.54,Shaper.CONCRETE,Color("ddd8cc"))
	_b(s,-0.36,-0.02,0,0.36,0.74,0.4,Shaper.PLAIN,Color("33383b"))
	for k: float in [-1,1]: s.box(k*0.37-0.025,-0.02,0,k*0.37+0.025,0.8,0.52,Shaper.GLOSS,c)
	for i in 9: s.box(-0.35,0.02+i*0.085,0.47,0.35,0.06+i*0.085,0.5,Shaper.GLOSS,c)
	_b(s,-0.395,0.78,0,0.395,0.82,0.53,Shaper.GLOSS,c)

# ───────── 楼脚、管线和屋顶 ─────────
# 散水：往外斜的一圈水泥，外沿一道明沟。沿 X 拉伸到墙长
func _apron(s: Shaper) -> void:
	var c := Color("a8a398")
	s.hexa([Vector3(-0.5,-0.15,0),Vector3(0.5,-0.15,0),Vector3(0.5,-0.15,0.85),Vector3(-0.5,-0.15,0.85),
		Vector3(-0.5,0.11,0),Vector3(0.5,0.11,0),Vector3(0.5,0.06,0.85),Vector3(-0.5,0.06,0.85)],Shaper.CONCRETE,c)
	s.box(-0.5,-0.15,0.85,0.5,0.025,1.05,Shaper.CONCRETE,Color("55534d"))
	s.box(-0.5,-0.15,1.05,0.5,0.07,1.15,Shaper.CONCRETE,c)

func _gas_tee(s: Shaper) -> void:
	s.tube(Vector3(0,0,0.07),Vector3(0.34,0,0.07),0.016,0.016,6,Shaper.GLOSS,GAS)
	s.tube(Vector3(0.34,0,0.07),Vector3(0.34,0,0),0.016,0.016,6,Shaper.GLOSS,GAS)
	s.box(0.12,-0.03,0.04,0.2,0.03,0.1,Shaper.METAL,STEEL)
	s.box(0.15,0.02,0.055,0.17,0.09,0.085,Shaper.PLAIN,Color("b92f24"))
	s.box(-0.035,-0.32,0,0.035,-0.29,0.1,Shaper.METAL,DARK)

# 女儿墙上的避雷带，一段四米。原点在屋面，y 和 檐口 的压顶对上
func _lightning(s: Shaper) -> void:
	s.tube(Vector3(-2,1.07,-0.1),Vector3(2,1.07,-0.1),0.012,0.012,5,Shaper.METAL,STEEL)
	for i in 4: s.tube(Vector3(-1.5+i,0.9,-0.1),Vector3(-1.5+i,1.07,-0.1),0.01,0.01,4,Shaper.METAL,STEEL)

# 屋顶楼梯间的铁门，带小雨檐、壁灯，旁边一架上屋顶的爬梯
func _roof_door(s: Shaper) -> void:
	_b(s,-0.55,0,0,0.55,2.12,0.06,Shaper.METAL,DARK)
	_b(s,-0.47,0.06,0,0.47,2.04,0.09,Shaper.METAL,Color("5d7f78"))
	for y: float in [0.25,1.15]: s.box(-0.36,y,0.09,0.36,y+0.7,0.105,Shaper.METAL,Color("6d9088"))
	s.box(0.34,1.0,0.09,0.39,1.14,0.15,Shaper.CHROME,STEEL)
	s.box(-0.8,2.2,0,0.8,2.29,0.7,Shaper.CONCRETE,TRIM)
	s.box(-0.65,0,0,0.65,0.1,0.55,Shaper.CONCRETE,Color("a5a097"))
	lit(s,-0.09,2.1,0.07,0.09,2.17,0.16,Color("ffe3b0"),-1.6)
	for x: float in [1.0,1.4]: s.tube(Vector3(x,0.3,0.16),Vector3(x,3.1,0.16),0.018,0.018,6,Shaper.METAL,STEEL)
	for i in 9: s.tube(Vector3(1.0,0.45+i*0.3,0.16),Vector3(1.4,0.45+i*0.3,0.16),0.012,0.012,5,Shaper.METAL,STEEL)

func _dish(s: Shaper) -> void:
	s.box(-0.22,0,-0.22,0.22,0.1,0.22,Shaper.CONCRETE,Color("9c978c"))
	s.tube(Vector3(0,0.1,0),Vector3(0,0.75,0),0.028,0.028,8,Shaper.METAL,STEEL)
	s.push(Transform3D(Basis(Vector3.RIGHT,0.85),Vector3(0,0.95,0.05)))
	s.lathe(Vector3.ZERO,[[0.02,0],[0.22,0.03],[0.38,0.1],[0.47,0.18]],18,Shaper.GLOSS,WHITE)   # 背面
	s.lathe(Vector3.UP*0.012,[[0.47,0.18],[0.38,0.1],[0.22,0.03],[0.02,0]],18,Shaper.GLOSS,Color("cfd2d0"))
	for i in 3:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)
		s.tube(a*0.44+Vector3.UP*0.17,Vector3.UP*0.55,0.008,0.008,4,Shaper.METAL,STEEL)
	s.tube(Vector3.UP*0.5,Vector3.UP*0.62,0.04,0.035,8,Shaper.PLAIN,WHITE,true)
	s.pop()

# ───────── 写字楼幕墙 ─────────
# 每层一道横向铝合金遮阳板：三片翼、两头收口。沿 X 拉伸到墙长
func _sunshade(s: Shaper) -> void:
	for i in 3: s.box(-0.5,-0.012-i*0.02,0.13+i*0.16,0.5,0.03-i*0.02,0.25+i*0.16,Shaper.GLOSS,Color("d3d6d6"))
	_b(s,-0.5,-0.09,0,0.5,0.06,0.13,Shaper.GLOSS,Color("b9bec0"))
	s.box(-0.5,-0.08,0.57,0.5,0.0,0.62,Shaper.GLOSS,Color("d3d6d6"))

# 上悬的开启扇，底边推出去一截。原点在这一格玻璃的底边正中（格宽 1.6、层高 3.7）
func _vent(s: Shaper) -> void:
	s.push(Transform3D(Basis(Vector3.RIGHT,-0.2),Vector3(0,2.5,0.07)))
	s.box(-0.7,-1.2,-0.01,0.7,0,0.0,Shaper.GLOSS,Color("41586a"))
	for k: float in [-0.72,0.68]: s.box(k,-1.22,-0.03,k+0.04,0.02,0.03,Shaper.METAL,Color("2f383e"))
	for y: float in [-1.22,-0.02]: s.box(-0.72,y,-0.03,0.72,y+0.04,0.03,Shaper.METAL,Color("2f383e"))
	s.pop()
	for k: float in [-0.66,0.66]: s.tube(Vector3(k,1.55,0.05),Vector3(k,1.42,0.27),0.01,0.01,5,Shaper.CHROME,STEEL)

# 屋顶边上的擦窗机：轨道、底座、转臂、吊篮。+Z 朝外
func _cradle(s: Shaper) -> void:
	for z: float in [-3.2,-1.8]: s.box(-6,0,z-0.06,6,0.18,z+0.06,Shaper.METAL,STEEL)
	s.box(-1.1,0.18,-3.4,1.1,0.5,-1.6,Shaper.METAL,Color("c9762a"))
	s.box(-0.75,0.5,-3.3,0.75,1.9,-1.9,Shaper.GLOSS,Color("d8872f"))
	for i in 5: s.box(0.75,0.8+i*0.18,-3.1,0.77,0.88+i*0.18,-2.1,Shaper.METAL,DARK)
	s.tube(Vector3(0,1.9,-2.6),Vector3(0,3.4,-2.6),0.22,0.18,12,Shaper.GLOSS,WHITE,true)
	s.tube(Vector3(0,3.3,-3.4),Vector3(0,4.0,1.4),0.14,0.09,10,Shaper.GLOSS,Color("d8872f"),true)
	for x: float in [-1.2,1.2]:
		s.tube(Vector3(0,3.98,1.3),Vector3(x,3.9,1.3),0.05,0.05,6,Shaper.METAL,STEEL)
		s.tube(Vector3(x,3.9,1.3),Vector3(x,2.6,1.3),0.01,0.01,4,Shaper.METAL,DARK)
	s.box(-1.4,1.6,0.95,1.4,1.66,1.65,Shaper.METAL,STEEL)
	for y: float in [2.1,2.6]: for z: float in [0.97,1.63]: s.tube(Vector3(-1.4,y,z),Vector3(1.4,y,z),0.02,0.02,6,Shaper.METAL,Color("c9762a"))
	for x: float in [-1.4,0,1.4]: for z: float in [0.97,1.63]: s.tube(Vector3(x,1.6,z),Vector3(x,2.6,z),0.02,0.02,6,Shaper.METAL,Color("c9762a"))

# ───────── 人行道 ─────────
# 树池：一圈花岗岩边石，里面铸铁箅子，正中留出树干。y=0 是路面，步道面高 0.058
func _tree_pit(s: Shaper) -> void:
	var stone := Color("b9b3a8")
	s.box(-0.52,0.05,-0.52,0.52,0.066,0.52,Shaper.SOIL,Shaper.C.soil)
	for k: float in [-1,1]:
		s.box(-0.62,0.03,k*0.57-0.05,0.62,0.1,k*0.57+0.05,Shaper.KERB,stone)
		s.box(k*0.57-0.05,0.03,-0.52,k*0.57+0.05,0.1,0.52,Shaper.KERB,stone)
		s.box(k*0.25-0.018,0.066,-0.5,k*0.25+0.018,0.09,0.5,Shaper.METAL,DARK)
		for i in 11:
			var z := -0.45+i*0.09
			s.box(minf(k*0.27,k*0.5),0.07,z-0.016,maxf(k*0.27,k*0.5),0.088,z+0.016,Shaper.METAL,Color("4a4f50"))
	for k: float in [-1,1]: for i in 3: s.box(-0.23,0.07,k*(0.29+i*0.09)-0.016,0.23,0.088,k*(0.29+i*0.09)+0.016,Shaper.METAL,Color("4a4f50"))

# 灯杆上的一对道旗：杆在原点，旗面顺着街
func _banner(s: Shaper) -> void:
	var blue := Color("2b5f9e")
	for k: float in [-1,1]:
		for y: float in [3.7,5.2]: s.tube(Vector3(k*0.1,y,0),Vector3(k*0.78,y,0),0.016,0.014,6,Shaper.METAL,STEEL)
		var a := minf(k*0.16,k*0.74)
		var b := maxf(k*0.16,k*0.74)
		s.box(a,3.72,-0.008,b,5.18,0.008,Shaper.CLOTH,blue)
		s.box(a,3.72,-0.011,b,4.05,0.011,Shaper.CLOTH,Color("e6e0cf"))
		var o := Vector3((a+b)/2,4.62,0)
		s.tube(o-Vector3.BACK*0.013,o+Vector3.BACK*0.013,0.2,0.2,20,Shaper.CLOTH,Color("e9c25a"),true)
		s.tube(o-Vector3.BACK*0.016,o+Vector3.BACK*0.016,0.13,0.13,18,Shaper.CLOTH,blue,true)
		for i in 3: s.box(a+0.08,3.8+i*0.07,-0.014,b-0.08-i*0.08,3.83+i*0.07,0.014,Shaper.CLOTH,blue)
