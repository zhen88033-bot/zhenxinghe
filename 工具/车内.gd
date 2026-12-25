extends SceneTree
## 生成各种车的内饰：物件/车内_皮卡.scn 等。先跑 皮卡.gd、跑车.gd、破晓.gd 出车身（烘遮蔽时要拿车身挡光），再跑这个：
##   Godot --path . --headless --script res://工具/车内.gd [-- 皮卡 跑车 …]
## 坐标和车架一致：车头朝 +X，驾驶位在 -Z 侧。能动的件各是一个节点，怎么动写在 脚本/车内饰.gd。
const Trim := preload("res://脚本/车内造型.gd")
const Street := preload("res://脚本/街车造型.gd")
const OWN := ["皮卡","跑车","流星","逐日","破晓"]        # 车身是存好的网格，车门的外皮也在里头
const FAMILY := ["轿车","越野","两厢","面包","货车","出租","警车","消防车"]   # 街上跑的和上班开的，内饰是同一套画法 family()
const LOOKS := {
	"皮卡": {main = Color("9b6338"), insert = Color("bd8450"), stitch = Color("ecdcb8"), top = Color("4a3b30"), low = Color("b8a884"), trim = Color("cfd2d0"),
		wood = Color("9c6236"), carpet = Color("5e4c3e"), liner = Color("ddd2b8"), glow = Color("ffc477"), face = Color("fff0d2")},
	"跑车": {main = Color("35363c"), insert = Color("8a2a24"), stitch = Color("f0dcb4"), top = Color("35363c"), low = Color("44464d"), trim = Color("d6c39a"),
		wood = Color("3a3d45"), carpet = Color("4a4b52"), liner = Color("3c3d43"), glow = Color("ff6a4a"), face = Color("f2f6ff"), mat = Trim.M_PERF},
	"流星": {main = Color("343a45"), insert = Color("2a5a94"), stitch = Color("9ad0ff"), top = Color("343a45"), low = Color("48505d"), trim = Color("b9c6d4"),
		wood = Color("3a4048"), carpet = Color("414955"), liner = Color("3a404a"), glow = Color("4fb4ff"), face = Color("e4f2ff"), mat = Trim.M_SUEDE},
	"逐日": {main = Color("38332f"), insert = Color("a85e1c"), stitch = Color("ffb65a"), top = Color("38332f"), low = Color("4d4640"), trim = Color("d9a25a"),
		wood = Color("40382f"), carpet = Color("4c443d"), liner = Color("3f3934"), glow = Color("ffa23c"), face = Color("ffeccd"), mat = Trim.M_SUEDE},
	"破晓": {main = Color("727d8a"), insert = Color("3c4a60"), stitch = Color("3fdcff"), top = Color("3a4456"), low = Color("4a566b"), trim = Color("a9bccf"),
		wood = Color("39465a"), carpet = Color("3a4456"), liner = Color("3a4456"), glow = Color("37dcff"), face = Color("d9f8ff"), mat = Trim.M_SUEDE},
	"轿车": {main = Color("b9a88e"), insert = Color("a8967b"), stitch = Color("6b5a44"), top = Color("3a3733"), low = Color("a3947c"), trim = Color("c9cbc8"),
		wood = Color("6b452c"), carpet = Color("5a5247"), liner = Color("d8d2c4"), glow = Color("ffd9a0"), face = Color("f3f6ff")},
	"越野": {main = Color("7a5236"), insert = Color("8a6244"), stitch = Color("e2c9a0"), top = Color("33302d"), low = Color("4b433c"), trim = Color("b6bcc0"),
		wood = Color("4a3526"), carpet = Color("453d36"), liner = Color("cfc9bd"), glow = Color("ffb765"), face = Color("ffeed8")},
	"两厢": {main = Color("9a9c9a"), insert = Color("6f8b90"), stitch = Color("4c8d9a"), top = Color("5a6a72"), low = Color("8b8f90"), trim = Color("d6dadb"),
		wood = Color("7f9296"), carpet = Color("67747a"), liner = Color("e6e9e8"), glow = Color("6fe3e0"), face = Color("e2fbff"), mat = Trim.M_SUEDE},
	"面包": {main = Color("5e5d5a"), insert = Color("76726a"), stitch = Color("aab4c0"), top = Color("45464a"), low = Color("6e6e6c"), trim = Color("b4bac0"),
		wood = Color("5a626c"), carpet = Color("4b5058"), liner = Color("d5d6d2"), glow = Color("9fd08a"), face = Color("eef6e8"), mat = Trim.M_CARPET},
	"货车": {main = Color("3f4b5c"), insert = Color("9a5a34"), stitch = Color("d8b48a"), top = Color("434a54"), low = Color("6b727c"), trim = Color("aeb4ba"),
		wood = Color("565e69"), carpet = Color("3d4148"), liner = Color("c9c8c2"), glow = Color("ffb060"), face = Color("fff0dc"), mat = Trim.M_CARPET},
	"出租": {main = Color("8d908d"), insert = Color("7b827f"), stitch = Color("2f8f86"), top = Color("3b3d40"), low = Color("7e8284"), trim = Color("c3c7c8"),
		wood = Color("4a4e52"), carpet = Color("4c4d4f"), liner = Color("d6d4cc"), glow = Color("7fe0c8"), face = Color("effff9"), mat = Trim.M_CARPET},
	"警车": {main = Color("2c323c"), insert = Color("2b3447"), stitch = Color("8fa6d8"), top = Color("2d3138"), low = Color("4b525c"), trim = Color("aeb6c0"),
		wood = Color("343a44"), carpet = Color("383c44"), liner = Color("c6cad0"), glow = Color("6ea2ff"), face = Color("e6eeff"), mat = Trim.M_CARPET},
	"消防车": {main = Color("33363c"), insert = Color("a8322a"), stitch = Color("f2c230"), top = Color("36393e"), low = Color("62666c"), trim = Color("b8bdc0"),
		wood = Color("454a52"), carpet = Color("35383d"), liner = Color("bdbbb4"), glow = Color("ff8a4a"), face = Color("fff2e0"), mat = Trim.M_CARPET},
}
var root_: Node3D
var look: Dictionary
var room := PackedVector3Array()
var eye_ := Vector3.ZERO     # family() 里司机的眼睛
var title := ""

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for t: String in OWN+FAMILY:
		if only.size() and not t in only: continue
		title = t
		look = LOOKS[t]
		room.clear()
		if t in OWN:
			for part_: String in ["车身","门左","门右","座舱盖"]:
				var path := "res://资源/网格/物件_%s_%s.res" % [t,part_]
				if ResourceLoader.exists(path): _solid(load(path), Transform3D.IDENTITY)
		elif t=="消防车": _solid(load("res://脚本/消防车.gd").shell_mesh(), Transform3D.IDENTITY)
		else: _solid(Street.model({"出租":"轿车","警车":"轿车"}.get(t,t)).mesh, Transform3D(Basis(Vector3.UP,-PI/2), Vector3.ZERO))
		root_ = Node3D.new()
		root_.name = "内饰"
		root_.set_script(load("res://脚本/车内饰.gd"))
		if t == "皮卡": pickup()
		elif t == "破晓": dawn()
		elif t in OWN: sport()
		else: family(dims(t))
		var scene := PackedScene.new()
		_own(root_)
		scene.pack(root_)
		var err := ResourceSaver.save(scene, "res://物件/车内_%s.scn" % t, ResourceSaver.FLAG_COMPRESS)
		if err != OK: push_error(error_string(err))
		root_.free()
	quit()

## 车身的三角面拿来挡光。街车网格里自带的旧座椅、旧仪表台和假人不算
func _solid(m: Mesh, at: Transform3D) -> void:
	for i in m.get_surface_count():
		if m.surface_get_name(i) == "玻璃": continue
		var a := m.surface_get_arrays(i)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var ids = a[Mesh.ARRAY_INDEX]
		for k in (ids.size() if ids else p.size()):
			var j: int = ids[k] if ids else k
			if roundi(c[j].a * 255) in [42, 43, 49, 50]: continue
			room.append(at * p[j])

func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = root_
		_own(c)

func new_trim() -> Trim: return Trim.new(88)

## 不动的那一大块：烘遮蔽
func still(s: Trim) -> void:
	var tris := 0
	var fine := s.finish(room)
	# 远处换成减过面的
	var im := ImporterMesh.new()
	for i in fine.get_surface_count():
		tris += fine.surface_get_array_index_len(i) / 3
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, fine.surface_get_arrays(i), [], {}, fine.surface_get_material(i), fine.surface_get_name(i))
	im.generate_lods(60, 25, [])
	var m := im.get_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "静"
	mi.mesh = m
	mi.visibility_range_end = 70
	root_.add_child(mi)
	print(title, " 内饰三角面 ", tris)

## 会动的件
func part(name_: String, s: Trim, at: Vector3, parent: Node3D = null, meta := {}, shade := PackedVector3Array()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = s.finish(shade)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40 if not name_.begins_with("车窗") else 0
	for k in meta: mi.set_meta(k, meta[k])
	(parent if parent else root_).add_child(mi)
	return mi

func mark(name_: String, at: Vector3, meta := {}, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = at
	for k in meta: n.set_meta(k, meta[k])
	(parent if parent else root_).add_child(n)
	return n

## 一扇门：合页在 hinge，里侧的门板 card 画在车的坐标里。门上的窗、开关挂在返回的节点底下，位置减去 hinge
func door(d: float, hinge: Vector3, card: Trim, grip: Vector3) -> Node3D:
	var side := "左" if d < 0 else "右"
	var n := mark("门" + side, hinge)
	var path := "res://资源/网格/物件_%s_门%s.res" % [title, side]
	if title in OWN and ResourceLoader.exists(path):
		var skin := MeshInstance3D.new()
		skin.name = "皮" + side
		skin.mesh = load(path)
		skin.position = -hinge
		n.add_child(skin)
	part("板" + side, card, -hinge, n, {}, room)
	control("开门" + side, grip - hinge, 0.055, n)
	return n

## 能对准操作的地方，r 是多近算对准
func control(name_: String, at: Vector3, r: float, parent: Node3D = null) -> void: mark("开关_" + name_, at, {r = r}, parent)
## 屏上一行会变的字
func label(name_: String, at: Vector3, size: float, tilt := 0.0, turn := 0.0) -> void: mark("字_" + name_, at, {size = size, tilt = tilt, turn = turn})

func needle(name_: String, at: Vector3, r: float) -> void:
	var s := new_trim()
	s.needle(r)
	part("针_" + name_, s, at)

func steering(at: Vector3, r: float, tilt: float, flat: bool) -> void:
	var seat_ := mark("盘座", at)
	seat_.rotation.z = tilt
	var s := new_trim()
	s.wheel(r, look, flat)
	part("盘", s, Vector3.ZERO, seat_)
	control("喇叭", at + Vector3(-0.03, 0, 0), 0.07)
	for q in [["拨杆右", 1.0], ["拨杆左", -1.0]]:
		s = new_trim()
		s.stalk(q[1], look)
		part(q[0], s, at + Vector3(0.075, 0.012, q[1] * 0.042))
	control("雨刷", at + Vector3(0.05, 0.03, 0.155), 0.035)
	control("车灯", at + Vector3(0.05, 0.03, -0.155), 0.035)

func pedals(x: float, floor_: float, z: float, up: float, manual: bool) -> void:
	for q in [["油门", 0.105, 0.05, 0.12], ["刹车", -0.03, 0.085, 0.07]] + ([["离合", -0.155, 0.065, 0.07]] if manual else []):
		var s := new_trim()
		s.pedal(q[2], q[3], up - 0.09, look.trim)
		part(q[0], s, Vector3(x, floor_ + up, z + q[1]))

func mirror(at: Vector3, w: float, h: float, parent: Node3D = null) -> void:
	var s := new_trim()
	s.mirror_shell(w, h)
	var m := part("后视镜", s, at - (parent.position if parent else Vector3.ZERO), parent)
	# 镜面朝着「司机的眼睛」和「正后方」中间，司机看进去正好是车后
	var eye: Vector3 = {"皮卡":Vector3(0.01, 1.52, -0.43), "破晓":Vector3(-0.06, 1.18, 0)}.get(title, eye_ if title in FAMILY else Vector3(-0.14, 1.13, -0.43))
	var way := (eye - at).normalized() + Vector3(-1, 0.03, 0).normalized()
	m.basis = Basis(Vector3.UP, atan2(way.z, -way.x)) * Basis(Vector3.BACK, -atan2(way.y, Vector2(way.x, way.z).length()))
	s = new_trim()
	s.plate(Vector3.ZERO, Vector3.LEFT, w, h, Trim.M_SATIN, Color("b9c6d0"))
	part("镜面", s, Vector3(-0.0182, 0, 0), m, {w = w, h = h})

func visors(x: float, y: float, z: float, w: float, deep: float) -> void:
	for q in [["遮阳板左", -1.0], ["遮阳板右", 1.0]]:
		var s := new_trim()
		s.visor(w, deep, look.liner, look.stitch)
		part(q[0], s, Vector3(x, y, z * q[1]))
		control(q[0], Vector3(x - deep * 0.5, y, z * q[1]), 0.075)

## 手套箱：盖子是仪表台的一截，合页在下沿；里头放着说明书、手套、手电
func glovebox(pts: Array, z0: float, z1: float, wide: float, wrap: float, mat: int, col: Color, s: Trim) -> void:
	var low: Vector2 = pts[-1]
	var high: Vector2 = pts[0]
	var hinge := Vector3(low.x, low.y, (z0 + z1) / 2)
	# 洞
	var deep := 0.17
	var xm := minf(low.x, high.x) + 0.012
	for q in [[Vector3(xm + deep / 2, low.y + 0.004, 0), Vector3(deep, 0.008, z1 - z0)], [Vector3(xm + deep / 2, high.y - 0.004, 0), Vector3(deep, 0.008, z1 - z0)], [Vector3(xm + deep, (low.y + high.y) / 2, 0), Vector3(0.008, high.y - low.y, z1 - z0)]]:
		s.pad(q[0] + Vector3(0, 0, hinge.z), q[1], 0.003, Trim.M_SUEDE, look.low, Vector3i(2, 1, 4))
	for z: float in [z0 + 0.004, z1 - 0.004]: s.pad(Vector3(xm + deep / 2, (low.y + high.y) / 2, z), Vector3(deep, high.y - low.y, 0.008), 0.003, Trim.M_SUEDE, look.low)
	s.pad(Vector3(xm + 0.09, low.y + 0.022, hinge.z - 0.05), Vector3(0.13, 0.024, 0.17), 0.004, Trim.M_SOFT, Color("c9d2d8"))
	s.text("使用手册", Vector3(xm + 0.09, low.y + 0.035, hinge.z - 0.05), Vector3.UP, 0.018, Color("30445a"), Trim.M_SOFT, 0, Vector3.RIGHT)
	s.tube(Vector3(xm + 0.03, low.y + 0.026, hinge.z + 0.09), Vector3(xm + 0.14, low.y + 0.026, hinge.z + 0.12), 0.015, 0.018, 16, Trim.M_SATIN, Color("c9452e"), true)
	# 盖
	var lid := new_trim()
	lid.push(Transform3D(Basis.IDENTITY, -hinge))
	lid.run(pts, z0 + 0.003, z1 - 0.003, wide, wrap, mat, col, 14)
	var back := []
	for p: Vector2 in pts: back.append(p + Vector2(0.012, 0))
	lid.run(back, z0 + 0.003, z1 - 0.003, wide, wrap, Trim.M_SOFT, look.low, 14)
	var grip := Trim.along(pts, 0.18)
	var bend := wrap * pow(absf(hinge.z) / wide, 3)
	lid.pad(Vector3(grip.x - 0.007 - bend, grip.y, hinge.z), Vector3(0.012, 0.018, 0.085), 0.005, Trim.M_SATIN, look.trim)
	lid.pop()
	part("手套箱", lid, hinge)
	control("手套箱", Vector3(minf(low.x, high.x) - bend, (low.y + high.y) / 2, hinge.z), 0.085)

## 地毯、脚垫
func carpet(s: Trim, x0: float, x1: float, y: float, w: float) -> void:
	s.skin(func(u, k): return Vector3(lerpf(x0, x1, u), y + 0.05 * pow(smoothstep(0.78, 1.0, u), 2), lerpf(-w, w, k)), 18, 24, Trim.M_CARPET, look.carpet, Vector3.UP)

func mat_(s: Trim, x0: float, x1: float, y: float, z: float, w: float) -> void:
	s.pad(Vector3((x0 + x1) / 2, y + 0.008, z), Vector3(x1 - x0, 0.014, w), 0.006, Trim.M_CARPET, Shaper.dim(look.carpet, 0.72), Vector3i(4, 1, 4))
	s.pad(Vector3((x0 + x1) / 2 + 0.02, y + 0.0165, z), Vector3((x1 - x0) * 0.5, 0.005, w * 0.6), 0.002, Trim.M_RUBBER, Color("2b2c30"), Vector3i(3, 1, 3))
	var a := Vector3(x0 + 0.012, y + 0.0155, z - w / 2 + 0.012)
	var b := Vector3(x1 - 0.012, y + 0.0155, z + w / 2 - 0.012)
	s.thread([a, Vector3(b.x, a.y, a.z), b, Vector3(a.x, a.y, b.z), a], Vector3.UP, look.stitch)

func cup_ring(s: Trim, at: Vector3, r := 0.038) -> void:
	s.disc(at + Vector3(0, 0.001, 0), Vector3.UP, r, Trim.M_SOFT, Color("0d0e10"))
	s.ring(at + Vector3(0, 0.003, 0), Vector3.UP, r, 0.0035, Trim.M_SATIN, look.trim, 28)

# ───────── 皮卡：老派的木纹、奶油色和棕皮 ─────────
func pickup() -> void:
	var s := new_trim()
	var w := 0.846
	var fl := 0.933
	var leaves := []
	carpet(s, -0.545, 1.03, fl, w)
	s.pad(Vector3(-0.553, 1.07, 0), Vector3(0.02, 0.28, w * 2), 0.006, Trim.M_CARPET, look.carpet, Vector3i(1, 3, 10))
	s.pad(Vector3(-0.545, 1.205, 0), Vector3(0.04, 0.03, w * 2), 0.012, Trim.M_SOFT, look.top, Vector3i(1, 1, 8))
	for d: float in [-1, 1]:
		var card := new_trim()
		card.door_card(-0.54, 0.89, 0.945, 1.205, d * 0.862, -d, look)
		card.pad(Vector3(0.175, 1.212, d * 0.852), Vector3(1.43, 0.02, 0.05), 0.009, Trim.M_SOFT, look.top, Vector3i(8, 1, 1))
		card.pad(Vector3(0.175, 0.71, d * 0.812), Vector3(1.43, 0.46, 0.012), 0.004, Trim.M_SOFT, look.low, Vector3i(4, 2, 1))
		leaves.append(door(d, Vector3(0.90, 0, d * 0.885), card, Vector3(0.647, 1.137, d * 0.835)))
		s.pad(Vector3(0.96, 1.07, d * 0.855), Vector3(0.12, 0.29, 0.03), 0.008, Trim.M_SOFT, look.low, Vector3i(1, 2, 1))
		s.seat(Vector3(-0.03, 1.10, d * 0.43), 0.53, look, false, 0.2, 0.46, 0.42)
		s.belt(Vector3(-0.50, 1.60, d * 0.79), Vector3(-0.36, 0.96, d * 0.79), Vector3(-0.2, 1.10, d * 0.135))
		mat_(s, 0.36, 0.86, fl, d * 0.43, 0.46)
	# 仪表台：上软包、木饰板、奶油色下半截
	var face := 0.70
	var wrap := 0.03
	var top := [Vector2(1.075, 1.085), Vector2(0.99, 1.148), Vector2(0.86, 1.176), Vector2(0.76, 1.174), Vector2(face + 0.008, 1.158), Vector2(face, 1.140), Vector2(face + 0.010, 1.128)]
	s.run(top, -w, w, w, wrap, Trim.M_SOFT, look.top, 30)
	s.seam_along(Vector2(face + 0.035, 1.168), -w, w, w, wrap, Vector3(-0.3, 1, 0).normalized(), look.stitch)
	s.run([Vector2(face + 0.012, 1.130), Vector2(face + 0.010, 1.10), Vector2(face + 0.012, 1.068)], -w, w, w, wrap, Trim.M_WOOD, look.wood, 30)
	for y: float in [1.1295, 1.068]:
		var rail := []
		for i in 31:
			var z := lerpf(-w, w, i / 30.0)
			rail.append(Vector3(face + 0.007 - wrap * pow(absf(z) / w, 3), y, z))
		s.path(rail, 0.003, 6, Trim.M_SATIN, look.trim)
	var low := [Vector2(face + 0.010, 1.066), Vector2(face - 0.004, 1.050), Vector2(face + 0.004, 1.015), Vector2(face + 0.05, 0.985)]
	s.run(low, -w, 0.22, w, wrap, Trim.M_SOFT, look.low, 18)
	s.run(low, 0.64, w, w, wrap, Trim.M_SOFT, look.low, 6)
	glovebox(low, 0.22, 0.64, w, wrap, Trim.M_SOFT, look.low, s)
	s.run([Vector2(face + 0.05, 0.985), Vector2(face + 0.16, 0.99), Vector2(1.0, 1.0)], -w, w, w, wrap, Trim.M_SOFT, Color("26272b"), 10)
	# 表：三只圆表嵌在弧罩里
	var cz := -0.43
	s.hood(Vector3(0, 1.075, cz), 0.648, 0.86, 0.225, 0.150, Trim.M_SOFT, look.top, look.stitch)
	s.pad(Vector3(0.712, 1.135, cz), Vector3(0.03, 0.135, 0.41), 0.012, Trim.M_WOOD, look.wood, Vector3i(1, 2, 6))
	s.dial(Vector3(0.694, 1.143, cz - 0.098), 0.056, [0, 20, 40, 60, 80, 100, 120, 140], "km/h", 0.86, look.face)
	s.dial(Vector3(0.694, 1.143, cz + 0.098), 0.056, [0, 1, 2, 3, 4, 5, 6], "x1000", 0.83, look.face)
	s.dial(Vector3(0.694, 1.170, cz), 0.031, ["E", "", "F"], "油", 2.0, look.face)
	s.dial(Vector3(0.694, 1.100, cz), 0.028, ["C", "", "H"], "", 2.0, look.face)
	needle("车速", Vector3(0.692, 1.143, cz - 0.098), 0.052)
	needle("转速", Vector3(0.692, 1.143, cz + 0.098), 0.052)
	needle("油量", Vector3(0.692, 1.170, cz), 0.027)
	needle("水温", Vector3(0.692, 1.100, cz), 0.024)
	steering(Vector3(0.545, 1.125, cz), 0.172, -0.30, false)
	# 中控：双出风口、老式收音机、三个空调旋钮
	for z: float in [-0.085, 0.085]: s.louver(Vector3(face + 0.004, 1.100, z), 0.13, 0.040, look.trim)
	s.pad(Vector3(face - 0.004, 1.024, 0.0), Vector3(0.022, 0.062, 0.27), 0.008, Trim.M_PIANO, Color("191a1d"), Vector3i(1, 1, 4))
	s.ring(Vector3(face - 0.0155, 1.026, -0.108), Vector3.LEFT, 0.0195, 0.002, Trim.M_SATIN, look.trim, 24)
	s.plate(Vector3(face - 0.0156, 1.032, 0), Vector3.LEFT, 0.15, 0.034, Trim.M_LCD, Color("3a2208"), 0.9)
	for i in 5: s.key(Vector3(face - 0.0155, 1.003, -0.052 + i * 0.026), Vector3.LEFT, 0.022, 0.012, str(i + 1))
	label("收音机", Vector3(face - 0.0168, 1.032, 0), 0.0125)
	for z: float in [-0.108, 0.108]: s.knob(Vector3(face - 0.015, 1.022, z), 0.0165, look.trim)
	control("收音机", Vector3(face - 0.02, 1.026, 0), 0.075)
	for d: float in [-1, 1]: s.turbine(Vector3(face - 0.018, 1.100, d * 0.755), 0.034, look.trim)
	# 双闪
	var b := new_trim()
	b.key(Vector3.ZERO, Vector3.LEFT, 0.034, 0.026, "▲", Color("ff4a34"))
	part("双闪", b, Vector3(face - 0.002, 1.1, 0.185))
	control("双闪", Vector3(face - 0.002, 1.1, 0.185), 0.026)
	s.text("星河牌", Vector3(face + 0.0065, 1.10, 0.43), Vector3.LEFT, 0.022, look.trim, Trim.M_SATIN, 0)
	# 地上：变速器鼓包、挡把、手刹、扶手箱、杯子
	s.pad(Vector3(0.42, fl + 0.020, 0), Vector3(0.62, 0.05, 0.26), 0.022, Trim.M_CARPET, look.carpet, Vector3i(6, 1, 4))
	s.pad(Vector3(0.10, fl + 0.055, 0), Vector3(0.52, 0.09, 0.19), 0.018, Trim.M_SOFT, look.low, Vector3i(6, 1, 2))
	s.pad(Vector3(-0.32, fl + 0.13, 0), Vector3(0.36, 0.19, 0.20), 0.020, Trim.M_SOFT, look.low, Vector3i(4, 2, 2))
	s.pad(Vector3(-0.32, fl + 0.238, 0), Vector3(0.38, 0.045, 0.21), 0.021, Trim.M_HIDE, look.main, Vector3i(5, 1, 3))
	for z: float in [-0.07, 0.07]: s.thread([Vector3(-0.49, fl + 0.2605, z), Vector3(-0.15, fl + 0.2605, z)], Vector3.UP, look.stitch)
	s.push(Transform3D(Basis.IDENTITY, Vector3(0.45, fl + 0.044, 0)))
	s.boot(look.main, look.stitch, 0.052, 0.06)
	s.pop()
	var l := new_trim()
	l.lever(0.21, false, look)
	part("挡把", l, Vector3(0.45, fl + 0.085, 0))
	l = new_trim()
	l.handbrake(look)
	part("手刹", l, Vector3(0.30, fl + 0.108, -0.045))
	s.pad(Vector3(0.29, fl + 0.104, -0.045), Vector3(0.09, 0.014, 0.05), 0.005, Trim.M_SOFT, Trim.BLACK)
	cup_ring(s, Vector3(0.20, fl + 0.1005, 0.045))
	cup_ring(s, Vector3(0.09, fl + 0.1005, 0.045))
	s.push(Transform3D(Basis.IDENTITY, Vector3(0.20, fl + 0.100, 0.045)))
	s.cup()
	s.pop()
	pedals(0.90, fl, cz, 0.17, true)
	# 车顶：顶棚、阅读灯、拉手、遮阳板、后视镜
	s.skin(func(u, k): return Vector3(lerpf(-0.60, 0.80, u), 1.728 - 0.035 * pow(absf(k * 2 - 1), 5) - 0.02 * pow(absf(u * 2 - 1), 6), lerpf(-0.80, 0.80, k)), 14, 16, Trim.M_LINER, look.liner, Vector3.DOWN)
	s.pad(Vector3(0.40, 1.721, 0), Vector3(0.12, 0.022, 0.20), 0.010, Trim.M_SOFT, look.liner, Vector3i(2, 1, 3))
	s.plate(Vector3(0.40, 1.7095, 0), Vector3.DOWN, 0.15, 0.065, Trim.M_SOFT, Color("f6f1e2"))
	dome(Vector3(0.40, 1.7085, 0), 0.146, 0.061)
	control("顶灯", Vector3(0.40, 1.71, 0), 0.075)
	for d: float in [-1, 1]:
		var g := [Vector3(-0.02, 1.70, d * 0.775), Vector3(0.0, 1.672, d * 0.765), Vector3(0.16, 1.672, d * 0.765), Vector3(0.18, 1.70, d * 0.775)]
		s.path(g, 0.009, 10, Trim.M_SOFT, look.liner)
	visors(0.755, 1.700, 0.42, 0.40, 0.15)
	mirror(Vector3(0.725, 1.612, 0), 0.23, 0.062)
	still(s)
	# 侧窗：摇下去就缩进门里
	for q in [["车窗左", -1.0], ["车窗右", 1.0]]:
		var g := new_trim()
		var z: float = 0.872 * q[1]
		g.glass(Vector3(-0.545, 1.2, z), Vector3(0.895, 1.2, z), Vector3(0.86, 1.36, z), Vector3(-0.545, 1.36, z), Vector3(0, 0, q[1]))
		g.glass(Vector3(-0.545, 1.36, z), Vector3(0.86, 1.36, z), Vector3(0.76, 1.755, z), Vector3(-0.545, 1.755, z), Vector3(0, 0, q[1]))
		var leaf: Node3D = leaves[int(q[1] > 0)]
		part(q[0], g, -leaf.position, leaf)
		control(q[0], Vector3(0.318, 1.107, 0.81 * q[1]) - leaf.position, 0.05, leaf)
	blinkers(-2.235, 2.25, 0.85, 0.633, 0.772, 0.655)
	mark("换座左", Vector3(-0.03, 1.10, -0.43), {r = 0.24})
	mark("换座右", Vector3(-0.03, 1.10, 0.43), {r = 0.24})

## 四角的转向灯，双闪时亮。x0 车尾、x1 车头
func blinkers(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	for d: float in [-1, 1]:
		mark("闪_%s后" % ["左", "右"][int(d > 0)], Vector3(x0, y0, z0 * d))
		mark("闪_%s前" % ["左", "右"][int(d > 0)], Vector3(x1, y1, z1 * d))

func dome(at: Vector3, w: float, l: float, parent: Node3D = null) -> void:
	var g := new_trim()
	g.plate(Vector3.ZERO, Vector3.DOWN, w, l, Trim.M_LCD, Color("fff2d2"), 2.2)
	part("灯片", g, at, parent)

# ───────── 跑车、流星、逐日：低趴双座，敞篷 ─────────
func sport() -> void:
	var s := new_trim()
	var w := 0.752
	var fl := 0.334
	var cz := -0.43
	carpet(s, -0.70, 0.86, fl, w)
	# 后隔板、前围
	s.skin(func(u, k): return Vector3(-0.70 - 0.03 * u, lerpf(fl, 0.735, u), lerpf(-w, w, k)), 5, 20, Trim.M_CARPET, look.carpet, Vector3.RIGHT)
	s.pad(Vector3(-0.715, 0.742, 0), Vector3(0.07, 0.026, w * 2 + 0.02), 0.012, Trim.M_HIDE, look.main, Vector3i(1, 1, 12))
	s.skin(func(u, k): return Vector3(0.86, lerpf(fl, 0.70, u), lerpf(-w, w, k)), 4, 12, Trim.M_CARPET, look.carpet, Vector3.LEFT)
	for d: float in [-1, 1]:
		var card := new_trim()
		card.door_card(-0.652, 0.594, fl, 0.722, d * 0.762, -d, look)
		card.pad(Vector3(-0.029, 0.728, d * 0.768), Vector3(1.244, 0.022, 0.055), 0.010, Trim.M_HIDE, look.main, Vector3i(8, 1, 1))
		card.pad(Vector3(-0.029, 0.303, d * 0.764), Vector3(1.244, 0.058, 0.012), 0.003, Trim.M_SOFT, look.low, Vector3i(4, 1, 1))
		card.thread([Vector3(-0.64, 0.7395, d * 0.757), Vector3(0.44, 0.7395, d * 0.757)], Vector3.UP, look.stitch)
		door(d, Vector3(0.60, 0, d * 0.90), card, Vector3(0.382, 0.622, d * 0.735))
		for x: float in [-0.70, 0.65]: s.pad(Vector3(x, 0.535, d * 0.770), Vector3(0.09, 0.40, 0.03), 0.008, Trim.M_SOFT, look.low, Vector3i(1, 2, 1))
		s.pad(Vector3(0.0, fl + 0.004, d * 0.725), Vector3(0.9, 0.014, 0.05), 0.005, Trim.M_SATIN, look.trim, Vector3i(6, 1, 1))
		s.seat(Vector3(-0.17, 0.515, d * 0.41), 0.52, look, true, 0.28, 0.54, 0.54)
		s.belt(Vector3(-0.66, 0.80, d * 0.68), Vector3(-0.40, 0.40, d * 0.70), Vector3(-0.30, 0.56, d * 0.125))
		mat_(s, 0.16, 0.66, fl, d * 0.43, 0.44)
		# 防滚架
		var hoop := []
		for i in 25:
			var a := PI * i / 24
			hoop.append(Vector3(-0.78, 0.77 + pow(sin(a), 0.7) * 0.42, d * 0.43 - signf(cos(a)) * pow(absf(cos(a)), 0.8) * 0.2))
		s.path(hoop, 0.022, 14, Trim.M_SATIN, look.trim if title == "跑车" else Color("5b6068"))
	# 仪表台
	var face := 0.455
	var wrap := 0.055
	var top := [Vector2(0.865, 0.735), Vector2(0.80, 0.790), Vector2(0.68, 0.822), Vector2(0.56, 0.828), Vector2(face + 0.012, 0.812), Vector2(face - 0.004, 0.792), Vector2(face + 0.010, 0.776)]
	s.run(top, -w, w, w, wrap, Trim.M_SUEDE if title != "流星" else Trim.M_HIDE, look.top, 30)
	s.seam_along(Vector2(face + 0.034, 0.823), -w, w, w, wrap, Vector3(-0.2, 1, 0).normalized(), look.stitch)
	s.seam_along(Vector2(face + 0.050, 0.826), -w, w, w, wrap, Vector3(-0.2, 1, 0).normalized(), look.stitch)
	var band: int = Trim.M_CARBON if title != "流星" else Trim.M_PIANO
	s.run([Vector2(face + 0.010, 0.778), Vector2(face + 0.018, 0.745), Vector2(face + 0.010, 0.712)], -w, w, w, wrap, band, Color("4a4d55") if band == Trim.M_CARBON else Color("23262c"), 30)
	for q in [[0.777, look.trim, Trim.M_SATIN], [0.712, look.trim, Trim.M_SATIN]]:
		var rail := []
		for i in 31:
			var z := lerpf(-w, w, i / 30.0)
			rail.append(Vector3(face + 0.006 - wrap * pow(absf(z) / w, 3), q[0], z))
		s.path(rail, 0.0028, 6, q[2], q[1])
	# 饰板下沿的氛围灯
	for i in 30:
		var z0 := lerpf(-w, w, i / 30.0)
		var z1 := lerpf(-w, w, (i + 1) / 30.0)
		var a := Vector3(face + 0.004 - wrap * pow(absf(z0) / w, 3), 0.7055, z0)
		var b := Vector3(face + 0.004 - wrap * pow(absf(z1) / w, 3), 0.7055, z1)
		var uv := Vector2(1.3, 0)
		s.quad(a, b, b + Vector3(0, 0.0035, 0), a + Vector3(0, 0.0035, 0), Vector3.LEFT, Trim.M_BACK, look.glow, PackedVector2Array([uv, uv, uv, uv]))
	var low := [Vector2(face + 0.008, 0.704), Vector2(face - 0.004, 0.680), Vector2(face + 0.012, 0.615), Vector2(face + 0.075, 0.560)]
	s.run(low, -w, 0.20, w, wrap, Trim.M_HIDE, look.main, 18)
	s.run(low, 0.62, w, w, wrap, Trim.M_HIDE, look.main, 6)
	glovebox(low, 0.20, 0.62, w, wrap, Trim.M_HIDE, look.main, s)
	s.run([Vector2(face + 0.075, 0.560), Vector2(face + 0.2, 0.565), Vector2(0.86, 0.60)], -w, w, w, wrap, Trim.M_SOFT, Color("222328"), 10)
	# 表
	s.hood(Vector3(0, 0.762, cz), 0.432, 0.70, 0.225, 0.156, Trim.M_SUEDE if title != "流星" else Trim.M_HIDE, look.top, look.stitch)
	s.pad(Vector3(0.505, 0.822, cz), Vector3(0.03, 0.13, 0.40), 0.012, Trim.M_PIANO, Color("1a1b1f"), Vector3i(1, 2, 6))
	var speeds := {"跑车":[0, 40, 80, 120, 160, 200, 240], "流星":[0, 40, 80, 120, 160, 200, 240, 280, 320], "逐日":[0, 60, 120, 180, 240, 300, 360, 420, 480]}
	s.dial(Vector3(0.486, 0.832, cz), 0.064, [0, 1, 2, 3, 4, 5, 6, 7, 8], "x1000", 0.86, look.face)
	s.dial(Vector3(0.488, 0.826, cz - 0.128), 0.050, speeds[title], "km/h", 2.0, look.face)
	s.dial(Vector3(0.488, 0.846, cz + 0.112), 0.030, ["E", "", "F"], "油", 2.0, look.face)
	s.dial(Vector3(0.488, 0.790, cz + 0.140), 0.026, ["C", "", "H"], "", 2.0, look.face)
	needle("转速", Vector3(0.484, 0.832, cz), 0.060)
	needle("车速", Vector3(0.486, 0.826, cz - 0.128), 0.046)
	needle("油量", Vector3(0.486, 0.846, cz + 0.112), 0.026)
	needle("水温", Vector3(0.486, 0.790, cz + 0.140), 0.022)
	s.plate(Vector3(0.4835, 0.797, cz), Vector3.LEFT, 0.050, 0.018, Trim.M_LCD, Color("10151c"), 1.0)
	label("挡位", Vector3(0.4825, 0.797, cz), 0.016)
	steering(Vector3(0.37, 0.768, cz), 0.170, -0.22, true)
	# 悬浮屏
	screen(s, Vector3(0.420, 0.795, 0.02), 0.235, 0.125, -0.16)
	for i in 3:
		s.knob(Vector3(face - 0.002, 0.690, -0.055 + i * 0.075), 0.0175, look.trim)
	s.key(Vector3(face + 0.004, 0.690, -0.105), Vector3.LEFT, 0.026, 0.018, "A/C")
	s.key(Vector3(face + 0.004, 0.690, 0.143), Vector3.LEFT, 0.026, 0.018, "AUTO")
	for z: float in [-0.150, 0.185]: s.turbine(Vector3(face + 0.004, 0.745, z), 0.027, look.trim)
	for d: float in [-1, 1]: s.turbine(Vector3(face - 0.036, 0.745, d * 0.685), 0.030, look.trim)
	s.text({"跑车":"赤 焰", "流星":"流 星", "逐日":"逐 日"}[title], Vector3(face + 0.012, 0.745, 0.43), Vector3.LEFT, 0.024, look.trim, Trim.M_SATIN)
	# 启动键
	s.ring(Vector3(face - 0.004, 0.672, -0.185), Vector3.LEFT, 0.021, 0.003, Trim.M_SATIN, look.trim, 28)
	s.disc(Vector3(face - 0.006, 0.672, -0.185), Vector3.LEFT, 0.019, Trim.M_PIANO, Color("a4231c"))
	s.text("启动", Vector3(face - 0.007, 0.672, -0.185), Vector3.LEFT, 0.010, Color.WHITE)
	# 中央通道
	s.blob_console(Vector3(0.10, 0.565, 0), Vector3(0.80, 0.145, 0.215), look)
	s.pad(Vector3(0.17, 0.6395, 0), Vector3(0.44, 0.008, 0.165), 0.003, band, Color("4a4d55") if band == Trim.M_CARBON else Color("23262c"), Vector3i(6, 1, 3))
	s.pad(Vector3(0.27, 0.6445, -0.005), Vector3(0.13, 0.006, 0.075), 0.003, Trim.M_SATIN, look.trim)
	var l := new_trim()
	l.lever(0.085, true, look)
	part("挡把", l, Vector3(0.27, 0.640, 0))
	for q in ["P", "R", "N", "D"]: s.text(q, Vector3(0.315 - "PRND".find(q) * 0.028, 0.6445, 0.056), Vector3.UP, 0.013, Color("f2f5fa"), Trim.M_BACK, 1.2, Vector3.RIGHT)
	var b := new_trim()
	b.key(Vector3.ZERO, Vector3.UP, 0.040, 0.026, "▲", Color("ff4a34"))
	part("双闪", b, Vector3(0.155, 0.645, 0.0))
	control("双闪", Vector3(0.155, 0.648, 0), 0.028)
	s.key(Vector3(0.155, 0.645, -0.052), Vector3.UP, 0.036, 0.024, "运动")
	s.key(Vector3(0.155, 0.645, 0.052), Vector3.UP, 0.036, 0.024, "雪地")
	for z: float in [-0.042, 0.042]: cup_ring(s, Vector3(0.065, 0.644, z), 0.034)
	s.push(Transform3D(Basis.IDENTITY, Vector3(0.065, 0.644, 0.042)))
	s.cup()
	s.pop()
	s.pad(Vector3(-0.27, 0.655, 0), Vector3(0.40, 0.060, 0.19), 0.028, Trim.M_HIDE, look.main, Vector3i(6, 1, 4))
	for z: float in [-0.06, 0.06]: s.thread([Vector3(-0.43, 0.6855, z), Vector3(-0.11, 0.6855, z)], Vector3.UP, look.stitch)
	s.pad(Vector3(-0.27, 0.6865, 0), Vector3(0.05, 0.003, 0.05), 0.001, Trim.M_SATIN, look.trim)
	pedals(0.72, fl, cz, 0.25, false)
	s.push(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0.74, fl + 0.07, cz - 0.21)))
	s.pad(Vector3.ZERO, Vector3(0.20, 0.014, 0.07), 0.005, Trim.M_SATIN, look.trim, Vector3i(3, 1, 1))
	s.pop()
	# 风挡横梁下：灯、镜子、遮阳板
	s.pad(Vector3(0.185, 1.293, 0), Vector3(0.075, 0.022, 0.24), 0.010, Trim.M_SOFT, look.liner, Vector3i(1, 1, 3))
	s.plate(Vector3(0.180, 1.2815, 0), Vector3.DOWN, 0.13, 0.036, Trim.M_SOFT, Color("eceff2"))
	dome(Vector3(0.180, 1.2805, 0), 0.126, 0.032)
	control("顶灯", Vector3(0.180, 1.283, 0), 0.07)
	visors(0.195, 1.300, 0.42, 0.38, 0.11)
	mirror(Vector3(0.225, 1.225, 0), 0.215, 0.055)
	still(s)
	blinkers(-2.075, 1.888, 0.555, 0.495, 0.70, 0.68)
	mark("换座左", Vector3(-0.17, 0.52, -0.41), {r = 0.25})
	mark("换座右", Vector3(-0.17, 0.52, 0.41), {r = 0.25})

## 触摸屏：外框、屏底和几块界面；会变的字由 车内饰.gd 写
func screen(s: Trim, at: Vector3, w: float, h: float, tilt: float) -> void:
	s.push(Transform3D(Basis(Vector3.BACK, tilt), at))
	s.pad(Vector3.ZERO, Vector3(0.016, h + 0.016, w + 0.016), 0.007, Trim.M_PIANO, Color("1a1c20"), Vector3i(1, 2, 3))
	s.pad(Vector3(0.022, -h * 0.35, 0), Vector3(0.04, 0.03, 0.08), 0.008, Trim.M_SATIN, look.trim)
	var g: Color = look.glow
	s.plate(Vector3(-0.0084, 0, 0), Vector3.LEFT, w, h, Trim.M_LCD, Shaper.dim(g, 0.22).lerp(Color("0c1220"), 0.6), 0.9)
	s.plate(Vector3(-0.0088, h * 0.13, -w * 0.24), Vector3.LEFT, w * 0.46, h * 0.52, Trim.M_LCD, Shaper.dim(g, 0.42).lerp(Color("15203a"), 0.35), 0.9)
	s.plate(Vector3(-0.0088, h * 0.13, w * 0.245), Vector3.LEFT, w * 0.45, h * 0.52, Trim.M_LCD, Shaper.dim(g, 0.30).lerp(Color("15203a"), 0.45), 0.9)
	s.plate(Vector3(-0.0088, -h * 0.33, 0), Vector3.LEFT, w * 0.94, h * 0.24, Trim.M_LCD, Shaper.dim(g, 0.34).lerp(Color("101a2c"), 0.4), 0.9)
	s.pop()
	var t := Transform3D(Basis(Vector3.BACK, tilt), at)
	label("时刻", t * Vector3(-0.0098, h * 0.20, -w * 0.24), h * 0.24, tilt)
	label("天气", t * Vector3(-0.0098, h * -0.02, -w * 0.24), h * 0.105, tilt)
	label("续航", t * Vector3(-0.0098, h * 0.22, w * 0.245), h * 0.13, tilt)
	label("车况", t * Vector3(-0.0098, h * 0.04, w * 0.245), h * 0.13, tilt)
	label("收音机", t * Vector3(-0.0098, h * -0.33, 0), h * 0.13, tilt)
	control("收音机", at, 0.085)

# ───────── 破晓：单座座舱 ─────────
func dawn() -> void:
	var s := new_trim()
	var w := 0.500
	var fl := 0.276
	carpet(s, -0.72, 1.33, fl, w)
	s.skin(func(u, k): return Vector3(-0.72 - 0.02 * u, lerpf(fl, 0.80, u), lerpf(-w, w, k)), 6, 14, Trim.M_HIDE, look.insert, Vector3.RIGHT)
	s.skin(func(u, k): return Vector3(1.32, lerpf(fl, 0.62, u), lerpf(-w, w, k)), 3, 8, Trim.M_CARPET, look.carpet, Vector3.LEFT)
	for d: float in [-1, 1]:
		# 内壁：下碳纤、上软包，中间一道灯
		s.skin(func(u, k): return Vector3(lerpf(-0.72, 1.32, k), lerpf(fl, 0.60, u), d * (0.518 - 0.02 * u)), 5, 24, Trim.M_CARBON, Color("4a5466"), Vector3(0, 0, -d))
		s.skin(func(u, k): return Vector3(lerpf(-0.72, 1.32, k), lerpf(0.60, 0.722, u), d * (0.498 - 0.018 * sin(u * PI) + 0.02 * u)), 7, 24, Trim.M_HIDE, look.main, Vector3(0, 0, -d))
		s.thread([Vector3(-0.70, 0.70, d * 0.500), Vector3(0.62, 0.70, d * 0.500)], Vector3(0, 0, -d), look.stitch)
		s.plate(Vector3(0.0, 0.598, d * 0.4955), Vector3(0, 0, -d), 1.4, 0.006, Trim.M_LCD, look.glow, 0.7)
		s.pad(Vector3(0.0, 0.727, d * 0.522), Vector3(1.40, 0.022, 0.05), 0.010, Trim.M_HIDE, look.insert, Vector3i(8, 1, 1))
		# 两侧控制台
		s.pad(Vector3(0.12, 0.47, d * 0.415), Vector3(0.86, 0.26, 0.15), 0.030, Trim.M_SOFT, look.low, Vector3i(8, 2, 2))
		s.pad(Vector3(0.12, 0.601, d * 0.415), Vector3(0.80, 0.008, 0.120), 0.003, Trim.M_CARBON, Color("4a5466"), Vector3i(8, 1, 2))
		s.pad(Vector3(-0.22, 0.612, d * 0.415), Vector3(0.24, 0.034, 0.125), 0.015, Trim.M_HIDE, look.main, Vector3i(4, 1, 2))
	s.seat(Vector3(-0.08, 0.495, 0), 0.58, look, true, 0.30, 0.58, 0.56)
	# 五点式安全带
	var web := Color("2aa9d8")
	for z: float in [-1, 1]:
		strap(s, [Vector3(-0.445, 1.05, z * 0.075), Vector3(-0.325, 0.93, z * 0.085), Vector3(-0.21, 0.74, z * 0.085), Vector3(-0.13, 0.62, z * 0.055), Vector3(0.0, 0.555, z * 0.02)], Vector3(0.7, 0.6, 0).normalized(), web)
		strap(s, [Vector3(-0.32, 0.54, z * 0.27), Vector3(-0.15, 0.545, z * 0.17), Vector3(0.0, 0.545, z * 0.03)], Vector3.UP, web)
	s.tube(Vector3(0.0, 0.540, 0), Vector3(0.004, 0.566, 0), 0.034, 0.030, 24, Trim.M_SATIN, Trim.STEEL, true)
	s.disc(Vector3(0.0045, 0.5675, 0), Vector3.UP, 0.020, Trim.M_LCD, Color("e0402c"), 0.7)
	mat_(s, 0.32, 0.86, fl, 0, 0.42)
	# 仪表台：一整条曲面屏
	var face := 0.62
	s.run([Vector2(1.02, 0.785), Vector2(0.86, 0.835), Vector2(0.72, 0.838), Vector2(face + 0.01, 0.812), Vector2(face, 0.790), Vector2(face + 0.02, 0.772)], -w, w, w, 0.10, Trim.M_SUEDE, look.top, 26)
	s.seam_along(Vector2(face + 0.035, 0.823), -w, w, w, 0.10, Vector3(-0.3, 1, 0).normalized(), look.stitch)
	s.run([Vector2(face + 0.02, 0.774), Vector2(face + 0.004, 0.74), Vector2(face + 0.02, 0.66), Vector2(face + 0.10, 0.60)], -w, w, w, 0.10, Trim.M_CARBON, Color("4a5466"), 26)
	var bow := func(z: float) -> float: return 0.655 - 0.30 * z * z
	s.skin(func(u, k): return Vector3(bow.call(lerpf(-0.40, 0.40, k)) + 0.010 + 0.035 * u, lerpf(0.812, 0.945, u), lerpf(-0.40, 0.40, k)), 3, 28, Trim.M_PIANO, Color("15181e"), Vector3.LEFT)
	s.skin(func(u, k): return Vector3(bow.call(lerpf(-0.405, 0.405, k)) + 0.024 + 0.035 * u, lerpf(0.808, 0.950, u), lerpf(-0.405, 0.405, k)), 3, 28, Trim.M_SATIN, look.trim, Vector3.RIGHT)
	for q in [[-0.385, -0.150], [-0.140, 0.140], [0.150, 0.385]]:
		s.skin(func(u, k):
			var z := lerpf(q[0], q[1], k)
			return Vector3(bow.call(z) + 0.0075 + 0.035 * lerpf(0.07, 0.93, u), lerpf(0.812, 0.945, lerpf(0.07, 0.93, u)), z), 2, 10, Trim.M_LCD, Color("0d3a52"), Vector3.LEFT)
	# 屏没有给 UV.x，单独补亮度
	_light_up(s, Color("0d3a52"), 0.9)
	var lean := -0.257
	label("车速", Vector3(0.6700, 0.903, 0), 0.055, lean)
	label("单位", Vector3(0.6600, 0.857, 0), 0.016, lean)
	label("充能", Vector3(bow.call(-0.265) + 0.022, 0.908, -0.265), 0.022, lean, 0.16)
	label("续航", Vector3(bow.call(-0.265) + 0.0115, 0.868, -0.265), 0.018, lean, 0.16)
	label("时刻", Vector3(bow.call(0.265) + 0.024, 0.915, 0.265), 0.026, lean, -0.16)
	label("天气", Vector3(bow.call(0.265) + 0.0155, 0.883, 0.265), 0.015, lean, -0.16)
	label("收音机", Vector3(bow.call(0.265) + 0.007, 0.848, 0.265), 0.014, lean, -0.16)
	control("收音机", Vector3(0.64, 0.88, 0.265), 0.085)
	steering(Vector3(0.470, 0.738, 0), 0.146, -0.20, true)
	# 左边一排拨动开关
	var names := [["车灯", "灯"], ["双闪", "双闪"], ["雨刷", "雨刷"], ["顶灯", "舱灯"]]
	for i in names.size():
		var at := Vector3(0.12 + i * 0.105, 0.606, -0.415)
		s.pad(at + Vector3(0, 0.003, 0), Vector3(0.060, 0.008, 0.060), 0.003, Trim.M_PIANO, Color("1d2230"))
		s.text(names[i][1], at + Vector3(-0.042, 0.0, 0), Vector3.UP, 0.014, look.face, Trim.M_LCD, 0.8, Vector3.RIGHT)
		for d: float in [-1, 1]: s.tube(at + Vector3(0, 0.005, d * 0.024) + Vector3(-0.022, 0, 0), at + Vector3(0, 0.030, d * 0.024), 0.0025, 0.0025, 8, Trim.M_SATIN, Trim.STEEL)
		var t := new_trim()
		t.toggle([Color("ffd76a"), Color("ff5a3c"), Color("5ac8ff"), Color("f4f7ff")][i])
		part("拨_" + names[i][0], t, at + Vector3(0, 0.006, 0))
		if names[i][0] in ["双闪", "顶灯"]: control(names[i][0], at + Vector3(0, 0.022, 0), 0.036)
		else: control(names[i][0] + "钮", at + Vector3(0, 0.022, 0), 0.036)
	# 右边喷气推杆
	s.pad(Vector3(0.24, 0.608, 0.415), Vector3(0.24, 0.008, 0.026), 0.003, Trim.M_SOFT, Color("0c0e12"))
	for i in 7: s.text(str(i), Vector3(0.14 + i * 0.033, 0.606, 0.455), Vector3.UP, 0.010, look.face, Trim.M_LCD, 0.8, Vector3.RIGHT)
	var thr := new_trim()
	thr.tube(Vector3.ZERO, Vector3(0, 0.10, 0), 0.008, 0.007, 14, Trim.M_SATIN, Trim.STEEL)
	thr.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.115, 0)))
	thr.blob(Vector3(0.055, 0.045, 0.085), 0.018, Vector3i(2, 2, 3), func(_p, _n): return [Trim.M_HIDE, look.insert])
	thr.plate(Vector3(-0.0285, 0, 0), Vector3.LEFT, 0.030, 0.012, Trim.M_LCD, Color("ff6a34"), 1.0)
	thr.pop()
	part("推杆", thr, Vector3(0.24, 0.606, 0.415))
	pedals(0.98, fl, 0, 0.30, false)
	# 座舱盖从后头掀起来，顶灯和镜子跟着走
	var hinge := Vector3(-1.26, 0.80, 0)
	var lid := mark("盖", hinge)
	var skin := MeshInstance3D.new()
	skin.name = "皮盖"
	skin.mesh = load("res://资源/网格/物件_破晓_座舱盖.res")
	skin.position = -hinge
	lid.add_child(skin)
	var up := new_trim()
	up.pad(Vector3(-0.12, 1.462, 0), Vector3(0.05, 0.020, 0.12), 0.008, Trim.M_SOFT, look.top)
	part("板盖", up, -hinge, lid)
	dome(Vector3(-0.12, 1.4505, 0) - hinge, 0.10, 0.03, lid)
	mirror(Vector3(0.40, 1.335, 0), 0.19, 0.05, lid)
	control("开门盖", Vector3(0.60, 0.715, 0.50) , 0.05)
	s.pad(Vector3(0.60, 0.715, 0.498), Vector3(0.07, 0.016, 0.020), 0.006, Trim.M_SATIN, Color("e0a030"))
	mark("换座左", Vector3(-0.08, 0.495, 0), {r = 0.0})
	blinkers(-3.03, 3.27, 0.44, 0.42, 0.72, 0.42)
	still(s)

func strap(s: Trim, pts: Array, n: Vector3, col: Color) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var side := n.cross(b - a).normalized() * 0.023
		s.quad(a - side, b - side, b + side, a + side, n, Trim.M_WEB, col)
		s.thread([a + side * 0.8, b + side * 0.8], n, Color("d8f4ff"), 0.002)
		s.thread([a - side * 0.8, b - side * 0.8], n, Color("d8f4ff"), 0.002)

func _light_up(s: Trim, col: Color, k: float) -> void:
	var c: PackedColorArray = s.surf.solid.c
	var u: PackedVector2Array = s.surf.solid.u
	for i in c.size():
		if roundi(c[i].a * 255) == Trim.M_LCD and Color(c[i], 1).is_equal_approx(col): u[i] = Vector2(k, 0)
	s.surf.solid.u = u

# ───────── 街上的车、警车、消防车：同一套画法，尺寸从车型表里量 ─────────
func dims(t: String) -> Dictionary:
	if t == "消防车": return {cowl = 3.80, up = 3.74, w = 1.10, sit = 1.50, fl = 1.085, rows = [2.75, 1.45], z = 0.62, belt = 1.75, over = 2.72, brow = 2.72,
		door = [2.31, 3.71, 1.135, 1.74], back = [], hinge = Vector3(3.72, 0, 1.17), card = 1.128, top = 1.78, big = true}
	var q: Dictionary = Street.STYLES[{"出租":"轿车","警车":"轿车"}.get(t, t)]
	var rows := []
	for z: float in q.seats: rows.append(-z)
	var cowl: float = -q.front[0]
	var up: float = -q.front[1]
	var belt := Street._curve(q.belt, -(rows[0] + 0.3))
	var fl := maxf(q.sit - 0.30, 0.335 if q.half < 2.8 else 0.52)
	var x0: float = -q.doors[1] if q.doors[1] < 9 else -q.doors[2]
	return {cowl = cowl, up = up, w = q.wide - 0.085, sit = q.sit, fl = fl, rows = rows, z = 0.37, belt = belt, over = Street._curve(q.top, -rows[0]) - 0.03, brow = Street._curve(q.top, q.front[1]) - 0.045,
		door = [x0 + 0.012, -q.doors[0] - 0.012, fl, belt - 0.015], back = [maxf(-q.doors[2], -(q.axles[1] - q.r - 0.07)), x0 - 0.05] if q.doors[1] < 9 else [],
		hinge = Vector3(-q.doors[0], 0, q.wide * 0.965), card = q.wide - 0.072, top = Street._curve(q.belt, q.front[0]) + (0.10 if t == "货车" else 0.015), big = t in ["货车", "面包"]}

func family(q: Dictionary) -> void:
	var s := new_trim()
	var w: float = q.w
	var fl: float = q.fl
	var sit: float = q.sit
	var x0: float = q.rows[0]
	var cz: float = -q.z
	var ty: float = q.top
	var face: float = x0 + (0.52 if q.big else 0.55)
	var smart: bool = title in ["两厢", "越野"]      # 表是一块屏
	var gated: bool = title in ["面包", "货车", "消防车"]   # 手动挡、手刹
	eye_ = Vector3(x0 - 0.02, sit + (0.74 if title == "消防车" else 0.67), cz)
	var last: float = q.rows[-1] - 0.42
	carpet(s, last, q.cowl - 0.10, fl, w)
	s.skin(func(u: float, k: float): return Vector3(last - 0.06 * u, lerpf(fl, minf(sit + 0.52, q.belt), u), lerpf(-w, w, k)), 5, 16, Trim.M_CARPET, look.carpet, Vector3.RIGHT)
	s.skin(func(u: float, k: float): return Vector3(q.cowl - 0.10, lerpf(fl, ty - 0.10, u), lerpf(-w, w, k)), 4, 12, Trim.M_CARPET, look.carpet, Vector3.LEFT)
	# 座椅
	for i in q.rows.size():
		var x: float = q.rows[i]
		var wide := 0.56 if q.big and i == 0 else (0.51 if i == 0 or title == "消防车" else 0.66)
		for d: float in [-1, 1]:
			var z: float = q.z if i == 0 or title == "消防车" else 0.345
			s.seat(Vector3(x - 0.02, sit, d * z), wide, look, false, 0.20, 0.48, 0.50)
			s.belt(Vector3(x - 0.42, minf(sit + 0.78, q.over - 0.14), d * (w - 0.045)), Vector3(x - 0.34, fl + 0.05, d * (w - 0.03)), Vector3(x - 0.18, sit + 0.02, d * (z - wide / 2 - 0.02)))
	for d: float in [-1, 1]: mat_(s, x0 + 0.30, minf(x0 + 0.80, q.cowl - 0.16), fl, d * q.z, 0.44)
	if q.rows.size() > 1:
		for d: float in [-1, 1]: mat_(s, q.rows[1] + 0.27, q.rows[1] + 0.52, fl, d * q.z, 0.40)
	# 门
	for d: float in [-1, 1]:
		var a: Array = q.door
		var card := new_trim()
		card.door_card(a[0], a[1], a[2], a[3], d * q.card, -d, look)
		card.pad(Vector3((a[0] + a[1]) / 2, a[3] + 0.008, d * (q.card - 0.012)), Vector3(a[1] - a[0], 0.022, 0.07), 0.009, Trim.M_SOFT, look.top, Vector3i(8, 1, 1))
		if title != "消防车":   # 门板和外皮之间封口，后沿、下沿
			var wide: float = q.w + 0.085
			var mid: float = d * (q.card + wide * 0.955) / 2
			var thick: float = wide * 0.955 - q.card
			card.pad(Vector3(a[0] + 0.010, (a[2] + a[3]) / 2, mid), Vector3(0.018, a[3] - a[2] + 0.02, thick), 0.004, Trim.M_SOFT, Color("33363b"), Vector3i(1, 4, 1))
			card.pad(Vector3((a[0] + a[1]) / 2, a[2] + 0.004, mid), Vector3(a[1] - a[0], 0.016, thick), 0.004, Trim.M_SOFT, Color("33363b"), Vector3i(4, 1, 1))
			card.pad(Vector3(a[0] - 0.001, lerpf(a[2], a[3], 0.72), mid), Vector3(0.006, 0.10, 0.035), 0.002, Trim.M_SATIN, Trim.STEEL)   # 门锁
		var grip := Vector3(a[1] - (a[1] - a[0]) * 0.17, a[2] + (a[3] - a[2]) * 0.74, d * (q.card - 0.026))
		door(d, q.hinge * Vector3(1, 1, d), card, grip)
		# 门洞口的门槛和前立柱脚
		s.pad(Vector3((a[0] + a[1]) / 2, fl + 0.006, d * (w + 0.008)), Vector3(a[1] - a[0], 0.016, 0.055), 0.006, Trim.M_SATIN, look.trim, Vector3i(6, 1, 1))
		if a[1] + 0.02 < q.cowl - 0.05: s.pad(Vector3((a[1] + q.cowl) / 2 + 0.005, (fl + ty) / 2 - 0.04, d * (q.card - 0.012)), Vector3(q.cowl - a[1] - 0.02, ty - fl - 0.08, 0.03), 0.010, Trim.M_SOFT, look.low, Vector3i(1, 3, 1))
		if q.back:
			var b: Array = q.back
			s.door_card(b[0], b[1], fl, a[3], d * q.card, -d, look)
			s.pad(Vector3((b[0] + b[1]) / 2, a[3] + 0.008, d * (q.card - 0.012)), Vector3(b[1] - b[0], 0.022, 0.07), 0.009, Trim.M_SOFT, look.top, Vector3i(6, 1, 1))
			s.pad(Vector3((b[1] + a[0]) / 2, (fl + a[3]) / 2, d * (q.card - 0.012)), Vector3(a[0] - b[1], a[3] - fl, 0.03), 0.008, Trim.M_SOFT, look.top, Vector3i(1, 3, 1))
			if last < b[0]: s.pad(Vector3((last + b[0]) / 2, (fl + a[3]) / 2, d * (q.card - 0.05)), Vector3(b[0] - last, a[3] - fl, 0.09), 0.03, Trim.M_SOFT, look.low, Vector3i(3, 3, 1))
		elif title == "消防车": s.door_card(1.06, 2.20, fl, 1.74, d * 1.128, -d, look)
		var g := [Vector3(x0 + 0.05, q.over - 0.05, d * (w - 0.17)), Vector3(x0 + 0.08, q.over - 0.085, d * (w - 0.18)), Vector3(x0 + 0.24, q.over - 0.09, d * (w - 0.18)), Vector3(x0 + 0.27, q.over - 0.055, d * (w - 0.17))]
		if d > 0: s.path(g, 0.009, 10, Trim.M_SOFT, look.liner)
	dash(s, q, w, face, ty, cz, smart)
	steering(Vector3(face - 0.09, ty - 0.055, cz), 0.205 if q.big else 0.178, -0.62 if title in ["货车", "消防车"] else -0.30, smart)
	console(s, q, face, fl, ty, gated)
	pedals(minf(x0 + 0.86, q.cowl - 0.16), fl, cz, minf(0.24, ty - fl - 0.32), gated)
	# 风挡上沿：灯、镜子、遮阳板
	var bx: float = q.up - 0.10
	s.pad(Vector3(bx - 0.10, q.brow + 0.008, 0), Vector3(0.14, 0.030, 0.24), 0.012, Trim.M_SOFT, look.liner, Vector3i(2, 1, 3))
	s.plate(Vector3(bx - 0.10, q.brow - 0.0075, 0), Vector3.DOWN, 0.15, 0.055, Trim.M_SOFT, Color("eef0ee"))
	dome(Vector3(bx - 0.10, q.brow - 0.0085, 0), 0.146, 0.050)
	control("顶灯", Vector3(bx - 0.10, q.brow - 0.005, 0), 0.07)
	visors(bx + 0.02, q.brow - 0.02, q.z + 0.02, 0.38, 0.14)
	mirror(Vector3(bx + 0.05, q.brow - 0.095, 0), 0.23, 0.060)
	call_extra(s, q, face, ty, cz, fl)
	still(s)
	mark("换座左", Vector3(x0 - 0.02, sit, cz), {r = 0.24})
	mark("换座右", Vector3(x0 - 0.02, sit, -cz), {r = 0.24})

## 仪表台，数字是照跑车那套往上往前挪的
func dash(s: Trim, q: Dictionary, w: float, face: float, ty: float, cz: float, smart: bool) -> void:
	var wrap := 0.035
	var far: float = q.cowl
	var g1: float = 0.62
	s.run([Vector2(far - 0.01, ty - 0.035), Vector2(lerpf(face, far, 0.72), ty - 0.004), Vector2(face + 0.12, ty + 0.002), Vector2(face + 0.018, ty - 0.012), Vector2(face - 0.004, ty - 0.034), Vector2(face + 0.010, ty - 0.050)], -w, w, w, wrap, Trim.M_SOFT, look.top, 30)
	s.seam_along(Vector2(face + 0.045, ty - 0.004), -w, w, w, wrap, Vector3(-0.2, 1, 0).normalized(), look.stitch)
	var band: int = {"轿车":Trim.M_WOOD, "越野":Trim.M_WOOD, "两厢":Trim.M_SATIN}.get(title, Trim.M_SOFT)
	s.run([Vector2(face + 0.010, ty - 0.050), Vector2(face + 0.018, ty - 0.085), Vector2(face + 0.010, ty - 0.118)], -w, w, w, wrap, band, look.wood, 30)
	for y: float in [ty - 0.051, ty - 0.118]:
		var rail := []
		for i in 31:
			var z := lerpf(-w, w, i / 30.0)
			rail.append(Vector3(face + 0.006 - wrap * pow(absf(z) / w, 3), y, z))
		s.path(rail, 0.0028, 6, Trim.M_SATIN, look.trim)
	if smart:   # 氛围灯
		for i in 30:
			var za := lerpf(-w, w, i / 30.0)
			var zb := lerpf(-w, w, (i + 1) / 30.0)
			var a := Vector3(face + 0.003 - wrap * pow(absf(za) / w, 3), ty - 0.1245, za)
			var b := Vector3(face + 0.003 - wrap * pow(absf(zb) / w, 3), ty - 0.1245, zb)
			var uv := Vector2(1.3, 0)
			s.quad(a, b, b + Vector3(0, 0.0035, 0), a + Vector3(0, 0.0035, 0), Vector3.LEFT, Trim.M_BACK, look.glow, PackedVector2Array([uv, uv, uv, uv]))
	var low := [Vector2(face + 0.008, ty - 0.125), Vector2(face - 0.004, ty - 0.148), Vector2(face + 0.012, ty - 0.215), Vector2(face + 0.075, ty - 0.270)]
	s.run(low, -w, 0.20, w, wrap, Trim.M_SOFT, look.low, 18)
	s.run(low, g1, w, w, wrap, Trim.M_SOFT, look.low, 6)
	glovebox(low, 0.20, g1, w, wrap, Trim.M_SOFT, look.low, s)
	s.run([Vector2(face + 0.075, ty - 0.270), Vector2(face + 0.2, ty - 0.262), Vector2(far - 0.08, ty - 0.235)], -w, w, w, wrap, Trim.M_SOFT, Color("222328"), 10)
	# 表
	if smart:
		s.pad(Vector3(face + 0.030, ty + 0.040, cz), Vector3(0.018, 0.105, 0.30), 0.008, Trim.M_PIANO, Color("16181c"), Vector3i(1, 2, 4))
		s.pad(Vector3(face + 0.055, ty + 0.005, cz), Vector3(0.05, 0.05, 0.10), 0.010, Trim.M_SOFT, look.top)
		var g: Color = look.glow
		s.plate(Vector3(face + 0.0205, ty + 0.040, cz), Vector3.LEFT, 0.286, 0.090, Trim.M_LCD, Shaper.dim(g, 0.20).lerp(Color("0c1220"), 0.6), 0.9)
		label("车速", Vector3(face + 0.0190, ty + 0.050, cz), 0.042)
		label("单位", Vector3(face + 0.0190, ty + 0.012, cz), 0.012)
		label("油", Vector3(face + 0.0190, ty + 0.045, cz + 0.100), 0.0125)
		label("时刻", Vector3(face + 0.0190, ty + 0.045, cz - 0.100), 0.0145)
	else:
		s.hood(Vector3(0, ty - 0.066, cz), face - 0.023, face + 0.22, 0.215, 0.150, Trim.M_SOFT, look.top, look.stitch)
		s.pad(Vector3(face + 0.050, ty - 0.006, cz), Vector3(0.03, 0.125, 0.385), 0.012, Trim.M_PIANO, Color("1a1b1f"), Vector3i(1, 2, 6))
		s.dial(Vector3(face + 0.031, ty + 0.004, cz - 0.090), 0.056, [0, 20, 40, 60, 80, 100, 120, 140] if q.big else [0, 40, 80, 120, 160, 200], "km/h", 2.0, look.face)
		s.dial(Vector3(face + 0.031, ty + 0.004, cz + 0.090), 0.056, [0, 1, 2, 3, 4, 5] if q.big else [0, 1, 2, 3, 4, 5, 6, 7], "x1000", 0.82, look.face)
		s.dial(Vector3(face + 0.033, ty + 0.030, cz), 0.026, ["E", "", "F"], "油", 2.0, look.face)
		s.dial(Vector3(face + 0.033, ty - 0.032, cz), 0.022, ["C", "", "H"], "", 2.0, look.face)
		needle("车速", Vector3(face + 0.029, ty + 0.004, cz - 0.090), 0.052)
		needle("转速", Vector3(face + 0.029, ty + 0.004, cz + 0.090), 0.052)
		needle("油量", Vector3(face + 0.031, ty + 0.030, cz), 0.022)
		needle("水温", Vector3(face + 0.031, ty - 0.032, cz), 0.018)
	# 出风口
	for d: float in [-1, 1]: s.turbine(Vector3(face - 0.026, ty - 0.084, d * (w - 0.075)), 0.030, look.trim)
	var b := new_trim()
	b.key(Vector3.ZERO, Vector3.LEFT, 0.036, 0.024, "▲", Color("ff4a34"))
	if smart:
		# 一块大屏立在中间
		screen(s, Vector3(face - 0.030, ty + 0.025 if title == "越野" else ty - 0.015, 0.02), 0.30, 0.165, -0.14)
		for z: float in [-0.175, 0.215]: s.louver(Vector3(face + 0.004, ty - 0.084, z), 0.075, 0.026, look.trim)
		part("双闪", b, Vector3(face - 0.004, ty - 0.150, 0.02))
		control("双闪", Vector3(face - 0.004, ty - 0.150, 0.02), 0.030)
		for i in 4: s.key(Vector3(face - 0.001, ty - 0.150, -0.09 + i * 0.04 + (0.10 if i > 1 else 0.0)), Vector3.LEFT, 0.030, 0.018, ["A/C", "前除霜", "座椅", "AUTO"][i])
	elif title in ["轿车"]:
		screen(s, Vector3(face - 0.018, ty - 0.010, 0.02), 0.25, 0.135, -0.12)
		for z: float in [-0.150, 0.185]: s.turbine(Vector3(face + 0.004, ty - 0.084, z), 0.027, look.trim)
		for i in 2: s.knob(Vector3(face - 0.002, ty - 0.165, -0.055 + i * 0.15), 0.0185, look.trim)
		part("双闪", b, Vector3(face - 0.004, ty - 0.165, 0.02))
		control("双闪", Vector3(face - 0.004, ty - 0.165, 0.02), 0.030)
	else:
		# 老式收音机、旋钮空调
		for z: float in [-0.072, 0.112]: s.louver(Vector3(face + 0.004, ty - 0.084, z), 0.13, 0.036, look.trim)
		s.pad(Vector3(face - 0.004, ty - 0.158, 0.02), Vector3(0.022, 0.058, 0.25), 0.008, Trim.M_PIANO, Color("191a1d"), Vector3i(1, 1, 4))
		s.plate(Vector3(face - 0.0156, ty - 0.150, 0.02), Vector3.LEFT, 0.14, 0.030, Trim.M_LCD, Shaper.dim(look.glow, 0.22), 0.9)
		for i in 5: s.key(Vector3(face - 0.0155, ty - 0.178, -0.030 + i * 0.025), Vector3.LEFT, 0.021, 0.011, str(i + 1))
		label("收音机", Vector3(face - 0.0168, ty - 0.150, 0.02), 0.0115)
		for z: float in [-0.080, 0.120]: s.knob(Vector3(face - 0.015, ty - 0.158, z), 0.0155, look.trim)
		control("收音机", Vector3(face - 0.02, ty - 0.155, 0.02), 0.075)
		for i in 3: s.knob(Vector3(face + 0.004, ty - 0.212, -0.045 + i * 0.065), 0.0165, look.trim)
		part("双闪", b, Vector3(face - 0.002, ty - 0.090, 0.205 if title != "消防车" else 0.215))
		control("双闪", Vector3(face - 0.002, ty - 0.090, 0.205 if title != "消防车" else 0.215), 0.026)

## 两个前座中间
func console(s: Trim, q: Dictionary, face: float, fl: float, ty: float, gated: bool) -> void:
	var x0: float = q.rows[0]
	var gap: float = q.z * 2 - (0.60 if q.big else 0.53)
	var cw := clampf(gap, 0.17, 0.30)
	var h := clampf(q.sit - fl + 0.05, 0.14, 0.24)
	var top := fl + h
	if gated:
		s.pad(Vector3(x0 + 0.36, fl + 0.045, 0), Vector3(0.60, 0.10, cw + 0.04), 0.024, Trim.M_CARPET, look.carpet, Vector3i(6, 1, 3))
		s.push(Transform3D(Basis.IDENTITY, Vector3(x0 + 0.34, fl + 0.092, 0)))
		s.boot(look.low, look.stitch, 0.052, 0.07)
		s.pop()
		var l := new_trim()
		l.lever(0.26 if title != "消防车" else 0.30, false, look)
		part("挡把", l, Vector3(x0 + 0.34, fl + 0.14, 0))
		s.pad(Vector3(x0 - 0.10, fl + 0.09, 0), Vector3(0.40, 0.18, cw), 0.020, Trim.M_SOFT, look.low, Vector3i(4, 2, 2))
	else:
		s.blob_console(Vector3(x0 + 0.13, fl + h / 2, 0), Vector3(0.84, h, cw), look)
		s.pad(Vector3(x0 + 0.26, top + 0.003, 0), Vector3(0.40, 0.008, cw - 0.05), 0.003, Trim.M_PIANO, Color("23262c"), Vector3i(6, 1, 3))
		var l := new_trim()
		l.lever(0.075, true, look)
		part("挡把", l, Vector3(x0 + 0.34, top + 0.004, 0))
		for k in ["P", "R", "N", "D"]: s.text(k, Vector3(x0 + 0.385 - "PRND".find(k) * 0.026, top + 0.0085, cw * 0.27), Vector3.UP, 0.012, Color("f2f5fa"), Trim.M_BACK, 1.2, Vector3.RIGHT)
		s.pad(Vector3(x0 - 0.14, top + 0.026, 0), Vector3(0.34, 0.052, cw - 0.02), 0.022, Trim.M_HIDE, look.main, Vector3i(5, 1, 3))
		for z: float in [-0.055, 0.055]: s.thread([Vector3(x0 - 0.28, top + 0.0525, z), Vector3(x0, top + 0.0525, z)], Vector3.UP, look.stitch)
	var cy := top + 0.0075 if not gated else fl + 0.181
	for i in 2:
		var at := Vector3(x0 + (0.13 if not gated else -0.02) + i * (0.085 if not gated else -0.10), cy, 0.0)
		cup_ring(s, at)
		if i == 0:
			s.push(Transform3D(Basis.IDENTITY, at))
			s.cup()
			s.pop()
	if gated:
		var b := new_trim()
		b.handbrake(look)
		part("手刹", b, Vector3(x0 + 0.10, fl + 0.195, -cw * 0.36))

## 各行各业多出来的东西
func call_extra(s: Trim, q: Dictionary, face: float, ty: float, cz: float, fl: float) -> void:
	var x0: float = q.rows[0]
	match title:
		"出租":
			# 计价器、服务监督卡、副驾前的车载对讲、挂在镜子上的平安结
			s.pad(Vector3(face + 0.060, ty + 0.030, 0.02), Vector3(0.09, 0.058, 0.19), 0.010, Trim.M_SOFT, Color("26282c"), Vector3i(2, 1, 3))
			s.plate(Vector3(face + 0.0145, ty + 0.034, 0.02), Vector3.LEFT, 0.165, 0.040, Trim.M_LCD, Color("1c0806"), 0.9)
			label("计价", Vector3(face + 0.0130, ty + 0.034, 0.02), 0.022)
			control("计价器", Vector3(face + 0.015, ty + 0.034, 0.02), 0.055)
			s.pad(Vector3(face + 0.10, ty + 0.055, 0.40), Vector3(0.010, 0.115, 0.20), 0.004, Trim.M_SATIN, look.trim)
			s.plate(Vector3(face + 0.0945, ty + 0.055, 0.40), Vector3.LEFT, 0.19, 0.105, Trim.M_SOFT, Color("f2f4f1"))
			s.text("枕川出租", Vector3(face + 0.0935, ty + 0.085, 0.375), Vector3.LEFT, 0.020, Color("1f6f68"), Trim.M_SOFT, 0)
			s.text("服务监督卡", Vector3(face + 0.0935, ty + 0.056, 0.375), Vector3.LEFT, 0.014, Color("30383a"), Trim.M_SOFT, 0)
			s.text("电话 12328", Vector3(face + 0.0935, ty + 0.032, 0.375), Vector3.LEFT, 0.013, Color("b3372c"), Trim.M_SOFT, 0)
			s.plate(Vector3(face + 0.0935, ty + 0.055, 0.468), Vector3.LEFT, 0.034, 0.046, Trim.M_SOFT, Color("9fb8c8"))
			var knot := Vector3(q.up - 0.045, q.brow - 0.17, 0.0)
			s.path([knot + Vector3(0, 0.05, 0), knot], 0.0016, 5, Trim.M_WEB, Color("c4231c"))
			s.push(Transform3D(Basis(Vector3.RIGHT, PI / 4), knot + Vector3(0, -0.020, 0)))
			s.pad(Vector3.ZERO, Vector3(0.008, 0.032, 0.032), 0.003, Trim.M_WEB, Color("c4231c"))
			s.pop()
			for i in 5: s.path([knot + Vector3(0, -0.042, 0), knot + Vector3(0, -0.095, -0.006 + i * 0.003)], 0.0012, 4, Trim.M_WEB, Color("c4231c"))
			fence(s, q, Color("aeb6b8"), -0.62, -0.02)   # 只护着司机
		"警车":
			# 警灯警报开关盒、电台手咪、隔栏
			s.pad(Vector3(face + 0.055, ty + 0.026, 0.02), Vector3(0.08, 0.052, 0.21), 0.009, Trim.M_SOFT, Color("22252b"), Vector3i(2, 1, 3))
			for i in 3: s.key(Vector3(face + 0.0140, ty + 0.028, -0.045 + i * 0.05), Vector3.LEFT, 0.042, 0.030, ["警灯", "喊话", "照明"][i], [Color("ff6a5a"), Color("e6eeff"), Color("e6eeff")][i])
			for z: float in [-0.074, 0.112]: s.disc(Vector3(face + 0.0145, ty + 0.028, z), Vector3.LEFT, 0.008, Trim.M_LCD, Color("ff3a2c") if z < 0 else Color("3a7aff"), 1.0, 14)
			control("警灯", Vector3(face + 0.012, ty + 0.028, -0.045), 0.045)
			s.pad(Vector3(face + 0.02, ty - 0.035, 0.265), Vector3(0.036, 0.075, 0.048), 0.012, Trim.M_SOFT, Color("17191d"), Vector3i(1, 2, 1))
			var cord := []
			for i in 60: cord.append(Vector3(face + 0.01 + 0.006 * cos(i * 1.3), ty - 0.075 - 0.16 * sin(PI * i / 59.0) * 0.8, lerpf(0.265, 0.14, i / 59.0) + 0.006 * sin(i * 1.3)))
			s.path(cord, 0.0022, 5, Trim.M_RUBBER, Color("17191d"))
			s.pad(Vector3(face + 0.10, ty + 0.030, 0.42), Vector3(0.05, 0.03, 0.16), 0.008, Trim.M_SOFT, Color("22252b"))
			s.text("值勤", Vector3(face + 0.0745, ty + 0.030, 0.42), Vector3.LEFT, 0.018, look.face, Trim.M_LCD, 0.8)
			fence(s, q, Color("4c545e"), -0.70, 0.70)
		"消防车":
			# 水泵表、警报盒、电台；后排背架上的空呼
			s.pad(Vector3(face + 0.055, ty + 0.035, 0.05), Vector3(0.09, 0.070, 0.44), 0.010, Trim.M_SOFT, Color("26282d"), Vector3i(2, 1, 5))
			s.dial(Vector3(face + 0.0090, ty + 0.036, 0.205), 0.026, ["0", "", "满"], "水", 2.0, look.face)
			needle("水量", Vector3(face + 0.0070, ty + 0.036, 0.205), 0.022)
			for i in 3: s.key(Vector3(face + 0.0090, ty + 0.036, -0.125 + i * 0.062), Vector3.LEFT, 0.052, 0.036, ["警笛", "爆闪", "泵"][i], [Color("ff6a5a"), Color("ffd27a"), Color("dfe6ee")][i])
			control("警灯", Vector3(face + 0.006, ty + 0.036, -0.125), 0.045)
			label("水", Vector3(face + 0.0085, ty + 0.036, 0.100), 0.020)
			s.pad(Vector3(face + 0.02, ty - 0.04, 0.36), Vector3(0.036, 0.075, 0.048), 0.012, Trim.M_SOFT, Color("17191d"), Vector3i(1, 2, 1))
			for d: float in [-1, 1]:
				s.tube(Vector3(1.13, 1.62, d * 0.62), Vector3(1.13, 2.12, d * 0.62), 0.075, 0.075, 24, Trim.M_SATIN, Color("e0a92c"), true)
				s.tube(Vector3(1.13, 2.12, d * 0.62), Vector3(1.13, 2.17, d * 0.62), 0.03, 0.025, 14, Trim.M_SATIN, Trim.STEEL, true)
				for y: float in [1.72, 2.0]: s.pad(Vector3(1.10, y, d * 0.62), Vector3(0.19, 0.025, 0.19), 0.010, Trim.M_SOFT, Color("1b1d21"))
				# 挂着的头盔
				s.push(Transform3D(Basis.IDENTITY, Vector3(1.10, 2.36, d * 1.0)))
				s.ell(Vector3.ZERO, Vector3(0.13, 0.10, 0.11), 22, 12, Trim.M_PIANO, Color("e6c12e"))
				s.disc(Vector3(0, -0.035, 0), Vector3.UP, 0.155, Trim.M_PIANO, Color("d4ad20"))
				s.pop()
		"货车":
			# 车顶置物架、靠背后头的铺盖卷
			s.pad(Vector3(x0 + 0.30, q.over - 0.10, 0), Vector3(0.40, 0.020, 1.30), 0.008, Trim.M_SOFT, look.liner, Vector3i(3, 1, 8))
			s.pad(Vector3(x0 + 0.12, q.over - 0.075, 0), Vector3(0.018, 0.055, 1.30), 0.006, Trim.M_SOFT, look.top, Vector3i(1, 1, 8))
			s.tube(Vector3(x0 - 0.40, q.sit + 0.12, -0.55), Vector3(x0 - 0.40, q.sit + 0.12, 0.55), 0.085, 0.085, 22, Trim.M_CARPET, Color("7d8f6a"), true)
		"面包":
			s.pad(Vector3(face + 0.12, ty + 0.018, 0.40), Vector3(0.16, 0.030, 0.20), 0.008, Trim.M_SOFT, Color("d8d2c0"))   # 压在台上的送货单
			s.pad(Vector3(face + 0.12, ty + 0.034, 0.40), Vector3(0.14, 0.003, 0.18), 0.001, Trim.M_SOFT, Color("f2efe6"))
		"越野":
			s.pad(Vector3(face + 0.10, ty + 0.014, 0.44), Vector3(0.07, 0.026, 0.15), 0.010, Trim.M_HIDE, look.main)   # 眼镜盒

## 前后排中间的隔栏
func fence(s: Trim, q: Dictionary, col: Color, z0: float, z1: float) -> void:
	var x: float = q.rows[0] - 0.46
	var y0: float = q.sit + 0.12
	var y1: float = q.over - 0.07
	s.path([Vector3(x, y0, z0), Vector3(x, y1 - 0.06, z0), Vector3(x, y1, z0 + 0.09), Vector3(x, y1, z1 - 0.09), Vector3(x, y1 - 0.06, z1), Vector3(x, y0, z1), Vector3(x, y0, z0)], 0.011, 10, Trim.M_SATIN, col)
	var n := roundi((z1 - z0) / 0.085)
	for i in range(1, n):
		var z := lerpf(z0, z1, float(i) / n)
		s.tube(Vector3(x, y0, z), Vector3(x, y1 - 0.03, z), 0.0045, 0.0045, 8, Trim.M_SATIN, col)
	for y: float in [lerpf(y0, y1, 0.34), lerpf(y0, y1, 0.67)]: s.tube(Vector3(x, y, z0), Vector3(x, y, z1), 0.0055, 0.0055, 8, Trim.M_SATIN, col)
