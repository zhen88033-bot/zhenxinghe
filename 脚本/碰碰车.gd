extends "res://脚本/游乐设施.gd"
## 碰碰车：坐进去自己开，W S 给电倒车，A D 打方向。别的车有游客开，会躲会撞。场子原点在地面正中，门朝东。
const HALF := Vector2(12.4,9.4)   # 场地半宽半深，车挨到这儿就弹回来
const ROUND := 0.82               # 车当成圆的来碰
const ROUND_TIME := 80.0

class Bumper:
	var node: Node3D
	var at := Vector2.ZERO
	var v := Vector2.ZERO
	var yaw := 0.0
	var goal := Vector2.ZERO
	var think := 0.0
	var gas := 0.0
	var steer := 0.0
	var body: AnimatableBody3D

var cars: Array[Bumper] = []
var clock := 0.0
var bumps := 0          # 玩家这一轮撞了几下
var kick := Vector2.ZERO
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	title = "碰碰车"
	price = 5
	wait = 3.0

func build() -> void:
	_rng.seed = 520
	var s := Shaper.quick()
	var w := HALF.x+0.35
	var d := HALF.y+0.35
	s.solid_box(-w,0,-d,w,TOP+0.05,d,Shaper.GLOSS,Color("4a5560"))
	for i in 9: s.box(-w+0.4,TOP+0.05,-d+1.1+i*2.2,w-0.4,TOP+0.054,-d+1.2+i*2.2,Shaper.PAINT,Color("e8c454"))
	# 橡胶边；东面留一道门
	for q in [[-w,-d,w,-d+0.35],[-w,d-0.35,w,d],[-w,-d,-w+0.35,d],[w-0.35,-d,w,-1.4],[w-0.35,1.4,w,d]]:
		s.solid_box(q[0],TOP,q[1],q[2],TOP+0.5,q[3],Shaper.PAINT,DARK)
		s.box(q[0]-0.02,TOP+0.2,q[1]-0.02,q[2]+0.02,TOP+0.34,q[3]+0.02,Shaper.PAINT,GOLD)
	for q in [[-w,-d,w,-d],[-w,d,w,d],[-w,-d,-w,d],[w,-d,w,-1.5],[w,1.5,w,d]]: rail(s,Vector3(q[0],TOP+0.5,q[1]),Vector3(q[2],TOP+0.5,q[3]),CREAM)
	# 棚子
	for x: float in [-w,-w/3,w/3,w]:
		for z: float in [-d,d]:
			s.tube(Vector3(x,TOP,z),Vector3(x,4.4,z),0.14,0.14,10,Shaper.PAINT,RED)
			s.col(x-0.15,0,z-0.15,x+0.15,4.4,z+0.15)
	s.box(-w-0.7,4.4,-d-0.7,w+0.7,4.65,d+0.7,Shaper.PAINT,CREAM)
	var n := 28
	for i in n:
		var x := lerpf(-w-0.7,w+0.7,float(i)/n)
		var x1 := lerpf(-w-0.7,w+0.7,float(i+1)/n)
		var c := [RED,CREAM,BLUE,CREAM][i%4] as Color
		s.quad(Vector3(x,4.65,-d-0.7),Vector3(x1,4.65,-d-0.7),Vector3(x1,6.3,0),Vector3(x,6.3,0),Vector3(0,1,-0.2),Shaper.PAINT,c)
		s.quad(Vector3(x,6.3,0),Vector3(x1,6.3,0),Vector3(x1,4.65,d+0.7),Vector3(x,4.65,d+0.7),Vector3(0,1,0.2),Shaper.PAINT,c)
	for x: float in [-w-0.7,w+0.7]:
		s.quad(Vector3(x,4.65,-d-0.7),Vector3(x,6.3,0),Vector3(x,6.3,0),Vector3(x,4.65,d+0.7),Vector3(signf(x),0,0),Shaper.PAINT,GOLD)
	s.box(-w,4.3,-d,w,4.32,d,Shaper.METAL,Color("7d868c"))   # 天花板的电网
	board_sign(s,Vector3(w+1.4,TOP,3.6),PI/2)
	done(s,"碰碰车场")
	word("碰 碰 车",Vector3(w+0.78,5.25,0),1.1,Color("fff0b8"),PI/2)
	var lamps := []
	for i in 40:
		for z: float in [-d-0.74,d+0.74]: lamps.append(Vector3(lerpf(-w-0.6,w+0.6,i/39.0),4.52,z))
	for i in 28: lamps.append(Vector3(w+0.74,4.52,lerpf(-d-0.6,d+0.6,i/27.0)))
	bulbs(self,lamps,0.15,CANDY,0.13,1.0)
	for i in 9:
		var c := Bumper.new()
		c.node = Node3D.new()
		add_child(c.node)
		var shell := MeshInstance3D.new()
		shell.mesh = _car(Color(CANDY[i%7]))
		c.node.add_child(shell)
		c.at = Vector2(-8.4+(i%3)*8.0,-5.6+floori(i/3.0)*5.6)
		c.yaw = _rng.randf()*TAU
		c.goal = c.at
		c.body = AnimatableBody3D.new()   # 走路的人穿不过车
		c.body.sync_to_physics = false
		c.body.collision_layer = DriveVehicle.CROWD_MASK
		c.body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.72
		shape.height = 0.7
		cs.shape = shape
		cs.position.y = 0.36
		c.body.add_child(cs)
		c.node.add_child(c.body)
		cars.append(c)
		add_seat(c.node,Transform3D(Basis.IDENTITY,Vector3(0,0.42,0.12)),Vector3(0.9,1.2,1.0))
	_put()

func _car(c: Color) -> Mesh:
	var s := Shaper.quick()
	s.push(Transform3D(Basis.from_scale(Vector3(0.86,1,1.06)),Vector3.ZERO))
	s.lathe(Vector3.ZERO,[[0.78,0.1],[0.86,0.16],[0.86,0.32],[0.78,0.38]],22,Shaper.PAINT,DARK)
	s.lathe(Vector3.ZERO,[[0.859,0.20],[0.872,0.21],[0.872,0.25],[0.859,0.26]],32,Shaper.GLOSS,GOLD)
	s.lathe(Vector3.ZERO,[[0.74,0.34],[0.74,0.5],[0.62,0.6],[0.56,0.58]],22,Shaper.GLOSS,c)
	s.lathe(Vector3.ZERO,[[0.6,0.3],[0,0.3]],16,Shaper.PAINT,DARK)
	s.pop()
	s.ell(Vector3(0,0.46,-0.56),Vector3(0.48,0.22,0.3),14,7,Shaper.GLOSS,c)
	for x: float in [-0.25,0.25]: s.ell(Vector3(x,0.52,-0.8),Vector3(0.08,0.08,0.05),8,5,Shaper.CHROME,Color("fff1c4"))
	for d: float in [-1,1]:
		s.ell(Vector3(d*.25,.52,-.786),Vector3(.108,.108,.054),12,7,Shaper.METAL,DARK)
		s.path([Vector3(d*.46,.5,-.42),Vector3(d*.59,.53,-.18),Vector3(d*.59,.53,.19),Vector3(d*.44,.52,.48)],.026,8,Shaper.CHROME,STEEL)
	s.box(-0.36,0.3,-0.08,0.36,0.42,0.42,Shaper.PAINT,Color("23282d"))
	s.box(-0.38,0.36,0.4,0.38,0.98,0.52,Shaper.PAINT,Color("23282d"))
	s.box(-0.4,0.94,0.38,0.4,1.02,0.54,Shaper.GLOSS,c)
	s.tube(Vector3(0,0.5,-0.42),Vector3(0,0.78,-0.28),0.025,0.025,6,Shaper.METAL,DARK)
	s.push(Transform3D(Basis(Vector3.RIGHT,0.9),Vector3(0,0.79,-0.27)))
	s.lathe(Vector3.ZERO,[[0.17,-0.015],[0.19,0],[0.17,0.015],[0.15,0],[0.17,-0.015]],14,Shaper.PAINT,DARK)
	s.pop()
	s.tube(Vector3(0,0.5,0.62),Vector3(0,TOP+3.9,0.62),0.02,0.012,6,Shaper.METAL,STEEL)   # 够着电网的杆
	return s.mesh()

func _put() -> void:
	for c in cars:
		c.node.position = Vector3(c.at.x,TOP+0.05,c.at.y)
		c.node.rotation.y = c.yaw

func tick(dt: float, open: bool) -> void:
	if not running:
		if due(dt,open):
			clock = 0
			bumps = 0
	else:
		clock += dt
		if clock>ROUND_TIME:
			finish(7.0)
			if rider>=0: park.travel.notice.emit("这一轮停电了，撞了 %d 下。坐着别动，下一轮接着开"%bumps)
	var p: Player = park.player
	var foot := to_local(p.global_position)
	var walking := rider<0 and absf(foot.x)<HALF.x+1 and absf(foot.z)<HALF.y+1 and foot.y<2
	for i in cars.size():
		var c := cars[i]
		c.gas = 0
		c.steer = 0
		if running:
			if i==rider:
				c.gas = p._key(KEY_W)+p._key(KEY_UP)-p._key(KEY_S)-p._key(KEY_DOWN)
				c.steer = p._key(KEY_A)+p._key(KEY_LEFT)-p._key(KEY_D)-p._key(KEY_RIGHT)
			elif seats[i].guest: _drive(c,i,dt)
		c.gas = clampf(c.gas,-1,1)
		c.steer = clampf(c.steer,-1,1)
		var ahead := Vector2(-sin(c.yaw),-cos(c.yaw))
		var turn := c.steer*2.5*dt*clampf(0.35+c.v.length()/2.5,0,1)*(-1.0 if c.gas<0 else 1.0)
		c.yaw = wrapf(c.yaw+turn,-PI,PI)
		if i==rider: p.look_to(p._yaw+turn,p._pitch)
		c.v += ahead*c.gas*(5.2 if c.gas>0 else 3.6)*dt
		# 轮子横着不滑：把侧向的速度磨掉
		var side := ahead.orthogonal()
		c.v -= side*c.v.dot(side)*minf(1,3.2*dt)
		c.v *= exp(-dt*(0.5 if running else 1.8))
		c.v = c.v.limit_length(4.4)
		c.at += c.v*dt
		for axis in 2:
			var edge: float = HALF[axis]-ROUND
			if absf(c.at[axis])>edge:
				c.at[axis] = edge*signf(c.at[axis])
				if c.v[axis]*signf(c.at[axis])>0:
					_thump(i,absf(c.v[axis]))
					c.v[axis] *= -0.55
		if walking:   # 场子里有人在走：贴着人就停住
			var off := c.at-Vector2(foot.x,foot.z)
			if off.length()<1.25 and off.length()>0.01:
				c.v = off.normalized()*0.8
	for i in cars.size():
		for j in range(i+1,cars.size()):
			var a := cars[i]
			var b := cars[j]
			var off := b.at-a.at
			var gap := off.length()
			if gap>=ROUND*2: continue
			var n := off/gap if gap>0.01 else Vector2.RIGHT
			a.at -= n*(ROUND-gap/2)
			b.at += n*(ROUND-gap/2)
			var hit := (a.v-b.v).dot(n)
			if hit<=0: continue
			a.v -= n*hit*0.85
			b.v += n*hit*0.85
			_thump(i,hit)
			_thump(j,hit)
	kick = kick.lerp(Vector2.ZERO,1-exp(-dt*7))
	_put()

func _thump(i: int, hard: float) -> void:
	if hard<0.7: return
	if i==rider:
		bumps += 1
		kick = Vector2(randf_range(-1,1),-1).normalized()*minf(0.07,hard*0.018)
	park.thump(cars[i].node.global_position,hard)

# 游客开车：挑个地方去，或者盯上一辆车撞过去
func _drive(c: Bumper, i: int, dt: float) -> void:
	c.think -= dt
	if c.think<=0:
		c.think = _rng.randf_range(1.2,3.4)
		var prey := _rng.randi_range(0,cars.size()-1)
		c.goal = cars[prey].at if prey!=i and _rng.randf()<0.6 else Vector2(_rng.randf_range(-9,9),_rng.randf_range(-6.5,6.5))
	var want := c.goal-c.at
	if want.length()<1.2: c.think = 0
	var off := angle_difference(c.yaw,atan2(-want.x,-want.y))
	c.steer = clampf(off*2,-1,1)
	c.gas = 0.75 if absf(off)<1.9 else -0.6

func refuse(_i: int) -> String: return ""

# 随时能跨出来，落在车旁边
func exit_at(i: int) -> Vector3:
	var c := cars[i]
	var out := (Vector2.ZERO-c.at).normalized() if c.at.length()>1 else Vector2.RIGHT
	var p := c.at+out*1.25
	return to_global(Vector3(p.x,TOP+0.08,p.y))

func help() -> Dictionary: return {"W":"给电", "S":"倒车", "A D":"方向", "E":"下来", "鼠标":"看"}
func hint() -> String: return "撞了 %d 下　还剩 %d 秒"%[bumps,ceili(ROUND_TIME-clock)] if running else "马上来电"
