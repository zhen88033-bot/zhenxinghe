extends RefCounted
## 界面统一用的几样东西：麻纸、墨、搪瓷蓝、窗花红，炕围框面板，搪瓷牌按钮，压在框上的签条。
## 生活面板、地图、设置最早定下这套样子；后来加的人生、出行、地铁、课堂都从这里取，免得各画各的。
const THEME := preload("res://资源/界面主题.tres")
const FONT := preload("res://资源/字体.tres")
const Kang := preload("res://脚本/炕围框.gd")

const PAPER := Color("efe6d2")  # 麻纸
const SLIP := Color("f7f0e0")  # 字条
const INK := Color("23201c")  # 墨
const MUTED := Color("5c5347")  # 淡墨
const WORN := Color("8a7e68")  # 旧纸边
const RED := Color("b8322a")  # 窗花红，只在告急、提醒和要紧处用
const BLUE := Color("1f3e7a")  # 搪瓷蓝
const SHADE := Color(0.137, 0.125, 0.11, 0.55)  # 打开面板时压暗身后的画面
const NIGHT := Color(0.02, 0.024, 0.05)  # 幕布
const NIGHT_TEXT := Color(0.91, 0.89, 0.84)  # 幕布上的字

## 面板里用的搪瓷牌：不画窗花，左边距收窄；暂时不能用的只褪色，不磕角。
static func enamel(b: Button, font_size := 19, margin := 18.0, extra_height := 0.0) -> Button:
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style: StyleBox = THEME.get_stylebox(state, "Button").duplicate()
		style.content_margin_left = margin
		style.content_margin_right = margin
		style.content_margin_top += extra_height
		style.content_margin_bottom += extra_height
		if state == "disabled": style.chipped = false
		b.add_theme_stylebox_override(state, style)
	return b

## 炕围框，色带跟季节换（0 春 1 夏 2 秋 3 冬）。
static func kang(season := 3) -> StyleBox:
	var k := Kang.new()
	k.season(season)
	return k

## 加粗一号的正文字体，签条和数字用。
static func bold() -> FontVariation:
	var f := FontVariation.new()
	f.base_font = FONT
	f.variation_embolden = 0.9
	return f

## 压在面板上沿正中的签条，两头削尖。at 是签条中心。
static func tag(ci: CanvasItem, at: Vector2, words: String, font: Font, font_size := 24) -> void:
	var w := maxf(128.0, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 64)
	var h := w / 2
	var tip := PackedVector2Array([at + Vector2(-h, 0), at + Vector2(-h + 12, -20), at + Vector2(h - 12, -20),
		at + Vector2(h, 0), at + Vector2(h - 12, 20), at + Vector2(-h + 12, 20)])
	ci.draw_colored_polygon(tip, PAPER)
	tip.append(tip[0])
	ci.draw_polyline(tip, INK, 2, true)
	ci.draw_string(font, at + Vector2(-h, font_size * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, INK)

## 平铺的一张字条：墨边、落影。
static func slip(ci: CanvasItem, rect: Rect2, fill := SLIP) -> void:
	ci.draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(INK, 0.22))
	ci.draw_rect(rect, fill)
	ci.draw_rect(rect, INK, false, 2)

## 面板里的小标题：一枚红菱形后面跟一行淡墨字。
static func section(words: String, tint := MUTED, font_size := 18) -> Label:
	var label := Label.new()
	label.text = "◆  " + words
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label
