extends DriveVehicle

func _turn_wheels() -> void:
	$车架/左转向.rotation.y = steer
	$车架/右转向.rotation.y = steer
	$车架/方向盘.rotation.x = steer * 2.4
