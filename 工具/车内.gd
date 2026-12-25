extends SceneTree
## 生成五辆车的内饰：物件/车内_皮卡.scn 等。先跑 皮卡.gd、跑车.gd、破晓.gd 出车身（烘遮蔽时要拿车身挡光），再跑这个：
##   Godot --path . --headless --script res://工具/车内.gd [-- 皮卡 跑车 …]
## 坐标和车架一致：车头朝 +X，驾驶位在 -Z 侧。能动的件各是一个节点，怎么动写在 脚本/车内饰.gd。
const Trim := preload("res://脚本/车内造型.gd")
const BODIES := {"皮卡":"皮卡","跑车":"跑车","流星":"流星","逐日":"逐日","破晓":"破晓"}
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
}
var root_: Node3D
var look: Dictionary
var room := PackedVector3Array()
var title := ""

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for t: String in BODIES:
		if only.size() and not t in only: continue
		title = t
		look = LOOKS[t]
		room.clear()
		var body: ArrayMesh = load("res://资源/网格/物件_%s_车身.res" % BODIES[t])
		for i in body.get_surface_count():
			if body.surface_get_name(i) == "玻璃": continue
			var a := body.surface_get_arrays(i)
			for k: int in a[Mesh.ARRAY_INDEX]: room.append(a[Mesh.ARRAY_VERTEX][k])
		root_ = Node3D.new()
		root_.name = "内饰"
		root_.set_script(load("res://脚本/车内饰.gd"))
		if t == "皮卡": pickup()
		elif t == "破晓": dawn()
		else: sport()
		var scene := PackedScene.new()
		_own(root_)
		scene.pack(root_)
		var err := ResourceSaver.save(scene, "res://物件/车内_%s.scn" % t, ResourceSaver.FLAG_COMPRESS)
		if err != OK: push_error(error_string(err))
		root_.free()
	quit()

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
func part(name_: String, s: Trim, at: Vector3, parent: Node3D = null, meta := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = s.finish()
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

## 能对准操作的地方，r 是多近算对准
func control(name_: String, at: Vector3, r: float) -> void: mark("开关_" + name_, at, {r = r})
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

func mirror(at: Vector3, w: float, h: float) -> void:
	var s := new_trim()
	s.mirror_shell(w, h)
	var m := part("后视镜", s, at)
	# 镜面朝着「司机的眼睛」和「正后方」中间，司机看进去正好是车后
	var eye: Vector3 = {"皮卡":Vector3(0.01, 1.52, -0.43), "破晓":Vector3(-0.06, 1.18, 0)}.get(title, Vector3(-0.14, 1.13, -0.43))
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
	carpet(s, -0.545, 1.03, fl, w)
	s.pad(Vector3(-0.553, 1.07, 0), Vector3(0.02, 0.28, w * 2), 0.006, Trim.M_CARPET, look.carpet, Vector3i(1, 3, 10))
	s.pad(Vector3(-0.545, 1.205, 0), Vector3(0.04, 0.03, w * 2), 0.012, Trim.M_SOFT, look.top, Vector3i(1, 1, 8))
	for d: float in [-1, 1]:
		s.door_card(-0.53, 0.98, fl, 1.205, d * 0.862, -d, look)
		s.pad(Vector3(0.25, 1.212, d * 0.852), Vector3(1.54, 0.02, 0.05), 0.009, Trim.M_SOFT, look.top, Vector3i(8, 1, 1))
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
		g.glass(Vector3(-0.525, 1.2, z), Vector3(1.03, 1.2, z), Vector3(0.78, 1.733, z), Vector3(-0.525, 1.733, z), Vector3(0, 0, q[1]))
		part(q[0], g, Vector3.ZERO)
		control(q[0], Vector3(0.376, fl + 0.272 * 0.575 + 0.012, 0.81 * q[1]), 0.05)
	blinkers(-2.24, 2.25, 0.74, 0.72, 0.76, 0.67)
	mark("换座左", Vector3(-0.03, 1.10, -0.43), {r = 0.24})
	mark("换座右", Vector3(-0.03, 1.10, 0.43), {r = 0.24})

## 四角的转向灯，双闪时亮。x0 车尾、x1 车头
func blinkers(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	for d: float in [-1, 1]:
		mark("闪_%s后" % ["左", "右"][int(d > 0)], Vector3(x0, y0, z0 * d))
		mark("闪_%s前" % ["左", "右"][int(d > 0)], Vector3(x1, y1, z1 * d))

func dome(at: Vector3, w: float, l: float) -> void:
	var g := new_trim()
	g.plate(Vector3.ZERO, Vector3.DOWN, w, l, Trim.M_LCD, Color("fff2d2"), 2.2)
	part("灯片", g, at)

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
		s.door_card(-0.70, 0.70, fl, 0.722, d * 0.762, -d, look)
		s.pad(Vector3(0.0, 0.728, d * 0.768), Vector3(1.42, 0.022, 0.055), 0.010, Trim.M_HIDE, look.main, Vector3i(8, 1, 1))
		s.thread([Vector3(-0.68, 0.7395, d * 0.757), Vector3(0.44, 0.7395, d * 0.757)], Vector3.UP, look.stitch)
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
	blinkers(-2.15, 2.16, 0.535, 0.41, 0.72, 0.64)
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
	dome(Vector3(-0.12, 1.4505, 0), 0.10, 0.03)
	s.pad(Vector3(-0.12, 1.462, 0), Vector3(0.05, 0.020, 0.12), 0.008, Trim.M_SOFT, look.top)
	mirror(Vector3(0.40, 1.335, 0), 0.19, 0.05)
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
