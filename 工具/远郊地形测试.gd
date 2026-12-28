extends SceneTree
## 不进主场景，只读取原项目市区/旷野地形 Mesh，验证远郊地形样本的实际高程和坡道。
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/远郊行业" godot --headless --script res://工具/远郊地形测试.gd
const Sites := preload("res://脚本/远郊行业站.gd")
class Town extends City:
	func _ready() -> void: pass
var fails := 0

func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"): quit(2); return
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	print("通过 " if ok else "失败 ",title)
	if not ok: fails+=1

func terrain(path: String) -> Node3D:
	var packed := load(path) as PackedScene
	var state := packed.get_state()
	var root_ := Node3D.new()
	root_.name = "大地"
	for i in state.get_node_count():
		var n := str(state.get_node_path(i))
		if not n.contains("大地/") or state.get_node_type(i)!="MeshInstance3D": continue
		var m := MeshInstance3D.new()
		m.name = state.get_node_name(i)
		for j in state.get_node_property_count(i):
			var key := state.get_node_property_name(i,j)
			if key in [&"mesh",&"transform"]: m.set(key,state.get_node_property_value(i,j))
		if m.mesh: root_.add_child(m)
		else: m.free()
	return root_

func run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var city := Town.new()
	# 原始烘焙楼体占据情况，核对新站尽量使用真正的空地；正式场景后续会清掉旧城重建壳。
	var original := load("res://场景/市区.scn") as PackedScene
	var state := original.get_state()
	for j in state.get_node_property_count(0):
		if state.get_node_property_name(0,j)==&"boxes": city.boxes = state.get_node_property_value(0,j)
	city.position=Vector3(7497.4,0,-53545.1)
	scene.add_child(city)
	var wild := Node3D.new()
	wild.name="旷野"
	scene.add_child(wild)
	city.add_child(terrain("res://场景/市区.scn"))
	wild.add_child(terrain("res://场景/旷野.scn"))
	check(city.get_node("大地").get_child_count()>0 and wild.get_node("大地").get_child_count()>0,"实际地形资源读取")
	var units := Sites.settle()
	for u in units:
		city.add_child(u)
		u.set_physics_process(false)
		u._foundation()
		print(u.code," ",u.position," 真实采样 ",u.terrain_samples," 坡道 ",u.ramp_end)
		if u.code.begins_with("N"):
			var overlaps := 0
			var mid: Vector3 = u.transform*Vector3(0,0,5.5)
			var center := Vector2(mid.x,mid.z)
			var key := Vector2i((center/city.chunk).floor())
			for x in range(-1,2):
				for z in range(-1,2):
					for b in [city.boxes.get(key+Vector2i(x,z),PackedFloat32Array())]:
						for i in range(0,b.size(),7):
							if b[i+2]<=0: continue
							var v := Vector2(b[i]-center.x,b[i+1]-center.y).rotated(u.rotation.y)
							if v.length()>90: continue
							var axis := Vector2.RIGHT.rotated(u.rotation.y-b[i+4])
							if City.footprint_hits(v,axis,Vector2(b[i+2],b[i+3]),Vector2(8.2,14.6),[]):
								print("原烘焙附近楼体 ",u.code," ",b[i]," ",b[i+1]," 尺寸 ",b[i+2]," ",b[i+3])
								overlaps+=1
			check(overlaps==0,"公共设施平台与坡道不碰原烘焙建筑 "+u.code)
		check(u.terrain_samples.size()==10,"平台下9个及坡道末端地形取样 "+u.code)
		if u.code in ["B4","B5"]: check(u.position.y>100,"北山位置不是平面假高程 "+u.code)
		if u.code=="B6": check(u.position.y>5,"东山口坡地真实高程")
		check(absf(u.ramp_end.y)<9.5,"可步行坡度 "+u.code)
		u.post.free()
		u.carry._down.free()
		u.carry.free()
		u._cash.free()
		u.free()
	for n in [city.estates,city.juniors,city.seniors,city.tenants]: n.free()
	print("远郊地形失败数 ",fails)
	quit(1 if fails else 0)
