extends RefCounted
## 马路上骑车的人：自行车蹬得动，电动车踩踏板，手都搭在把手上。车头朝 -Z，单位米。
const Models := preload("res://脚本/街景造型.gd")
const Props := preload("res://脚本/街边造型.gd")
const Vehicle := preload("res://脚本/街车造型.gd")
const THIGH := 0.4
const SHIN := 0.336
const ARM := 0.29
const FORE := 0.27
const CRANK := Vector3(0,0.31,0)
const REACH := 140.0  # 画到多远
const COATS := ["3d6a9e","c9553f","e6e3da","4f7d5a","f0b32e","2b2f3a","8a5a86","d98f3e","5f8fa8","a63a4a"]
const PANTS := ["2b3242","4a5568","6b5d4c","22242b"]
static var _cache := {}

# 三种车：自行车、简易电动车、踏板电动车。车漆用实例参数 coat 换色。
static func _machine(kind: String) -> Mesh:
	if _cache.has(kind): return _cache[kind]
	var s := Vehicle.new()
	if kind=="踏板": _scooter(s)
	else:
		s.push(Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
		Props.new()._bike(s,kind=="电动",true,Color("8b9298"))
		s.pop()
		# 车架换成能改色的漆面
		var colors: PackedColorArray = s.surf.solid.c
		for i in colors.size():
			if Color(colors[i],1).is_equal_approx(Color("8b9298")): colors[i].a = Vehicle.BODY_PLAIN/255.0
		s.surf.solid.c = colors
	_cache[kind] = s._body_mesh()
	return _cache[kind]

static func _hull(s: Shaper, rows: Array, c: Color, mat := Vehicle.BODY_PLAIN) -> void:
	# 沿 Z 放样的圆润壳体。每层 [z, 中心高, 半宽, 半高]
	for i in rows.size()-1:
		for k in 16:
			var pts := []
			var ns := []
			for q in [[i,k],[i,k+1],[i+1,k+1],[i+1,k]]:
				var r: Array = rows[q[0]]
				var a: float = q[1]*TAU/16
				var x := signf(cos(a))*pow(absf(cos(a)),0.7)
				var y := signf(sin(a))*pow(absf(sin(a)),0.7)
				pts.append(Vector3(x*r[2],r[1]+y*r[3],r[0]))
				ns.append(Vector3(cos(a)/maxf(r[2],0.01),sin(a)/maxf(r[3],0.01),0).normalized())
			s.patch(pts[0],pts[1],pts[2],pts[3],ns[0],ns[1],ns[2],ns[3],c,mat)

static func _scooter(s: Vehicle) -> void:
	var paint := Color("8b9298")
	var dark := Color("1b1f26")
	var steel := Color("a9b1b7")
	for z: float in [-0.64,0.62]:
		var first: int = s._surface(Shaper.PLAIN).s.size()
		var c := Vector3(0,0.24,z)
		for q in [[-0.05,0.17,-0.045,0.215],[-0.045,0.215,-0.02,0.24],[-0.02,0.24,0.02,0.24],[0.02,0.24,0.045,0.215],[0.045,0.215,0.05,0.17]]:
			s.tube(c+Vector3.RIGHT*q[0],c+Vector3.RIGHT*q[2],q[1],q[3],28,Shaper.PLAIN,dark)
		s.tube(c-Vector3.RIGHT*0.045,c+Vector3.RIGHT*0.045,0.17,0.17,28,Shaper.GLOSS,steel)
		s.tube(c-Vector3.RIGHT*0.055,c+Vector3.RIGHT*0.055,0.06 if z<0 else 0.1,0.06 if z<0 else 0.1,18,Shaper.GLOSS,steel,true)
		for i in 5:
			var u := Vector3(0,sin(i*TAU/5),cos(i*TAU/5))
			for x: float in [-0.03,0.03]: s.tube(c+Vector3.RIGHT*x+u*0.05,c+Vector3.RIGHT*x*0.8+u*0.17,0.017,0.012,8,Shaper.GLOSS,steel)
		var marks: PackedVector2Array = s.surf.solid.s
		for i in range(first,marks.size()): marks[i] = Vector2(0.24,z)
		s.surf.solid.s = marks
		# 挡泥板
		for i in 9:
			var a := deg_to_rad((25 if z<0 else 40)+i*13.0)
			var b := deg_to_rad((25 if z<0 else 40)+(i+1)*13.0)
			var p := c+Vector3(0,sin(a),cos(a))*0.275
			var q := c+Vector3(0,sin(b),cos(b))*0.275
			s.quad(p+Vector3.LEFT*0.065,p+Vector3.RIGHT*0.065,q+Vector3.RIGHT*0.065,q+Vector3.LEFT*0.065,(p-c).normalized(),Vehicle.BODY_PLAIN,paint)
	for x: float in [-0.075,0.075]:
		s.tube(Vector3(x,0.24,-0.64),Vector3(x*0.8,0.66,-0.5),0.018,0.022,10,Shaper.GLOSS,steel)
		s.tube(Vector3(x*1.3,0.27,0.6),Vector3(x*1.5,0.56,0.46),0.016,0.016,10,Shaper.GLOSS,steel)
		for i in 6: s.tube(Vector3(x*1.32,0.32+i*0.035,0.57-i*0.017),Vector3(x*1.33,0.335+i*0.035,0.565-i*0.017),0.028,0.028,10,Shaper.PLAIN,Color("b5402f"))
	# 前围板：从大灯一路弯到脚踏板
	var shield := [[-0.60,0.86,0.12],[-0.585,0.78,0.17],[-0.54,0.66,0.2],[-0.47,0.5,0.2],[-0.4,0.36,0.17],[-0.34,0.28,0.15]]
	for i in shield.size()-1:
		for k in 8:
			var pts := []
			for q in [[i,k],[i,k+1],[i+1,k+1],[i+1,k]]:
				var r: Array = shield[q[0]]
				var u: float = q[1]/4.0-1
				pts.append(Vector3(u*r[2],r[1],r[0]+u*u*0.09))
			var n: Vector3 = (pts[1]-pts[0]).cross(pts[3]-pts[0]).normalized()
			if n.z>0: n = -n
			s.quad(pts[0],pts[1],pts[2],pts[3],n,Vehicle.BODY_PLAIN,paint)
			var back := pts.map(func(p: Vector3) -> Vector3: return p+Vector3(0,0,0.02))
			s.quad(back[0],back[1],back[2],back[3],-n,Shaper.PLAIN,dark)
	s.box(-0.15,0.25,-0.36,0.15,0.3,0.12,Shaper.PLAIN,dark)
	for i in 5: s.box(-0.13,0.3,-0.3+i*0.08,0.13,0.306,-0.27+i*0.08,Shaper.PLAIN,Color("353b44"))
	# 座桶、坐垫、尾部
	_hull(s,[[0.06,0.42,0.1,0.13],[0.12,0.45,0.13,0.18],[0.3,0.5,0.15,0.17],[0.5,0.56,0.145,0.13],[0.7,0.62,0.11,0.08],[0.84,0.66,0.05,0.03]],paint)
	_hull(s,[[0.0,0.72,0.06,0.02],[0.05,0.73,0.12,0.045],[0.25,0.735,0.145,0.055],[0.5,0.75,0.14,0.055],[0.72,0.77,0.1,0.04],[0.78,0.77,0.02,0.01]],dark,Shaper.PLAIN)
	s.path([Vector3(-0.11,0.74,0.62),Vector3(-0.12,0.86,0.84),Vector3(0.12,0.86,0.84),Vector3(0.11,0.74,0.62)],0.014,8,Shaper.GLOSS,steel)
	# 车头：大灯、仪表、把手、后视镜
	_hull(s,[[-0.68,0.93,0.05,0.04],[-0.66,0.94,0.1,0.07],[-0.58,0.96,0.12,0.08],[-0.46,1.0,0.09,0.05],[-0.42,1.0,0.03,0.02]],paint)
	s.tube(Vector3(0,0.93,-0.67),Vector3(0,0.93,-0.69),0.05,0.047,18,Shaper.GLOW,Color("fff3dc"),true)
	s.tube(Vector3(0,0.55,-0.53),Vector3(0,1.0,-0.46),0.035,0.03,12,Shaper.PLAIN,dark)
	s.path([Vector3(-0.31,1.05,-0.34),Vector3(-0.17,1.04,-0.44),Vector3(0.17,1.04,-0.44),Vector3(0.31,1.05,-0.34)],0.014,10,Shaper.GLOSS,steel)
	for side: float in [-1,1]:
		s.tube(Vector3(side*0.2,1.043,-0.42),Vector3(side*0.33,1.052,-0.325),0.02,0.02,12,Shaper.PLAIN,dark,true)
		s.tube(Vector3(side*0.19,1.03,-0.46),Vector3(side*0.31,1.04,-0.385),0.007,0.007,6,Shaper.GLOSS,steel)
		s.tube(Vector3(side*0.18,1.05,-0.44),Vector3(side*0.25,1.22,-0.45),0.007,0.007,6,Shaper.PLAIN,dark)
		s.ell(Vector3(side*0.27,1.26,-0.45),Vector3(0.06,0.042,0.018),14,7,Shaper.PLAIN,dark)
		s.ell(Vector3(side*0.27,1.26,-0.44),Vector3(0.052,0.035,0.012),14,7,Shaper.GLOSS,steel)
		s.ell(Vector3(side*0.13,0.84,-0.6),Vector3(0.035,0.02,0.02),10,5,Shaper.GLOSS,Color("ff9a2e"))
	s.box(-0.08,0.63,0.835,0.08,0.67,0.85,Shaper.GLOSS,Color("b5202c"))
	s.box(-0.09,0.42,0.86,0.09,0.54,0.868,Shaper.GLOSS,Color("e9ece8"))

static func _box() -> Mesh:
	if _cache.has("外卖箱"): return _cache["外卖箱"]
	var s := Vehicle.new()
	s.box(-0.23,0.83,0.42,0.23,1.27,0.88,Vehicle.BODY_PLAIN,Color("f2b51d"))
	s.box(-0.245,1.25,0.405,0.245,1.31,0.895,Shaper.PLAIN,Color("23262d"))
	s.box(-0.235,0.98,0.41,0.235,1.02,0.89,Shaper.GLOSS,Color("e9ece8"))
	_cache["外卖箱"] = s._body_mesh()
	return _cache["外卖箱"]

static func _helmet() -> Mesh:
	if _cache.has("头盔"): return _cache["头盔"]
	var s := Vehicle.new()
	var c := Color("d8dbd8")
	for j in 6:
		for i in 22:
			var pts := []
			for q in [[i,j],[i+1,j],[i+1,j+1],[i,j+1]]:
				var a: float = q[0]*TAU/22
				var b: float = lerpf(-0.12,PI/2,q[1]/6.0)
				pts.append(Vector3(cos(b)*cos(a),sin(b),cos(b)*sin(a)))
			var at := pts.map(func(p: Vector3) -> Vector3: return Vector3(0,1.635,0.0)+p*Vector3(0.208,0.205,0.232))
			s.patch(at[0],at[1],at[2],at[3],pts[0],pts[1],pts[2],pts[3],c,Vehicle.BODY_PLAIN)
	s.box(-0.12,1.625,-0.3,0.12,1.645,-0.19,Shaper.PLAIN,Color("23262d"))
	for x: float in [-0.15,0.15]: s.tube(Vector3(x,1.62,-0.02),Vector3(x*0.4,1.42,-0.09),0.006,0.006,6,Shaper.PLAIN,Color("23262d"))
	_cache["头盔"] = s._body_mesh()
	return _cache["头盔"]

static func _node(parent: Node3D, mesh: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.visibility_range_end = REACH
	parent.add_child(m)
	return m

## 把车和人装到 a 上，返回两条腿，第一条的 meta 里记着是不是电动车
static func assemble(a: MeshInstance3D, i: int) -> Array[MeshInstance3D]:
	var kind: String = ["踏板","自行","踏板","自行","电动"][i%5]
	var courier := kind=="踏板" and i%4==0
	a.mesh = _machine(kind)
	a.visibility_range_end = 220
	var coat := Color(COATS[(i*3)%COATS.size()])
	if courier: coat = Color("f2b51d") if i%8 else Color("1f8fe0")
	a.set_instance_shader_parameter("coat",coat if courier else Color(["d9dcd9","2f6f8f","b23a34","2b2f36","e8b53a","6f9a7c"][i%6]))
	var look := "人%d" % (i%12)+coat.to_html()
	if not _cache.has(look): _cache[look] = Models.walker(coat,i%3==1,"",Color(PANTS[i%4]),i)
	var parts: Dictionary = _cache[look]
	# 胯对着车座，身子稍往前倾
	var seat := Vector3(0,0.98,0.21) if kind!="踏板" else Vector3(0,0.86,0.28)
	var lean := -0.24 if kind=="自行" else -0.07
	var body := _node(a,null)
	body.basis = Basis(Vector3.RIGHT,lean)
	body.position = seat-body.basis*Vector3(0,0.846,0)
	if kind!="自行": _node(body,_helmet()).set_instance_shader_parameter("coat",coat if courier else Color("e4e6e2").lerp(coat,0.3*(i%3)))
	if courier: _node(a,_box()).set_instance_shader_parameter("coat",coat)
	var joints: Array[MeshInstance3D] = []
	var grip := Vector3(0.24,1.06,-0.33) if kind!="踏板" else Vector3(0.27,1.08,-0.37)
	for side: float in [-1,1]:
		var arm := _node(a,null,body.transform*Vector3(side*parts.shoulder,1.285,0))
		joints.append(arm)
		var fore := _node(arm,null,Vector3.DOWN*ARM)
		_reach(arm,fore,grip*Vector3(side,1,1),ARM,FORE,Vector3(side*0.6,-1,0.3))
	var limbs: Array[MeshInstance3D] = []
	for side: float in [-1,1]:
		var leg := _node(a,null,seat+Vector3(side*0.1,0,0))
		var knee := _node(leg,null,Vector3.DOWN*THIGH)
		_node(knee,null,Vector3.DOWN*SHIN)
		limbs.append(leg)
	limbs[0].set_meta("motor",kind!="自行")
	limbs[0].set_meta("turn",i*0.7)
	if kind=="自行": limbs[0].set_meta("crank",[_crank(a),_crank(a)])
	pedal(limbs,0.0)
	if kind!="自行":
		for k in 2:
			var foot := Vector3((k*2-1)*0.1,0.42 if kind=="踏板" else 0.44,-0.2 if kind=="踏板" else -0.06)
			_step(limbs[k],foot)
	Models.Crowd.bind_to(a,parts,[joints[0],limbs[0],joints[1],limbs[1]],REACH,body)
	return limbs

static func _crank(a: Node3D) -> MeshInstance3D:
	if not _cache.has("曲柄"):
		var s := Vehicle.new()
		s.tube(Vector3.ZERO,Vector3(0,-0.165,0),0.013,0.011,8,Shaper.GLOSS,Color("a9b1b7"),true)
		_cache["曲柄"] = s._body_mesh()
		s = Vehicle.new()
	return _node(a,_cache["曲柄"],CRANK)

## 往前走 distance 米，脚跟着踏板转
static func pedal(limbs: Array, distance: float) -> void:
	if limbs[0].get_meta("motor") and distance>0: return
	var turn: float = limbs[0].get_meta("turn")+distance/0.86
	limbs[0].set_meta("turn",fposmod(turn,TAU))
	for k in 2:
		var a := turn+k*PI
		var at := CRANK+Vector3((k*2-1)*0.1,-cos(a)*0.165,-sin(a)*0.165)
		_step(limbs[k],at+Vector3.UP*0.11)
		if limbs[0].has_meta("crank"):
			var crank: Node3D = limbs[0].get_meta("crank")[k]
			crank.position = CRANK+Vector3((k*2-1)*0.07,0,0)
			crank.rotation.x = a

# 脚踝放到 at，鞋底保持水平
static func _step(leg: MeshInstance3D, at: Vector3) -> void:
	var knee: Node3D = leg.get_child(0)
	_reach(leg,knee,at,THIGH,SHIN,Vector3(0,0.2,-1))
	knee.get_child(0).basis = (leg.basis*knee.basis).inverse()

# 两段骨头够到 at，中间的关节往 pole 那边弯
static func _reach(root: Node3D, joint: Node3D, at: Vector3, l1: float, l2: float, pole: Vector3) -> void:
	var v := at-root.position
	var d := clampf(v.length(),absf(l1-l2)+0.01,l1+l2-0.002)
	var dir := v.normalized()
	var bend := (pole-dir*pole.dot(dir)).normalized()
	var a := acos(clampf((l1*l1+d*d-l2*l2)/(2*l1*d),-1,1))
	var upper := dir*cos(a)+bend*sin(a)
	var lower := (dir*d-upper*l1).normalized()
	root.basis = _hang(upper)
	joint.basis = root.basis.inverse()*_hang(lower)

# 肢体的网格都是从关节往 -Y 垂着的，转到 dir 方向
static func _hang(dir: Vector3) -> Basis:
	var y := -dir
	var x := Vector3.RIGHT
	x = (x-y*x.dot(y)).normalized()
	return Basis(x,y,x.cross(y))
