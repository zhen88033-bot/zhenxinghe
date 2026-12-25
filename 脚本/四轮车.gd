extends DriveVehicle

func _turn_wheels() -> void:
	$车架/左转向.rotation.y = steer
	$车架/右转向.rotation.y = steer
	$车架/方向盘.rotation.x = steer * 2.4

func _ready() -> void:
	super()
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
