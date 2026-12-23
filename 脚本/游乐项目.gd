extends RefCounted
## 摩天轮、旋转木马、海盗船、跳楼机。每台的原点在自己地面正中，正门朝 +Z。
const Ride := preload("res://脚本/游乐设施.gd")

# ═════════ 摩天轮：一直慢慢转，座舱到了底下就能上下 ═════════
class Wheel extends "res://脚本/游乐设施.gd":
	const HUB := 26.6
	const R := 22.5
	const N := 18
	const HANG := 2.72         # 吊点到舱底
	const PACE := TAU/170.0    # 正常一圈不到三分钟
	const DOOR := 0.17         # 离最低点多少弧度以内开着门
	var angle := 0.0
	var speed := PACE
	var rim := Node3D.new()
	var cabins: Array[Node3D] = []

	func _init() -> void:
		title = "摩天轮"
		price = 10
		running = true

	func build() -> void:
		rim.position = Vector3(0,HUB,0)
		add_child(rim)
		var s := Shaper.quick()
		var lamps := []
		for z: float in [-1.25,1.25]:
			for k in 2:
				var r := R-k*2.2
				var n := N*3
				for i in n:
					var a := i*TAU/n
					var b := (i+1)*TAU/n
					var p := Vector3(sin(a)*r,-cos(a)*r,z)
					var q := Vector3(sin(b)*r,-cos(b)*r,z)
					s.tube(p,q,0.13,0.13,6,Shaper.PAINT,CREAM)
					if k==0: lamps.append(p+Vector3(0,0,signf(z)*0.16))
					elif i%3==0: s.tube(p,Vector3(sin(a)*R,-cos(a)*R,z),0.07,0.07,5,Shaper.PAINT,CREAM)
					if k==0 and i%3!=0: s.tube(p,Vector3(sin(a)*(R-2.2),-cos(a)*(R-2.2),z),0.05,0.05,5,Shaper.PAINT,CREAM)
			for i in N:
				var a := i*TAU/N
				var out := Vector3(sin(a),-cos(a),0)
				s.tube(out*1.3+Vector3(0,0,z*1.5),out*(R-2.2)+Vector3(0,0,z),0.09,0.07,6,Shaper.PAINT,Color("e9eef2"))
				for k in 7: lamps.append(out*(3.0+k*2.6)+Vector3(0,0,lerpf(z*1.5,z,(3.0+k*2.6)/R)+signf(z)*0.14))
		for i in N:
			var a := i*TAU/N
			var p := Vector3(sin(a)*R,-cos(a)*R,0)
			s.tube(p+Vector3(0,0,-1.4),p+Vector3(0,0,1.4),0.09,0.09,8,Shaper.METAL,STEEL)
			s.tube(p*0.9+Vector3(0,0,-1.25),p*0.9+Vector3(0,0,1.25),0.06,0.06,6,Shaper.PAINT,CREAM)
		s.tube(Vector3(0,0,-2.6),Vector3(0,0,2.6),1.35,1.35,24,Shaper.PAINT,RED,true)
		s.tube(Vector3(0,0,-2.75),Vector3(0,0,2.75),0.7,0.7,18,Shaper.PAINT,GOLD,true)
		done(s,"轮圈",rim)
		bulbs(rim,lamps,0.27,CANDY,0.037,0.35,2600)
		var strips := []
		for z: float in [-1.0,1.0]:
			for i in N:
				var a := i*TAU/N
				var out := Vector3(sin(a),-cos(a),0)
				strips.append([out*2.2+Vector3(0,0,z*1.92),out*(R-2.4)+Vector3(0,0,z*1.32)])
		neon(rim,strips,0.09,CANDY,1.0/N,0.3)
		strips = []
		for z: float in [-1.0,1.0]:
			for i in N*3:
				var a := i*TAU/(N*3)
				var b := (i+1)*TAU/(N*3)
				strips.append([Vector3(sin(a)*(R+0.14),-cos(a)*(R+0.14),z*1.3),Vector3(sin(b)*(R+0.14),-cos(b)*(R+0.14),z*1.3)])
		neon(rim,strips,0.12,["ff7fb0","ffd76a","7fd4ff"],1.0/27,0.45)
		# 吊舱：四面敞着半截，坐两头
		var shells := []
		for c in [RED,GOLD,BLUE,TEAL,PINK,Color("8a63b8")]: shells.append(_cabin(c))
		for i in N:
			var cabin := MeshInstance3D.new()
			cabin.mesh = shells[i%shells.size()]
			add_child(cabin)
			cabins.append(cabin)
			for side: float in [-1.0,1.0]:
				add_seat(cabin,Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(side*0.62,-HANG+0.57,0)),Vector3(2.0,1.6,0.8))
		# 支架和站台
		s = Shaper.quick()
		for z: float in [-3.4,3.4]:
			for x: float in [-9.5,9.5]:
				s.tube(Vector3(x,TOP,z*1.75),Vector3(0,HUB,z*0.72),0.42,0.3,12,Shaper.PAINT,Color("e9eef2"))
				s.solid_box(x-0.9,0,z*1.75-0.9,x+0.9,TOP+0.7,z*1.75+0.9,Shaper.CONCRETE,CREAM)
			s.tube(Vector3(-4.6,HUB*0.52,z*1.22),Vector3(4.6,HUB*0.52,z*1.22),0.18,0.18,10,Shaper.PAINT,Color("e9eef2"))
		var y := TOP+1.1
		s.solid_box(-5.2,0,1.2,5.2,y,4.4,Shaper.PLANK,Color("b98a5a"))
		s.box(-5.2,y,1.2,5.2,y+0.012,1.42,Shaper.PAINT,GOLD)
		stairs(s,Vector3(-1.6,y,4.4),Vector3.BACK,Vector3(3.2,0,0),1.9)
		rail(s,Vector3(-5.1,y,4.3),Vector3(-1.7,y,4.3))
		rail(s,Vector3(1.7,y,4.3),Vector3(5.1,y,4.3))
		for x: float in [-5.1,5.1]: rail(s,Vector3(x,y,1.3),Vector3(x,y,4.3))
		for x: float in [-1.0,1.0]: rail(s,Vector3(x*5.1,y,1.3),Vector3(x*2.4,y,1.3))
		# 转盘底下围起来，免得走进舱底
		for x: float in [-1.0,1.0]: rail(s,Vector3(x*5.2,TOP,1.2),Vector3(x*5.2,TOP,-3.0))
		rail(s,Vector3(-5.2,TOP,-3.0),Vector3(5.2,TOP,-3.0))
		board_sign(s,Vector3(3.6,TOP,6.6))
		done(s,"摩天轮站台")
		_place()

	func _cabin(c: Color) -> Mesh:
		var s := Shaper.quick()
		var f := -HANG
		s.lathe(Vector3.ZERO,[[0.05,f-0.12],[0.75,f-0.08],[1.05,f+0.1],[1.12,f+0.5]],8,Shaper.GLOSS,c)
		s.box(-0.95,f,-0.75,0.95,f+0.05,0.75,Shaper.PLANK,Color("a87a4e"))
		for side: float in [-1.0,1.0]:
			s.box(side*0.62-0.28,f+0.05,-0.62,side*0.62+0.28,f+0.55,0.62,Shaper.PAINT,CREAM)
			s.box(side*0.98-0.05,f+0.3,-0.72,side*0.98+0.05,f+1.05,0.72,Shaper.GLOSS,c)
			for z: float in [-0.72,0.72]:
				s.tube(Vector3(side*0.95,f+0.4,z),Vector3(side*0.95,-0.62,z),0.035,0.035,6,Shaper.METAL,STEEL)
			s.tube(Vector3(-0.95,f+1.05,side*0.76),Vector3(0.95,f+1.05,side*0.76),0.035,0.035,6,Shaper.METAL,STEEL)
			s.tube(Vector3(0,-0.3,side*0.5),Vector3(0,0,0),0.05,0.05,6,Shaper.METAL,STEEL)
		s.lathe(Vector3.ZERO,[[1.32,-0.68],[1.3,-0.6],[0.8,-0.32],[0.12,-0.2],[0.05,-0.05]],12,Shaper.GLOSS,c)
		return s.mesh()

	## 第 i 个舱离最低点转过了多少，-PI 到 PI
	func turn_of(i: int) -> float: return wrapf(angle+i*TAU/N,-PI,PI)

	func _place() -> void:
		rim.rotation.z = angle
		for i in N:
			var a := angle+i*TAU/N
			cabins[i].position = Vector3(sin(a)*R,HUB-cos(a)*R,0)

	func tick(dt: float, open: bool) -> void:
		var goal := PACE if open or rider>=0 else 0.0
		if rider>=0 and cut:   # 有人喊停：转快些送到底下
			goal = clampf(fposmod(-turn_of(floori(rider/2.0)),TAU)*0.4,PACE,0.3)
		speed = move_toward(speed,goal,dt*0.1)
		angle = fposmod(angle+speed*dt,TAU)
		_place()

	func refuse(i: int) -> String:
		return "" if absf(turn_of(floori(i/2.0)))<DOOR else "座舱转到站台前再上"

	func exit_at(i: int) -> Vector3:
		var c := floori(i/2.0)
		if absf(turn_of(c))>DOOR: return Vector3.INF
		return to_global(Vector3(clampf(cabins[c].position.x,-2.0,2.0),TOP+1.12,1.95))

	func hint() -> String:
		if cut: return "师傅把你先转下来"
		return "到站台了　按 E 下来" if absf(turn_of(floori(rider/2.0)))<DOOR else "按 E 喊师傅放你下来"

# ═════════ 旋转木马：台子是真的在转，走上去也会被带着转 ═════════
class Carousel extends "res://脚本/游乐设施.gd":
	const DECK := 0.36
	const EDGE := 7.2
	const LAP := 55.0
	var spin := Node3D.new()
	var horses: Array[Node3D] = []
	var power := 0.0
	var clock := 0.0
	var phase := 0.0

	func _init() -> void:
		title = "旋转木马"
		price = 5

	func build() -> void:
		var s := Shaper.quick()
		s.lathe(Vector3.ZERO,[[8.3,TOP],[7.25,TOP+DECK-0.03]],40,Shaper.PAINT,RED)
		done(s,"木马底座")
		spin.position.y = TOP
		add_child(spin)
		s = Shaper.quick()
		s.lathe(Vector3.ZERO,[[EDGE,0],[EDGE,DECK],[0,DECK]],40,Shaper.PLANK,Color("c49a68"))
		s.lathe(Vector3.ZERO,[[EDGE+0.02,DECK-0.12],[EDGE+0.02,DECK+0.005],[EDGE-0.2,DECK+0.005]],40,Shaper.PAINT,GOLD)
		# 中间的鼓：一块块画着花的镜面
		for i in 12:
			var a := i*TAU/12
			s.at(0,DECK,0,a)
			s.box(-0.62,0,2.1,0.62,3.9,2.3,Shaper.PAINT,CREAM if i%2 else PINK)
			s.box(-0.42,0.7,2.3,0.42,2.9,2.33,Shaper.CHROME,Color("dfe9ee"))
			s.box(-0.62,3.5,2.3,0.62,3.9,2.42,Shaper.PAINT,GOLD)
			s.pop()
		# 伞顶：一瓣红一瓣白，边上一圈垂花
		var lamps := []
		for i in 24:
			var a := i*TAU/24
			var b := (i+1)*TAU/24
			var u := Vector3(sin(a),0,cos(a))
			var w := Vector3(sin(b),0,cos(b))
			var c := RED if i%2 else CREAM
			s.quad(u*8+Vector3.UP*4.7,w*8+Vector3.UP*4.7,w*3+Vector3.UP*6.2,u*3+Vector3.UP*6.2,(u+w+Vector3.UP*4).normalized(),Shaper.PAINT,c)
			s.quad(u*3+Vector3.UP*6.2,w*3+Vector3.UP*6.2,Vector3.UP*7.9,Vector3.UP*7.9,(u+w+Vector3.UP).normalized(),Shaper.PAINT,c)
			s.quad(u*8+Vector3.UP*4.7,w*8+Vector3.UP*4.7,w*8+Vector3.UP*4.05,u*8+Vector3.UP*4.05,(u+w).normalized(),Shaper.PAINT,GOLD if i%2 else RED)
			s.quad(u*8+Vector3.UP*4.6,w*8+Vector3.UP*4.6,w*2.2+Vector3.UP*4.6,u*2.2+Vector3.UP*4.6,Vector3.DOWN,Shaper.PAINT,Color("fbe7c4"))
			for k in 2: lamps.append(u.slerp(w,k*0.5)*8.06+Vector3.UP*4.02)
			for k in 4: lamps.append(u*(3.2+k*1.25)+Vector3.UP*(6.18-k*0.37))
		s.ell(Vector3(0,8.2,0),Vector3(0.35,0.45,0.35),12,8,Shaper.PAINT,GOLD)
		s.tube(Vector3(0,8.5,0),Vector3(0,9.7,0),0.05,0.03,6,Shaper.METAL,GOLD)
		done(s,"木马转台",spin)
		bulbs(spin,lamps,0.15,["ffd76a","fff0c0"],0.125,0.9)
		var coats := ["fbf6ec","e8c9a0","8a5a3c","f4d9e2","cfd8dc"]
		var models := []
		for i in 5: models.append(_horse(Color(coats[i]),Color(CANDY[i])))
		for i in 16:
			var outer := i<10
			var holder := Node3D.new()
			var a := (i*TAU/10) if outer else ((i-10)*TAU/6+0.3)
			var r := 5.75 if outer else 3.75
			holder.position = Vector3(sin(a)*r,DECK,cos(a)*r)
			holder.rotation.y = a-PI/2
			spin.add_child(holder)
			var pole := Shaper.quick()
			pole.tube(Vector3(0,0,-0.12),Vector3(0,4.3,-0.12),0.03,0.03,8,Shaper.CHROME,GOLD)
			done(pole,"杆",holder,160)
			var horse := MeshInstance3D.new()
			horse.mesh = models[i%5]
			holder.add_child(horse)
			horses.append(horse)
			add_seat(horse,Transform3D(Basis.IDENTITY,Vector3(0,1.0,0.12)),Vector3(0.7,1.3,1.5))
		var ground := StaticBody3D.new()
		ground.name = "台面"
		add_child(ground)
		mound(8.3,TOP,EDGE,TOP+DECK)
		for q in [[2.4,4.0,TOP]]:
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = q[0]
			shape.height = q[1]
			cs.shape = shape
			cs.position.y = q[2]+q[1]/2
			ground.add_child(cs)
		s = Shaper.quick()
		board_sign(s,Vector3(6.6,TOP,8.4),0.5)
		done(s,"木马牌子")

	func _horse(c: Color, trim: Color) -> Mesh:
		var s := Shaper.quick()
		var m := Shaper.GLOSS
		s.ell(Vector3(0,0.86,0.05),Vector3(0.2,0.23,0.52),14,9,m,c)
		s.ell(Vector3(0,0.9,0.4),Vector3(0.21,0.24,0.24),12,8,m,c)
		s.tube(Vector3(0,0.95,-0.33),Vector3(0,1.38,-0.62),0.17,0.105,10,m,c)
		s.ell(Vector3(0,1.42,-0.7),Vector3(0.095,0.11,0.19),10,7,m,c)
		s.ell(Vector3(0,1.36,-0.86),Vector3(0.072,0.08,0.11),9,6,m,c)
		for x: float in [-0.055,0.055]:
			s.tube(Vector3(x,1.5,-0.62),Vector3(x*1.25,1.62,-0.62),0.032,0.008,6,m,c)
			s.ell(Vector3(x*1.6,1.45,-0.74),Vector3(0.016,0.022,0.022),6,4,m,DARK)
			# 前腿一只扬着一只蜷着，后腿往后蹬
			var up := x>0
			s.path([Vector3(x*2,0.78,-0.3),Vector3(x*2,0.52,-0.58 if up else -0.46),Vector3(x*2,0.3,-0.42 if up else -0.62)],0.048,7,m,c)
			s.path([Vector3(x*2.2,0.8,0.42),Vector3(x*2.2,0.5,0.5),Vector3(x*2.2,0.22,0.74 if up else 0.64)],0.052,7,m,c)
			s.ell(Vector3(x*2,0.28,-0.42 if up else -0.62),Vector3(0.055,0.05,0.065),7,5,m,trim)
			s.ell(Vector3(x*2.2,0.2,0.74 if up else 0.64),Vector3(0.055,0.05,0.065),7,5,m,trim)
		for k in 6: s.ell(Vector3(0,1.5-k*0.085,-0.53+k*0.055),Vector3(0.045,0.085,0.075),7,5,m,trim)
		for k in 4: s.ell(Vector3(0,0.98-k*0.12,0.62+k*0.05),Vector3(0.06,0.11,0.075),7,5,m,trim)
		s.ell(Vector3(0,1.02,0.08),Vector3(0.215,0.075,0.29),12,6,m,trim)     # 鞍子
		s.ell(Vector3(0,1.1,0.34),Vector3(0.15,0.1,0.06),9,5,m,trim)
		for z: float in [-0.16,0.33]: s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0.87,z))); s.lathe(Vector3.ZERO,[[0.235,-0.025],[0.235,0.025]],14,m,GOLD); s.pop()
		return s.mesh()

	func tick(dt: float, open: bool) -> void:
		if not running and power<=0:
			if not due(dt,open): return
			clock = 0
		clock += dt
		if cut or clock>LAP: running = false
		power = move_toward(power,1.0 if running else 0.0,dt*(0.35 if cut else 0.22))
		var turn := 0.44*power*dt
		spin.rotation.y = wrapf(spin.rotation.y+turn,-PI,PI)
		phase += dt*2.2*power
		for i in horses.size(): horses[i].position.y = 0.16+0.17*sin(phase+i*2.1)
		# 站在台上的人跟着转
		var p: Player = park.player
		if not p.held and not p.riding and not p.flying and not p.locked:
			var q := to_local(p.global_position)
			if Vector2(q.x,q.z).length()<EDGE+0.1 and q.y>TOP+DECK-0.15 and q.y<TOP+DECK+1.6:
				p.global_position = to_global(q.rotated(Vector3.UP,turn))
				p.look_to(p._yaw+turn,p._pitch)
		if not running and power<=0: finish(12.0)

	func refuse(_i: int) -> String: return ""   # 转得慢，追着跨上去也行

	# 在哪儿都能翻身下来，落在马外侧的台面上
	func exit_at(i: int) -> Vector3:
		var holder: Node3D = horses[i].get_parent()
		return holder.global_transform*Vector3(0.95,0.03,0)

	func hint() -> String: return "按 E 翻身下马"

# ═════════ 海盗船 ═════════
class Ship extends "res://脚本/游乐设施.gd":
	const AXLE := 12.0
	const KEEL := 10.6
	const TOPMOST := 1.12
	var hull := Node3D.new()
	var amp := 0.0
	var phase := 0.0
	var clock := 0.0

	func _init() -> void:
		title = "海盗船"
		price = 8
		least = 1.2
		dry = true

	func build() -> void:
		hull.position.y = AXLE
		add_child(hull)
		var s := Shaper.quick()
		var wood := Color("8a4f2c")
		var n := 14
		var half := func(t: float) -> float: return 1.45*sqrt(maxf(0.03,1.0-pow(absf(t),2.6)))
		var low := func(t: float) -> float: return -KEEL+2.3*t*t
		var high := func(t: float) -> float: return -KEEL+1.45+2.5*t*t
		for i in n:
			var a := -1.0+2.0*i/n
			var b := -1.0+2.0*(i+1)/n
			for side: float in [-1.0,1.0]:
				var p0 := Vector3(a*6.4,low.call(a),0)
				var p1 := Vector3(b*6.4,low.call(b),0)
				var q0 := Vector3(a*6.4,lerpf(low.call(a),high.call(a),0.55),side*half.call(a))
				var q1 := Vector3(b*6.4,lerpf(low.call(b),high.call(b),0.55),side*half.call(b))
				var r0 := Vector3(a*6.6,high.call(a),side*half.call(a)*1.05)
				var r1 := Vector3(b*6.6,high.call(b),side*half.call(b)*1.05)
				s.quad(p0,p1,q1,q0,Vector3(0,-0.7,side),Shaper.PLANK,wood)
				s.quad(q0,q1,r1,r0,Vector3(0,0,side),Shaper.PLANK,Color("a8623a"))
				s.tube(r0,r1,0.08,0.08,6,Shaper.PAINT,GOLD)
				s.tube(q0,q1,0.05,0.05,5,Shaper.PAINT,GOLD)
			s.quad(Vector3(a*6.3,low.call(a)+0.5,-half.call(a)*0.9),Vector3(b*6.3,low.call(b)+0.5,-half.call(b)*0.9),Vector3(b*6.3,low.call(b)+0.5,half.call(b)*0.9),Vector3(a*6.3,low.call(a)+0.5,half.call(a)*0.9),Vector3.UP,Shaper.PLANK,Color("b98a5a"))
		# 船头的龙首
		for side: float in [-1.0,1.0]:
			s.path([Vector3(side*6.5,-KEEL+3.6,0),Vector3(side*7.3,-KEEL+4.6,0),Vector3(side*7.5,-KEEL+5.6,0),Vector3(side*8.1,-KEEL+6.1,0)],0.26,9,Shaper.PAINT,GOLD)
			s.ell(Vector3(side*8.25,-KEEL+6.2,0),Vector3(0.55,0.36,0.32),12,8,Shaper.PAINT,GOLD)
			for z: float in [-0.24,0.24]:
				s.ell(Vector3(side*8.35,-KEEL+6.42,z),Vector3.ONE*0.09,8,6,Shaper.GLOSS,RED)
				s.tube(Vector3(side*8.0,-KEEL+6.45,z*0.7),Vector3(side*7.5,-KEEL+7.0,z*1.6),0.07,0.015,6,Shaper.PAINT,CREAM)
		# 吊臂
		for z: float in [-1.75,1.75]:
			for x: float in [-3.6,3.6]: s.tube(Vector3(0,0,z),Vector3(x,-KEEL+2.2,z*0.8),0.17,0.17,10,Shaper.PAINT,Color("e9eef2"))
		s.tube(Vector3(0,0,-2.7),Vector3(0,0,2.7),0.3,0.3,14,Shaper.METAL,STEEL,true)
		s.ell(Vector3(0,0,2.75),Vector3(0.9,0.9,0.12),18,6,Shaper.PAINT,RED)
		s.ell(Vector3(0,0,-2.75),Vector3(0.9,0.9,0.12),18,6,Shaper.PAINT,RED)
		# 一排排对着坐
		for side: float in [-1.0,1.0]:
			for k in 4:
				var x := side*(1.3+k*1.12)
				var t := x/6.4
				var y: float = low.call(t)+0.5
				s.box(x-0.24,y,-1.15,x+0.24,y+0.45,1.15,Shaper.PAINT,RED if k%2 else BLUE)
				s.box(x+side*0.24-0.05,y,-1.15,x+side*0.24+0.05,y+1.0,1.15,Shaper.PAINT,RED if k%2 else BLUE)
				s.tube(Vector3(x-side*0.36,y+0.78,-1.1),Vector3(x-side*0.36,y+0.78,1.1),0.035,0.035,6,Shaper.CHROME,STEEL)
				for z: float in [-0.55,0.55]: add_seat(hull,Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(x,y+0.47,z)),Vector3(0.95,1.1,0.7))
		done(s,"船身",hull)
		var lamps := []
		for i in 27:
			var t := -1.0+i/13.0
			for side: float in [-1.0,1.0]: lamps.append(Vector3(t*6.5,lerpf(low.call(t),high.call(t),0.8),side*(half.call(t)*1.03+0.1)))
		bulbs(hull,lamps,0.17,["ffd76a","ff7a4a"],0.08,0.9)
		var strips := []
		for z: float in [-1.0,1.0]:
			for x: float in [-1.0,1.0]:
				for k in 4: strips.append([Vector3(x*6.4,TOP-AXLE,z*3.42).lerp(Vector3(0,0,z*2.8),k/4.0)+Vector3.UP*AXLE,Vector3(x*6.4,TOP-AXLE,z*3.42).lerp(Vector3(0,0,z*2.8),(k+1)/4.0)+Vector3.UP*AXLE])
		neon(self,strips,0.1,["5fe0d0"],0.25,0.5)
		s = Shaper.quick()
		for z: float in [-2.5,2.5]:
			for x: float in [-6.4,6.4]:
				s.tube(Vector3(x,TOP,z*1.25),Vector3(0,AXLE,z),0.34,0.26,12,Shaper.PAINT,TEAL)
				s.solid_box(x-0.7,0,z*1.25-0.6,x+0.7,TOP+0.5,z*1.25+0.6,Shaper.CONCRETE,CREAM)
		s.solid_box(-6.0,0,-1.0,6.0,TOP+0.25,1.0,Shaper.CONCRETE,Color("8d9498"))
		# 站台在南面，和船舷一般高
		var y := TOP+1.3
		s.solid_box(-5.6,0,1.75,5.6,y,2.35,Shaper.PLANK,Color("b98a5a"))
		s.solid_box(-5.6,0,2.35,5.6,y,5.2,Shaper.PLANK,Color("b98a5a"))
		s.box(-5.6,y,1.75,5.6,y+0.012,1.95,Shaper.PAINT,GOLD)
		stairs(s,Vector3(-1.5,y,5.2),Vector3.BACK,Vector3(3.0,0,0),2.1)
		rail(s,Vector3(-5.5,y,5.1),Vector3(-1.6,y,5.1))
		rail(s,Vector3(1.6,y,5.1),Vector3(5.5,y,5.1))
		for x: float in [-5.5,5.5]: rail(s,Vector3(x,y,1.9),Vector3(x,y,5.1))
		# 摆到的地方围一圈
		for x: float in [-1.0,1.0]:
			rail(s,Vector3(x*12.5,TOP,-4.2),Vector3(x*12.5,TOP,5.2))
			rail(s,Vector3(x*12.5,TOP,5.2),Vector3(x*5.7,TOP,5.2))
		rail(s,Vector3(-12.5,TOP,-4.2),Vector3(12.5,TOP,-4.2))
		board_sign(s,Vector3(3.6,TOP,7.4))
		done(s,"海盗船站台")

	func tick(dt: float, open: bool) -> void:
		if not running:
			if not due(dt,open): return
			clock = 0
			phase = 0
		clock += dt
		var ending := cut or clock>42
		amp = move_toward(amp,0.0 if ending else TOPMOST,dt*(0.22 if cut else 0.1))
		phase += dt*1.02
		hull.rotation.z = amp*sin(phase)
		park.roar(self,absf(cos(phase))*amp/TOPMOST)
		if ending and amp<=0:
			hull.rotation.z = 0
			finish()

	func exit_at(i: int) -> Vector3:
		if absf(hull.rotation.z)>0.03 or running and amp>0.03: return Vector3.INF
		return to_global(Vector3(clampf(seats[i].at.origin.x,-4.8,4.8),TOP+1.33,2.75))

	func hint() -> String: return "" if not running else "正在收船，扶好" if cut else "按 E 喊停"

# ═════════ 跳楼机 ═════════
class Tower extends "res://脚本/游乐设施.gd":
	const HIGH := 31.0
	const BRAKE := 10.5     # 掉到这么高开始刹
	const FLOOR := 0.62
	var ring := Node3D.new()
	var speed := 0.0
	var phase := "停"
	var hold := 0.0

	func _init() -> void:
		title = "跳楼机"
		price = 10
		least = 1.3
		dry = true

	func build() -> void:
		var s := Shaper.quick()
		s.lathe(Vector3.ZERO,[[5.0,TOP],[3.9,TOP+0.42],[1.2,TOP+0.42]],28,Shaper.PLANK,Color("b98a5a"))
		s.lathe(Vector3.ZERO,[[1.7,TOP+0.4],[1.7,TOP+1.2],[1.1,TOP+1.5]],16,Shaper.PAINT,DARK)
		var lamps := []
		for i in 4:
			var a := i*TAU/4+PI/4
			var o := Vector3(cos(a),0,sin(a))*0.85
			var b := a+TAU/4
			var w := Vector3(cos(b),0,sin(b))*0.85
			s.tube(o,o+Vector3.UP*35,0.12,0.12,8,Shaper.PAINT,RED)
			for k in 17:
				var y := 1.0+k*2
				s.tube(o+Vector3.UP*y,w+Vector3.UP*y,0.05,0.05,5,Shaper.PAINT,CREAM)
				s.tube(o+Vector3.UP*y,w+Vector3.UP*(y+2),0.045,0.045,5,Shaper.PAINT,CREAM)
			for k in 34: lamps.append(o*1.16+Vector3.UP*(1.5+k))
		var strips := []
		for i in 4:
			var a := i*TAU/4+PI/4
			var o := Vector3(cos(a),0,sin(a))*1.0
			for k in 17: strips.append([o+Vector3.UP*(1.2+k*2),o+Vector3.UP*(3.1+k*2)])
		neon(self,strips,0.1,["ff4f5e"],0.059,0.9)
		s.lathe(Vector3(0,35,0),[[0.1,0],[1.7,0],[1.9,0.5],[1.5,1.3],[0.1,2.4]],16,Shaper.PAINT,GOLD)
		s.tube(Vector3(0,37,0),Vector3(0,40,0),0.05,0.02,6,Shaper.METAL,STEEL)
		s.col(-0.95,0,-0.95,0.95,36,0.95)
		bulbs(self,lamps,0.2,["ff5a4a","ffd76a"],0.03,1.1,2600)
		board_sign(s,Vector3(-3.2,TOP,5.7))
		done(s,"跳楼机塔身")
		mound(5.0,TOP,3.9,TOP+0.42)
		add_child(ring)
		ring.position.y = TOP+0.42
		s = Shaper.quick()
		s.lathe(Vector3.ZERO,[[1.25,0.35],[1.75,0.35],[1.75,1.9],[1.25,1.9]],24,Shaper.GLOSS,BLUE)
		s.lathe(Vector3.ZERO,[[1.77,1.5],[1.77,1.7]],24,Shaper.PAINT,GOLD)
		for i in 12:
			s.at(0,0,0,i*TAU/12)
			s.box(-0.24,FLOOR-0.12,-2.3,0.24,FLOOR,-1.75,Shaper.PAINT,DARK)
			s.box(-0.24,FLOOR,-1.85,0.24,FLOOR+0.95,-1.72,Shaper.PAINT,RED if i%2 else GOLD)
			for x: float in [-0.17,0.17]: s.path([Vector3(x,FLOOR+1.0,-1.8),Vector3(x,FLOOR+0.85,-2.12),Vector3(x,FLOOR+0.3,-2.2)],0.035,6,Shaper.PAINT,DARK)
			s.pop()
			add_seat(ring,Transform3D(Basis(Vector3.UP,i*TAU/12),Basis(Vector3.UP,i*TAU/12)*Vector3(0,FLOOR+0.02,-2.02)),Vector3(0.56,1.1,0.7))
		done(s,"跳楼机座圈",ring)

	func height() -> float: return ring.position.y-TOP-0.42

	func tick(dt: float, open: bool) -> void:
		if not running:
			if not due(dt,open): return
			phase = "升"
		var y := height()
		match phase:
			"升":
				speed = move_toward(speed,-3.0 if cut else 3.4,dt*4)
				if y>=HIGH-0.01 and not cut:   # 存成单精度会差一点点，不能要求正好相等
					phase = "停顶"
					hold = randf_range(1.2,3.6)   # 什么时候掉谁也不知道
					speed = 0
				elif cut and y<=0: phase = "到"
			"停顶":
				hold -= dt
				if cut: phase = "升"
				elif hold<=0:
					phase = "掉"
					park.scream(self)
			"掉":
				if y>BRAKE: speed -= 9.8*dt
				else: speed = -maxf(1.3,sqrt(maxf(0,y)/BRAKE)*20.0)
				if y<=0.02: phase = "到"
		y = clampf(y+speed*dt,0,HIGH)
		ring.position.y = TOP+0.42+y
		park.roar(self,clampf(-speed/20.0,0,1))
		if phase=="到":
			ring.position.y = TOP+0.42
			speed = 0
			phase = "停"
			finish()

	func exit_at(i: int) -> Vector3:
		if running: return Vector3.INF
		return to_global(Basis(Vector3.UP,i*TAU/12)*Vector3(0,TOP+0.45,-3.1))

	func hint() -> String:
		return "" if not running or phase in ["掉","到"] else "正在放下来" if cut else "按 E 不玩了，放我下去"
