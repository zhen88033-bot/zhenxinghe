class_name DetailMat
extends RefCounted
## 城里方块拼的东西用的材质，着色器是 着色器/通用.gdshader。同样的颜色、种类和参数只建一份。
##     mesh.material = DetailMat.paint("bd865c", DetailMat.WOOD)

enum {PAINT, FLOOR, WOOD, METAL, WALL, CEILING, GLASS, STONE}

const SHADER := preload("res://着色器/通用.gdshader")
static var _cache := {}

static func paint(tint: Variant, kind := PAINT, outdoor := false, self_lit := 0.0, glow := 0.0) -> ShaderMaterial:
	var color: Color = tint if tint is Color else Color(tint)
	var key := "%s|%d|%d|%.3f|%.3f" % [color.to_html(), kind, int(outdoor), self_lit, glow]
	if not _cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("albedo", Color(color.r, color.g, color.b))
		mat.set_shader_parameter("kind", kind)
		mat.set_shader_parameter("outdoor", outdoor)
		mat.set_shader_parameter("self_lit", self_lit)
		mat.set_shader_parameter("glow", glow)
		_cache[key] = mat
	return _cache[key]

## 按颜色猜种类：常用的木色、金属色、玻璃色各归各类，猜不出来就当漆面
static func guess(tint: String, size := Vector3.ONE) -> int:
	var c := Color(tint)
	if size.y < 0.1 and size.x > 3 and size.z > 3:
		return FLOOR
	if tint in ["bd865c", "b8885a", "8a6440", "b08a5c", "c7a06f"]:
		return WOOD
	if tint in ["a9bdc6", "93a5af", "748993", "c4c8ca", "9aa0a4"]:
		return METAL
	if c.s < 0.2 and c.v > 0.8 and maxf(size.x, size.z) > 3 and size.y > 2:
		return WALL
	return PAINT
