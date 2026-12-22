extends RefCounted
## 走近才挂上去的楼房零件：窗套、封阳台、空调外机、防盗网、单元门、临街铺面……
## 都按标准开间画，单位是米，贴墙的一面在 z=0，+Z 朝外；摆的时候再按实际开间略微拉伸。
const TRIM := Color("dfd6c5")
const DARK := Color("3d464d")
const ALU := Color("c4c8ca")
const WHITE := Color("e6e4dc")
const STEEL := Color("9aa0a4")
const SIZE := {"窗":Vector2(2.04,1.51),"窗简":Vector2(2.04,1.51),"窗窄":Vector2(0.95,1.51),"防盗网":Vector2(2.04,1.51),"底层大窗":Vector2(3.2,1.62),"大窗":Vector2(3.2,1.62),
	"阳台":Vector2(3.4,2.9),"阳台简":Vector2(3.4,2.9),"铺面":Vector2(4.2,3.6)}
const BAY := 1.1       # 封阳台挑出去多少，与 楼房.gdshader 一致
const SHOPFRONTS := 4  # 铺面有几种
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
		_: _shopfront(s,int(key.trim_prefix("铺面")))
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
func _shopfront(s: Shaper,i: int) -> void:
	var accent: Color = [Color("a63a2c"),Color("2f5b86"),Color("3f7566"),Color("4a4038")][i]
	for k: float in [-1,1]:
		s.box(k*2.1-0.13,0,0,k*2.1+0.13,2.5,0.2,Shaper.WALL_TILE,Color("bdb3a4"))
		s.box(k*2.1-0.16,0,0,k*2.1+0.16,0.28,0.25,Shaper.CONCRETE,Color("8f8a81"))
	var door: float = [0.0,-1.15,1.15,0.0][i]
	# 橱窗：下面一截踢脚，竖梃、横梃
	for q in [[-1.95,door-0.8],[door+0.8,1.95]]:
		if q[1]-q[0]<0.2: continue
		_b(s,q[0],0,0,q[1],0.42,0.14,Shaper.WALL_TILE,accent)
		_b(s,q[0],0.42,0,q[1],0.48,0.2,Shaper.GLOSS,ALU)
		_b(s,q[0],2.02,0,q[1],2.07,0.1,Shaper.GLOSS,ALU)
		_b(s,q[0],2.36,0,q[1],2.42,0.1,Shaper.GLOSS,ALU)
		var n := maxi(1,roundi((q[1]-q[0])/0.95))
		for j in n+1:
			var x := lerpf(q[0]+0.025,q[1]-0.025,float(j)/n)
			_b(s,x-0.025,0.48,0,x+0.025,2.38,0.1,Shaper.GLOSS,ALU)
		for j in n:  # 贴在玻璃上的海报
			if (i+j)%2: continue
			var x := lerpf(q[0],q[1],(j+0.5)/n)
			s.box(x-0.27,0.95,0,x+0.27,1.7,0.035,Shaper.PLAIN,WHITE)
			s.box(x-0.23,1.25,0.035,x+0.23,1.66,0.04,Shaper.PLAIN,accent)
			for m in 3: s.box(x-0.2,1.02+m*0.07,0.035,x+0.2-m*0.09,1.05+m*0.07,0.04,Shaper.PLAIN,DARK)
	# 对开玻璃门
	for k: float in [-1,1]:
		var a := door+k*0.78
		_b(s,minf(a,a-k*0.06),0.1,0,maxf(a,a-k*0.06),2.4,0.16,Shaper.GLOSS,DARK)
		var b := door+k*0.03
		for x: float in [b,door+k*0.68]: _b(s,minf(x,x+k*0.05),0.12,0,maxf(x,x+k*0.05),2.14,0.12,Shaper.GLOSS,DARK)
		for y in [0.12,2.09]: _b(s,minf(b,a),y,0,maxf(b,a),y+(0.16 if y<1 else 0.05),0.12,Shaper.GLOSS,DARK)
		s.path([Vector3(door+k*0.13,0.85,0.12),Vector3(door+k*0.13,0.85,0.19),Vector3(door+k*0.13,1.45,0.19),Vector3(door+k*0.13,1.45,0.12)],0.016,8,Shaper.CHROME,STEEL)
	_b(s,door-0.8,2.34,0,door+0.8,2.4,0.16,Shaper.GLOSS,DARK)
	s.box(door-0.95,0,0,door+0.95,0.1,0.7,Shaper.CONCRETE,Color("a5a097"))
	s.box(door-0.6,0.1,0.12,door+0.6,0.115,0.6,Shaper.PLAIN,accent.darkened(0.3))
	# 雨篷：两种做法，弧面布篷和玻璃挑檐
	if i%2==0:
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
	else:
		s.box(-2.0,2.44,0.05,2.0,2.48,1.1,Shaper.GLOSS,Color("6d8792"))
		s.box(-2.02,2.41,1.08,2.02,2.51,1.13,Shaper.METAL,DARK)
		for x in [-1.9,-0.65,0.65,1.9]:
			s.box(x-0.025,2.36,0,x+0.025,2.44,1.08,Shaper.METAL,DARK)
			s.tube(Vector3(x,3.05,0.27),Vector3(x,2.5,0.95),0.012,0.012,6,Shaper.CHROME,STEEL)
	# 招牌四周的边框。招牌面的颜色由 楼房.gdshader 画，门头比墙凸出 0.28
	for y in [2.5,3.4]: s.box(-2.06,y,0.2,2.06,y+0.05,0.34,Shaper.GLOSS,ALU)
	for x in [-2.06,2.01]: s.box(x,2.5,0.2,x+0.05,3.45,0.34,Shaper.GLOSS,ALU)
	for x in [-1.4,0,1.4]:
		s.path([Vector3(x,3.45,0.28),Vector3(x,3.62,0.4),Vector3(x,3.62,0.72),Vector3(x,3.55,0.78)],0.013,6,Shaper.METAL,DARK)
		s.tube(Vector3(x,3.56,0.77),Vector3(x,3.46,0.7),0.035,0.085,10,Shaper.METAL,DARK,true,Shaper.PLAIN,WHITE)
