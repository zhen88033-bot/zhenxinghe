extends RefCounted
## 只在玩家主动快进时模拟日常。旧档的日程和周/月推进合并为快进。
const FREE := "自由行动"
const FAST := "快进过日子"
const MODES := [FREE, FAST]
const OLD := ["自由生活", "日程", "人生推进"]
const Festivals := preload("res://脚本/社区节日历.gd")

static func mode(s: Dictionary) -> String:
	return FAST if s.get("time_flow", {}).get("mode") in [FAST, "日程", "人生推进"] else FREE

static func valid(v: Variant) -> bool:
	if not v is Dictionary: return false
	if v.get("mode") in OLD:
		if not v.get("span") is int or v.span not in [7, 30]: return false
	elif v.get("mode") not in MODES or v.has("span"): return false
	return v.get("last_schedule") is int and v.last_schedule >= -1000001 and v.last_schedule <= 1000000

static func choose(s: Dictionary, value: String) -> bool:
	if value not in MODES: return false
	s.time_flow = {"mode":value, "last_schedule":s.get("time_flow", {}).get("last_schedule", -1000001)}
	return true

static func simulate_first(s: Dictionary, day: int, exam: bool) -> bool:
	return mode(s) == FAST and not exam and day > s.time_flow.last_schedule and s.pending == "" and s.injury == "" and s.class_today == 0

static func free_sleep_available(hour: float) -> bool:
	return hour < 6.0 or hour >= 18.0

## 月龄按世界里的实际年龄换算，停在能力生效后的第一个清晨。
## 同一天的变化合并显示。提示能尝试的动作，不预设玩家已做过。
const MORNING := 7.0
const Hands := preload("res://脚本/小手.gd")
const First := preload("res://脚本/第一次.gd")
const Toddler := preload("res://脚本/学步.gd")
const Outside := preload("res://脚本/出门.gd")
const Food := preload("res://脚本/辅食.gd")
# 年龄、日历短标题、在世界里亲手尝试的方法。生日也在这里提供操作提示。
const GROWTH := [
	[0.0, "叫大人来抱", "按住空格哭，抱起后用 W A D 探身指路"],
	[Outside.YOUNG, "坐婴儿车、泡澡", "看准风车或水面按 E，按住 S 离开"],
	[Hands.GRASP, "伸手抓玩具", "看着摇铃按 E 抓，再按 E 松手"],
	[Hands.TOSS, "轻轻抛玩具", "抓起玩具，再按住 E 半秒，朝前松手"],
	[Hands.ROLL, "翻身、趴着抬头", "交替按 A D 晃动翻身，趴好后按住 W"],
	[preload("res://脚本/新生儿视野.gd").CLEAR, "看清远处", "在怀里转头看窗户，按 W 朝窗边探身"],
	[Food.FOODS["米糊"][0], "坐餐椅尝辅食", "勺子送来时按住 W 吃，扭头就能拒绝"],
	[Outside.SHY.x, "认生", "邻居伸手时朝他按 W，抱过去后按 E 回来"],
	[Toddler.CREEP, "爬行探索", "用 WASD 爬到活动垫，瞄准布页按 E 翻开"],
	[Food.FOODS["蛋黄泥"][0], "尝蛋黄泥和菠菜泥", "勺子递来时按 W 吃，含着时点空格吐出"],
	[First.WORD, "开口叫人", "看着家人的脸，连点两下空格"],
	[Food.FOODS["鱼肉泥"][0], "尝鱼肉泥", "餐椅上按 E 抢勺，看着碗舀，点空格吃"],
	[First.STAND, "扶站", "爬到家具边按 E 站起，按 A D 横挪，S 坐下"],
	[Hands.FAR, "把玩具扔远", "抓起玩具，再按住 E 一秒，朝目标松手"],
	[First.LET_GO, "松手迈步", "扶站后按 E 松手，W 迈步，A D 保持平衡"],
	[preload("res://脚本/玩伴.gd").AGES.x, "下楼找玩伴", "按住 S 下地，按 E 抓球，按住 E 甩回去"],
	[1.0, "周岁抓周", "周岁上午看准地毯上的物件，按 E 抓喜欢的"],
	[1.2, "搭积木、搬凳子", "用 WASD 走，按 E 搬放凳子或叠放积木"],
	[Toddler.TALK, "指物学说话", "看着沙发或饭桌，连点两下空格"],
	[Toddler.SCRIBBLE, "蜡笔画墙", "按 E 拿蜡笔，靠近墙按住 E 移动视线"],
	[Toddler.HIDE, "捉迷藏", "按住 C 钻到桌下，点空格叫人来找"],
	[Toddler.PAIR, "连说两个词", "看着做饭或扫地的家人，连点两下空格"],
	[Toddler.BOWL, "滚球撞塔", "按 E 拿皮球，低头对准积木，按住 E 半秒松开"],
	[Toddler.KICK, "助跑踢球", "空手按住 Shift 和 W，朝地上的皮球跑过去"],
	[Toddler.ALIGN, "稳稳搭高塔", "拿好积木，对准塔顶按住 E 半秒再松开"],
	[Toddler.COLORS, "入园前认颜色", "看着不同颜色的积木，连点两下空格报颜色"],
]

# 抓周只在周岁当天起连续三个上午可玩，过后提示仍能做的动作。
const SHOW_TOY := [369.0 / 365.25, "给家人看玩具", "按 E 拿起玩具，看着家人再按 E"]
const SOOTHE := [1.1, "安抚自己", "按 E 抓住心爱的玩具，抱一会儿"]

static func lesson(age: float) -> Array:
	if age < 0 or age >= 3: return []
	if age >= SOOTHE[0] and age < 1.2: return SOOTHE
	if age >= SHOW_TOY[0] and age < SOOTHE[0]: return SHOW_TOY
	for i in range(GROWTH.size() - 1, -1, -1):
		if age >= GROWTH[i][0]: return GROWTH[i]
	return []

static func tip(age: float) -> String:
	var entry := lesson(age)
	return "" if entry.is_empty() else entry[1] + "　·　" + entry[2]

static func growth(s: Dictionary, day: int) -> String:
	var days: int = day - s.born
	if days < 1 or days >= 3 * 365.25: return ""
	var changes: PackedStringArray = []
	for entry in GROWTH:
		if entry[0] in [1.0, 2.0]: continue # 生日当天单独停靠
		if days == ceili(entry[0] * 365.25 - MORNING / 24.0):
			changes.append(entry[1])
	# 错过亲手尝试的窗口时，第一次.fill 会在这两天补记成长。
	if days == ceili(1.02 * 365.25) and not s.has("zhua"):
		changes.append("抓周纪念")
	if days == ceili(1.1 * 365.25):
		if not s.has("first_word"): changes.append("第一声称呼")
		if not s.has("comfort"): changes.append("有了心爱的玩具")
	return "、".join(changes)

## 和人生档案的年龄阈值一致。下一次长一岁也是没有考试或节日时的自然终点。
static func next_event(s: Dictionary, start: int, appointment: int, move: int) -> Dictionary:
	var Story := preload("res://脚本/人生档案.gd")
	var age := floori(Story.age(s, start)) + 1
	var birthday: int = s.born + ceili(age * 365.25)
	var due: int = s.get("family_play", {}).get("due", -1)
	for d in range(start + 1, birthday + 1):
		var names: PackedStringArray = []
		var change := growth(s, d)
		if change != "": names.append(change)
		var exam := Story.exam_kind(s, d)
		if exam != "": names.append(exam)
		if Story.stage(s, d) == "幼儿园" and Story.children_day(d): names.append("六一演出")
		if d == appointment: names.append("实训约定")
		if d == move: names.append("搬家" if s.get("boxes", {}).get("st") == "装" else "收拾行李")
		if d == due: names.append("孩子预产期")
		if d == birthday:
			names.append({1:"周岁抓周", 2:"2 岁生日 · 滚球撞塔", 3:"入园", 6:"上小学", 12:"上初中", 18:"成年"}.get(age, "%d 岁生日" % age))
		var festival := Festivals.event(d)
		if festival != "" and Festivals.event(d - 1) != festival: names.append(festival)
		if not names.is_empty(): return {"day":d, "title":" · ".join(names)}
	return {}
