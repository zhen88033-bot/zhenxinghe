extends CanvasLayer
## 每个场景一份。数值项依次为标题、默认值、下限、上限、步长、单位。
signal closed
signal save_asked
signal load_asked
signal menu_asked
signal quitting  ## 退出前通知一声，村里借此自动存档
static func mobile() -> bool:
	return OS.has_feature("android") or OS.has_environment("DREAM_TOUCH")

## 横屏 expand 下，用实际画布大小换算四边内缩；切换方向时可能短暂拿到旧尺寸。
static func safe_rect(view: Vector2) -> Rect2:
	var full := Rect2(Vector2.ZERO,view)
	if OS.has_environment("DREAM_TEST") and Engine.has_meta("test_safe_rect"):
		return Engine.get_meta("test_safe_rect")
	if not OS.has_feature("android"): return full
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0 or win.y <= 0: return full
	var area := Rect2(DisplayServer.get_display_safe_area())
	area.position -= Vector2(DisplayServer.window_get_position())
	area = area.intersection(Rect2(Vector2.ZERO,win))
	if area.size.x < win.x*0.7 or area.size.y < win.y*0.7: return full
	return Rect2(area.position*view/win,area.size*view/win)

## 不锁鼠标：触屏，或者在跑测试。用 --script 启动时主循环上挂着脚本，忘了设 DREAM_TEST 也认得出来
static func free_mouse() -> bool:
	return mobile() or OS.has_environment("DREAM_TEST") or Engine.get_main_loop().get_script() != null

const MOBILE_DEFAULTS := {"fps":false, "cap":1, "scale":70, "msaa":0, "ao":false, "volume_fog":false, "distance":30, "shadow":true, "ssil":false, "tonemap":4}
const FILE := "user://settings.cfg"
const CAPS := [0, 30, 45, 60, 75, 90, 120, 144, 165, 240, 200]
const DESKTOP_DEFAULTS := {"cap":6, "vsync":false, "msaa":0, "fxaa":false, "taa":false, "ao":false, "ssil":false, "volume_fog":false, "lod":2}
const SESSION := ["season", "weather"]  # 只管眼下这一局，不存进设置文件、不随“恢复默认”重置
const MOONS := [-1, 0, 40, 90, 135, 180, 270, 318]  # 和“月相”的选项一一对应，度；-1 照电脑的日期算
const BUSES := {"Doors":"doors", "Trike":"trike", "Yard":"yard", "Weather":"weather_sound",
	"Thunder":"thunder", "Street":"street", "Announcements":"speech", "Metro":"metro", "Actions":"actions"}
const DESKTOP_ONLY := ["steady", "fullscreen", "vsync", "taa", "taa_sharp", "fsr2", "ao", "ao_strength", "volume_fog", "volume_density",
	"ssil", "ssr", "window_size", "borderless", "always_top", "pause_background", "background_mute", "mouse_use", "wheel_reverse", "map_scroll", "auto_run"]
## 人生里锁成默认值的项：速度、需求、车损、时间和天气都关系到平衡。自由探索照旧能调
const LIFE_LOCKED := ["walk", "run", "jump", "fly", "boost", "hunger", "thirst", "energy", "hygiene", "mood",
	"health_loss", "recovery", "rest", "fuel_rate", "wear", "damage", "running", "minutes", "scrub", "season", "weather"]
const WINDOWS := [Vector2i.ZERO, Vector2i(960,540), Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440)]
# 备用键只使用没有游戏快捷键的物理键，保留原按键及指南。
const ALT_KEYS := [KEY_NONE, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0,
	KEY_KP_0, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9,
	KEY_COMMA, KEY_PERIOD, KEY_SLASH, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_MINUS, KEY_EQUAL]
const ALT_NAMES := ["未绑定", "3", "4", "5", "6", "7", "8", "9", "0", "小键盘 0", "小键盘 1",
	"小键盘 2", "小键盘 3", "小键盘 4", "小键盘 5", "小键盘 6", "小键盘 7", "小键盘 8", "小键盘 9",
	",", ".", "/", "[", "]", "-", "="]
const PRIMARY := {"forward":KEY_W, "backward":KEY_S, "left":KEY_A, "right":KEY_D, "sprint_key":KEY_SHIFT,
	"jump_key":KEY_SPACE, "descend":KEY_C, "use_key":KEY_E, "camera_key":KEY_V, "fly_key":KEY_F,
	"lamp_key":KEY_L, "map_key":KEY_N, "phone_key":KEY_Y, "daily_key":KEY_I, "travel_key":KEY_O}
const PAGES := {
	"显示": {
		"fps": ["帧率显示    F3", true],
		"ms": ["显示平均帧时", false],
		"corner": ["统计位置", 0, ["左上", "右上", "左下", "右下"]],
		"fullscreen": ["全屏    F11", false],
		"pause_background": ["切到后台时暂停", true],
		"window_size": ["窗口大小（窗口模式）", 2, ["沿用当前", "960 × 540", "1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440"]],
		"borderless": ["无边框窗口", false],
		"always_top": ["窗口置顶", false],
		"vsync": ["垂直同步", true],
		"cap": ["帧率上限", 0, ["不限", "30", "45", "60", "75", "90", "120", "144", "165", "240", "200"]],
		"steady": ["自动稳帧（忙时自动降渲染比例）", true],
		"scale": ["3D 渲染比例", 100, 50, 150, 5, "%"],
		"msaa": ["多重采样", 1, ["关闭", "2×", "4×", "8×"]],
		"fxaa": ["快速抗锯齿 FXAA", false],
		"lod": ["模型细节（LOD 像素阈值）", 1, 0, 5, 0.5, " px"],
		"deband": ["减少色带", false],
		"sharp_bias": ["纹理 Mipmap 偏移", 0, -1, 1, 0.1, ""],
		"taa": ["时间抗锯齿 TAA", false],
		"taa_sharp": ["TAA 锐化（开 TAA 时有效）", 100, 0, 200, 10, "%"],
		"fsr2": ["FSR 2 抗锯齿与放大（代替 TAA）", false],
	},
	"光影": {
		"lamp": ["村灯亮度", 100, 0, 200, 5, "%"],
		"shadow": ["日光、月光与星光阴影", true],
		"distance": ["阴影距离", 72, 12, 180, 2, " 米"],
		"ao": ["环境光遮蔽", true],
		"ao_strength": ["遮蔽强度", 2.2, 0, 4, 0.1, ""],
		"ssil": ["屏幕空间间接光", true],
		"ssr": ["屏幕空间反射", false],
		"fog_density": ["远景雾浓度", 100, 0, 200, 5, "%"],
		"volume_density": ["体积雾浓度", 100, 0, 200, 5, "%"],
		"fog": ["远景雾", true],
		"volume_fog": ["体积雾", true],
		"glow": ["辉光强度", 50, 0, 150, 5, "%"],
		"bloom": ["泛光", 2, 0, 100, 1, "%"],
		"tonemap": ["色调映射", 4, ["线性", "Reinhard", "Filmic", "ACES", "AgX"]],
		"brightness": ["画面亮度", 100, 50, 150, 5, "%"],
		"exposure": ["曝光", 100, 50, 200, 5, "%"],
		"contrast": ["对比度", 100, 50, 150, 5, "%"],
		"saturation": ["饱和度", 100, 0, 200, 5, "%"],
	},
	"声音": {
		"mute": ["静音    M", false],
		"master": ["主音量", 100, 0, 100, 1, "%"],
		"music": ["背景音乐", 35, 0, 100, 1, "%"],
		"background_mute": ["切到后台时静音", false],
		"weather_sound": ["风沙与雨声", 100, 0, 100, 1, "%"],
		"thunder": ["雷声", 100, 0, 100, 1, "%"],
		"street": ["鸣笛、汽笛与叫卖", 100, 0, 100, 1, "%"],
		"speech": ["到站广播", 100, 0, 100, 1, "%"],
		"metro": ["地铁行车与提示音", 100, 0, 100, 1, "%"],
		"actions": ["生活动作", 100, 0, 100, 1, "%"],
		"wind": ["夜风", 100, 0, 100, 1, "%"],
		"bugs": ["虫鸣", 100, 0, 100, 1, "%"],
		"steps": ["脚步", 100, 0, 100, 1, "%"],
		"doors": ["开关门", 100, 0, 100, 1, "%"],
		"trike": ["车辆", 100, 0, 100, 1, "%"],
		"yard": ["院里", 100, 0, 100, 1, "%"],
	},
	"操控": {
		"fov": ["垂直视野", 72, 45, 110, 1, "°"],
		"sense": ["视角基础灵敏度", 100, 10, 300, 5, "%"],
		"invert": ["反转上下视角", false],
		"bob": ["走路镜头起伏", 100, 0, 150, 5, "%"],
		"newborn": ["刚出生时视野模糊", true],
		"invert_x": ["反转左右视角", false],
		"pitch_gain": ["纵向灵敏度倍率", 100, 10, 200, 5, "%"],
		"mouse_use": ["鼠标左键互动", true],
		"wheel_reverse": ["反转飞行调速滚轮", false],
		"auto_run": ["默认跑步（Shift 改为走）", false],
		"walk": ["步行速度", 2.6, 1, 4, 0.1, " 米/秒"],
		"run": ["跑步速度", 5.4, 4, 10, 0.1, " 米/秒"],
		"jump": ["起跳速度", 4.6, 3, 8, 0.1, " 米/秒"],
		"fly": ["飞行速度", 9, 2, 80, 1, " 米/秒"],
		"boost": ["飞行加速倍率", 2.6, 1, 4, 0.1, "×"],
	},
	"按键": {
		"forward": ["前进 W · 备用键", 0, ALT_NAMES],
		"backward": ["后退 S · 备用键", 0, ALT_NAMES],
		"left": ["向左 A · 备用键", 0, ALT_NAMES],
		"right": ["向右 D · 备用键", 0, ALT_NAMES],
		"sprint_key": ["加速 Shift · 备用键", 0, ALT_NAMES],
		"jump_key": ["跳跃 / 刹车 空格 · 备用键", 0, ALT_NAMES],
		"descend": ["下降 C · 备用键", 0, ALT_NAMES],
		"use_key": ["互动 E · 备用键", 0, ALT_NAMES],
		"camera_key": ["切换视角 V · 备用键", 0, ALT_NAMES],
		"fly_key": ["自由飞行 F · 备用键", 0, ALT_NAMES],
		"lamp_key": ["车灯 L · 备用键", 0, ALT_NAMES],
		"map_key": ["地图 N · 备用键", 0, ALT_NAMES],
		"phone_key": ["手机 Y · 备用键", 0, ALT_NAMES],
		"daily_key": ["生活 I · 备用键", 0, ALT_NAMES],
		"travel_key": ["出行 O · 备用键", 0, ALT_NAMES],
	},
	"视角": {
		"third": ["初始第三人称（新游戏）", false],
		"shoulder": ["第三人称肩位", 0, ["右肩", "左肩", "居中"]],
		"follow": ["步行跟随距离", 3.25, 1, 8, 0.25, " 米"],
		"pullback": ["避障后拉远速度", 100, 10, 250, 5, "%"],
		"breathing": ["虚弱时镜头起伏", true],
		"fly_response": ["自由飞行响应速度", 100, 25, 250, 5, "%"],
		"jet_fov": ["破晓加力视野增量", 9, 0, 20, 1, "°"],
	},
	"驾驶": {
		"car_distance": ["车辆跟随距离", 6, 3, 15, 0.5, " 米"],
		"dawn_distance": ["破晓跟随距离", 8, 4, 20, 0.5, " 米"],
		"sky_distance": ["天隼跟随距离", 15, 8, 35, 1, " 米"],
		"recenter": ["第三人称自动回正视角", true],
		"delay": ["回正等待时间", 1.2, 0, 5, 0.1, " 秒"],
		"center_rate": ["自动回正速度", 100, 10, 250, 5, "%"],
		"steering": ["地面转向响应", 100, 25, 200, 5, "%"],
		"reverse_delay": ["刹停后倒车等待", 250, 0, 1000, 25, " 毫秒"],
		"fuel_rate": ["地面车辆能耗", 100, 0, 300, 5, "%"],
		"wear": ["行驶磨损", 100, 0, 300, 5, "%"],
		"damage": ["碰撞损耗", 100, 0, 200, 5, "%"],
		"dashboard": ["车辆仪表", true],
		"mirror": ["车内和左右后视镜实时反射", true],
		"units": ["仪表速度单位", 0, ["公里/小时", "英里/小时", "米/秒"]],
	},
	"天气": {
		"weather": ["当日天气（联动季节）", 0, ["自动", "春 · 杨柳絮", "春 · 沙尘", "夏 · 晴", "夏 · 雷雨", "夏 · 雨后", "秋 · 落叶", "冬 · 降雪", "冬 · 晴雪"]],
		"flash": ["闪电亮度", 100, 0, 100, 5, "%"],
		"breath": ["冬季呼气白雾", true],
		"pollen": ["杨柳絮密度", 100, 0, 150, 5, "%"],
		"dust": ["沙尘粒子密度", 100, 0, 150, 5, "%"],
		"rain": ["雨滴密度", 100, 0, 150, 5, "%"],
		"leaves": ["落叶密度", 100, 0, 150, 5, "%"],
		"snow": ["雪花密度", 100, 0, 150, 5, "%"],
	},
	"生活": {
		"rich": ["无限钱（关掉后恢复原来的余额）", false],
		"needs_hud": ["生存状态栏", true],
		"hunger": ["饱腹消耗", 100, 0, 200, 5, "%"],
		"thirst": ["水分消耗", 100, 0, 200, 5, "%"],
		"energy": ["精力消耗", 100, 0, 200, 5, "%"],
		"hygiene": ["卫生消耗", 100, 0, 200, 5, "%"],
		"mood": ["心情消耗", 100, 0, 200, 5, "%"],
		"health_loss": ["饥渴疲劳造成的伤害", 100, 0, 200, 5, "%"],
		"recovery": ["自然健康恢复", 100, 0, 200, 5, "%"],
		"rest": ["睡眠精力恢复", 100, 0, 200, 5, "%"],
	},
	"地图": {
		"minimap": ["小地图", true],
		"map_opacity": ["小地图不透明度", 100, 20, 100, 5, "%"],
		"map_zoom": ["小地图缩放", 100, 50, 250, 5, "%"],
		"map_labels": ["小地图地名", true],
		"rail": ["地铁线路图层", true],
		"grid": ["地图网格", true],
		"marker": ["场景导航标记", true],
		"map_scroll": ["反转大地图滚轮", false],
	},
	"触屏": {
		"pad_opacity": ["触控不透明度", 100, 20, 100, 5, "%"],
		"deadzone": ["摇杆死区", 10, 0, 40, 1, "%"],
		"stick_range": ["摇杆推满距离", 100, 50, 140, 5, "%"],
		"sprint": ["摇杆加速阈值", 96, 50, 100, 1, "%"],
		"swipe": ["滑动视角倍率", 100, 10, 300, 5, "%"],
	},
	"昼夜": {
		"season": ["当前季节（立刻换季）", 0, ["春", "夏", "秋", "冬"]],
		"start": ["进村日期（下次进村）", 5, ["今天", "春（4月15日）", "夏（7月15日）", "秋（10月1日）", "冬（1月15日）", "随机四季"]],
		"arrival": ["进村时刻（下次进村）", -5, -5, 1435, 5, ""],
		"running": ["时间流动    T", true],
		"minutes": ["昼夜周期（1440 与现实同速）", 24, 1, 1440, 1, " 分钟"],
		"scrub": ["拨时速度    Z / X", 1.5, 0.1, 6, 0.1, " 小时/秒"],
		"ambient": ["清醒时夜间亮度", 34, 0, 100, 1, "%"],
		"star": ["清醒时星光强度", 15, 0, 100, 1, "%"],
		"moon": ["月相", 0, ["今天的真实月相", "新月（初一）", "娥眉月（初四）", "上弦月（初八）", "盈凸月（十二）", "满月（十五）", "下弦月（廿三）", "残月（廿七）"]],
		"moonlight": ["清醒时月光强度", 70, 0, 100, 1, "%"],
		"moon_size": ["月亮大小（真实为 1）", 3, 1, 8, 0.1, " 倍"],
		"galaxy": ["清醒时银河亮度", 100, 0, 250, 5, "%"],
		"flies": ["萤火虫", true],
		"smoke": ["炊烟", true],
	},
	"提示": {
		"hud": ["显示提示    H", true],
		"keys": ["操作指引", true],
		"places": ["地名提示", true],
		"interaction": ["互动提示", true],
		"clock": ["显示村中时间", false],
		"tips_time": ["操作指引时长", 100, 25, 300, 5, "%"],
		"message_time": ["消息停留时长", 100, 25, 300, 5, "%"],
		"stats_size": ["统计字号", 20, 14, 34, 1, " px"],
		"stats_bg": ["统计背景不透明度", 76, 0, 100, 1, "%"],
		"dot_color": ["准星颜色", 0, ["白色", "青色", "金色", "红色", "绿色"]],
		"dot_opacity": ["准星不透明度", 100, 10, 100, 5, "%"],
		"dot": ["中心准星", false],
		"size": ["准星直径", 5, 2, 14, 1, " 像素"],
	},
}

static var _window_ready := false  ## 封面上已经按设置摆好窗口。进村时不再摆一遍，免得搭到一半闪一下，也不动玩家自己拉的大小
var _background := false
var _defaults := {}
var v := {}
var eff := {}  ## 实际生效的值：人生里 LIFE_LOCKED 换成默认值，其余同 v
var life_lock := false
var panel := ColorRect.new()
var stats := Label.new()
var dot := Panel.new()
var _steady := preload("res://脚本/稳帧.gd").new()
var _sharpen := CanvasLayer.new()  ## TAA 后面的锐化，垫在所有界面下面
var player: Player
var day: DayNight
var _rows := {}
var _tabs := TabContainer.new()
var _guide := preload("res://脚本/操作指南.gd").new()
var _last_page := 0
var _reset: Button
var _save := Timer.new()
var _status := Label.new()
var _saves := HBoxContainer.new()  # 存档、读档，进了村才有
var _home: Button  # 返回主菜单，同上
var _elapsed := 0.0
var _started := Time.get_ticks_msec()
var _wind: AudioStreamPlayer
var _wind_db: float
var _step_db: float
const PAPER := Color("efe6d2")
const SLIP := Color("f7f0e0")
const INK := Color("23201c")
const MUTED := Color("5c5347")
const BLUE := Color("1f3e7a")
const RED := Color("b8322a")
var _kang: StyleBox = preload("res://脚本/炕围框.gd").new()
var _on: Dictionary = {}  # “开启”时的搪瓷牌：蓝底白字

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if not OS.has_environment("DREAM_BENCHMARK"): cfg.load(FILE)
	# 从 200 帧默认版升级时只迁移一次，之后手动选回 200 仍能保存。
	if not mobile() and cfg.has_section_key("settings", "fps200_version") and not cfg.has_section_key("settings", "cap30_restored"):
		if cfg.get_value("settings", "cap", -1) == CAPS.find(200):
			cfg.set_value("settings", "cap", DESKTOP_DEFAULTS.cap)
	# 更早的版本同时迁移旧桌面光影组合。
	if not mobile() and not cfg.has_section_key("settings", "fps200_version"):
		var previous := 1 if cfg.has_section_key("settings", "cap30_version") else 6
		if cfg.get_value("settings", "cap", previous) == previous:
			cfg.set_value("settings", "cap", DESKTOP_DEFAULTS.cap)
			if not cfg.get_value("settings", "taa", false) and cfg.get_value("settings", "fxaa", true):
				cfg.set_value("settings", "fxaa", false)
			if cfg.get_value("settings", "shadow", true) and cfg.get_value("settings", "ao", true) and cfg.get_value("settings", "ssil", true):
				for key in ["shadow", "ao", "ssil"]: cfg.set_value("settings", key, false)
	# 默认上限提到 120 帧：还停在旧默认的 30、或选了 60 的，调上来一次，之后手动改回去的照样保留
	if not mobile() and not cfg.has_section_key("settings", "cap120_version") and cfg.get_value("settings", "cap", -1) in [CAPS.find(30), CAPS.find(60)]:
		cfg.set_value("settings", "cap", DESKTOP_DEFAULTS.cap)
	# 影子改用替身投以后省了一大半，重新默认打开。只迁移一次、只动上一版整组关掉的，之后手动关掉的照样保留
	if not mobile() and not cfg.has_section_key("settings", "shade_version") and not ["shadow", "ao", "ssil"].any(func(key: String) -> bool: return cfg.get_value("settings", key, false)):
		cfg.set_value("settings", "shadow", true)
	# 旧版会把整页默认值一起写入配置，只迁移原来的默认组合。
	if not cfg.has_section_key("settings", "arrival_version") and cfg.get_value("settings", "start", 0) == 0 and cfg.get_value("settings", "arrival", 1290) == 1290:
		cfg.set_value("settings", "start", 5)
		cfg.set_value("settings", "arrival", -5)
	if not mobile() and not cfg.has_section_key("settings", "light_version") and cfg.get_value("settings", "tonemap", 3) == 3:
		cfg.set_value("settings", "tonemap", 4)
	for page in PAGES.values():
		for key in page:
			var spec: Array = page[key]
			_defaults[key] = (MOBILE_DEFAULTS if mobile() else DESKTOP_DEFAULTS).get(key, spec[1])
			var value = _defaults[key] if key in SESSION or (mobile() and key in DESKTOP_ONLY) else cfg.get_value("settings", key, _defaults[key])
			if spec.size() == 2:
				v[key] = value if value is bool else _defaults[key]
			else:
				if not (value is float or value is int) or not is_finite(value): value = _defaults[key]
				v[key] = clampi(int(value), 0, spec[2].size()-1) if spec.size() == 3 else clampf(value, spec[2], spec[3])
	_refresh_eff()
	_bind_keys()
	add_child(_save)
	_save.one_shot = true
	_save.timeout.connect(_flush)
	var sharp := ColorRect.new()
	sharp.set_anchors_preset(Control.PRESET_FULL_RECT)
	sharp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sharp.material = ShaderMaterial.new()
	sharp.material.shader = preload("res://着色器/锐化.gdshader")
	_sharpen.layer = -100
	_sharpen.hide()
	_sharpen.add_child(sharp)
	add_child(_sharpen)
	add_child(_steady)
	_build()
	if OS.has_environment("DREAM_BENCHMARK"):
		hide()
		return
	_apply_display(true, not _window_ready)
	_window_ready = true
	_apply_sound()
	_update_stats()

func start_clock(new_life := false) -> void:
	var today := DayNight.today()
	var year: int = Time.get_date_dict_from_unix_time(today * 86400).year
	if new_life or v.start == 5:
		day.date = DayNight.random_date(year)
	elif v.start == 0:
		day.date = today
	else:
		day.date = DayNight.day_of(year, [4, 7, 10, 1][v.start - 1], [15, 15, 1, 15][v.start - 1])
	day.preview = -1
	day.hour = randi_range(0, 1439) / 60.0 if new_life or v.arrival < 0 else v.arrival / 60.0
	_set_moon()
	_sync_season()

func bind_world(p: Player, d: DayNight) -> void:
	player = p
	day = d
	_wind = day.get_node("../夜风")
	_wind_db = _wind.volume_db
	_step_db = player.steps.volume_db
	start_clock()
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for sound in day.owner.find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.get_parent() is Door: sound.bus = "Doors"
		elif sound.get_parent() is DriveVehicle: sound.bus = "Trike"
	_saves.show()
	_home.show()
	day.flow_changed.connect(func(on): change("running", on))
	# 滚轮能调到每秒 1500 米，这里只记住起飞时用得上的部分，不去改正在飞的速度
	player.speed_changed.connect(func(speed):
		if life_lock: return
		v.fly = minf(speed, PAGES["操控"].fly[3])
		_refresh_eff()
		_sync("fly")
		_save.start(0.35))
	_apply_sound()
	_apply_world()
	_update_stats()

## window：连窗口模式、大小、置顶和垂直同步一起设
func _apply_display(resize := false, window := true) -> void:
	var w := get_window()
	if window and not mobile() and DisplayServer.get_name() != "headless" and not OS.has_environment("DREAM_TEST"):
		var mode := Window.MODE_FULLSCREEN if v.fullscreen else Window.MODE_WINDOWED
		if w.mode != mode: w.mode = mode
		w.always_on_top = v.always_top and not v.fullscreen
		if not v.fullscreen:
			w.borderless = v.borderless
			if resize and v.window_size > 0:
				var area := DisplayServer.screen_get_usable_rect(w.current_screen)
				var preferred: Vector2i = WINDOWS[v.window_size]
				var limit := area.size - Vector2i(32, 80)
				var ratio := minf(1.0, minf(float(limit.x)/preferred.x, float(limit.y)/preferred.y))
				w.size = Vector2i(Vector2(preferred) * ratio)
				w.position = area.position + (area.size - w.size) / 2
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = CAPS[v.cap]
	w.msaa_3d = v.msaa
	w.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	if not _steady.scaled.is_connected(_sharp): _steady.scaled.connect(_sharp)
	# 测试里要固定的画面和 60 步物理，设了 DREAM_STEADY 才放开
	_steady.setup(v.steady and not mobile() and DisplayServer.get_name() != "headless" and (not OS.has_environment("DREAM_TEST") or OS.has_environment("DREAM_STEADY")),
		Engine.max_fps, v.scale / 100.0, v.taa and not mobile(), v.fsr2 and not mobile())
	(_sharpen.get_child(0) as ColorRect).material.set_shader_parameter("amount", v.taa_sharp * 0.02)
	w.mesh_lod_threshold = v.lod
	w.use_debanding = v.deband
	w.texture_mipmap_bias = v.sharp_bias

func _sharp(scaled: bool) -> void: _sharpen.visible = not scaled and v.taa and not v.fsr2 and not mobile() and v.taa_sharp > 0

func _gain(percent: float) -> float:
	return linear_to_db(percent / 100.0) if percent > 0 else -100.0

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_background = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		if v.has("mute"): _apply_mute()

func _apply_mute() -> void:
	AudioServer.set_bus_mute(0, v.mute or v.master == 0 or (_background and v.background_mute))

func _apply_sound() -> void:
	_apply_mute()
	AudioServer.set_bus_volume_db(0, _gain(v.master))
	# 用路径找，不直接写 BackgroundMusic：--script 跑测试时脚本先编译，那会儿全局节点还没登记
	var music := get_node_or_null("/root/BackgroundMusic")
	if music: music.set_level(v.music)
	if not day: return
	_wind.volume_db = _wind_db + _gain(v.wind)
	player.steps.volume_db = _step_db + _gain(v.steps)
	for bus in BUSES:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), _gain(v[BUSES[bus]]))
	day.cricket_gain_db = _gain(v.bugs)
	day.refresh_crickets()

func _apply_world(page := "") -> void:
	if not day: return
	if page == "":
		player.secondary_keys = _secondary
		player.preferences = eff
		player.third_person = v.third
		player.life.preferences = eff
	if page == "" or page == "操控":
		player.base_fov = v.fov
		player.cam.fov = v.fov
		player.mouse_sense = 0.00215 * v.sense / 100.0
		player.invert_y = v.invert
		player.bob_scale = v.bob / 100.0
		if not life_lock:  # 人生里步速、起跳按年龄算，由 人生.gd 摆
			player.walk_speed = eff.walk
			player.run_speed = eff.run
			player.jump_speed = eff.jump
		if page == "": player.fly_speed = eff.fly
		player.boost = eff.boost
	if page == "" or page == "光影":
		var env := day.world.environment
		env.ssao_enabled = v.ao and not mobile()
		env.ssao_intensity = v.ao_strength
		env.ssil_enabled = v.ssil and not mobile()
		env.ssr_enabled = v.ssr and not mobile()
		env.ssil_radius = 6.0
		env.ssil_intensity = 1.3
		day.tone = v.tonemap
		day.exposure = v.exposure / 100.0
		day.look = Vector3(v.brightness, v.contrast, v.saturation) / 100.0
		day.refresh_tone()
		env.glow_bloom = v.bloom / 100.0
		day.fog_scale = v.fog_density / 100.0
		day.volume_scale = v.volume_density / 100.0
		env.fog_enabled = v.fog
		env.volumetric_fog_enabled = v.volume_fog and not mobile()
		env.glow_enabled = v.glow > 0
		env.glow_intensity = v.glow / 100.0
		day.shadow_distance = v.distance
		day.shadows = v.shadow
		for light in [day.sunlight, day.starlight]:
			light.shadow_enabled = v.shadow
		day.set_shadow_reach(v.distance)
		day.lamp_scale = v.lamp / 100.0
	if page == "" or page == "昼夜":
		day.running = eff.running
		day.day_minutes = eff.minutes
		day.scrub_speed = eff.scrub
		day.night_ambient = v.ambient / 100.0
		day.night_starlight = v.star / 100.0
		day.night_moonlight = v.moonlight / 100.0
		day.moon_scale = v.moon_size
		day.show_fireflies = v.flies
		if day.smoke: day.smoke.visible = v.smoke
		day.world.environment.sky.sky_material.set_shader_parameter("milky_light", 2.1 * v.galaxy / 100.0)
	if page != "操控": day.refresh_settings()

func _set_moon() -> void:
	if day: day.set_moon(MOONS[v.moon] if v.moon > 0 else DayNight.real_moon(day.unix_time()).x)

## 季节跟着眼下的日期走（F6 换季、时间流过都会变）；没进村时不能调
func _sync_season() -> void:
	if not _rows.has("season"): return
	_rows.season[0].disabled = day == null or life_lock
	_rows.weather[0].disabled = day == null or life_lock
	if day:
		v.season = day.quarter()
		v.weather = day.preview + 1
	_sync("weather")
	_sync("season")

var _secondary := {}

func _bind_keys() -> void:
	_secondary.clear()
	if mobile(): return
	for name_key in PRIMARY:
		var code: Key = ALT_KEYS[v[name_key]]
		if code == KEY_NONE: continue
		if _secondary.has(code):
			v[name_key] = 0
			continue
		_secondary[code] = PRIMARY[name_key]

## 人生开始或结束时调用：锁住或放开 LIFE_LOCKED 里的项
func set_life_lock(on: bool) -> void:
	life_lock = on
	_refresh_eff()
	if day:
		day.locked_time = on
		if on and day.preview != -1:  # 人生里天气照季节自然变
			day.preview = -1
			_sync_season()
		_apply_world()
	if player: player.fly_speed = eff.fly
	for key in LIFE_LOCKED: _sync(key)
	_sync_season()

func _refresh_eff() -> void:
	for key in v: eff[key] = _defaults[key] if life_lock and key in LIFE_LOCKED and key not in SESSION else v[key]

func change(key: String, value: Variant) -> void:
	if life_lock and key in LIFE_LOCKED:
		if panel.visible: tell("人生里这一项固定为默认值")
		_sync(key)
		return
	if key in PRIMARY and value != 0:
		for old in PRIMARY:
			if old != key and v[old] == value:
				tell("该键已用于 " + PAGES["按键"][old][0].get_slice(" · ", 0))
				_sync(key)
				return
	v[key] = value
	if key in PRIMARY:
		_bind_keys()
		tell("备用键已更新，原按键仍可用")
	_refresh_eff()
	_sync(key)
	if key in ["fps", "ms", "corner", "arrival", "start"]: pass
	elif key == "season":
		if day:
			day.set_season(value)
			if v.moon > 0: _set_moon()  # 定了月相的，换季后月相不变
		_sync_season()
	elif key == "weather" and day:
		var mode := int(value) - 1
		if mode >= 0:
			var quarter: int = [0,0,1,1,1,2,3,3][mode]
			if day.quarter() != quarter:
				day.set_season(quarter)
				if v.moon > 0: _set_moon()
		day.preview = mode
		day.refresh_settings()
		_sync_season()
	elif key == "flash" and day:
		day.flash = minf(day.flash, 0.85 * value / 100.0)
		day.refresh_settings()
	elif key == "moon": _set_moon()
	elif key in PAGES["显示"]: _apply_display(key in ["fullscreen", "window_size"])
	elif key in PAGES["声音"]: _apply_sound()
	elif key in PAGES["操控"]:
		if key == "fly" and player: player.fly_speed = eff.fly
		_apply_world("操控")
	elif key in PAGES["光影"]: _apply_world("光影")
	elif key in PAGES["昼夜"]: _apply_world("昼夜")
	_update_stats()
	_save.start(0.35)

func _flush() -> void:
	_save.stop()
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "arrival_version", 2)
	cfg.set_value("settings", "light_version", 1)
	if not mobile(): cfg.set_value("settings", "cap30_restored", 1)
	if not mobile(): cfg.set_value("settings", "cap120_version", 1)
	if not mobile(): cfg.set_value("settings", "fps200_version", 1)
	if not mobile(): cfg.set_value("settings", "cap30_version", 1)
	if not mobile(): cfg.set_value("settings", "shadow_version", 1)
	if not mobile(): cfg.set_value("settings", "shade_version", 1)
	for key in v:
		if key not in SESSION: cfg.set_value("settings", key, v[key])
	if cfg.save(FILE) != OK:
		_status.text = "无法保存设置"
		push_warning(_status.text)

func _exit_tree() -> void:
	if not _save.is_stopped(): _flush()

func _process(dt: float) -> void:
	if mobile() and panel.visible:
		var card := panel.get_child(0) as Control
		var area := safe_rect(panel.size)
		card.scale = Vector2.ONE*minf(1.0,(area.size.y-12)/card.size.y)
		card.position = (area.get_center()-card.size*card.scale/2).round()
	if player: player.life.endless(v.rich)
	_elapsed += dt
	if _elapsed >= 0.5:
		_elapsed = 0
		_update_stats()

func _update_stats() -> void:
	var parts := PackedStringArray()
	var fps := Engine.get_frames_per_second()
	if v.fps: parts.append("%d FPS" % fps if Time.get_ticks_msec() - _started >= 1000 else "… FPS")
	if v.ms and fps > 0 and Time.get_ticks_msec() - _started >= 1000: parts.append("%.1f ms" % (1000.0 / fps))
	if day and v.clock: parts.append(day.clock())
	stats.add_theme_font_size_override("font_size", int(v.stats_size))
	stats.get_theme_stylebox("normal").bg_color.a = v.stats_bg / 100.0
	dot.modulate = Color(["ffffff","71efdb","ffcf83","ff5252","72ff72"][v.dot_color], v.dot_opacity / 100.0)
	stats.text = "   ·   ".join(parts)
	stats.visible = not parts.is_empty()
	stats.reset_size()
	var right := int(v.corner) % 2 == 1
	var bottom: bool = v.corner >= 2
	stats.set_anchors_and_offsets_preset([Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT][v.corner], Control.PRESET_MODE_KEEP_SIZE)
	stats.position += Vector2(-22 if right else 22, -18 if bottom else 18)
	if mobile():
		var area := safe_rect(panel.size)
		stats.position += Vector2(area.end.x-panel.size.x if right else area.position.x,area.end.y-panel.size.y if bottom else area.position.y)
	dot.visible = player != null and v.dot and not panel.visible and not player.locked
	dot.size = Vector2.ONE * v["size"]
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)

func _box(color: Color, radius := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(8)
	return box

## 设置面板的样子：在界面主题上加纸面分页、滑块、下拉菜单和滚动条。
func _paper_theme() -> Theme:
	var theme: Theme = preload("res://资源/界面主题.tres").duplicate()
	theme.set_font_size("font_size", "Button", 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style: StyleBox = theme.get_stylebox(state, "Button").duplicate()
		style.content_margin_left = 16
		style.content_margin_right = 16
		if state == "disabled": style.chipped = false
		theme.set_stylebox(state, "Button", style)
	for state in ["normal", "hover", "focus"]: _on[state] = theme.get_stylebox("hover", "Button")
	# 分页像一摞纸条：当前页白纸墨边，其余页旧麻纸。
	var tab := _box(SLIP, 0)
	tab.set_border_width_all(2)
	tab.border_width_bottom = 0
	tab.border_color = INK
	tab.content_margin_left = 16
	tab.content_margin_right = 16
	var old := tab.duplicate()
	old.bg_color = Color("e2d5b8")
	old.border_color = Color("8a7e68")
	var hover := old.duplicate()
	hover.border_color = BLUE
	theme.set_stylebox("tab_selected", "TabContainer", tab)
	theme.set_stylebox("tab_unselected", "TabContainer", old)
	theme.set_stylebox("tab_hovered", "TabContainer", hover)
	theme.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	var sheet := _box(SLIP, 0)
	sheet.set_border_width_all(2)
	sheet.border_color = INK
	sheet.set_content_margin_all(14)
	theme.set_stylebox("panel", "TabContainer", sheet)
	theme.set_color("font_selected_color", "TabContainer", INK)
	theme.set_color("font_unselected_color", "TabContainer", MUTED)
	theme.set_color("font_hovered_color", "TabContainer", BLUE)
	# 滑块：一道墨线，走过的部分是搪瓷蓝，捏手是一粒蓝边白瓷。
	var track := _box(INK, 2)
	track.set_content_margin_all(0)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var filled := _box(BLUE, 2)
	filled.set_content_margin_all(0)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_icon("grabber", "HSlider", _knob(BLUE))
	theme.set_icon("grabber_highlight", "HSlider", _knob(RED))
	# 下拉菜单：一张字条，悬停的一行反成搪瓷蓝。
	var menu := _box(SLIP, 0)
	menu.set_border_width_all(2)
	menu.border_color = INK
	theme.set_stylebox("panel", "PopupMenu", menu)
	theme.set_stylebox("hover", "PopupMenu", _box(BLUE, 4))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hover_color", "PopupMenu", SLIP)
	theme.set_color("font_color", "OptionButton", BLUE)
	theme.set_font("font", "OptionButton", theme.get_font("font", "Button"))
	theme.set_icon("arrow", "OptionButton", _arrow())
	theme.set_constant("arrow_margin", "OptionButton", 18)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(c, "OptionButton", SLIP)
	var bar := _box(Color("e2d5b8"), 4)
	bar.set_content_margin_all(4)
	theme.set_stylebox("scroll", "VScrollBar", bar)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _box(BLUE if state != "grabber" else Color("8a7e68"), 4))
	var line := StyleBoxLine.new()
	line.color = INK
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	return theme

## 滑块捏手：蓝（或红）边的一粒白瓷，中间一个点。
func _knob(rim: Color) -> ImageTexture:
	var n := 26
	var image := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for x in n:
		for y in n:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5)
			var c := Color(0, 0, 0, 0)
			if r < 12.5: c = rim
			if r < 8.5: c = SLIP
			if r < 3: c = rim
			c.a *= clampf(12.5 - r + 0.5, 0, 1)
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)

## 下拉框的小三角：蓝色，描一圈纸色边，悬停变蓝底时也看得清。
func _arrow() -> ImageTexture:
	var image := Image.create_empty(20, 14, false, Image.FORMAT_RGBA8)
	for x in 20:
		for y in 14:
			var edge := 8.0 - (y - 2 + 0.5) * 0.8 - absf(x + 0.5 - 10)  # 到三角斜边的距离，正数在里面
			var c := Color(0, 0, 0, 0)
			if y >= 1 and edge > -1.6: c = SLIP
			if y >= 2 and y <= 11 and edge > 0: c = BLUE
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)

func quit_game() -> void:
	quitting.emit()
	get_tree().quit()

func _button(parent: Control, title: String, action: Callable) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = title
	b.custom_minimum_size = Vector2(160, 58 if mobile() else 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

func _build() -> void:
	add_child(dot)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle := _box(Color.WHITE, 10)
	circle.set_content_margin_all(0)
	circle.set_border_width_all(1)
	circle.border_color = Color.BLACK
	dot.add_theme_stylebox_override("panel", circle)
	add_child(panel)
	panel.hide()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color(INK, 0.55)
	var theme := _paper_theme()
	panel.theme = theme
	var card := PanelContainer.new()
	panel.add_child(card)
	card.size = Vector2(1050, 800)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_kang.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", _kang)
	var layout := VBoxContainer.new()
	card.add_child(layout)
	layout.add_theme_constant_override("separation", 16)
	var title := Label.new()
	var head := HBoxContainer.new()
	layout.add_child(head)
	head.add_child(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_saves)
	_saves.add_theme_constant_override("separation", 12)
	_saves.hide()
	_button(_saves, "存档" if mobile() else "存档  F5", save_asked.emit)
	_button(_saves, "读档" if mobile() else "读档  F9", load_asked.emit)
	title.text = "枕星河   /   设置"
	title.add_theme_font_size_override("font_size", 30)
	var heavy := FontVariation.new()
	heavy.base_font = preload("res://资源/字体.tres")
	heavy.variation_embolden = 0.9
	title.add_theme_font_override("font", heavy)
	layout.add_child(_tabs)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	for page in PAGES:
		if page == "触屏" and not mobile(): continue
		if page == "按键" and mobile(): continue
		var scroll := ScrollContainer.new()
		scroll.name = page
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		_tabs.add_child(scroll)
		var list := VBoxContainer.new()
		scroll.add_child(list)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if mobile() and page == "显示":
			var row := HBoxContainer.new()
			list.add_child(row)
			row.add_theme_constant_override("separation",12)
			var names := ["省电 55% · 30帧","均衡 70% · 30帧（默认）","清晰 90% · 60帧"]
			for i in names.size():
				var b := _button(row,names[i],mobile_quality.bind(i))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for key in PAGES[page]: _add_row(list, key, PAGES[page][key])
	_guide.name = "指南"
	_guide.touch = mobile()
	_tabs.add_child(_guide)
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	footer.add_theme_constant_override("separation", 12)
	footer.add_child(_status)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", MUTED)
	_reset = _button(footer, "本页恢复默认", _reset_page)
	_tabs.tab_changed.connect(func(index: int):
		_reset.visible = _tabs.get_tab_control(index) != _guide
		if _reset.visible: _last_page = index)
	_home = _button(footer, "返回主菜单", menu_asked.emit)
	_home.hide()
	_button(footer, "退出游戏" if mobile() else "退出游戏  Q", quit_game)
	_button(footer, "返回" if mobile() else "返回  Esc", close_menu)
	add_child(stats)
	stats.theme = theme
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slip := _box(SLIP, 0)
	slip.set_border_width_all(2)
	slip.border_color = INK
	stats.add_theme_stylebox_override("normal", slip)

## 快捷档只改列出的选项，仍可逐项微调，沿用原有存取和校验。
func mobile_quality(level: int) -> void:
	if not mobile(): return
	var profile := [
		{"scale":55,"cap":1,"shadow":false,"distance":18,"msaa":0,"lod":3},
		{"scale":70,"cap":1,"shadow":true,"distance":30,"msaa":0,"lod":1},
		{"scale":90,"cap":3,"shadow":true,"distance":46,"msaa":0,"lod":1}
	][level if level in [0,1,2] else 1] as Dictionary
	for key in profile: change(key,profile[key])
	tell("渲染 %d%% · 上限 %d 帧 · %s" % [v.scale,CAPS[v.cap],"阴影 %d 米"%v.distance if v.shadow else "无阴影"])

func _add_row(parent: Control, key: String, spec: Array) -> void:
	var row := HBoxContainer.new()
	row.visible = not mobile() or key not in DESKTOP_ONLY
	parent.add_child(row)
	row.custom_minimum_size.y = 66 if mobile() else 48
	row.add_theme_constant_override("separation", 18)
	var label := Label.new()
	row.add_child(label)
	label.text = spec[0].get_slice("    ", 0) if mobile() else spec[0]
	label.custom_minimum_size.x = 335
	var control: Control
	if spec.size() == 2:
		control = _button(row, "", func(): change(key, not v[key]))
	elif spec.size() == 3:
		var options := OptionButton.new()
		row.add_child(options)
		for item in spec[2]: options.add_item(item)
		options.item_selected.connect(func(index): change(key, index))
		control = options
	else:
		var slider := HSlider.new()
		row.add_child(slider)
		slider.min_value = spec[2]
		slider.max_value = spec[3]
		slider.step = spec[4]
		slider.scrollable = false
		slider.value_changed.connect(func(value): change(key, value))
		control = slider
	if mobile(): control.custom_minimum_size.y = 58
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := Label.new()
	row.add_child(readout)
	readout.custom_minimum_size.x = 160
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.add_theme_color_override("font_color", BLUE)
	var reset := _button(row, "还原", func(): change(key, _defaults[key]))
	reset.custom_minimum_size.x = 76
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset.visible = key not in SESSION
	_rows[key] = [control, readout, spec, reset]
	_sync(key)

func _sync(key: String) -> void:
	if not _rows.has(key): return
	var row: Array = _rows[key]
	var locked := life_lock and key in LIFE_LOCKED
	row[3].disabled = locked or v[key] == _defaults[key]
	row[3].modulate.a = 0.55 if row[3].disabled else 1.0  # 已是默认值时淡一些
	match row[2].size():
		2:
			var on: bool = eff[key]
			row[0].disabled = locked
			row[0].text = "开启" if on else "关闭"
			for state in _on:
				if on: row[0].add_theme_stylebox_override(state, _on[state])
				else: row[0].remove_theme_stylebox_override(state)
			for c in ["font_color", "font_focus_color"]:
				if on: row[0].add_theme_color_override(c, SLIP)
				else: row[0].remove_theme_color_override(c)
		3: row[0].select(v[key])
		_:
			row[0].editable = not locked
			row[0].set_value_no_signal(eff[key])
			if key == "arrival":
				row[1].text = "随机" if v[key] < 0 else "%02d:%02d" % [int(v[key] / 60.0), int(v[key]) % 60]
				return
			row[1].text = (("%.2f" if row[2][4] == 0.25 else "%.1f" if row[2][4] < 1 else "%d") % eff[key]) + row[2][5]

func _reset_page() -> void:
	var page: Dictionary = PAGES[_tabs.get_tab_title(_tabs.current_tab)]
	for key in page:
		if key in SESSION or (life_lock and key in LIFE_LOCKED) or not _rows[key][0].get_parent().visible or v[key] == _defaults[key]: continue
		change(key, _defaults[key])

func open_menu(guide := false) -> void:
	if guide: _tabs.current_tab = _tabs.get_tab_idx_from_control(_guide)
	panel.show()
	if day: _kang.season(day.quarter())
	_sync_season()
	_status.text = "已暂停  ·  设置自动保存" if mobile() else "已暂停  ·  F1 操作指南"
	if not day: _status.text = "设置自动保存  ·  场景选项进村后生效"
	elif life_lock: _status.text += "  ·  人生里速度、需求、车损、时间和天气固定为默认值"
	_update_stats()

func tell(message: String) -> void:
	_status.text = message

func close_menu() -> void:
	if not _save.is_stopped(): _flush()
	panel.hide()
	_tabs.current_tab = _last_page
	_update_stats()
	closed.emit()

func _input(event: InputEvent) -> void:
	if is_instance_valid(get_parent().get("computer")) and not panel.visible: return
	if player and not panel.visible and event is InputEventKey and _secondary.has(event.physical_keycode):
		var translated := event.duplicate() as InputEventKey
		translated.physical_keycode = _secondary[event.physical_keycode]
		translated.keycode = translated.physical_keycode
		get_viewport().push_input(translated, true)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_F1:
			if not panel.visible: return
			if _tabs.get_current_tab_control() == _guide: close_menu()
			else: _tabs.current_tab = _tabs.get_tab_idx_from_control(_guide)
		KEY_F3: change("fps", not v.fps)
		KEY_F11: change("fullscreen", not v.fullscreen)
		KEY_M: change("mute", not v.mute)
		KEY_ESCAPE:
			if not panel.visible: return
			close_menu()
		KEY_Q:
			if not panel.visible: return
			quit_game()
		_: return
	get_viewport().set_input_as_handled()
