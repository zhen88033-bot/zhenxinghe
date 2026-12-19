extends SceneTree
# 画月亮的正面，可以加 --headless，半分钟左右：
#   Godot --headless --path . --script res://工具/月亮.gd
# 月海和大坑照 工具/数据/月面.txt 的真实位置画；高地上的小坑和深浅不匀是随机撒的。
# 出来的是正对着看的月面：上北，右边是月面的东（危海那边），明暗只算石头自己的颜色，日照由 天空.gdshader 现算。
const SIZE := 512
const FILL := 0.97  # 月轮占图的多少，留一圈边；和 天空.gdshader 的 moon_fill 一致
const OUT := "res://资源/贴图/月面.res"
const KM := 30.32  # 月面上一度有多少公里

var _seas := []     # [纬度, 经度, 南北半径, 东西半径, 深浅]
var _craters := []  # [朝向, 半径（弧度）, 辐射纹长（弧度）, 亮度, 东, 北, 随机数]
var _edge := _noise(2.4, 5, 11)   # 海岸线弯弯曲曲
var _broad := _noise(2.2, 4, 12)
var _fine := _noise(13.0, 4, 13)
var _ray := _noise(5.0, 3, 14)

func _noise(frequency: float, octaves: int, number: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = number
	n.frequency = frequency
	n.fractal_octaves = octaves
	return n

func _dir(lat: float, lon: float) -> Vector3:  # 右、上、朝着我们
	return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))

func _crater(lat: float, lon: float, radius: float, reach: float, bright: float, number: float) -> void:
	var d := _dir(lat, lon)
	var east := Vector3.UP.cross(d).normalized()
	_craters.append([d, radius, reach, bright, east, d.cross(east), number])

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1969
	for line in FileAccess.get_file_as_string("res://工具/数据/月面.txt").split("\n", false):
		var q := line.strip_edges().split(" ", false)
		if q[0] == "海": _seas.append([q[2].to_float(), q[3].to_float(), q[4].to_float(), q[5].to_float(), q[6].to_float()])
		elif q[0] == "坑":
			_crater(deg_to_rad(q[2].to_float()), deg_to_rad(q[3].to_float()), deg_to_rad(q[4].to_float() * 0.5 / KM), deg_to_rad(q[5].to_float()), q[6].to_float(), rng.randf() * 50.0)
	var named := _craters.size()
	for i in 420:  # 小坑越小越多
		var z := rng.randf_range(-1, 1)
		_crater(asin(z), rng.randf_range(-PI / 2, PI / 2), deg_to_rad(0.45 * pow(rng.randf_range(0.03, 1.0), -0.5)), 0.0, rng.randf_range(0.05, 0.22), 0.0)
	var im := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2((x + 0.5) / SIZE * 2.0 - 1.0, 1.0 - (y + 0.5) / SIZE * 2.0) / FILL
			if p.length() > 0.9995: p = p.normalized() * 0.9995  # 边上一圈接着画，缩小时不渗黑
			im.set_pixel(x, y, _stone(Vector3(p.x, p.y, sqrt(1.0 - p.length_squared()))))
	im.generate_mipmaps()
	print("月海 ", _seas.size(), " 大坑 ", named, " 保存 ", error_string(ResourceSaver.save(ImageTexture.create_from_image(im), OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()

func _stone(d: Vector3) -> Color:
	var w := d + Vector3(_edge.get_noise_3dv(d), _edge.get_noise_3dv(d + Vector3.ONE * 7.0), _edge.get_noise_3dv(d + Vector3.ONE * 13.0)) * 0.17
	w = w.normalized()
	var lat := rad_to_deg(asin(w.y))
	var lon := rad_to_deg(atan2(w.x, w.z))
	var land := 1.0  # 没被任何一片海盖住的程度
	for s in _seas:
		var r := Vector2((lon - s[1]) * cos(deg_to_rad(lat)) / s[3], (lat - s[0]) / s[2]).length()
		if r < 1.3: land *= 1.0 - minf(s[4], 1.0) * (1.0 - smoothstep(0.82, 1.12, r))
	var sea := 1.0 - land
	var broad := _broad.get_noise_3dv(d)
	var fine := _fine.get_noise_3dv(d)
	# 高地南边更亮更碎；海里也有深有浅
	var high := 0.74 + 0.10 * broad + 0.13 * fine + 0.05 * smoothstep(0.1, -0.8, d.y)
	var low := 0.35 + 0.17 * broad + 0.07 * fine
	var v := lerpf(high, low, sea)
	for c in _craters:
		var dot: float = d.dot(c[0])
		var reach: float = maxf(c[1] * 1.8, c[2])
		if dot < cos(reach): continue
		var a := acos(minf(dot, 1.0))
		var r: float = a / c[1]
		# 坑沿亮，坑底略暗，外面一圈溅出来的亮土
		v += c[3] * (0.16 * exp(-pow((r - 1.0) / 0.22, 2.0)) - 0.05 * (1.0 - smoothstep(0.6, 0.9, r)))
		if c[2] > 0:
			var far: float = a / c[2]
			var turn := atan2(d.dot(c[4]), d.dot(c[5]))
			var ring := Vector3(cos(turn), sin(turn), 0.0) * 1.1 + Vector3(0, 0, c[6])
			var streak := smoothstep(0.10, 0.42, _ray.get_noise_3dv(ring)) * (0.75 + 0.6 * fine)
			v += c[3] * 0.20 * (streak * pow(1.0 - far, 1.3) * smoothstep(0.8, 1.6, r) + 0.8 * exp(-pow(a / (c[2] * 0.16), 2.0)))
	v = clampf(v, 0.12, 1.0)
	# 高地微微发黄，月海微微发蓝；静海钛多，更蓝一点
	var tint := Color(1.0, 0.975, 0.93).lerp(Color(0.96, 0.98, 1.0), sea)
	return Color(v * tint.r, v * tint.g, v * tint.b)
