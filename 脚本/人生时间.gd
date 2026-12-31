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
const GROWTH := [
	[Outside.YOUNG, "能坐婴儿车、泡澡了"],
	[Hands.GRASP, "试着伸手抓玩具"],
	[0.3, "双手更灵活了"],
	[Hands.ROLL, "试着翻身、趴着抬头"],
	[preload("res://脚本/新生儿视野.gd").CLEAR, "远处也看清了"],
	[Food.FOODS["米糊"][0], "坐餐椅尝辅食"],
	[Outside.SHY.x, "开始认生"],
	[Toddler.CREEP, "学爬、探索地毯、翻出澡盆"],
	[Food.FOODS["蛋黄泥"][0], "能尝蛋黄泥和菠菜泥了"],
	[First.WORD, "试着开口叫人"],
	[Food.FOODS["鱼肉泥"][0], "能吃鱼肉泥了"],
	[First.STAND, "试着扶站"],
	[0.9, "小手扔得更远了"],
	[First.LET_GO, "试着松手迈步"],
	[preload("res://脚本/玩伴.gd").AGES.x, "下楼找玩伴"],
	[1.2, "学走路、搭积木、搬小凳"],
	[Toddler.TALK, "指着东西学说话"],
	[Toddler.SCRIBBLE, "用蜡笔画墙"],
	[Toddler.HIDE, "玩捉迷藏"],
	[Toddler.PAIR, "试着连说两个词"],
	[2.2, "跑得更稳了"],
	[2.5, "又长高了，袖子短了"],
	[2.8, "家里开始准备入园"],
]

static func growth(s: Dictionary, day: int) -> String:
	var days: int = day - s.born
	if days < 1 or days >= 3 * 365.25: return ""
	var changes: PackedStringArray = []
	for entry in GROWTH:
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
			names.append({1:"周岁抓周", 3:"入园", 6:"上小学", 12:"上初中", 18:"成年"}.get(age, "%d 岁生日" % age))
		var festival := Festivals.event(d)
		if festival != "" and Festivals.event(d - 1) != festival: names.append(festival)
		if not names.is_empty(): return {"day":d, "title":" · ".join(names)}
	return {}
