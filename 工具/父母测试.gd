extends SceneTree
## 爸妈的模型：每个职业都有自己的行头，家境、性子、年纪看得出来，动作不穿帮，做一个人花的时间和面数不过分。
## 用法（DREAM_TEST=1）：Godot --headless --path . --script res://工具/父母测试.gd
const Story := preload("res://脚本/人生档案.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Actor := preload("res://脚本/旅人.gd")
var fails := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("通过  " if ok else "失败  ") + label)
	if not ok: fails += 1

func run() -> void:
	var worst := 0.0
	var total := 0.0
	var heavy := 0
	var count := 0
	for who in 2:
		var jobs := {}
		for f in Story.FAMILIES.values():
			for j in f[["dad", "mom"][who]]: jobs[j] = f.wealth[0]
		var table: Dictionary = [Looks.DAD, Looks.MOM][who]
		check(jobs.keys().all(func(j): return table.has(j)) and table.size() == jobs.size(), "%s的 %d 种职业各有一身行头" % [["爸爸", "妈妈"][who], jobs.size()])
		var outfits := {}
		for j in table: outfits[str(table[j])] = true
		check(outfits.size() == table.size(), "没有两种职业穿得一样")
		var broken := []
		var i := 0
		for j in jobs:
			i += 1
			var look := Looks.look(who, j, [jobs[j], 2 if i % 2 else 1][i % 2], i % 4, 24 + i, i * 31)
			var from := Time.get_ticks_usec()
			var a := Actor.new()
			a.look = look
			root.add_child(a)
			var ms := (Time.get_ticks_usec() - from) / 1000.0
			worst = maxf(worst, ms)
			total += ms
			count += 1
			a.pose(0, 0, 0, false, false)
			var faces := 0
			var ok := true
			for m: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
				if m.mesh == null or m.get_parent() in a.props.items.values(): continue
				for s in m.mesh.get_surface_count():
					var arrays := m.mesh.surface_get_arrays(s)
					faces += arrays[Mesh.ARRAY_INDEX].size() / 3
					for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]: ok = ok and p.is_finite() and p.length() < 3
					for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]: ok = ok and n.is_finite() and n.length() > .9
				var box := m.global_transform * m.get_aabb()
				if m.is_visible_in_tree(): ok = ok and box.position.y > -.004 and box.end.y < 1.95
			heavy = maxi(heavy, faces)
			for k in 2: ok = ok and a.hands[k].transform.is_finite() and a.boots[k].global_basis.y.y > .999
			a.squat(1.3)
			ok = ok and absf(a.boots[0].to_global(Vector3.DOWN * .11).y) < .001
			if look.legs == "裙": ok = ok and not a.skirts[0].visible and a.skirts[1].visible
			a.position = Vector3.ZERO
			a.pose(0, 0, 0, false, false)
			if look.legs == "裙": ok = ok and a.skirts[0].visible and not a.skirts[1].visible
			if not ok: broken.append(j)
			a.free()
		check(broken.is_empty(), "网格、脚底、下蹲都正常 %s" % [broken])
	print("做一个人平均 %.0f 毫秒，最慢 %.0f 毫秒，最多 %d 个三角面" % [total / count, worst, heavy])
	check(heavy < 60000, "面数不过分")
	var poor := Looks.look(0, "工厂工人", 0, 0, 30, 5)
	var rich := Looks.look(1, "开美容院的", 2, 1, 30, 5)
	check(poor.knees == "补丁" and "项链" in rich.gear and not "手表" in poor.gear, "手头紧的打补丁，宽裕的戴首饰")
	var ways := {}
	for t in 4: ways[Looks.look(1, "会计", 1, t, 30, 5).style] = true
	check(ways.size() >= 3, "性子不同，发型也不同 %s" % [ways.keys()])
	check(Looks.look(0, "电工", 1, 0, 68, 5).hair.v > poor.hair.v + .3, "老了头发会白")
	var st := Story.born(77, 20800)
	check(Looks.of(st, 0, 1.0) == Looks.of(st, 0, 1.0) and Looks.of(st, 0, 0).build == Looks.of(st, 0, 9).build, "同一家的爸爸一直是同一个人")
	check(Looks.of(st, 0, 0, true).hat == "" and Looks.of(st, 3).age > 40, "抱孩子时摘帽子，奶奶是老人")
	print("父母测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)
