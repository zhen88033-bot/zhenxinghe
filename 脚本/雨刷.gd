extends Node3D
## 局部 X 横跨风挡，Y 顺着玻璃向车顶。
var phase := 0.0
var manual := false   # 车里拨了雨刷杆，不下雨也刮
var day: DayNight

func fit(base: Vector3, up: Vector3, right: Vector3, single := false) -> void:
	name = "雨刷"
	hide()
	position = base
	basis = Basis(right,up.normalized(),right.cross(up.normalized()))
	var shape := Shaper.new()
	var dark := Color("171c25")
	shape.tube(Vector3.ZERO,Vector3(.29,0,0),.013,.009,6,Shaper.METAL,dark)
	shape.box(.15,-.013,-.01,.61,.013,.01,Shaper.PLAIN,dark)
	var mesh := shape.mesh()
	for x: float in ([-.3] if single else [-.67,.02]):
		var arm := MeshInstance3D.new()
		arm.mesh = mesh
		arm.position.x = x
		add_child(arm)
	phase = float(get_instance_id()%100)*.03

func _process(dt: float) -> void:
	if not get_parent().is_visible_in_tree(): return
	if not day:
		day = get_tree().get_first_node_in_group("天气时钟")
		if not day: return
	visible = manual or day.sky_state.y > 0
	if visible:
		phase += dt*6.8
		for arm in get_children(): arm.rotation.z = .83+.77*sin(phase)
