extends SceneTree
# 生成醒着时看到的星星，可以加 --headless：
#   Godot --headless --path . --script res://工具/真实星空.gd
# 亮星照 工具/数据/亮星.txt 的真实位置摆；4 等以下的暗星是随机撒的，数量按肉眼能见的星等规律，银河边上更密。
# 网格用赤道坐标（Z 指北天极，X 指春分点），运行时由 sky_turn 转到地面上看的方向。
const FAINTEST := 6.5
const OUT := "res://资源/网格/真实的星.res"

var _v := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()
var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_rng.seed = 404
	var bright := 0
	for line in FileAccess.get_file_as_string("res://工具/数据/亮星.txt").split("\n", false):
		if line.begins_with("#"): continue
		var q := line.strip_edges().split(" ", false)
		_star(_dir((q[1].to_float() + q[2].to_float() / 60.0) * 15.0, q[3].to_float()), q[4].to_float(), q[5].to_float())
		bright += 1
	var pole := _dir(192.86, 27.13)  # 银河的北极
	var faint := 0
	while faint < 8400:
		var z := _rng.randf_range(-1, 1)
		var a := _rng.randf_range(0, TAU)
		var d := Vector3(sqrt(1 - z * z) * cos(a), sqrt(1 - z * z) * sin(a), z)
		var b := rad_to_deg(asin(d.dot(pole)))
		if _rng.randf() > (1.0 + 1.5 * exp(-absf(b) / 12.0)) / 2.5: continue
		# 每暗一等，星星大约多到 3.2 倍
		var m := FAINTEST + log(_rng.randf_range(pow(3.2, 3.9 - FAINTEST), 1.0)) / log(3.2)
		_star(d, m, clampf(_rng.randfn(0.6, 0.5), -0.2, 1.7))
		faint += 1
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.custom_aabb = AABB(Vector3.ONE * -8000, Vector3.ONE * 16000)
	print("亮星 ", bright, " 暗星 ", faint, " 保存 ", error_string(ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()

func _dir(ra: float, dec: float) -> Vector3:
	var a := deg_to_rad(ra)
	var d := deg_to_rad(dec)
	return Vector3(cos(d) * cos(a), cos(d) * sin(a), sin(d))

# 星色：蓝白、白、黄、橙。肉眼看星星颜色很淡
func _tint(bv: float) -> Color:
	var t := clampf(bv, -0.3, 1.8)
	if t < 0.3: return Color(0.78, 0.87, 1.0).lerp(Color(1, 0.99, 0.97), (t + 0.3) / 0.6)
	return Color(1, 0.99, 0.97).lerp(Color(1, 0.76, 0.52), (t - 0.3) / 1.5)

func _star(d: Vector3, mag: float, bv: float) -> void:
	var n := _v.size()
	var c := _tint(bv)
	var phase := _rng.randf()
	for k in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		_v.append(d)
		_c.append(c)
		_uv.append(k)
		_uv2.append(Vector2(mag, phase))
	for k in [0, 1, 2, 0, 2, 3]: _i.append(n + k)
