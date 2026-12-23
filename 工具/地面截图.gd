extends "res://工具/街景截图.gd"
## 市区地面的固定机位截图：马路、步道、路口和各种地块，改前改后各拍一次。用法和 工具/街景截图.gd 一样：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/地面截图.gd -- 改前 [机位名 …]

const KINDS := ["草坪","人行道砖","沥青","塑胶跑道","停车位","广场石板","足球草坪","土地"]

func _views() -> Dictionary:
	# 参数里带上 雨天、雪天、夜里 就换成那样的天再拍
	var args := OS.get_cmdline_user_args()
	if "雨天" in args: travel.day_night.set_season(1)
	if "雨天" in args: travel.day_night.preview = 3
	if "雪天" in args: travel.day_night.set_season(3)
	if "雪天" in args: travel.day_night.preview = 7
	if "夜里" in args: travel.day_night.hour = 22.0
	travel.day_night._forecast()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var views := {}
	var street: Array = _road()
	var a: Vector3 = street[0]
	var d: Vector3 = street[1]
	var side: Vector3 = d.cross(Vector3.UP)*street[2]
	views["车道"] = [a+side*0.45+Vector3.UP*1.6,a+side*0.55+d*6]
	views["路沿"] = [a+side*0.7+Vector3.UP*1.6,a+side+side.normalized()*1.2+d*3.5]
	views["步道"] = [a+side+side.normalized()*2.2+Vector3.UP*1.6,a+side+side.normalized()*2.4+d*4.5]
	views["马路远看"] = [a+Vector3.UP*9-d*20,a+d*30]
	var spots := _spots()
	for i in KINDS.size():
		if not spots.has(i): continue
		var p: Vector3 = spots[i]
		views[KINDS[i]] = [p+Vector3.UP*1.6,p+Vector3(3.2,0,2.4)]
	var shop := travel.city.get_node("星华商业街/便利店") as Node3D
	views["商业街"] = [shop.to_global(Vector3(5.5,1.8,14)),shop.to_global(Vector3(3,0,9.5))]
	for q in [["小学操场","星河小学",Vector3(20,1.7,8)],["小学跑道","星河小学",Vector3(3,1.7,5.5)]]:
		var top := travel.city.get_node(q[1]) as Node3D
		views[q[0]] = [top.to_global(q[2]),top.to_global(q[2]+Vector3(4,-1.2,1))]
	return views

## 离广场最近的一条平直宽马路：[中点, 方向, 半宽]
func _road() -> Array:
	var best := []
	var near := INF
	for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json")).roads:
		if r.o>0 or r.c<2 or r.w<14: continue
		for i in r.p.size()-1:
			var a := Vector3(r.p[i][0],0,r.p[i][1])
			var b := Vector3(r.p[i+1][0],0,r.p[i+1][1])
			if r.p[i][2]>0 or r.p[i+1][2]>0 or a.distance_to(b)<140: continue
			var mid := (a+b)/2
			if mid.length()<near:
				near = mid.length()
				best = [mid,a.direction_to(b),r.w/2]
	return best

## 每种地块在城中心附近最大的一块三角形的中心
func _spots() -> Dictionary:
	var best := {}
	var size := {}
	for mi: MeshInstance3D in travel.city.get_node("地块").get_children():
		var s := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = s[Mesh.ARRAY_VERTEX]
		var w: PackedVector2Array = s[Mesh.ARRAY_TEX_UV2]
		var ix: PackedInt32Array = s[Mesh.ARRAY_INDEX]
		for i in range(0,ix.size(),3):
			var c := (v[ix[i]]+v[ix[i+1]]+v[ix[i+2]])/3
			if c.length()>3500: continue
			var k := roundi(w[ix[i]].x)
			var area := (v[ix[i+1]]-v[ix[i]]).cross(v[ix[i+2]]-v[ix[i]]).length()
			if area>size.get(k,0.0):
				size[k] = area
				best[k] = c
	return best

func _shot(title: String,from: Vector3,to: Vector3) -> void:
	await super(title,from,to)
	var gpu := 0.0
	for i in 40:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/40
	print("    显卡 %.2f ms" % gpu)
