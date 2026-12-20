extends ScrollContainer
## 只读页。保留设置页的字体与缩放，手柄或键盘也能通过页签切换。
const GROUPS := [
	["在村里", [
		["WASD / 鼠标", "走动 / 环顾四周"],
		["Shift / 空格", "跑步 / 跳跃"],
		["E / 左键", "对准物件互动、开关门"],
		["V", "第一、第三人称切换"]]],
	["枕河入梦", [
		["P", "指路到东院西间，再按取消"],
		["E", "天黑后对准炕上的星河枕"],
		["Z / X / T", "拨早 / 拨晚 / 暂停时间"],
		["R", "从梦中醒来"]]],
	["地图与远行", [
		["N", "地图点选目的地，右键取消"],
		["G / J", "进城或回村 / 城市的家"],
		["K / B / U", "十九中 / 附中 / 内大南校区"],
		["F / 滚轮", "自由飞行或落下 / 调速度"]]],
	["驾驶与飞行", [
		["E / L / 中键", "上下车 / 车灯 / 镜头回正"],
		["W S / A D", "加减速，长按 S 倒车 / 转向"],
		["空格 / C", "地面急刹，飞行上升 / 下降"],
		["Shift + W", "加速、破晓喷气、天隼加力"]]],
	["地铁", [
		["E", "进站、购票、过闸、乘直梯"],
		["空格 / 回车", "切换车速 / 跳过等待或行车"],
		["E / Q", "上下车 / 换乘站直梯旁换乘"],
		["出站", "乘直梯，过闸、安检，回街面"]]],
	["存档与显示", [
		["F5 / F9", "存档 / 连按两次读档"],
		["H / M", "隐藏提示 / 静音"],
		["F3 / F11", "帧率 / 全屏"],
		["Esc / F1", "设置 / 操作指南"]]],
]

func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 15)
	add_child(grid)
	for group in GROUPS:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(box)
		var heading := _label(box, group[0], Color("f6d69c"))
		heading.add_theme_font_size_override("font_size", 21)
		var line := HSeparator.new()
		box.add_child(line)
		for binding in group[1]:
			var row := HBoxContainer.new()
			box.add_child(row)
			var key := _label(row, binding[0], Color("9edfdc"))
			key.custom_minimum_size.x = 119
			_label(row, binding[1], Color("e7ebf5"))

func _label(parent: Control, words: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label
