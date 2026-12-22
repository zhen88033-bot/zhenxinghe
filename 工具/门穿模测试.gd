extends SceneTree
## Godot --headless --script res://工具/门穿模测试.gd            全部
## 后面加 -- 0/4 只查第 1 份（共 4 份），可以同时开几份一起跑
## 逐扇量村里和自家院子的门：从关到开的几个角度，门扇有没有扎进墙、门柱，有没有和别的面叠在一起闪。

const NEAR := 0.002      # 两个面离得比这还近就会闪
const AREA := 0.0004     # 叠着的面积，平方米
const DEEP := 0.003      # 扎进去多深才算
const STEPS := [0.0, 0.25, 0.5, 0.75, 1.0]
var failures := 0
var faces := {}
var colors := {}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func _faces(m: Mesh) -> PackedVector3Array:
	if not faces.has(m): faces[m] = m.get_faces()
	return faces[m]

func bad(text: String) -> void:
	failures += 1
	print("✗ ", text)

func run() -> void:
	var part := [0, 1]
	for a in OS.get_cmdline_user_args():
		if "/" in a: part = [int(a.get_slice("/", 0)), int(a.get_slice("/", 1))]
	var main: Node = load("res://场景/主场景.tscn").instantiate()
	var world := Node3D.new()
	root.add_child(world)
	for n in ["村子", "东院", "西院", "点缀"]:
		var c := main.get_node(n) as Node3D
		c.owner = null
		main.remove_child(c)
		world.add_child(c)
	main.free()
	await process_frame
	var doors := world.find_children("*", "AnimatableBody3D", true, false).filter(func(d): return d is Door)
	var meshes := world.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh and m.is_visible_in_tree())
	var seen := {}
	var count := 0
	for i in doors.size():
		if i % part[1] != part[0]: continue
		_door(world, doors[i], meshes)
		count += 1
		var m: Mesh = doors[i].get_node("门扇").mesh
		if not seen.has(m):
			seen[m] = true
			_self(m)
	print("查了 %d 扇门，%s" % [count, "门穿模测试通过" if failures == 0 else "%d 处不对" % failures])
	quit(1 if failures else 0)

func _of(m: Node) -> Door:
	while m:
		if m is Door: return m
		m = m.get_parent()
	return null

func _door(world: Node, d: Door, meshes: Array) -> void:
	var mi: MeshInstance3D = d.get_node("门扇")
	var a := _faces(mi.mesh)
	var box := mi.get_aabb()
	# 门扇整个转一圈能碰到的三角形，换到门轴的坐标里，只挑一次
	var frame := (d.get_parent() as Node3D).global_transform * Transform3D(Basis(Vector3.UP, d._base), d._home)
	var inv := frame.affine_inverse()
	var reach := AABB(Vector3(0, box.position.y, 0), Vector3(0, box.size.y, 0)).grow(box.size.x + 0.15)
	reach.position.y = box.position.y - 0.02
	reach.size.y = box.size.y + 0.04
	var groups := []
	for m: MeshInstance3D in meshes:
		if _of(m): continue
		var x := inv * m.global_transform
		if not (x * m.get_aabb()).intersects(reach): continue
		var f := x * _faces(m.mesh)
		var keep := PackedVector3Array()
		for i in range(0, f.size(), 3):
			if AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2]).grow(0.001).intersects(reach): keep.append_array([f[i], f[i + 1], f[i + 2]])
		if keep.size(): groups.append([m, keep])
	for t: float in STEPS:
		d._t = t
		d._apply()
		var local := inv * mi.global_transform
		var back := local.affine_inverse()
		for g in groups:
			var f: PackedVector3Array = back * (g[1] as PackedVector3Array)
			var hit := AABB()
			var hits := 0
			var over := 0.0
			for i in range(0, f.size(), 3):
				var bb := AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2]).grow(NEAR)
				if not bb.intersects(box): continue
				var nb := (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).normalized()
				for j in range(0, a.size(), 3):
					if not bb.intersects(AABB(a[j], Vector3.ZERO).expand(a[j + 1]).expand(a[j + 2]).grow(0.0001)): continue
					var na := (a[j + 1] - a[j]).cross(a[j + 2] - a[j]).normalized()
					if absf(na.dot(nb)) > 0.9999:
						if absf((f[i] - a[j]).dot(na)) < NEAR: over += _overlap(a, j, f, i, na)
						continue
					for e in 3:
						for q in [[a[j + e], a[j + (e + 1) % 3], f, i], [f[i + e], f[i + (e + 1) % 3], a, j]]:
							var h = Geometry3D.segment_intersects_triangle(q[0], q[1], q[2][q[3]], q[2][q[3] + 1], q[2][q[3] + 2])
							if h == null: continue
							hit = AABB(h, Vector3.ZERO) if hits == 0 else hit.expand(h)
							hits += 1
			var tag := "%s 开到 %d%% 碰 %s" % [world.get_path_to(d), t * 100, world.get_path_to(g[0])]
			var s := [hit.size.x, hit.size.y, hit.size.z]
			s.sort()
			if hits and s[1] > DEEP: bad("穿模 %s 门扇上 %s 大小 %s" % [tag, hit.position.snappedf(0.001), hit.size.snappedf(0.001)])
			if over > AREA: bad("叠面 %s %.1f 平方厘米" % [tag, over * 1e4])
	d._t = 1.0 if d.is_open else 0.0
	d._apply()

func _flat(p: PackedVector3Array, i: int, n: Vector3) -> PackedVector2Array:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	return PackedVector2Array([Vector2(p[i].dot(u), p[i].dot(v)), Vector2(p[i + 1].dot(u), p[i + 1].dot(v)), Vector2(p[i + 2].dot(u), p[i + 2].dot(v))])

func _overlap(a: PackedVector3Array, i: int, b: PackedVector3Array, j: int, n: Vector3) -> float:
	var total := 0.0
	for p in Geometry2D.intersect_polygons(_flat(a, i, n), _flat(b, j, n)):
		var s := 0.0
		for k in p.size(): s += p[k].cross(p[(k + 1) % p.size()])
		total += absf(s) / 2
	return total

# 门扇自己：颜色不同的两个面叠在一起，又没被别的面盖住，就会闪
func _self(m: Mesh) -> void:
	var f := PackedVector3Array()
	var c := PackedColorArray()
	for k in m.get_surface_count():
		var q := m.surface_get_arrays(k)
		var ix: PackedInt32Array = q[Mesh.ARRAY_INDEX] if q[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(q[Mesh.ARRAY_VERTEX].size()))
		for i in ix:
			f.append(q[Mesh.ARRAY_VERTEX][i])
			c.append(q[Mesh.ARRAY_COLOR][i] if q[Mesh.ARRAY_COLOR] != null else Color.WHITE)
	var total := 0.0
	var where := Vector3.ZERO
	for i in range(0, f.size(), 3):
		var n := (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).normalized()
		var ta := AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2]).grow(NEAR / 2)
		for j in range(i + 3, f.size(), 3):
			if c[i].is_equal_approx(c[j]): continue
			var tb := AABB(f[j], Vector3.ZERO).expand(f[j + 1]).expand(f[j + 2])
			if not ta.intersects(tb.grow(0.0001)): continue
			if absf((f[j + 1] - f[j]).cross(f[j + 2] - f[j]).normalized().dot(n)) < 0.9999 or absf((f[j] - f[i]).dot(n)) > NEAR / 2: continue
			var s := _overlap(f, i, f, j, n)
			if s < 0.0001: continue
			var at := ta.intersection(tb.grow(0.0001)).get_center() + Vector3(0.0013, 0.0007, 0.0011)
			if _open(f, at, n) or _open(f, at, -n):
				total += s
				where = at
	if total > AREA: bad("门扇自己叠面 %s %.1f 平方厘米，在 %s" % [m.resource_path.get_file(), total * 1e4, where.snappedf(0.001)])

func _open(f: PackedVector3Array, p: Vector3, n: Vector3) -> bool:
	for i in range(0, f.size(), 3):
		if Geometry3D.segment_intersects_triangle(p + n * NEAR, p + n * 3.0, f[i], f[i + 1], f[i + 2]) != null: return false
	return true
