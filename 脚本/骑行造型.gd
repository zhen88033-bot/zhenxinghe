extends RefCounted
## 马路上骑车的人：自行车蹬得动，电动车踩踏板，手都搭在把手上。车头朝 -Z，单位米。
const Models := preload("res://脚本/街景造型.gd")
const Bikes := preload("res://脚本/两轮车.gd")
const THIGH := 0.4
const SHIN := 0.336
const ARM := 0.29
const FORE := 0.27
const CRANK := Vector3(0,0.31,0)
const REACH := 140.0  # 画到多远
const COATS := ["3d6a9e","c9553f","e6e3da","4f7d5a","f0b32e","2b2f3a","8a5a86","d98f3e","5f8fa8","a63a4a"]
const PANTS := ["2b3242","4a5568","6b5d4c","22242b"]
static var _cache := {}

static func wheel_radius(limbs: Array) -> float:
	return Bikes.MOPED_R if limbs[0].get_meta("motor") else Bikes.BIKE_R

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
	a.mesh = Bikes.machine(kind)   # 车漆用实例参数 coat 换色
	a.set_instance_shader_parameter("plate",float(i*13+5))
	a.visibility_range_end = 220
	var coat := Color(COATS[(i*3)%COATS.size()])
	if courier: coat = Color("f2b51d") if i%8 else Color("1f8fe0")
	a.set_instance_shader_parameter("coat",coat if courier else Color(["d9dcd9","2f6f8f","b23a34","2b2f36","e8b53a","6f9a7c"][i%6]))
	var look := "人%d" % (i%12)+coat.to_html()
	if not _cache.has(look): _cache[look] = Models.walker(coat,i%3==1,"",Color(PANTS[i%4]),i)
	var parts: Dictionary = _cache[look]
	# 胯对着车座，身子往前倾到手够得着车把；女的胳膊短，倾得多一点
	var seat: Vector3 = {"自行":Vector3(0,0.98,0.18),"电动":Vector3(0,0.98,0.15),"踏板":Vector3(0,0.86,0.18)}[kind]
	var lean: float = {"自行":[-0.48,-0.59],"电动":[-0.38,-0.48],"踏板":[-0.36,-0.47]}[kind][int(not parts.male)]
	var body := _node(a,null)
	body.basis = Basis(Vector3.RIGHT,lean)
	body.position = seat-body.basis*Vector3(0,0.846,0)
	var lid: MeshInstance3D = null
	if kind!="自行":
		lid = _node(body,Bikes.helmet())
		lid.set_instance_shader_parameter("coat",coat if courier else Color("e4e6e2").lerp(coat,0.3*(i%3)))
	if courier: _node(a,Bikes.crate()).set_instance_shader_parameter("coat",coat)
	var joints: Array[MeshInstance3D] = []
	# 右手握在把套上的那一点，照着 两轮车.gd 里 _controls 的位置
	var grip: Vector3 = {"自行":Vector3(0.244,1.041,-0.311),"电动":Vector3(0.252,1.041,-0.307),"踏板":Vector3(0.297,1.050,-0.352)}[kind]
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
	var view := Models.Crowd.bind_to(a,parts,[joints[0],limbs[0],joints[1],limbs[1]],REACH,body)
	view.helmet = lid
	view.grip = grip
	return limbs

# 曲柄带着脚踏。脚踏始终放平，见 pedal()
static func _crank(a: Node3D) -> MeshInstance3D:
	var arm := _node(a,Bikes.crank(),CRANK)
	_node(arm,Bikes.pedal())
	return arm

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
			var flat: Node3D = crank.get_child(0)
			flat.transform = Transform3D(Basis(Vector3.RIGHT,-a),Vector3((k*2-1)*0.052,-0.165,0))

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
