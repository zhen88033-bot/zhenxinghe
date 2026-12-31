extends Control
## 互动与侧边快捷键共用一套键帽。只有内容或窗口大小改变时才重画。
@export var vertical := false

const KEY := Color("1f3e7a")  # 搪瓷蓝
const FONT := preload("res://资源/字体.tres")
const THEME := preload("res://资源/界面主题.tres")
var SIGN: Font = THEME.get_font("font", "KeyCap")
var items := {}
var interaction_key := "E"
var _key: StyleBox = THEME.get_stylebox("normal", "KeyCap")
var _cloth_key := StyleBoxFlat.new()
const THREAD := Color("e9e4d6")
const INDIGO := Color("1b2340")
## 梦里换成白布按键
var dreaming := false:
	set(v):
		if v == dreaming: return
		dreaming = v
		queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_cloth_key.bg_color = THREAD
	_cloth_key.set_corner_radius_all(3)

func set_items(values: Dictionary) -> void:
	items = values
	queue_redraw()

func prompt(s: String) -> void:
	if s == items.get(interaction_key, ""): return
	set_items({} if s.is_empty() else {interaction_key: s})

func _draw() -> void:
	if items.is_empty(): return
	var single := items.size() == 1
	var px := 21 if single else 17
	var kx := px - 1
	var gap := 22.0
	var widths := []
	var total := -gap
	var widest_key := 0.0
	for key in items:
		var w := maxf(30, ceilf(SIGN.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kx).x) + 18)
		var title := FONT.get_string_size(items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(Vector2(w, title))
		widest_key = maxf(widest_key, w)
		total += w + 9 + title + gap
	var pad := Vector2(20, 26) if dreaming else Vector2(16, 24)
	var stride := 36.0
	var rows_height := stride * (items.size() - 1) if vertical else 0.0
	var x := pad.x if vertical else floorf((size.x - total) * 0.5)
	var y := size.y - pad.y - rows_height if vertical else floorf(size.y * 0.5)
	var baseline := y + roundf((FONT.get_ascent(px) - FONT.get_descent(px)) * 0.5)
	var key_line := y - 1 + roundf((SIGN.get_ascent(kx) - SIGN.get_descent(kx)) * 0.5)
	var i := 0
	for key in items:
		var w: Vector2 = widths[i]
		draw_style_box(_cloth_key if dreaming else _key, Rect2(x, y - 15, w.x, 30))
		draw_string(SIGN, Vector2(x, key_line), key, HORIZONTAL_ALIGNMENT_CENTER, w.x, kx, INDIGO if dreaming else KEY)
		var title_x := x + (widest_key if vertical else w.x) + 9
		var pos := Vector2(title_x, baseline)
		draw_string_outline(FONT, pos, items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color("191714db"))
		draw_string(FONT, pos, items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		if vertical:
			y += stride
			baseline += stride
			key_line += stride
		else:
			x = title_x + w.y + gap
		i += 1
