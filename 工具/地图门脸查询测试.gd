extends SceneTree
## DREAM_TEST=1，--windowed。无渲染后端时无法读取烘焙的 MultiMesh 实例。
func _initialize() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless":
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	RenderingServer.render_loop_enabled = false
	var city: City = load("res://场景/市区.scn").instantiate()
	city.get_node("地标/星华广场").free()
	root.add_child(city)
	var details := city._details
	var hits := details.find_shops(city,Vector2(215,250),"宾馆")
	var ok := hits.size()==5 and details.live.is_empty()
	var last := 0.0
	for hit in hits:
		var point: Vector2 = hit.point
		details.update(city,Vector3(point.x,0,point.y))
		var found := false
		for cell in details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for bay in cell.get_meta("bays"):
				if bay.title!=hit.title or bay.layout!=14: continue
				var door: Vector3 = bay.face*Vector3(bay.door,0,1)
				if point.distance_to(Vector2(door.x,door.z))<0.01: found = true
		print("门口核对 ",point," ",found)
		ok = ok and found and hit.distance>=last
		last = hit.distance
	for word in ["宾馆","药","超市","咖啡","便利"]:
		var start := Time.get_ticks_msec()
		var shops := details.find_shops(city,Vector2(0,53000),word)
		print(word," ",shops.size()," ",Time.get_ticks_msec()-start," ms")
		ok = ok and not shops.is_empty()
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
