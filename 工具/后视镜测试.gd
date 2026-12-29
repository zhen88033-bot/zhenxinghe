extends SceneTree
## 无窗口检查驾驶位的反射方向、镜片数量和关闭时的恢复。
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var failures := 0
	for title in ["轿车","出租","越野","两厢","面包","货车","警车","消防车","皮卡","跑车","流星","逐日","破晓"]:
		var v
		if title in ["警车","消防车"]:
			v = load("res://脚本/%s.gd"%title).make()
		elif title in ["皮卡","跑车","流星","逐日","破晓"]:
			v = load("res://物件/%s.tscn"%title).instantiate()
		else:
			v = load("res://脚本/街车驾驶.gd").of(title)
		root.add_child(v)
		var c = v.cabin
		c._mirror(true)
		var ok: bool = c._mirrors.size() == (1 if title == "破晓" else 3)
		for m in c._mirrors:
			m.start(c,title=="货车")
			if m.side:
				var extent: Vector3 = m.face.mesh.get_aabb().size
				ok = ok and Vector2(extent.z,extent.y).is_equal_approx(m.size)
				ok = ok and signf(m.face.global_position.z) == m.side
			m.draw(v.eye(),Vector3.UP,null)
			var rear: Vector3 = -m.camera.global_basis.z
			ok = ok and rear.x < -.85 and (not m.side or rear.z*m.side > .05)
			ok = ok and m.view.size.x > 0 and m.view.size.y > 0 and not m.camera.get_cull_mask_value(20)
			m.draw(v.eye()+Vector3.BACK*.08,Vector3.UP,null)
			ok = ok and rear.distance_to(-m.camera.global_basis.z) > .001
		c._mirror(false)
		if not ok or not c._mirrors.is_empty() or c._parts["镜面"].material_override:
			push_error(title+"后视镜异常")
			failures += 1
		v.queue_free()
		await process_frame
	print("13 款后视镜，失败 ",failures)
	quit(failures)
