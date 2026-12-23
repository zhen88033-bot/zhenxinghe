extends Node3D
## 用 VRoid 底模拆出来的头（工具/底模拆头.py）。原点在脖子根，和 旅人.gd 的 head 节点对齐，面向 -Z。
const SIZE := 1.42
const CHIN := 1.362   # 底模里下巴的高度，对到脖子节点
const SOLID := preload("res://着色器/头像.gdshader")
const CLEAR := preload("res://着色器/头像透明.gdshader")
const EDGE := preload("res://着色器/头像描边.gdshader")
var face: MeshInstance3D

func build(path: String, hair := Color.TRANSPARENT, skin := Color.WHITE) -> void:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	add_child(model)
	model.transform = Transform3D(Basis(Vector3.UP,PI).scaled(Vector3.ONE*SIZE),Vector3(0,-CHIN*SIZE,-.006))
	for m: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if m.find_blend_shape_by_name("Fcl_EYE_Close") >= 0: face = m
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			m.set_surface_override_material(i,_paint(old,hair,skin))
			if "Hair_00" in old.resource_name: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 发丝的影子落在脸上太碎

func _paint(old: BaseMaterial3D, hair: Color, skin: Color) -> ShaderMaterial:
	var title := old.resource_name
	var m := ShaderMaterial.new()
	var layer := ["EyeIris","EyeHighlight","FaceEyeline","FaceEyelash","FaceBrow"].find_custom(func(k): return k in title)
	m.shader = SOLID if layer < 0 else CLEAR
	m.render_priority = layer+1
	m.set_shader_parameter("paint",old.albedo_texture)
	var part := 1 if "HAIR" in title else 0 if "SKIN" in title else 3 if "Mouth" in title else 4 if layer in [2,3] else 2
	m.set_shader_parameter("part",part)
	if part == 1 and hair.a > 0 or "Brow" in title and hair.a > 0:
		m.set_shader_parameter("tint",hair)
		m.set_shader_parameter("recolor",1.0)
	elif part == 0: m.set_shader_parameter("tint",skin)
	if part < 2:
		var line := ShaderMaterial.new()
		line.shader = EDGE
		if part == 1:
			line.set_shader_parameter("ink",(hair if hair.a > 0 else Color("6b4636")).darkened(.45))
			m.set_shader_parameter("shine",preload("res://资源/人物头/女生_高光.png"))
			line.set_shader_parameter("width",.8)
			line.set_shader_parameter("back",.05)
		m.next_pass = line
	return m

func mood(values: Dictionary) -> void:
	for i in face.get_blend_shape_count(): face.set_blend_shape_value(i,0)
	for k in values: face.set_blend_shape_value(face.find_blend_shape_by_name(k),values[k])
