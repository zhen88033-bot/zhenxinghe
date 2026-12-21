extends SceneTree
## 无头运行检查车身尺寸，图形模式另存同机位预览。
const Cars := preload("res://脚本/街景造型.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var props := preload("res://脚本/街边造型.gd").new()
	var scene := Node3D.new()
	root.add_child(scene)
	var failed := false
	var models := [Cars.car(Color("b83d33"),false),Cars.car(Color("316484"),true),
		Cars.van(Color("e6e2d8"),false),Cars.van(Color("247898"),true),Cars.bus(Color("198979")),
		props.model("单车"),props.model("电动车")]
	for i in models.size():
		var m := MeshInstance3D.new()
		m.mesh = models[i]
		m.position.x = [0,3.3,8,11.5,19,30,32][i]
		scene.add_child(m)
		var b := m.mesh.get_aabb()
		print(i," ",b," 三角面 ",m.mesh.surface_get_array_index_len(0)/3)
		if not b.is_finite() or absf(b.position.y)>0.012: failed = true
		if i<5:
			var axes := {}
			var arrays := m.mesh.surface_get_arrays(0)
			for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
				if uv.x>0: axes[uv] = true
			if axes.size()!=2: failed = true
			var half: float = [2.1,2.1,2.3,2.3,5.5][i]
			if maxf(absf(b.position.z),absf(b.end.z))>half+0.08 or b.size.z<half*1.98: failed = true
	if DisplayServer.get_name()=="headless":
		quit(int(failed))
		return
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.scale = Vector3.ONE*100
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("49494c")
	ground.material_override = mat
	scene.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-145,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.7
	scene.add_child(sun)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("bbd7ec")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = 0.65
	cam.fov = 43
	var shots := [[Vector3(-3.7,1.65,-5.6),Vector3(0.8,0.78,0)],
		[Vector3(6.7,1.9,5.7),Vector3(2.9,0.83,0)],
		[Vector3(3.6,2.4,-7.2),Vector3(9.3,1,0)],
		[Vector3(29,3.3,-10),Vector3(19,1.6,0)],
		[Vector3(30,1.22,-3.35),Vector3(31,0.52,0)],
		[Vector3(15.8,2.2,5.4),Vector3(11,1.1,0)]]
	for i in shots.size():
		cam.position = shots[i][0]
		cam.look_at(shots[i][1])
		for n in 5: await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.save_png("res://.godot/车%d.png"%i)
		if i==0:
			var car := scene.get_child(0) as MeshInstance3D
			car.set_instance_shader_parameter("wheel_angle",PI/5)
			for n in 4: await RenderingServer.frame_post_draw
			if frame.get_data()==root.get_texture().get_image().get_data():
				push_error("轮毂未转动")
				failed = true
			car.set_instance_shader_parameter("wheel_angle",0.0)
	quit(int(failed))
