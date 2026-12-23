extends "res://工具/楼房截图.gd"
## 店铺招牌的固定机位，用法、出图位置和 楼房截图.gd 一样：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/招牌截图.gd -- 改前 [夜里] [机位名 …]

func _views(city: City) -> Dictionary:
	var r := {}
	var all := super(city)
	for k: String in ["店铺","店铺近看"]: if all.has(k): r[k] = all[k]
	# 离广场、学校、医院、菜市场最近的底商，各站在街对面平看、贴着墙斜看
	for kind: String in ["小学","医院","菜市场","商场"]:
		var at := Vector2.INF
		for p: Dictionary in city.places:
			if p.k==kind and not p.has("quiet") and Vector2(p.x-1200,p.z+1300).length()<(at-Vector2(1200,-1300)).length(): at = Vector2(p.x,p.z)
		if at==Vector2.INF: continue
		var hit := _tower(city,at,2)
		if hit.is_empty(): continue
		var t: Transform3D = hit[0]
		var size := t.basis.get_scale()
		var o := t.orthonormalized()
		r[kind+"旁平看"] = [o*Vector3(0,2.2,-size.z/2-13),o*Vector3(0,3.1,-size.z/2)]
		r[kind+"旁斜看"] = [o*Vector3(size.x*0.3,1.7,-size.z/2-3.2),o*Vector3(-size.x*0.12,3.2,-size.z/2)]
	# 新华里几家有名有姓的铺子
	for title: String in ["便利店","网吧"]:
		var room: Node3D = city.get_node("星华商业街/"+title)
		r[title+"一排"] = [room.to_global(Vector3(3,1.9,17.5)),room.to_global(Vector3(-0.5,2.9,5))]
	for title: String in ["银行","酒店","超市","饭店"]:
		var room: Node3D = city.get_node("星华商业街/"+title)
		r[title+"门口"] = [room.to_global(Vector3(1.5,1.7,10.5)),room.to_global(Vector3(0,2.9,5))]
	return r
