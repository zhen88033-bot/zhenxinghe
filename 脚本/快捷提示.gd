extends Control
## 互动与底部快捷键共用一套键帽。只有内容或窗口大小改变时才重画。

const KEY := Color("f9daa0")
const TEXT := Color("f0f2f7")
const FONT := preload("res://资源/字体.tres")
var items := {}
var interaction_key := "E"
var _back := StyleBoxFlat.new()
var _key := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_back.bg_color = Color("081222cf")
	_back.set_corner_radius_all(10)
	_key.bg_color = Color("263444")
	_key.border_color = Color("bcbdbe85")
	_key.set_border_width_all(1)
	_key.set_corner_radius_all(5)

func set_items(values: Dictionary) -> void:
	items = values
	queue_redraw()

func prompt(s: String) -> void:
	if s == items.get(interaction_key, ""): return
	set_items({} if s.is_empty() else {interaction_key: s})

func _draw() -> void:
	if items.is_empty(): return
	var single := items.size() == 1
	var px := 22 if single else 18
	var gap := 24.0
	var widths := []
	var total := -gap
	for key in items:
		var w := maxf(32, ceilf(FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 17)
		var title := FONT.get_string_size(items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(Vector2(w, title))
		total += w + 9 + title + gap
	var x := floorf((size.x - total) * 0.5)
	var y := floorf(size.y * 0.5)
	var baseline := y + roundf((FONT.get_ascent(px) - FONT.get_descent(px)) * 0.5)
	draw_style_box(_back, Rect2(x - 17, y - 24, total + 34, 48))
	var i := 0
	for key in items:
		var w: Vector2 = widths[i]
		draw_style_box(_key, Rect2(x, y - 15, w.x, 30))
		draw_string(FONT, Vector2(x,baseline), key, HORIZONTAL_ALIGNMENT_CENTER, w.x, px, KEY)
		x += w.x + 9
		draw_string(FONT, Vector2(x,baseline), items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px, TEXT)
		x += w.y + gap
		i += 1
