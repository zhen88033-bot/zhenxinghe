class_name Refine
extends RefCounted
## 把粗模型变细：菱形叶子变成有叶脉、会对折下垂的叶片；邻居家的光板屋顶变成瓦顶，加屋脊和烟囱。
## build.gd 和 造型.gd 都用这里的画法。

static func _h(p: Vector3, k: float) -> float:
	return fposmod(sin(p.dot(Vector3(127.1, 311.7, 74.7)) + k * 53.13) * 43758.5453, 1.0)

## 一片叶子 → [[位置, 法线, UV], …]，三个一组。W 是从左到右的整宽向量，n 是叶面法线
static func leaf(p: Vector3, tip: Vector3, W: Vector3, n: Vector3, cuts: int) -> Array:
	var d := tip - p
	var l := d.length()
	var up := W.cross(d).normalized()
	if up.dot(n) < 0: up = -up
	var droop := l * (0.06 + 0.16 * _h(p, 1.0))
	var fold := W.length() * 0.13
	var st := [[0.0, 0.0], [0.28, 0.44], [0.66, 0.36], [1.0, 0.0]] if cuts > 1 else [[0.0, 0.0], [0.42, 0.5], [1.0, 0.0]]
	var rows := []
	for q in st:
		var t: float = q[0]
		var m := p + d * t - up * droop * t * t
		var e: Vector3 = W * q[1] + Vector3.ZERO
		var f: Vector3 = up * fold * (1.0 if q[1] > 0.0 else 0.0)
		var sn := W.normalized() * 0.32
		var u := maxf(t, 0.002)
		rows.append([[m + e + f, (n - sn).normalized(), Vector2(u, 1)], [m, n, Vector2(u, 0)], [m - e + f, (n + sn).normalized(), Vector2(u, -1)]])
	var out := []
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for s: int in [0, 2]:
			if i == 0: out.append_array([a[1], b[s], b[1]])
			elif i == rows.size() - 2: out.append_array([a[1], a[s], b[1]])
			else: out.append_array([a[1], a[s], b[s], a[1], b[s], b[1]])
	return out

## 找出网格里的菱形叶子（六个点一片）换成新叶片，其余照旧
static func leaves(a: Array, tree: bool) -> Array:
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var S: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var P2 := PackedVector3Array()
	var N2 := PackedVector3Array()
	var C2 := PackedColorArray()
	var U2 := PackedVector2Array()
	var S2 := PackedVector2Array()
	var i := 0
	while i < P.size():
		var k := _kite(P, N, C, i)
		if k.is_empty():
			for j in 3:
				P2.append(P[i + j]); N2.append(N[i + j]); C2.append(C[i + j]); U2.append(U[i + j]); S2.append(S[i + j])
			i += 3
			continue
		var base: Vector3 = k[0]
		var tip: Vector3 = k[1]
		var W: Vector3 = k[2]
		var d := tip - base
		var bits := [[base, d, W]]
		if tree and d.length() > 0.75:  # 远处的大叶子散成一小簇，树冠才不像插着几张纸
			bits = []
			for q in 6:
				var o := (Vector3(_h(base, q + 2.0), _h(base, q + 9.0), _h(base, q + 17.0)) - Vector3.ONE * 0.5) * d.length() * 1.1
				var r := Basis(Vector3.UP, _h(base, q + 31.0) * 4.0 - 2.0)
				bits.append([base + d * 0.3 + o, r * d * 0.52, r * W * 0.52])
		for b in bits:
			var n: Vector3 = N[i]
			if tree:  # 法线偏向树冠外侧，整棵树才有受光面和背光面
				n = n.lerp((b[0] - Vector3(0, b[0].y * 0.75, 0)).normalized(), 0.6).normalized()
			var sh := 0.86 + 0.28 * _h(b[0], 5.0)
			var col := Color(C[i].r * sh, C[i].g * sh, C[i].b * sh, C[i].a)
			var tri := leaf(b[0], b[0] + b[1], b[2], n, 1 if tree else 2)
			for j in range(0, tri.size(), 3):
				var o := [0, 1, 2]
				if (tri[j + 1][0] - tri[j][0]).cross(tri[j + 2][0] - tri[j][0]).dot(tri[j][1]) > 0: o = [0, 2, 1]
				for q: int in o:
					P2.append(tri[j + q][0]); N2.append(tri[j + q][1]); C2.append(col); U2.append(tri[j + q][2]); S2.append(S[i])
		i += 6
	return _arrays(P2, N2, C2, U2, S2)

# 是叶子就返回 [叶柄, 叶尖, 宽]，不是返回 []
static func _kite(P: PackedVector3Array, N: PackedVector3Array, C: PackedColorArray, i: int) -> Array:
	if i + 6 > P.size() or roundi(C[i].a * 255) != 8: return []
	for j in range(1, 6):
		if not N[i + j].is_equal_approx(N[i]) or not C[i + j].is_equal_approx(C[i]): return []
	if not P[i].is_equal_approx(P[i + 3]): return []
	var tip := -1
	for x in [1, 2]:
		for y in [4, 5]:
			if P[i + x].is_equal_approx(P[i + y]): tip = x * 10 + y
	if tip < 0: return []
	var L := P[i + 3 - tip / 10]
	var R := P[i + 9 - tip % 10]
	var T := P[i + tip / 10]
	var e0 := L.distance_to(P[i])
	if absf(e0 - R.distance_to(P[i])) > e0 * 0.02 or absf(L.distance_to(T) - R.distance_to(T)) > e0 * 0.02: return []
	return [P[i], T, L - R]

static func _arrays(p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, s: PackedVector2Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = s
	return a

## 邻居家：朝上的光板坡面换成瓦，主屋加屋脊和烟囱
static func neighbour(a: Array) -> Array:
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var top := -INF
	var roof := Color.WHITE
	for i in P.size():
		if roundi(C[i].a * 255) != 0: continue
		if absf(N[i].x) > 0.9 and P[i].y > 1.5 and C[i].r > C[i].b * 1.4:  # 山墙尖露出砖
			C[i] = Color(Shaper.C.brick2.r * 0.9, Shaper.C.brick2.g * 0.9, Shaper.C.brick2.b * 0.9, 1 / 255.0)
		elif N[i].y < -0.5 and P[i].y > 1.5: C[i] = Color(Shaper.C.wood_dark, 5 / 255.0)  # 檐底是木头
		if N[i].y < 0.3 or N[i].y > 0.9995 or roundi(C[i].a * 255) != 0: continue
		if P[i].y > top:
			top = P[i].y
			roof = C[i]
		U[i] = Vector2(P[i].x if absf(N[i].z) > absf(N[i].x) else P[i].z, (P[i].z if absf(N[i].z) > absf(N[i].x) else P[i].x) / N[i].y)
		C[i] = Color(C[i].r, C[i].g, C[i].b, 20 / 255.0)
	a[Mesh.ARRAY_COLOR] = C
	a[Mesh.ARRAY_TEX_UV] = U
	if top == -INF: return a
	var x0 := INF
	var x1 := -INF
	var z := 0.0
	for i in P.size():
		if P[i].y > top - 0.01:
			x0 = minf(x0, P[i].x)
			x1 = maxf(x1, P[i].x)
			z = P[i].z
	var s := Shaper.new()
	var rc := Color(roof.r, roof.g, roof.b)
	s.tube(Vector3(x0, top, z), Vector3(x1, top, z), 0.1, 0.1, 8, Shaper.PLAIN, Shaper.dim(rc, 0.72), true)
	var cx := lerpf(x0, x1, 0.22)
	s.box(cx - 0.26, top - 0.7, z - 0.95, cx + 0.26, top + 0.5, z - 0.5, Shaper.BRICK, Shaper.C.brick2)
	s.box(cx - 0.32, top + 0.5, z - 1.01, cx + 0.32, top + 0.58, z - 0.44, Shaper.CONCRETE, Shaper.C.conc)
	var q: Dictionary = s.surf.solid
	for k in [[Mesh.ARRAY_VERTEX, "p"], [Mesh.ARRAY_NORMAL, "n"], [Mesh.ARRAY_COLOR, "c"], [Mesh.ARRAY_TEX_UV, "u"], [Mesh.ARRAY_TEX_UV2, "s"]]:
		var r = a[k[0]]
		r.append_array(q[k[1]])
		a[k[0]] = r
	return a
