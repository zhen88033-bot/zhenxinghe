extends DriveVehicle
const CABINS := {"物件_皮卡_车身":"皮卡","物件_跑车_车身":"跑车","物件_流星_车身":"流星","物件_逐日_车身":"逐日","物件_破晓_车身":"破晓"}
var cabin   # 车内饰.gd；消防车、警车、生活公交没有

func _turn_wheels() -> void:
	$车架/左转向.rotation.y = steer
	$车架/右转向.rotation.y = steer
	if not cabin: $车架/方向盘.rotation.x = steer * 2.4

func _ready() -> void:
	super()
	_fit_cabin()
	var blades := preload("res://脚本/雨刷.gd").new()
	_frame.add_child(blades)
	if model == "皮卡":
		blades.fit(Vector3(1.095,1.13,0),Vector3(-.37,.76,0),Vector3.BACK)
	elif model == "消防车":
		blades.fit(Vector3(3.985,1.78,0),Vector3(-.16,1,0),Vector3.BACK)
	elif model == "警车":
		blades.fit(Vector3(1.0,1.0,0),Vector3(-.83,.4,0),Vector3.BACK)
	elif model == "破晓喷气超跑":
		blades.fit(Vector3(1.39,.82,0),Vector3(-1.03,.63,0),Vector3.BACK,true)
	else:
		blades.fit(Vector3(.85,.79,0),Vector3(-.68,.61,0),Vector3.BACK)

## 照车身的网格配内饰
func _fit_cabin() -> void:
	var body := get_node_or_null("车架/车身") as MeshInstance3D
	if not body or not body.visible or not body.mesh: return
	var kind: String = CABINS.get(body.mesh.resource_path.get_file().get_basename(),"")
	if kind == "": return
	cabin = load("res://物件/车内_%s.scn" % kind).instantiate()
	_frame.add_child(cabin)
	cabin.setup(kind,self)
	$车架/方向盘.hide()

func mount(p: Player, smooth := true) -> void:
	super(p,smooth)
	if cabin: cabin.enter()

func release() -> void:
	if cabin: cabin.leave()
	super()

func drive(gas: float, turn: float, brake: bool, dt: float, boost := false) -> void:
	if cabin:
		if cabin.aside:   # 坐在副驾，够不着方向盘和踏板
			gas = 0
			turn = 0
			brake = true
		cabin.gas = gas
		cabin.braking = brake
	super(gas,turn,brake,dt,boost)
