extends RefCounted
## 给现做的、烘焙好的网格补上「离远了用的几档」，引擎按画面上差几个像素自己挑。
static var _done := {}

## path 是存好的网格，做一次大家共用
static func load_mesh(path: String) -> Mesh:
	if not _done.has(path): _done[path] = lighter(load(path))
	return _done[path]

static func lighter(full: Mesh) -> Mesh:
	if DisplayServer.get_name()=="headless": return full
	var body := ArrayMesh.new()
	for i in full.get_surface_count():
		var a := full.surface_get_arrays(i)
		var maker := ImporterMesh.new()
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES,a)
		maker.generate_lods(60,-1,[])
		var far := {}
		for k in maker.get_surface_lod_count(0): far[maker.get_surface_lod_size(0,k)] = maker.get_surface_lod_indices(0,k)
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],far)
		body.surface_set_material(i,full.surface_get_material(i))
		if full is ArrayMesh: body.surface_set_name(i,full.surface_get_name(i))
	return body
