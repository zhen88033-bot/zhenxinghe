extends RefCounted
const S := preload("res://工具/造型.gd")
const WHITE := Color("e9e9e7")

static func soft_box(s: Shaper, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, r: float, mat: int, c: Color) -> void:
	s.hexa([Vector3(x0 + r, y0, z1 - r), Vector3(x1 - r, y0, z1 - r), Vector3(x1 - r, y0, z0 + r), Vector3(x0 + r, y0, z0 + r),
		Vector3(x0, y0 + r, z1), Vector3(x1, y0 + r, z1), Vector3(x1, y0 + r, z0), Vector3(x0, y0 + r, z0)], mat, c)
	s.box(x0, y0 + r, z0, x1, y1 - r, z1, mat, c, {py = null, ny = null})
	s.hexa([Vector3(x0, y1 - r, z1), Vector3(x1, y1 - r, z1), Vector3(x1, y1 - r, z0), Vector3(x0, y1 - r, z0),
		Vector3(x0 + r, y1, z1 - r), Vector3(x1 - r, y1, z1 - r), Vector3(x1 - r, y1, z0 + r), Vector3(x0 + r, y1, z0 + r)], mat, c)

static func bottle(s: Shaper, x: float, y: float, z: float, r: float, h: float, c: Color, cap := WHITE, label := Color(0, 0, 0, 0)) -> void:
	var o := Vector3(x, y, z)
	s.lathe(o, [[0.001, 0], [r, 0.004], [r, h * 0.62], [r * 0.45, h * 0.80], [r * 0.40, h * 0.84]], 10, S.GLOSS, c)
	s.tube(o + Vector3(0, h * 0.84, 0), o + Vector3(0, h, 0), r * 0.46, r * 0.44, 8, S.GLOSS, cap, true)
	if label.a > 0: s.tube(o + Vector3(0, h * 0.16, 0), o + Vector3(0, h * 0.5, 0), r * 1.03, r * 1.03, 10, S.GLOSS, label)
