@tool
extends StyleBox
## 搪瓷牌按钮：厚蓝边、里面一道细边、底下一道深色厚度。按下时沉下去，不可用时角上磕掉一块瓷。

@export var fill := Color("f7f4ec")
@export var rim := Color("1f3e7a")
@export var line := Color("1f3e7a")
@export var base := Color("14284f")
@export var radius := 12
@export var depth := 4
@export var sunk := false
@export var chipped := false

func _box(color: Color, r: int, border := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(maxi(r, 0))
	s.anti_aliasing = true
	if border > 0:
		s.draw_center = false
		s.set_border_width_all(border)
		s.border_color = color
	else:
		s.bg_color = color
	return s

func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow_individual(0, 0, 0, depth)

func _draw(ci: RID, rect: Rect2) -> void:
	var r := rect
	if sunk: r.position.y += depth
	else: _box(base, radius).draw(ci, Rect2(r.position + Vector2(0, depth), r.size))
	_box(rim, radius).draw(ci, r)
	_box(fill, radius - 3).draw(ci, r.grow(-3))
	_box(line, radius - 6, 2).draw(ci, r.grow(-6))
	if chipped:
		# 右上角磕掉的一块，露出底下的黑铁。
		var o := Vector2(r.end.x, r.position.y)
		var chip := PackedVector2Array([o + Vector2(-21, -1), o + Vector2(1, -1), o + Vector2(1, 17),
			o + Vector2(-5, 10), o + Vector2(-9, 13), o + Vector2(-12, 6), o + Vector2(-17, 5)])
		RenderingServer.canvas_item_add_polygon(ci, chip, [Color("23201c")])
