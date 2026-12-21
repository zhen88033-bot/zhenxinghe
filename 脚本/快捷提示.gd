extends Control
## 互动与底部快捷键共用一套键帽：麻纸字条上排一溜小搪瓷牌。只有内容或窗口大小改变时才重画。

const KEY := Color("1f3e7a")  # 搪瓷蓝
const TEXT := Color("23201c")  # 墨
const FONT := preload("res://资源/字体.tres")
const THEME := preload("res://资源/界面主题.tres")
var SIGN: Font = THEME.get_font("font", "KeyCap")
var items := {}
var interaction_key := "E"
var _back := StyleBoxFlat.new()
var _key: StyleBox = THEME.get_stylebox("normal", "KeyCap")
var _cloth: StyleBox = THEME.get_stylebox("normal", "ClothSlip")
var _cloth_key := StyleBoxFlat.new()
const THREAD := Color("e9e4d6")
const INDIGO := Color("1b2340")
## 梦里换成蓝印花布：布条底、白布按键、白字
var dreaming := false:
	set(v):
		if v == dreaming: return
		dreaming = v
		queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_back.bg_color = Color("f7f0e0f0")
	_back.border_color = TEXT
	_back.set_border_width_all(2)
	_back.shadow_color = Color(TEXT, 0.25)
	_back.shadow_size = 1
	_back.shadow_offset = Vector2(3, 4)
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
	for key in items:
		var w := maxf(30, ceilf(SIGN.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kx).x) + 18)
		var title := FONT.get_string_size(items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(Vector2(w, title))
		total += w + 9 + title + gap
	var x := floorf((size.x - total) * 0.5)
	var y := floorf(size.y * 0.5)
	var baseline := y + roundf((FONT.get_ascent(px) - FONT.get_descent(px)) * 0.5)
	var key_line := y - 1 + roundf((SIGN.get_ascent(kx) - SIGN.get_descent(kx)) * 0.5)
	draw_style_box(_cloth if dreaming else _back, Rect2(x - 20, y - 26, total + 40, 52) if dreaming else Rect2(x - 16, y - 24, total + 32, 48))
	var i := 0
	for key in items:
		var w: Vector2 = widths[i]
		draw_style_box(_cloth_key if dreaming else _key, Rect2(x, y - 15, w.x, 30))
		draw_string(SIGN, Vector2(x, key_line), key, HORIZONTAL_ALIGNMENT_CENTER, w.x, kx, INDIGO if dreaming else KEY)
		x += w.x + 9
		draw_string(FONT, Vector2(x, baseline), items[key], HORIZONTAL_ALIGNMENT_LEFT, -1, px, THREAD if dreaming else TEXT)
		x += w.y + gap
		i += 1
