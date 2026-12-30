extends DriveVehicle
const Leaf := preload("res://脚本/车门.gd")
const CABINS := {"物件_皮卡_车身":"皮卡","物件_跑车_车身":"跑车","物件_流星_车身":"流星","物件_逐日_车身":"逐日","物件_破晓_车身":"破晓"}
var cabin   # 车内饰.gd；生活公交没有
var trim_kind := ""   # 用哪套内饰，空的就照车身网格的名字找
var trim_glass := []  # 雨刷根部、顺着风挡往上
var doors := {}       # -1 左门，1 右门；破晓只有座舱盖，两边都是它

func _turn_wheels() -> void:
	$车架/左转向.rotation.y = steer
	$车架/右转向.rotation.y = steer
	if not cabin: $车架/方向盘.rotation.x = steer * 2.4

func _ready() -> void:
	super()
	preload("res://脚本/车辆外饰.gd").fit(_frame,model)
	_fit_cabin()
	if model in ["私家车","皮卡","跑车","流星超跑","逐日超跑","破晓喷气超跑","轿车","越野","两厢","面包"]:
		damage_fx = preload("res://脚本/家用车损.gd").new()
		_frame.add_child(damage_fx)
		damage_fx.setup(self)
	var blades := preload("res://脚本/雨刷.gd").new()
	_frame.add_child(blades)
	if model == "皮卡":
		blades.fit(Vector3(1.095,1.13,0),Vector3(-.37,.76,0),Vector3.BACK)
	elif model == "消防车":
		blades.fit(Vector3(3.985,1.78,0),Vector3(-.16,1,0),Vector3.BACK)
	elif trim_glass:
		blades.fit(trim_glass[0],trim_glass[1],Vector3.BACK)
	elif model == "破晓喷气超跑":
		blades.fit(Vector3(1.39,.82,0),Vector3(-1.03,.63,0),Vector3.BACK,true)
	elif model in ["跑车","流星超跑","逐日超跑"]:
		blades.fit(Vector3(.85,.79,0),Vector3(-.68,.61,0),Vector3.BACK)

## 照车身的网格配内饰
func _fit_cabin() -> void:
	var body := get_node_or_null("车架/车身") as MeshInstance3D
	if not body or not body.visible or not body.mesh: return
	var kind: String = trim_kind if trim_kind else CABINS.get(body.mesh.resource_path.get_file().get_basename(),"")
	if kind == "": return
	cabin = load("res://物件/车内_%s.scn" % kind).instantiate()
	_frame.add_child(cabin)
	cabin.setup(kind,self)
	if has_node("车架/方向盘"): $车架/方向盘.hide()
	for q in [["门左",-1.0],["门右",1.0],["盖",0.0]]:
		var leaf: Node3D = cabin.get_node_or_null(q[0])
		if not leaf: continue
		var one := Leaf.new()
		add_child(one)
		one.setup(leaf,q[1],q[1]==0.0)
		if q[1]==0.0:
			doors[-1.0] = one
			doors[1.0] = one
		else: doors[q[1]] = one

## 直接把一边的门摆到开了几成，拍照用
func swing(side: float, v: float) -> void:
	if doors.has(side): doors[side].put(v)

func mount(p: Player, smooth := true) -> void:
	if smooth and doors and is_inside_tree(): _climb(p)
	super(p,smooth)
	if cabin: cabin.enter()

# 从人站的那一侧拉开门坐进去：先到门外，再钻进座位，坐好门关上。人在副驾那边就从那边上，挪到驾驶位
func _climb(p: Player) -> void:
	var from := p.eye()+p._slip
	var at := global_transform.affine_inverse()*from
	var eye: Vector3 = $车架/眼睛.position
	var side := -1.0 if at.z<=0 else 1.0
	var out: float = _shape.shape.size.z*0.5+0.38
	var path: Array[Vector3] = [at]
	var gate := Vector3(eye.x+0.10,lerpf(at.y,eye.y+0.25,0.35),side*out)
	if absf(at.z)<out and absf(at.x)>_shape.shape.size.x*0.45: path.append(Vector3(at.x,at.y,side*(out+0.25)))   # 站在车头车尾，绕过车角
	path.append(gate)
	path.append(Vector3(eye.x+0.05,eye.y+0.10,side*absf(eye.z if absf(eye.z)>0.1 else 0.25)))
	if side*eye.z<0: path.append(Vector3(eye.x,eye.y+0.04,0))
	path.append(eye)
	var far := 0.0
	for i in path.size()-1: far += path[i].distance_to(path[i+1])
	var span := clampf(far/2.4,0.8,1.9)
	doors[side].swing(0.30+span*0.88)
	p.climb(path,self,0.30,span)

func release() -> void:
	var p := rider
	var from: Vector3 = p.eye()+p._slip if p else Vector3.ZERO
	var moving := absf(speed)>1.0
	if cabin: cabin.leave()
	super()
	if not p or not doors or p.locked or moving or not is_inside_tree(): return
	# 推开门，眼睛从座位出来，在门外站直
	var to := global_transform.affine_inverse()*p.eye()
	var at := global_transform.affine_inverse()*from
	var side := -1.0 if to.z<=0 else 1.0
	var out: float = _shape.shape.size.z*0.5+0.30
	var path: Array[Vector3] = [from-p.eye()]
	for q: Vector3 in [Vector3(at.x+0.05,at.y+0.06,side*out*0.62),Vector3(at.x+0.08,lerpf(at.y,to.y,0.7),side*out)]: path.append(global_transform*q-p.eye())
	path.append(Vector3.ZERO)
	doors[side].swing(0.95)
	p.climb(path,null,0.24,0.75)

## 人坐在驾驶位上的位置：[坐垫顶面, 地板高, 方向盘中心]，都是车架里的坐标。第三人称照着摆人
func perch() -> Array:
	if not cabin: return []
	var seat: Node3D = cabin.get_node_or_null("换座右" if cabin.aside else "换座左")
	var hub: Node3D = cabin.get_node_or_null("盘座")
	return [seat.position,cabin.floor_y,hub] if seat and hub else []

func drive(gas: float, turn: float, brake: bool, dt: float, boost := false) -> void:
	if doors and absf(speed)>1.5:   # 开起来了门还敞着就带上
		for d in doors.values(): if d.goal>0: d.shut()
	if cabin:
		if cabin.aside:   # 坐在副驾，够不着方向盘和踏板
			gas = 0
			turn = 0
			brake = true
		cabin.gas = gas
		cabin.braking = brake
	super(gas,turn,brake,dt,boost)
