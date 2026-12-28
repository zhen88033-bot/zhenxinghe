extends SceneTree
## Visual geometry and new collision clearance tests for C manufacturing round 5.
const Space := preload("res://脚本/制造业空间.gd")
const Scene := preload("res://脚本/制造业场景.gd")
var count := 0
var failed := 0
func check(ok: bool,title: String) -> void:
	count += 1
	if not ok:
		failed += 1
		push_error(title)
func valid(s: Shaper,title: String) -> void:
	var mesh := s.mesh()
	var a := mesh.get_aabb()
	check(mesh.get_surface_count()>0 and a.position.is_finite() and a.size.is_finite() and a.size.length()>0.05,title+" 网格边界")
	var finite := true
	for i in mesh.get_surface_count():
		var array := mesh.surface_get_arrays(i)
		for v: Vector3 in array[Mesh.ARRAY_VERTEX]:
			if not v.is_finite(): finite = false
	check(finite,title+" 全部顶点有限")
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func run() -> void:
	for make: String in Space.TITLES:
		var d := Scene.profile(make)
		var p := {"make":make,"tint":d.skirt}
		var s := Shaper.quick()
		Space.trusses(s,make,p.tint)
		valid(s,make+" 桁架")
		check(s.solids.is_empty(),make+" 桁架不增加地面碰撞")
		s = Shaper.quick()
		Space.processing(s,make,p.tint)
		valid(s,make+" 工艺罩段")
		check(s.solids.is_empty(),make+" 工艺罩不占新增通路")
		s = Shaper.quick()
		Space.zones(s,make,d)
		valid(s,make+" 分色与标牌")
		check(s.solids.is_empty(),make+" 分色与标牌无阻挡")
		s = Shaper.quick()
		Space.storage(s,make,p.tint)
		valid(s,make+" 周转架")
		check(s.solids.size()==2,make+" 两个固定角落的碰撞")
		for col in s.solids:
			var xf: Transform3D = col[0]
			var dim: Vector3 = col[1]
			var low := xf.origin-dim*0.5
			var high := xf.origin+dim*0.5
			check((high.x<=-21.05 and low.z>=-33.70 and high.z<=-31.20) or (low.x>=20.82 and high.z<=-47.75),make+" 架体碰撞完全位于墙边保留空间")
		s = Shaper.quick()
		Space.facade(s,p,d)
		valid(s,make+" 立面与厂院")
		check(s.solids.size()==5,make+" 五个绿化池")
		for col in s.solids:
			var xf: Transform3D = col[0]
			var dim: Vector3 = col[1]
			var low := xf.origin-dim*.5
			var high := xf.origin+dim*.5
			check(low.x>=37.10 or (low.z>=-18.50 and high.z<=-17.50 and low.x>3.0 and high.x<20.0),make+" 绿化不压原行车线")
		s = Shaper.quick()
		Space.staff(s,p.tint)
		valid(s,make+" 更衣办公附属")
		check(s.solids.is_empty(),make+" 原家具附属不改变碰撞")
	var s := Shaper.quick()
	Space.craft(s)
	valid(s,"手作坊附属")
	check(s.solids.is_empty(),"手作坊不增碰撞")
	print("制造空间检查：",count," 项，失败 ",failed)
	quit(1 if failed else 0)
