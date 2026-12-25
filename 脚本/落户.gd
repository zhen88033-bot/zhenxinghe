extends RefCounted
## 投胎后家落在哪：从城里已经摆着的几万栋楼里随机挑一栋、一层、一户。
## 楼的种类按进深认（和 工具/市区.gd 摆楼的尺寸一致）：板楼 12 米深，高层 14.5 米深，平房和两层坡顶的宅子 7.5 米深。
const Story := preload("res://脚本/人生档案.gd")
const BAY := 3.4   # 外墙一个开间大约多宽，和 楼房.gdshader 一致
const GROUND := 0.12
## 各类家庭住什么样的房子：[板楼, 高层, 平房, 别墅] 的比重
const KINDS := ["板楼","高层","平房","别墅"]
const TASTE := {
	"进城务工":[35,5,60,0], "单亲":[75,20,5,0], "下岗再就业":[80,5,15,0], "留守":[15,0,85,0], "工薪双职工":[60,38,2,0],
	"个体户":[45,35,20,0], "体制内":[45,55,0,0], "专业技术":[15,85,0,0], "老板":[0,35,0,65]}
## 从前出生的家是单独盖的 18 间小屋，现在拆了。老存档里人要是正站在里面，得挪到新家
const OLD := [Vector2(-5215,2286),Vector2(-512,-1501),Vector2(-2354,682),Vector2(3431,7353),Vector2(-4331,1693),Vector2(-2921,1244),Vector2(684,-65),Vector2(3513,-908),Vector2(5799,-1792),
	Vector2(-5005,2276),Vector2(-282,-1371),Vector2(-2044,392),Vector2(3621,7303),Vector2(-3981,1713),Vector2(-2901,1444),Vector2(1054,-205),Vector2(3563,-728),Vector2(6019,-1732)]
static var _pools := {}
static var _of := 0

static func kind_of(b: PackedFloat32Array, i: int) -> String:
	if b[i + 5] != 0 or b[i + 2] <= 0: return ""
	var h := b[i + 6]
	if absf(b[i + 3] - 6.0) < 0.001 and absf(h / 2.9 - roundf(h / 2.9)) < 0.01: return "板楼"
	if absf(b[i + 3] - 7.25) < 0.001: return "高层"
	if absf(b[i + 3] - 3.75) < 0.001:
		if h < 6: return "平房"
		if h >= 7.3 and b[i + 2] >= 7.1: return "别墅"
	return ""

static func pools(city: City) -> Dictionary:
	if _of == city.get_instance_id(): return _pools
	_of = city.get_instance_id()
	_pools = {"板楼":[], "高层":[], "平房":[], "别墅":[]}
	for c in city.boxes:
		var b: PackedFloat32Array = city.boxes[c]
		for i in range(0, b.size(), 7):
			var k := kind_of(b, i)
			if k: _pools[k].append(Vector2(b[i], b[i + 1]))
	return _pools

## 估算家里一个月挣多少。单亲只算共同生活的一方，留守家庭计入在外务工的收入
static func pay_of(st: Dictionary) -> int:
	var pay := 0
	var jobs := [st.fjob, st.mjob]
	for i in 2:
		if Story.family_of(st) == "单亲" and st.get("away", [false, false])[i]: continue
		var base: int = [2300, 4200, 8500][st.wealth]
		var job: String = jobs[i]
		if job == "在家照顾你": continue
		if job in ["工程师","医生","律师","程序员","大学老师"]: base += 2200
		elif job in ["建材公司老板","开连锁饭店的","做煤炭生意的","开车行的"]: base += 9500
		elif job.contains("师") or job.contains("司机") or job in ["会计","电工","护士"]: base += 800
		elif job.contains("店") or job.contains("摊"): base += 400
		pay += base
	return pay

## 爸妈的性子，跟着种子走，老存档也稳定
static func traits_of(st: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = st.seed
	return [rng.randi_range(0, 3), rng.randi_range(0, 3)]

## 几个开间：挣得越多，家越宽
static func bays_for(pay: int, kind: String) -> int:
	if kind == "别墅": return 4
	var n := 2 if pay < 6000 else (3 if pay < 14000 else (4 if pay < 21000 else 5))
	return clampi(n, 3, 4) if kind == "平房" else n

## 随机挑一户。again 是第几回重挑，搬家时用。返回的只有数字，直接存进人生档案
static func pick(city: City, st: Dictionary, again := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([st.seed, "落户"] + ([again] if again else []))
	var pay := pay_of(st)
	var all := pools(city)
	for attempt in 400:
		var weights: Array = TASTE[Story.family_of(st)]
		var n := rng.randi_range(1, 100)
		var kind := ""
		for i in 4:
			n -= weights[i]
			if n <= 0:
				kind = KINDS[i]
				break
		var list: Array = all[kind]
		if list.is_empty(): continue
		var p: Vector2 = list[rng.randi_range(0, list.size() - 1)]
		var at := city.box_at(p)
		if at.is_empty(): continue
		# 手头紧的住得偏一些，宽裕的多半靠近城中心；都只是倾向
		var far := p.length() / 9000.0
		if rng.randf() > [0.35 + far, 0.9, 1.25 - far * 0.8][st.wealth]: continue
		var b: PackedFloat32Array = city.boxes[at[0]]
		var i: int = at[1]
		var half := Vector2(b[i + 2], b[i + 3])
		var cols := maxi(1, floori(half.x * 2 / BAY + .001))
		var bays := mini(bays_for(pay, kind), cols)
		var left := floori(bays / 2.0)
		var right := bays - 1 - left
		if kind == "高层": right = maxi(right, 1)  # 右边那间宽的地方还要放电梯
		# 客厅朝南，单元门朝北；北面堵着就反过来
		var yaw := b[i + 4]
		var north := 1 if cos(yaw) < 0 else -1
		for side: int in [north, -north]:
			# 屋里的左边在楼上是哪边，跟单元门朝向有关
			var low := left if side > 0 else right
			var high := right if side > 0 else left
			if low + high >= cols: continue
			var col := rng.randi_range(low, cols - 1 - high)
			var home := {"x":p.x, "z":p.y, "kind":kind, "front":side, "col":col, "bays":bays, "floor":1}
			if not _open_front(city, home, b, i): continue
			var storeys := storeys_of(kind, b[i + 6])
			if storeys > 1 and kind != "别墅":
				var traits := traits_of(st)
				var lo := 1 if 1 in traits else 2
				var hi := storeys
				if kind == "高层" and 2 in traits: lo = storeys / 2  # 爱读书的图清静，住得高
				elif kind == "高层" and 1 in traits: hi = maxi(3, storeys / 2)
				home.floor = rng.randi_range(lo, hi)
			return home
	return {}

static func storeys_of(kind: String, h: float) -> int:
	match kind:
		"板楼": return roundi(h / 2.9)
		"高层": return roundi(h / 2.95)
	return 1

# 单元门（院门）外头要能走得通，不能正对着别的楼的墙
static func _open_front(city: City, home: Dictionary, b: PackedFloat32Array, i: int) -> bool:
	var basis := Basis(Vector3.UP, b[i + 4])
	var side := float(home.front)
	var cols := maxi(1, floori(b[i + 2] * 2 / BAY + .001))
	var cw := b[i + 2] * 2 / cols
	var x: float = (home.col + 0.5) * cw - b[i + 2]
	var wide: float = 2.0 if home.kind in ["板楼","高层"] else cw * home.bays * 0.5
	var deep: float = 6.0 if home.kind in ["板楼","高层"] else 6.5
	for u: float in [-wide, 0.0, wide]:
		for v in [1.0, deep * 0.5, deep]:
			var q := basis * Vector3(x + u, 0, side * (b[i + 3] + v)) + Vector3(b[i], 0, b[i + 1])
			if _taken(city, Vector2(q.x, q.z), Vector2(b[i], b[i + 1])): return false
	return true

static func _taken(city: City, p: Vector2, mine: Vector2) -> bool:
	var k := Vector2i(floori(p.x / city.chunk), floori(p.y / city.chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var b: PackedFloat32Array = city.boxes.get(Vector2i(x, z), PackedFloat32Array())
			for i in range(0, b.size(), 7):
				var d := Vector2(p.x - b[i], p.y - b[i + 1])
				if absf(d.x) > 80 or absf(d.y) > 80 or (b[i] == mine.x and b[i + 1] == mine.y): continue
				var c := cos(b[i + 4])
				var s := sin(b[i + 4])
				if absf(d.x * c - d.y * s) < b[i + 2] + 0.6 and absf(d.x * s + d.y * c) < b[i + 3] + 0.6: return true
	return false

## 存档里的落户记录合不合法
static func valid(h: Variant) -> bool:
	if not h is Dictionary: return false
	if h.is_empty(): return true
	for k in ["x","z"]:
		if not h.get(k) is float or not is_finite(h[k]) or absf(h[k]) > 60000: return false
	for k in ["front","col","bays","floor"]:
		if not h.get(k) is int: return false
	return h.get("kind") in KINDS and h.front in [-1, 1] and h.col >= 0 and h.col < 60 and h.bays >= 1 and h.bays <= 5 and h.floor >= 1 and h.floor <= 40

## 离哪个地方近，就报哪里的名字
static func address(city: City, h: Dictionary) -> String:
	var here := Vector2(h.x, h.z)
	for p: Dictionary in city.places:
		if p.k in ["板楼", "高层", "平房"] and absf(p.x - h.x) < 260 and absf(p.z - h.z) < 260 and Geometry2D.is_point_in_polygon(here, p.poly):
			return "%s·%s" % [p.n, _door(h)]
	var best := ""
	var near := INF
	for z: Node3D in city.get_node("地名").get_children():
		if z.name == "枕川": continue
		var d := Vector2(z.position.x, z.position.z).distance_to(Vector2(h.x, h.z))
		if d < near:
			near = d
			best = z.name
	return "%s附近·%s" % [best, _door(h)]

static func _door(h: Dictionary) -> String:
	var n := absi(hash(Vector2i(roundi(h.x), roundi(h.z))))
	var tail := ""
	match h.kind:
		"板楼": tail = "%d号楼%d单元%d02" % [n % 24 + 1, h.col / 3 + 1, h.floor]
		"高层": tail = "%d号楼%d单元%d02" % [n % 16 + 1, h.col / 5 + 1, h.floor]
		"平房": tail = "平房巷%d号院" % (n % 60 + 1)
		"别墅": tail = "花园洋房%d号" % (n % 40 + 1)
	return tail
