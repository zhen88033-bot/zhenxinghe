extends SceneTree
## 仅验证模型的边界、有限值、可复用与部件/缺陷全部能渲染。
const Hall := preload("res://脚本/厂房内景.gd")
const Cell := preload("res://脚本/制造合装.gd")
const Entity := preload("res://脚本/制造业实体.gd")
const Craft := preload("res://脚本/手作坊.gd")
var total := 0
var failed := 0

func check(ok: bool,what: String) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error(what)

func mesh_ok(m: Mesh,limit: Vector3,what: String) -> void:
	check(is_instance_valid(m) and m.get_surface_count()>0,what+"：有网格")
	if not is_instance_valid(m) or m.get_surface_count()==0: return
	var a := m.get_aabb()
	check(a.position.is_finite() and a.size.is_finite() and a.size.x>0 and a.size.y>0 and a.size.z>0,what+"：有限非空边界")
	check(a.size.x<=limit.x and a.size.y<=limit.y and a.size.z<=limit.z,what+"：局部尺寸没有越出预定范围")
	var finite := true
	for i in m.get_surface_count():
		var arrays := m.surface_get_arrays(i)
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if not v.is_finite(): finite = false
	check(finite,what+"：全部顶点有效")

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	for make: String in Cell.SPEC:
		for bad in 3:
			var model := Hall.piece(make,bad)
			mesh_ok(model,Vector3(0.67,0.38,0.37),"%s 缺陷%d"%[make,bad])
			check(model==Hall.piece(make,bad),make+"：产品网格缓存")
		mesh_ok(Hall.raw(make),Vector3(1.08,0.48,0.65),make+" 原料")
		mesh_ok(Hall.tool(make),Vector3(0.50,0.70,0.74),make+" 机头")
		mesh_ok(Hall.blank(make),Vector3(1.45,0.25,0.60),make+" 坯料")
		for variant in 2:
			for part in 3:
				for built in [false,true]:
					mesh_ok(Cell.mesh(make,part,variant,built),Vector3(0.84,0.65,0.62),"%s %d/%d %s"%[make,part,variant,built])
			var product := Cell.mesh(make,-1,variant)
			mesh_ok(product,Vector3(0.90,0.65,0.62),make+" 合装成品")
			check(product==Cell.mesh(make,-1,variant),make+"：合装成品缓存")
	for title: String in Craft.CRAFTS:
		for variant in 2:
			mesh_ok(Craft._ware(title,variant),Vector3(0.45,0.36,0.20),title+" 实物花样")
	mesh_ok(Hall.carton(Color("5e8293")),Vector3(0.57,0.34,0.40),"物流箱")
	mesh_ok(Hall.pallet(),Vector3(1.14,0.16,1.14),"货运栈板")
	var contact := Entity.contact_layer()
	check(contact.mesh.get_surface_count()==1 and contact.get_child_count()==0,"接触阴影合批且不生成实体碰撞")
	contact.free()
	print("制造实体网格：",total," 项；失败 ",failed)
	quit(1 if failed else 0)
