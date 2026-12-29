extends "res://脚本/游乐设施.gd"
## 过山车：绕着西边花园一整圈，爬坡、俯冲、竖着翻一个圈。车速按高低差算，不是照着时间表放的。
## 坐标是园子自己的：x 往东，z 往南。轨道从翻圈的出口排起，绕一圈回到翻圈的入口。
const STEP := 0.5
const TURN_IN := Vector3(-80,2.6,-14)   # 翻圈从这儿往北进
const SHIFT := 3.2                      # 出来时往东错开，不撞上自己
const ROUTE := [Vector3(-76.8,3.0,-34),Vector3(-74.5,6.5,-48),Vector3(-67.5,10.6,-60),Vector3(-56,11.6,-66),Vector3(-42,6.4,-67),Vector3(-28,3.4,-66),
	Vector3(-15,7.6,-64),Vector3(-6,10.4,-56),Vector3(-3.4,8.0,-43),Vector3(-3.4,4.6,-28),Vector3(-5,6.2,-14),Vector3(-12,8.8,-3),Vector3(-25,9.2,1),
	Vector3(-41,6.9,1),Vector3(-56,5.9,1),Vector3(-65,5.7,10),Vector3(-56,5.6,19.5),Vector3(-40,5.3,20),Vector3(-22,5.7,20),
	Vector3(-6,5.7,20),Vector3(2,5.4,23.4),Vector3(5,5.0,31),Vector3(2,3.7,38.6),Vector3(-6,2.3,42),Vector3(-14,1.7,42),Vector3(-30,1.7,42),
	Vector3(-46,1.7,42),Vector3(-52,2.8,42),Vector3(-62,9.2,42),Vector3(-72,16.6,42),Vector3(-79,21.0,41),Vector3(-84,22.4,35),Vector3(-85,21.0,26),
	Vector3(-84,14.5,13),Vector3(-81.5,6.6,0)]
const CAR := 3.4       # 两节车中间隔多远
const CARS := 3
const CHAIN := 4.6     # 链条拉着爬坡
const SEAT_Y := 0.62

var at := PackedVector3Array()
var along := PackedVector3Array()   # 朝前
var above := PackedVector3Array()   # 头顶
var length := 0.0
var home := 0.0        # 中间那节停在站里时在轨道上的位置
var lift := Vector2.ZERO
var gone := 0.0        # 从站里开出来多远
var speed := 0.0
var halted := false    # 半道停下来放人
var cars: Array[Node3D] = []
var rolls := 0

func _init() -> void:
	title = "过山车"
	price = 15
	least = 1.3
	dry = true

func build() -> void:
	_plot()
	_rails()
	_station()
	var meshes := [_car(true),_car(false)]
	for i in CARS:
		var car := MeshInstance3D.new()
		car.name = "车%d"%(i+1)
		car.mesh = meshes[0 if i==0 else 1]
		add_child(car)
		cars.append(car)
		for z: float in [-0.62,0.62]:
			for x: float in [-0.4,0.4]: add_seat(car,Transform3D(Basis.IDENTITY,Vector3(x,SEAT_Y,z)),Vector3(0.7,1.2,1.0))
	_put()

# ───────── 轨道怎么走 ─────────
func _plot() -> void:
	# 翻圈：底下的弧缓，顶上的弧急，这样翻过去时身子还压在座位上
	var ring := PackedVector3Array()
	var p := TURN_IN
	var a := 0.0
	var ds := 0.1
	while a<TAU:
		ring.append(p)
		var k := lerpf(1.0/12.5,1.0/5.6,(1-cos(a))/2)
		p += Vector3(0,sin(a),-cos(a))*ds
		a += k*ds
	var n := ring.size()
	for i in n: ring[i].x += SHIFT*smoothstep(0.0,1.0,float(i)/(n-1))
	ring[n-1].y = TURN_IN.y
	var out := ring[n-1]
	var knots := [out+Vector3(0,0,8),out]
	knots.append_array(ROUTE)
	knots.append_array([TURN_IN,TURN_IN+Vector3(0,0,-8)])
	var raw := PackedVector3Array(ring)
	for i in range(1,knots.size()-2):
		var steps := ceili(knots[i].distance_to(knots[i+1])/0.25)
		for j in range(1,steps+1): raw.append(_spline(knots[i-1],knots[i],knots[i+1],knots[i+2],float(j)/steps))
	# 高低和拐弯再抹匀一点，翻圈那段不动
	for again in 6:
		var old := raw.duplicate()
		for i in range(n+6,raw.size()-6): raw[i] = (old[i-4]+old[i]*2+old[i+4])/4
	# 按半米一段重新量
	var dist := PackedFloat32Array([0])
	for i in range(1,raw.size()): dist.append(dist[i-1]+raw[i].distance_to(raw[i-1]))
	var count := floori((dist[-1]+raw[-1].distance_to(raw[0]))/STEP)
	length = count*STEP
	var scale_by := (dist[-1]+raw[-1].distance_to(raw[0]))/length
	var j := 0
	for i in count:
		var d := i*STEP*scale_by
		while j<dist.size()-2 and dist[j+1]<d: j += 1
		at.append(raw[j].lerp(raw[j+1],clampf((d-dist[j])/maxf(0.0001,dist[j+1]-dist[j]),0,1)))
	for i in count: along.append((at[(i+1)%count]-at[posmod(i-1,count)]).normalized())
	# 倾斜：弯越急、越快，往里歪得越多
	var loop_end := ceili(n*ds/STEP)
	var lean := []
	for i in count:
		var h := along[(i+3)%count]-along[posmod(i-3,count)]
		var v2 := maxf(16.0,2*9.8*(22.0-at[i].y)*0.8)
		var side := Vector3(h.x,0,h.z)/(6*STEP)*v2/9.8
		lean.append(side.limit_length(1.5) if i>loop_end else Vector3.ZERO)
	for i in count:
		if i<=loop_end:
			var t := along[i]
			above.append(Vector3(0,-t.z,t.y).normalized())   # 翻圈里头顶一直朝着圈心
			continue
		var mean := Vector3.ZERO
		for k in range(-9,10): mean += lean[posmod(i+k,count)]
		var up := Vector3.UP+mean/19.0
		above.append((up-along[i]*up.dot(along[i])).normalized())
	for i in count:
		if at[i].z>41.5 and absf(at[i].x+30)<STEP*0.6 and i>loop_end: home = i*STEP
		if i>loop_end and at[i].x<-47 and at[i].z>41 and lift.x==0: lift.x = i*STEP
	var best := -INF
	for i in count: if at[i].y>best and i>loop_end:
		best = at[i].y
		lift.y = i*STEP+1.0

static func _spline(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	# 向心式的，疏密不匀也不打结
	var t1 := sqrt(a.distance_to(b))
	var t2 := t1+sqrt(b.distance_to(c))
	var t3 := t2+sqrt(c.distance_to(d))
	var u := lerpf(t1,t2,t)
	var p := a.lerp(b,u/t1)
	var q := b.lerp(c,(u-t1)/(t2-t1))
	var r := c.lerp(d,(u-t2)/(t3-t2))
	return p.lerp(q,u/t2).lerp(q.lerp(r,(u-t1)/(t3-t1)),(u-t1)/(t2-t1))

## 轨道上 s 米处：原点在轨面，-Z 朝前
func pose(s: float) -> Transform3D:
	var f := fposmod(s,length)/STEP
	var i := floori(f)%at.size()
	var k := (i+1)%at.size()
	var t := f-floorf(f)
	var z := -along[i].lerp(along[k],t).normalized()
	var x := above[i].lerp(above[k],t).cross(z).normalized()
	return Transform3D(Basis(x,z.cross(x),z),at[i].lerp(at[k],t))

# ───────── 轨道、立柱 ─────────
func _rails() -> void:
	var n := at.size()
	var part := 0
	var s := Shaper.quick()
	var lamps := []
	for i in n:
		var a := pose(i*STEP)
		var b := pose((i+1)*STEP)
		if i%2==0:
			var c := pose((i+2)*STEP)
			for x: float in [-0.55,0.55]: s.tube(a*Vector3(x,0,0),c*Vector3(x,0,0),0.075,0.075,6,Shaper.PAINT,RED)
			s.tube(a*Vector3(0,-0.62,0),c*Vector3(0,-0.62,0),0.2,0.2,8,Shaper.PAINT,CREAM)
			for x: float in [-0.55,0.55]: s.tube(a*Vector3(x,-0.02,0),a*Vector3(0,-0.55,0),0.05,0.05,5,Shaper.PAINT,RED)
		if i%5==0: for x: float in [-0.72,0.72]: lamps.append(a*Vector3(x,-0.1,0))
		var here := i*STEP
		if here>=lift.x and here<lift.y and i%2==0: beam(s,a*Vector3(0,-0.1,0),b*Vector3(0,-0.1,0),0.12,0.05,Shaper.METAL,DARK)
		if i%160==159 or i==n-1:   # 分段，看不见的那段不画
			part += 1
			done(s,"轨道%d"%part)
			s = Shaper.quick()
	bulbs(self,lamps,0.15,["ff6a5a","ffd76a","ffffff"],0.03,1.2,1600)
	var strips := []
	for k in range(0,n,4):
		for x: float in [-0.66,0.66]: strips.append([pose(k*STEP)*Vector3(x,-0.05,0),pose((k+4)*STEP)*Vector3(x,-0.05,0)])
	neon(self,strips,0.055,["ff6a4a","ffd76a"],0.02,0.8,1800)
	var i := 0
	while i<n:
		var t := pose(i*STEP)
		var p := t*Vector3(0,-0.8,0)
		if above[i].y>0.45 and p.y>1.4 and _free(i,p):
			var tall := p.y
			var r := 0.17+tall*0.006
			s.tube(Vector3(p.x,TOP,p.z),p,r,r,10,Shaper.PAINT,Color("e9eef2"))
			s.tube(p,t*Vector3(0,-0.6,0),r,0.2,8,Shaper.PAINT,Color("e9eef2"))
			s.box(p.x-0.45,TOP,p.z-0.45,p.x+0.45,TOP+0.22,p.z+0.45,Shaper.CONCRETE,CREAM)
			s.col(p.x-r,0,p.z-r,p.x+r,minf(tall,6),p.z+r)
			i += 14
		else: i += 2
	# 翻圈两边的高架子
	var top := 0
	for k in 120: if at[k].y>at[top].y: top = k
	for side: float in [-1.0,1.0]:
		var hang := at[top]+Vector3(side*2.6,0.9,0)
		for z: float in [-7.0,7.0]:
			var foot := Vector3(at[top].x+side*(5.2 if side>0 else 3.4),TOP,at[top].z+z)
			s.tube(foot,hang,0.28,0.22,10,Shaper.PAINT,Color("e9eef2"))
			s.col(foot.x-0.35,0,foot.z-0.35,foot.x+0.35,3,foot.z+0.35)
	s.tube(at[top]+Vector3(-2.6,0.9,0),at[top]+Vector3(2.6,0.9,0),0.22,0.22,10,Shaper.PAINT,Color("e9eef2"))
	# 贴着地的那几段，人钻不过去
	for k in range(0,n,4):
		if at[k].y<2.7 and k>30: s.solids.append([pose(k*STEP).translated_local(Vector3(0,-0.4,0)),Vector3(1.5,0.8,2.1)])
	done(s,"轨道立柱")

# 柱子不能戳在路上、站台上，也不能穿过底下另一段轨道
func _free(i: int, p: Vector3) -> bool:
	if park.on_path(Vector2(p.x,p.z),0.8): return false
	if p.x>-50 and p.x<-10 and p.z>35: return false
	for k in range(0,at.size(),2):
		var gap := absi(k-i)
		if mini(gap,at.size()-gap)<12: continue
		if at[k].y<p.y and Vector2(at[k].x-p.x,at[k].z-p.z).length()<2.3: return false
	return true

## 离 p 最近的轨道有多远；树要让开它
func clear_of(p: Vector2) -> float:
	var best := INF
	for q in at: best = minf(best,Vector2(q.x,q.z).distance_squared_to(p))
	return sqrt(best)

# ───────── 站台 ─────────
func _station() -> void:
	var s := Shaper.quick()
	var y := 1.72+SEAT_Y-0.45
	# 台面在轨道北边，从东西两头的台阶上来
	s.solid_box(-44,0,37.0,-16,y,40.75,Shaper.PLANK,Color("b98a5a"))
	s.solid_box(-44,0,43.25,-16,y,44.6,Shaper.PLANK,Color("a87a4e"))
	s.box(-44,y,40.5,-16,y+0.012,40.75,Shaper.PAINT,GOLD)
	stairs(s,Vector3(-44,y,37.2),Vector3.LEFT,Vector3(0,0,2.4),2.7)
	stairs(s,Vector3(-16,y,37.2),Vector3.RIGHT,Vector3(0,0,2.4),2.7)
	rail(s,Vector3(-43.9,y,37.1),Vector3(-16.1,y,37.1))
	for x: float in [-43.9,-16.1]: rail(s,Vector3(x,y,39.7),Vector3(x,y,40.7))
	# 蓝白条的棚子
	for x: float in [-42,-33.3,-26.7,-18]:
		for z: float in [37.4,44.3]:
			s.tube(Vector3(x,y,z),Vector3(x,y+4.2,z),0.11,0.11,10,Shaper.PAINT,CREAM)
			s.col(x-0.12,y,z-0.12,x+0.12,y+4,z+0.12)
	for k in 30:
		var x := -45.0+k
		var c := BLUE if k%2 else CREAM
		s.quad(Vector3(x,y+4.1,36.4),Vector3(x+1,y+4.1,36.4),Vector3(x+1,y+5.7,40.9),Vector3(x,y+5.7,40.9),Vector3(0,1,-0.35),Shaper.PAINT,c)
		s.quad(Vector3(x,y+5.7,40.9),Vector3(x+1,y+5.7,40.9),Vector3(x+1,y+4.1,45.3),Vector3(x,y+4.1,45.3),Vector3(0,1,0.35),Shaper.PAINT,c)
		s.quad(Vector3(x,y+4.1,36.4),Vector3(x+1,y+4.1,36.4),Vector3(x+1,y+3.6,36.4),Vector3(x+0.0,y+3.6,36.4),Vector3.FORWARD,Shaper.PAINT,RED if k%2 else GOLD)
	board_sign(s,Vector3(-12.4,TOP,35.4),PI)
	board_sign(s,Vector3(-47.6,TOP,35.4),PI)
	done(s,"过山车站台")
	var lamps := []
	for k in 61: lamps.append(Vector3(-45+k*0.5,y+3.56,36.36))
	bulbs(self,lamps,0.13,CANDY,0.07,0.9)
	word("星 河 飞 车",Vector3(-30,y+5.1,36.3),1.5,Color("ffe08a"),PI)

func _car(front: bool) -> Mesh:
	var s := Shaper.quick()
	var paint := Color("2b62c4") if front else Color("e0482f")
	s.box(-0.72,0.12,-1.35,0.72,0.3,1.35,Shaper.PAINT,DARK)
	for x: float in [-0.76,0.76]:
		s.box(minf(x,x*0.88),0.25,-1.35,maxf(x,x*0.88),0.82,1.4,Shaper.GLOSS,paint)
		for i in 4:
			var z := -1.28+i*.66
			var u := x*1.011
			s.quad(Vector3(u,.34,z),Vector3(u,.69,z+.23),Vector3(u,.69,z+.53),Vector3(u,.34,z+.30),Vector3.RIGHT*signf(x),Shaper.GLOSS,GOLD)
		s.box(x-.022,.25,-1.33,x+.022,.31,1.39,Shaper.METAL,STEEL)
		s.tube(Vector3(x,0.84,-1.35),Vector3(x,0.84,1.4),0.05,0.05,8,Shaper.CHROME,GOLD)
	for z: float in [-0.62,0.62]:
		s.box(-0.68,0.28,z-0.2,0.68,SEAT_Y,z+0.3,Shaper.PAINT,DARK)
		for x: float in [-0.4,0.4]:
			s.box(x-0.25,SEAT_Y,z+0.24,x+0.25,SEAT_Y+0.82,z+0.36,Shaper.PAINT,Color("262b30"))
			s.path([Vector3(x-0.17,SEAT_Y+0.1,z-0.42),Vector3(x-0.17,SEAT_Y+0.3,z-0.3),Vector3(x+0.17,SEAT_Y+0.3,z-0.3),Vector3(x+0.17,SEAT_Y+0.1,z-0.42)],0.035,6,Shaper.PAINT,GOLD)
	if front:
		s.ell(Vector3(0,0.5,-1.4),Vector3(0.76,0.42,0.75),16,9,Shaper.GLOSS,paint)
		for x: float in [-0.36,0.36]: s.ell(Vector3(x,0.62,-1.98),Vector3(0.14,0.11,0.09),10,6,Shaper.CHROME,Color("fff1c4"))
		s.ell(Vector3(0,0.84,-1.55),Vector3(0.16,0.1,0.42),10,6,Shaper.GLOSS,GOLD)
	else: s.box(-0.7,0.25,-1.42,0.7,0.8,-1.32,Shaper.GLOSS,paint)
	for z: float in [-0.95,0.95]:
		for x: float in [-0.55,0.55]:
			s.tube(Vector3(x-0.05,0.13,z),Vector3(x+0.05,0.13,z),0.12,0.12,10,Shaper.METAL,STEEL,true)
	s.box(-0.06,0.14,1.35,0.06,0.24,2.05,Shaper.METAL,DARK)
	return s.mesh()

# ───────── 开起来 ─────────
func _put() -> void:
	for i in CARS: cars[i].transform = pose(home+gone+(1-i)*CAR)

func tick(dt: float, open: bool) -> void:
	if not running:
		if not due(dt,open): return
		gone = 0
		speed = 0
		halted = false
	if halted:   # 等人下去了再接着走
		if rider>=0: return
		halted = false
	var s := fposmod(home+gone,length)
	var slope := 0.0
	for i in CARS: slope += along[floori(fposmod(s+(1-i)*CAR,length)/STEP)%along.size()].y/CARS
	var left := length-gone
	if gone<lift.x-home: speed = move_toward(speed,CHAIN,dt*2.2)
	elif gone<lift.y-home: speed = move_toward(speed,CHAIN,dt*8)
	else:
		speed += (-9.8*slope-0.0009*speed*speed-0.05)*dt
		if not (cut and rider>=0): speed = maxf(speed,3.6)
	speed = minf(speed,sqrt(2*3.4*maxf(0,left-0.02))+0.25)   # 进站前刹住
	if cut and rider>=0 and gone>18:   # 倒着的时候不停，过了翻圈再刹
		if above[floori(s/STEP)%above.size()].y<0.8: speed = maxf(speed,3.6)
		elif gone>lift.y-home: speed -= 12*dt
		else: speed = 0
		if speed<=0.2:
			speed = 0
			halted = true
			return
	gone += speed*dt
	if gone>=length-0.03:
		gone = 0
		speed = 0
		rolls += 1
		_put()
		finish(12.0)
		return
	_put()
	park.roar(self,clampf(speed/20.0,0,1))
	if gone>lift.y-home+6 and gone-speed*dt<=lift.y-home+6: park.scream(self)

func exit_at(i: int) -> Vector3:
	if running and not halted and gone>0.5: return Vector3.INF
	var car := cars[floori(i/4.0)]
	var p := car.position
	if halted:   # 顺着检修梯下到地上，落在轨道里侧
		var right := car.basis.x
		var inner := signf(right.x*(-38-p.x)+right.z*(-20-p.z))
		var flat := Vector3(right.x,0,right.z).normalized()
		return to_global(Vector3(p.x,TOP+0.12,p.z)+flat*(inner if inner!=0 else 1.0)*2.4)
	return to_global(Vector3(clampf(p.x+seats[i].at.origin.z*-1.0,-43,-17),1.72+SEAT_Y-0.4,40.1))

func hint() -> String:
	return "" if not running or halted else "正在刹车，抓稳" if cut else "按 E 拉停车绳"
