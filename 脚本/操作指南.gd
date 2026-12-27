extends ScrollContainer
var touch := false
## 只读页。保留设置页的字体与缩放，手柄或键盘也能通过页签切换。
const GROUPS := [
	["在村里", [
		["WASD / 鼠标", "走动 / 环顾四周"],
		["Shift / 空格", "跑步 / 跳跃"],
		["E / 左键", "对准物件互动、开关门"],
		["V / I", "切换视角 / 打开生活面板"],
		["1 / 2", "吃便当 / 喝水；灶台、外卖柜、钓位按 E"],
		["O", "出行：查公交怎么坐、打车、共享单车、停车、救援"],
		["Y", "掏出、收起手机。鼠标点屏幕，滚轮翻页，按着空处拖转头，WASD 照样走"],
		["手机相机", "鼠标取景，左键拍照，滚轮变焦，Esc 返回"],
		["抱着箱子 + E", "对准笼车、车尾、店门口放下；快递扫码出库后按 E 拆"],
		["按住 E", "在农场和自家菜园翻地、点种、收菜、挤奶、栽树；松手就停。手里有东西时按 E 放下"]]],
	["枕河入梦", [
		["P", "指路到东院西间，再按取消"],
		["E", "天黑后对准炕上的星河枕"],
		["Z / X / T", "拨早 / 拨晚 / 暂停时间"],
		["R", "从梦中醒来"]]],
	["地图与远行", [
		["N", "地图点选目的地，右键取消"],
		["G / J", "进城或回村 / 城市的家"],
		["K / B / U", "星河中学 / 星河高级中学 / 星河大学南校区"],
		["F / 滚轮", "自由飞行或落下 / 调速度"]]],
	["驾驶与飞行", [
		["E / L / 中键", "上下车 / 车灯 / 镜头回正"],
		["W S / A D", "加减速，长按 S 倒车 / 转向"],
		["对准路上的车 + E", "招手让它停，停稳再按就跟司机借来开；用完停路边就行"],
		["准星对着车里的东西 + E", "喇叭、收音机、顶灯、双闪、手套箱、遮阳板、车窗，停稳了还能换到副驾"],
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

const TOUCH_GROUPS := [
	["在村里", [["左侧摇杆","移动，推到底加速"], ["右侧滑动","环顾四周"], ["互动","对准物件，开门或上下车"], ["视角","切换第一、第三人称"]]],
	["枕河入梦", [["地图","选择星河枕，跟着金色星标走"], ["更多","按住快进或倒时，拨到夜里"], ["互动","对准西间炕上的星河枕"], ["醒来","回到睡前的位置"]]],
	["日常生活", [["人生","看近况、过日子、做决定、去学校"], ["吃饭 / 喝水","随时吃便当、喝水"], ["互动","灶台做饭，外卖柜接单交付，河边钓鱼"], ["生活","买补给、洗漱、睡觉"], ["跳过","结束当前生活动画"]]],
	["驾驶与飞行", [["摇杆","向前加速，向后刹车或倒车"], ["急刹","迅速停车"], ["互动","对准路上的车招手，停稳后借来开"], ["回正","镜头朝向车头"], ["飞行","可上升、下降、调速度"]]],
	["地铁", [["互动","进站、过闸、乘直梯、上下车"], ["变速","切换原速和快速行车"], ["跳过","跳过等待或行车"], ["换乘","在换乘站直梯旁操作"]]],
	["上学与作业", [["起身","课上到一半也能离开座位"], ["听讲、举手等","坐着时左边一排，随时换"], ["1 / 2 / 3","答题、写作业选答案"], ["交换、结伴等","对准同学时右边出现"]]],
	["地图与远行", [["地图","点地名或空白处开始导航"], ["＋ / －","放大或缩小地图"], ["更多","进城、回村、回家、去学校"], ["设置","暂停、存档或读档"]]],
]

func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 15)
	add_child(grid)
	for group in TOUCH_GROUPS if touch else GROUPS:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(box)
		var heading := _label(box, group[0], Color("b8322a"))
		heading.add_theme_font_size_override("font_size", 21)
		var line := HSeparator.new()
		box.add_child(line)
		for binding in group[1]:
			var row := HBoxContainer.new()
			box.add_child(row)
			var key := _label(row, binding[0], Color("1f3e7a"))
			key.custom_minimum_size.x = 119
			key.add_theme_font_override("font", preload("res://资源/界面主题.tres").get_font("font", "KeyCap"))
			_label(row, binding[1], Color("23201c"))

func _label(parent: Control, words: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label
