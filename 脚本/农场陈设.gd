extends RefCounted
## 农场公共的路面、工区照明和地面标记。
const Art := preload("res://脚本/农场造型.gd")
const GRAVEL := Color("9a8970")
const STEEL := Color("535f60")
const CREAM := Color("d4c69c")
const GRAIN := preload("res://资源/贴图/噪声.res")
static var _track_material: ShaderMaterial

static func track(parent: Node3D, rect: Rect2, y: float, tint: Color, ruts: Vector4) -> void:
	if not _track_material:
		_track_material = ShaderMaterial.new()
		_track_material.shader = preload("res://着色器/农场路面.gdshader")
		_track_material.set_shader_parameter("grain_tex",GRAIN)
	var slab := MeshInstance3D.new()
	slab.name = "压实路面"
	var plane := PlaneMesh.new()
	plane.size = rect.size
	plane.material = _track_material
	slab.mesh = plane
	slab.position = Vector3(rect.get_center().x,y,rect.get_center().y)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slab.set_instance_shader_parameter("base_tint",tint)
	slab.set_instance_shader_parameter("tracks",ruts)
	parent.add_child(slab)

static func wind(mesh: MeshInstance3D, root_height: float, height: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://着色器/农场岸草.gdshader")
	material.set_shader_parameter("root_height",root_height)
	material.set_shader_parameter("stem_height",height)
	mesh.material_override = material
	mesh.custom_aabb = mesh.get_aabb().grow(0.24)

static func trough_water(parent: Node3D, at: Vector3, size: Vector2, tint: Color, impact: Vector2) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = preload("res://着色器/农场槽水.gdshader")
	material.set_shader_parameter("trough_color",tint)
	material.set_shader_parameter("impact",impact)
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = material
	var water := MeshInstance3D.new()
	water.name = "槽内水面"
	water.mesh = plane
	water.position = at
	water.visibility_range_end = 57.0
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	return water

static func verge(s: Shaper, rect: Rect2, count: int) -> void:
	for i in count:
		var at := Vector3(s.rnd(rect.position.x,rect.end.x),0.027,s.rnd(rect.position.y,rect.end.y))
		var tall := s.rnd(0.12,0.36)
		var tint := s.vary(Color("777d49"),0.19)
		for j in 4:
			var root := at+Vector3(s.rnd(-0.13,0.13),0,s.rnd(-0.13,0.13))
			s.blade(root,s.rnd(0,TAU),tall*s.rnd(0.66,1.12),0.014,0.88,0.37,tint,0.21,3)
		if i%5==0:
			var tip := at+Vector3(0.05,tall*1.38,0.024)
			s.tube(at,tip,0.008,0.004,4,Shaper.LEAF,tint)
			s.tube(tip,tip+Vector3(0.03,0.085,0.01),0.014,0.006,5,Shaper.LEAF,Color("b4a77b"),true)

static func headland(s: Shaper, rect: Rect2, y: float, tint := GRAVEL) -> void:
	s.box(rect.position.x,0,rect.position.y,rect.end.x,y,rect.end.y,Shaper.SOIL,tint,{ny=null})
	for i in clampi(roundi(rect.get_area()*2.0),16,160):
		var x := s.rnd(rect.position.x+0.05,rect.end.x-0.05)
		var z := s.rnd(rect.position.y+0.05,rect.end.y-0.05)
		s.ell(Vector3(x,y,z),Vector3(s.rnd(0.025,0.1),s.rnd(0.009,0.021),s.rnd(0.025,0.08)),5,3,Shaper.SOIL,s.vary(tint,0.16))

static func drain(s: Shaper, a: Vector3, length: float) -> void:
	s.box(a.x,a.y,a.z,a.x+length,a.y+0.016,a.z+0.21,Shaper.METAL,Color("3a4343"))
	for i in floori(length/0.12):
		var x := a.x+i*0.12+0.025
		s.box(x,a.y+0.016,a.z+0.02,x+0.055,a.y+0.022,a.z+0.19,Shaper.SATIN_STEEL,Color("7a8584"))

static func lamp(parent: Node3D, at: Vector3, radius: float, energy: float, tint := Color("ffdfae")) -> OmniLight3D:
	var s := Shaper.quick(713)
	s.box(-0.6,0.1,-0.13,0.6,0.19,0.13,Shaper.METAL,STEEL)
	s.box(-0.54,0.065,-0.095,0.54,0.105,0.095,Shaper.GLOSS,Color("ece3c8"))
	var frame := s.build("防尘罩灯")
	parent.add_child(frame)
	frame.position = at
	var light := OmniLight3D.new()
	light.name = "作业灯"
	light.position.y = -0.06
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.45
	light.shadow_enabled = false
	light.set_meta("亮度",energy)
	var cover := MeshInstance3D.new()
	var lens := BoxMesh.new()
	lens.size = Vector3(1.07,0.018,0.185)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("eee4cc")
	material.roughness = 0.47
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 0.0
	lens.material = material
	cover.mesh = lens
	cover.position.y = 0.067
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(cover)
	light.set_meta("灯罩材质",material)
	frame.add_child(light)
	return light

static func night(hour: float) -> float:
	return 1.0-smoothstep(5.2,7.0,hour) if hour<12.0 else smoothstep(17.4,19.1,hour)

static func marker(s: Shaper, at: Vector3, tint: Color) -> void:
	s.at(at.x,at.y,at.z)
	s.solid_box(-0.09,0,-0.09,0.09,0.72,0.09,Shaper.GREY_WOOD,Color("6b5340"))
	s.box(-0.094,0.49,-0.094,0.094,0.68,0.094,Shaper.PAINT,tint)
	s.box(-0.096,0.59,-0.096,0.096,0.625,0.096,Shaper.PAINT,CREAM)
	s.pop()

static func raised_bed(s: Shaper, center: Vector3, half: float, width: float) -> void:
	for side: float in [-1,1]:
		var z := center.z+side*width
		s.box(center.x-half,center.y,z-0.055,center.x+half,center.y+0.19,z+0.055,Shaper.GREY_WOOD,Color("75604b"))
		for i in 5:
			var x := center.x+lerpf(-half+0.14,half-0.14,i/4.0)
			s.box(x-0.045,center.y,z-0.075,x+0.045,center.y+0.27,z+0.075,Shaper.END_GRAIN,Art.WOOD)

static func dock_edge(s: Shaper, z: float, side: float) -> void:
	var x := 0.97*side
	for i in 4:
		var p := Vector3(x,0.79,z+i*1.55)
		s.box(p.x-0.055,p.y,p.z-0.055,p.x+0.055,p.y+0.65,p.z+0.055,Shaper.GREY_WOOD,Color("7c6348"))
	for y: float in [1.11,1.40]:
		s.tube(Vector3(x,y,z),Vector3(x,y,z+4.65),0.019,0.019,7,Shaper.STRAW,Color("bdab78"))
