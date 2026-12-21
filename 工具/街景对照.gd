extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var city := City.new()
	root.add_child(city)
	var source: Node3D = load("res://场景/市区.scn").instantiate()
	for group in ["楼","树","路灯","平房"]:
		var node := Node3D.new()
		node.name = group
		city.add_child(node)
		var mi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = source.get_node(group).get_child(0).multimesh.mesh
		mm.use_colors = group=="楼"
		mm.use_custom_data = mm.use_colors
		mm.instance_count = 0 if group=="平房" else 2
		for i in mm.instance_count:
			var pos := Vector3(9-i*40,0,19)
			var size := Vector3(38,17.4,12)
			if group=="楼":
				mm.set_instance_color(i,Color("d9bc9e"))
				mm.set_instance_custom_data(i,Color(0,2.9,0.45,0.3))
			else:
				pos = Vector3(6-i*15 if group=="树" else 12-i*14,0,2.6 if group=="树" else 0.5)
				size = Vector3.ONE
			mm.set_instance_transform(i,Transform3D(Basis.from_scale(size),pos))
		mi.multimesh = mm
		mi.name = group+"0_0"
		node.add_child(mi)
	source.free()
	var models := preload("res://脚本/街边造型.gd").new()
	for item in [["步道",-28,0],["长椅",1,3.5],["花箱",3,3.5],["垃圾桶",4.7,3.5],["商铺",-9,5],["青城烧麦",-5.5,5],["北疆书屋",-12.5,5],["站台",10,5],["消防栓",-0.6,3.4]]:
		var m := MeshInstance3D.new()
		m.mesh = models.model(item[0])
		m.position = Vector3(item[1],0 if item[0] in ["步道","商铺","站台"] else 0.06,item[2])
		if item[0]=="步道": m.scale.x = 60
		city.add_child(m)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.scale = Vector3.ONE*100
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("49494c")
	ground.material_override = mat
	city.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-145,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.7
	city.add_child(sun)
	var cam := Camera3D.new()
	city.add_child(cam)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("bbd7ec")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = 0.65
	city.follow(Vector3.ZERO)
	for i in 3:
		cam.position = [Vector3(13,2,-11),Vector3(5,1.4,-1),Vector3(22,6,1)][i]
		cam.look_at([Vector3(1,5,6),Vector3(2,0.85,3.4),Vector3(3,8,13)][i])
		for n in 7: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/view%d.png"%i)
	quit()
