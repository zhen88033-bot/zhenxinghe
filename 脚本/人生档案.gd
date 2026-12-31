extends RefCounted
## 人生模式的数据和规则：随机家庭、年龄阶段、隐患累积、意外、考试、分流、寿命。
## 只管数字，不碰场景。快进的「过日子」和亲历的每一天都用 live_day() 结算。

const Career := preload("res://脚本/人生职业账.gd")
const FamilyLife := preload("res://脚本/人生家庭账.gd")
const SUBJECTS := ["语文","数学","英语","理科","文科"]
const SKILLS := ["语文","数学","英语","理科","文科","运动","社交","手艺"]
const RISKS := ["心血管","代谢","肝胃","肺","颈腰眼","精神","免疫"]
## 每条隐患分两级爆发：先是慢性病，再重一级可能致命。
const ILLS := {
	"心血管":["高血压","心梗"], "代谢":["糖尿病","糖尿病并发症"], "肝胃":["胃溃疡","肝硬化"],
	"肺":["慢性支气管炎","肺病"], "颈腰眼":["近视","颈椎病"], "精神":["焦虑症","抑郁症"], "免疫":["反复感冒","重症肺炎"]}
const SIGNS := {"心血管":"有时胸闷、头晕","代谢":"老觉得口渴、容易累","肝胃":"胃时常隐隐作痛","肺":"早上总要咳几声",
	"颈腰眼":"看黑板有点模糊、脖子发僵","精神":"心里总是闷闷的，睡不踏实","免疫":"三天两头着凉"}
## 第二级里会要命的
const FATAL := ["心梗","糖尿病并发症","肝硬化","肺病","重症肺炎"]
## 日常方针：每项的选项
const PLANS := {
	"学习":["认真","中等","贪玩"],
	"课余":["写作业","打球运动","上网打游戏","出去玩"],
	"作息":["早睡早起","正常","熬夜"],
	"饮食":["清淡","随便","重口外卖"],
	"烟酒":["不沾","偶尔","常常"]}
const SCHOOLS := {"幼儿园":"星河幼儿园","小学":"星河小学","初中":"星河中学","高中":"星河高级中学",
	"中专":"月城星河职业技术学校","大专":"星河职业学院","大学":"星河大学","研究生":"星河大学研究生院"}
## 阶段持续多少年
const TERMS := {"高中":3,"中专":3,"初三复读":1,"高三复读":1,"大学":4,"大专":3,"研究生":3,"参军":2}
const EDU := ["无","小学","初中","中专","高中","大专","本科","硕士"]
## [职业, 日薪, 最低学历]
const JOBS := [["学徒工",90,"无"],["外卖骑手",140,"无"],["店员",110,"初中"],["汽修工",150,"中专"],["厨师",160,"中专"],
	["护士",170,"大专"],["文员",150,"高中"],["技术员",200,"大专"],["教师",230,"本科"],["工程师",300,"本科"],["医生",330,"硕士"]]
## 投胎抽的家庭类型。w 是权重（合计 100，大致按城里常见程度定）；
## wealth 从列表里等概率抽一档；dad/mom 是父母职业池；age 是孩子出生时父母的年龄范围；
## skill 是起点倾向，risk 是先天带来的隐患；away 是谁不在身边（0 爸 1 妈）。
const FAMILIES := {
	"工薪双职工":{"w":28, "wealth":[0,1,1], "age":[[25,33],[23,31]],
		"dad":["公交司机","工厂工人","开出租的","电工","保安队长","超市理货员"],
		"mom":["超市收银员","会计","护工","商场导购","社区网格员","药店店员"],
		"skill":{}, "risk":{},
		"words":"爸妈都上班，日子不紧也不松"},
	"进城务工":{"w":13, "wealth":[0,0,1], "age":[[21,28],[20,26]],
		"dad":["建筑工人","外卖骑手","装修师傅","搬家师傅","货车司机"],
		"mom":["保洁员","饭店服务员","菜市场摊贩","家政阿姨","快递分拣员"],
		"skill":{"手艺":8.0,"运动":6.0,"英语":-6.0}, "risk":{},
		"words":"爸妈从村里进城打工，一家人租着不大的房子"},
	"个体户":{"w":14, "wealth":[0,1,1,2], "age":[[24,34],[22,32]],
		"dad":["开小饭馆的","开小卖部的","卖羊肉的","开修车铺的","开五金店的"],
		"mom":["在自家店里帮忙","开早点摊的","开服装店的","开理发店的"],
		"skill":{"社交":8.0,"手艺":5.0,"语文":-3.0}, "risk":{},
		"words":"家里开店，爸妈起早贪黑，你在柜台边长大"},
	"体制内":{"w":12, "wealth":[1,1,2], "age":[[27,35],[25,33]],
		"dad":["公务员","中学老师","事业单位职员","警察"],
		"mom":["小学老师","护士","公务员","银行职员"],
		"skill":{"语文":5.0,"数学":5.0,"文科":4.0,"运动":-3.0}, "risk":{},
		"words":"爸妈都在单位上班，家里讲规矩，看重成绩"},
	"单亲":{"w":9, "wealth":[0,0,1], "age":[[24,34],[22,32]],
		"dad":["开出租的","工厂工人","货车司机","保安队长"],
		"mom":["超市收银员","护工","商场导购","会计"],
		"skill":{"手艺":4.0,"社交":-3.0}, "risk":{"精神":12.0}, "away":"一方",
		"words":"爸妈很早就分开了，你跟着%s过"},
	"专业技术":{"w":8, "wealth":[1,2,2], "age":[[28,37],[27,35]],
		"dad":["工程师","医生","大学老师","程序员"],
		"mom":["医生","工程师","大学老师","律师"],
		"skill":{"数学":6.0,"英语":8.0,"理科":6.0}, "risk":{},
		"words":"爸妈都是搞技术的，家里书比家具多"},
	"留守":{"w":7, "wealth":[0,0,1], "age":[[21,29],[20,27]],
		"dad":["在外地工地干活","在外地跑运输","在外地煤矿上班"],
		"mom":["在外地工厂上班","在外地饭店打工","在外地做家政"],
		"skill":{"手艺":4.0,"社交":-5.0}, "risk":{"精神":15.0}, "away":"双方",
		"words":"爸妈在外地打工，爷爷奶奶把你带大"},
	"下岗再就业":{"w":5, "wealth":[0,0,1], "age":[[26,34],[24,32]],
		"dad":["下岗后开出租","下岗后当保安","下岗后跑运输"],
		"mom":["下岗后摆早点摊","下岗后做钟点工","下岗后当收银员"],
		"skill":{"手艺":5.0}, "risk":{"心血管":8.0},
		"words":"爸妈原来都是厂里的工人，厂子关了以后重新找活路"},
	"老板":{"w":4, "wealth":[2], "age":[[28,40],[24,34]],
		"dad":["建材公司老板","开连锁饭店的","做煤炭生意的","开车行的"],
		"mom":["自家公司的会计","在家照顾你","开美容院的"],
		"skill":{"社交":6.0,"英语":4.0}, "risk":{"代谢":10.0},
		"words":"家里做生意发了家，住着大房子，爸爸常在外面应酬"}}

## 按权重抽一个家庭类型
static func roll_family(rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in FAMILIES: total += FAMILIES[k].w
	var r := rng.randi_range(1, total)
	for k in FAMILIES:
		r -= FAMILIES[k].w
		if r <= 0: return k
	return "工薪双职工"

## 家庭类型；老存档没有这一项，按工薪双职工算
static func family_of(s: Dictionary) -> String:
	var f = s.get("family", "")
	return f if f is String and FAMILIES.has(f) else "工薪双职工"

## 爸爸(0)/妈妈(1) 现在在不在家里
static func at_home(s: Dictionary, i: int) -> bool:
	var away = s.get("away", [false, false])
	return s.kin_alive[i] and not away[i]

## 一句话说出身
static func family_words(s: Dictionary) -> String:
	var w: String = FAMILIES[family_of(s)].words
	if w.contains("%s"): w = w % ("爸爸" if s.get("away", [false,false])[1] else "妈妈")
	return w
const SURNAMES := "王李张刘陈杨赵黄周吴徐孙胡朱高林何郭马罗梁宋郑谢韩唐冯于董萧程曹袁邓许傅沈曾彭吕苏卢蒋蔡贾丁魏薛叶阎余潘杜戴夏钟汪田任姜范方石姚谭廖邹熊金陆郝孔白崔康毛邱秦江史顾侯邵孟龙万段雷钱汤尹黎易常武乔贺赖龚文"
const BOY := ["浩然","子轩","宇航","俊杰","博文","天佑","明哲","一鸣","思远","嘉豪","志强","晨阳","雨泽","昊天","子墨","奕辰","乐乐","小虎","星宇","凯文"]
const GIRL := ["欣怡","梓涵","诗琪","雨桐","佳怡","可馨","思彤","若曦","晓雯","一诺","心悦","梦瑶","语嫣","静怡","晨曦","子萱","小满","安琪","星月","乐瑶"]
const ACCIDENTS := ["一辆车突然失控冲上人行道，你被撞倒了","楼上掉下一个花盆，正砸在你身边","下楼梯时一脚踩空",
	"电动车刹车失灵，你摔了出去","路口一辆货车急转，刮倒了你","打球时和人撞在一起"]
const WINTER_ACCIDENT := "冬天路面结了冰，你重重滑倒"
## 一节课的开始时刻和长度，课堂和快进都用
const PERIODS := [8.0,8.92,9.83,10.75,14.0,14.92]
const PERIOD_HOURS := 0.75
const TEACHER_TYPES := ["严厉","温和","幽默","偏心"]

static func _pick(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi_range(0, list.size()-1)]

static func person_name(rng: RandomNumberGenerator, girl: bool) -> String:
	return SURNAMES[rng.randi_range(0, SURNAMES.length()-1)] + _pick(rng, GIRL if girl else BOY)

## 随机投胎。today 是出生那天（1970 年以来第几天）。
static func born(seed: int, today: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var girl := rng.randf() < 0.49
	var surname: String = SURNAMES[rng.randi_range(0, SURNAMES.length()-1)]
	var given: String = _pick(rng, GIRL if girl else BOY)
	var family := roll_family(rng)
	var fam: Dictionary = FAMILIES[family]
	var away := [false, false]
	match fam.get("away", ""):
		"双方": away = [true, true]
		"一方": away = [true, false] if rng.randf() < 0.75 else [false, true]
	var skills := {}
	for k in SKILLS: skills[k] = clampf(rng.randfn(45, 8), 20, 70)
	# 一点天赋倾向，只是起点
	skills[_pick(rng, SKILLS)] += 12.0
	for k in fam.skill: skills[k] = clampf(skills[k] + fam.skill[k], 15, 85)
	var s := {
		"v":1, "seed":seed, "name":surname+given, "sex":"女" if girl else "男", "born":today, "last":today,
		"father":surname+_pick(rng, BOY).substr(0,1)+_pick(rng,["军","强","伟","平","刚","斌","磊"]),
		"mother":person_name(rng, true), "fjob":_pick(rng, fam.dad), "mjob":_pick(rng, fam.mom),
		"wealth":_pick(rng, fam.wealth), "family":family, "away":away,
		"kin":[rng.randi_range(fam.age[0][0], fam.age[0][1]), rng.randi_range(fam.age[1][0], fam.age[1][1])], "kin_alive":[true,true],
		"body":rng.randi_range(45,95), "skills":skills,
		"risks":[0.0,0.0,0.0,0.0,0.0,0.0,0.0], "ills":[], "injury":"", "heal":0.0,
		"track":"", "track_start":today, "edu":"无", "pending":"", "score":0, "retake":false, "term":0.0,
		"plan":{"学习":1,"课余":0,"作息":1,"饮食":1,"烟酒":0},
		"mates":[], "teachers":[], "warn":0, "absent":0, "class_today":0, "lived":false,
		"job":"", "income":0, "partner":"", "married":false, "kids":0,
		"memories":[], "alive":true, "cause":"", "events":[]}
	# 先天少量疾病
	if rng.randf() < 0.06: s.risks[rng.randi_range(0,6)] = 40.0
	for k in fam.risk: s.risks[RISKS.find(k)] += fam.risk[k]
	remember(s, today, "%s出生在附属医院。爸爸%s是%s，妈妈%s是%s。%s。" % [s.name, s.father, s.fjob, s.mother, s.mjob, family_words(s)])
	return s

static func remember(s: Dictionary, day: int, words: String) -> void:
	s.memories.append([day, words])
	if s.memories.size() > 120: s.memories.remove_at(1)

## 满周岁那天
static func birthday(s: Dictionary) -> int:
	return s.born + 366

## 平时带你的大人：爸妈谁在家算谁，都不在就是爷爷奶奶
static func carers(s: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for i in 2:
		if at_home(s, i): names.append(["爸爸","妈妈"][i])
	if names.is_empty(): names.assign(["爷爷","奶奶"])
	return names

static func age(s: Dictionary, day: float) -> float:
	return maxf(0.0, (day - s.born) / 365.25)

## 现在处在哪个阶段
static func stage(s: Dictionary, day: float) -> String:
	if not s.alive: return "离世"
	var a := age(s, day)
	if a < 1: return "婴儿"
	if a < 3: return "幼儿"
	if a < 6: return "幼儿园"
	if a < 12: return "小学"
	if s.track == "": return "初中"
	return s.track

static func studying(st: String) -> bool:
	return st in ["幼儿园","小学","初中","高中","中专","初三复读","高三复读","大学","大专","研究生"]

static func school_of(st: String) -> String:
	match st:
		"初三复读": return SCHOOLS["初中"]
		"高三复读": return SCHOOLS["高中"]
	return SCHOOLS.get(st, "")

## 几年级，比如「初二」「大三」
static func grade(s: Dictionary, day: float) -> String:
	var st := stage(s, day)
	var a := age(s, day)
	match st:
		"小学": return "%s年级" % "一二三四五六"[clampi(int(a-6),0,5)]
		"初中": return "初" + "一二三"[clampi(int(a-12),0,2)]
		"初三复读": return "初三（复读）"
		"高三复读": return "高三（复读）"
	var years := int((day - s.track_start) / 365.25)
	match st:
		"高中": return "高" + "一二三"[clampi(years,0,2)]
		"中专","大专": return "%s年级" % "一二三"[clampi(years,0,2)]
		"大学": return "大" + "一二三四"[clampi(years,0,3)]
		"研究生": return "研" + "一二三"[clampi(years,0,2)]
	return ""

## 身高：0 岁 0.5 米，18 岁定型，老了略矮
static func height(s: Dictionary, day: float) -> float:
	var a := age(s, day)
	var adult := 1.72 if s.sex == "男" else 1.62
	var h: float
	if a < 2: h = lerpf(0.5, 0.86, a/2.0)
	elif a < 12: h = lerpf(0.86, 1.48, (a-2)/10.0)
	elif a < 18: h = lerpf(1.48, adult, (a-12)/6.0)
	else: h = adult
	if a > 65: h -= minf(0.06, (a-65)*0.004)
	return h

static func date_text(day: int) -> String:
	var d := Time.get_date_dict_from_unix_time(day * 86400)
	return "%d年%d月%d日" % [d.year, d.month, d.day]

## 上学的日子：周一到周五，避开暑假和寒假
static func school_day(day: int) -> bool:
	var d := Time.get_date_dict_from_unix_time(day * 86400)
	if d.weekday == 0 or d.weekday == 6: return false
	var md: int = d.month*100 + d.day
	if md >= 710 and md < 901: return false
	if md >= 120 and md < 220: return false
	return true

## 幼儿园过六一的那天：6 月 1 日赶上周末就提前到周五
static func children_day(day: int) -> bool:
	if not school_day(day): return false
	var weekday: int = Time.get_date_dict_from_unix_time(day * 86400).weekday
	for ahead in 3:
		var d := Time.get_date_dict_from_unix_time((day + ahead) * 86400)
		if d.month == 6 and d.day == 1: return ahead == 0 or weekday == 5
	return false

## 头疼脑热的小病，小孩得了要请假在家
static func sick(s: Dictionary) -> bool:
	return s.injury in ["感冒","发烧","肠胃炎","咳嗽"]

static func avg_study(s: Dictionary) -> float:
	var t := 0.0
	for k in SUBJECTS: t += s.skills[k]
	return t / SUBJECTS.size()

## 认识的同学和老师，进初中、高中、大学时换一批。初中分科，理科、文科拆成几门课，各有各的老师；
## 语数英里挑一位当班主任。
static func new_class(s: Dictionary, rng: RandomNumberGenerator, junior := false, count:=17) -> void:
	s.mates.clear()
	for i in clampi(count,1,49):
		var girl := rng.randf() < 0.5
		s.mates.append({"n":person_name(rng, girl), "s":"女" if girl else "男", "f":rng.randi_range(25,55), "k":rng.randi()})
	s.teachers.clear()
	var used := ""
	for sub in SUBJECTS:
		var list: Array = [sub]
		if junior and COURSES.has(sub): list = COURSES_ALL[sub]
		for course in list:
			var girl := rng.randf() < 0.6
			var surname: String = SURNAMES[rng.randi_range(0,SURNAMES.length()-1)]
			while used.contains(surname): surname = SURNAMES[rng.randi_range(0,SURNAMES.length()-1)]
			used += surname
			s.teachers.append({"n":surname + "老师", "sub":sub, "k":course, "t":rng.randi_range(0,3), "f":50, "s":"女" if girl else "男"})
	s.head = rng.randi_range(0, 2 if junior else 1)
	s.post = ""
	s.hw = []
	s.seat = rng.randi_range(1, 3) * 6 + rng.randi_range(0, 5)

# ---------------------------------------------------------------- 初中的班级生活

## 初中分科：理科、文科在初一到初三各分成哪几门
const COURSES := {"理科":[["生物"],["物理","生物"],["物理","化学"]], "文科":[["历史","地理","道德与法治"],["历史","地理","道德与法治"],["历史","道德与法治"]]}
const COURSES_ALL := {"理科":["物理","化学","生物"], "文科":["历史","地理","道德与法治"]}
## 初一到初三，每天大致留几科作业
const HOMEWORK := [3, 4, 5]
const REBEL_WORDS := ["还算听话","有点逆反","叛逆期","跟家里顶着干"]

## 初一 0、初二 1、初三（含复读）2
static func grade_index(s: Dictionary, day: float) -> int:
	if stage(s, day) == "初三复读": return 2
	return clampi(int(age(s, day) - 12), 0, 2)

## 这节课实际上的是哪一门：理科、文科按年级分科
static func course_of(s: Dictionary, sub: String, day: float, n: int) -> String:
	if not COURSES.has(sub):return sub
	if stage(s,day) in ["高中","高三复读"]:
		var chosen:=String(preload("res://脚本/人生升学账.gd").elective_course(s,sub,n))
		if not chosen.is_empty():return chosen
		return COURSES_ALL[sub][posmod(n,COURSES_ALL[sub].size())]
	if stage(s, day) not in ["初中","初三复读"]: return sub
	var list: Array = COURSES[sub][grade_index(s, day)]
	return list[n % list.size()]

## 教这门课的老师；老存档里没分科，就按大科找
static func teacher_of(s: Dictionary, course: String) -> Dictionary:
	for t in s.teachers:
		if t.get("k", t.sub) == course: return t
	for t in s.teachers:
		if t.sub == course or (COURSES_ALL.has(t.sub) and course in COURSES_ALL[t.sub]): return t
	return {}

## 一门课算在哪项学业上：物理算理科，历史算文科，小学的科学、道德与法治也一样
static func skill_of(s: Dictionary, course: String) -> String:
	if course in SKILLS: return course
	if course in preload("res://脚本/小学课程.gd").BASE: return preload("res://脚本/小学课程.gd").BASE[course]
	for k in COURSES_ALL:
		if course in COURSES_ALL[k]: return k
	if course == "科学": return "理科"
	if course == "道德与法治": return "文科"
	var t := teacher_of(s, course)
	return t.get("sub", "语文") if t.get("sub", "") in SUBJECTS else "语文"

static func head_teacher(s: Dictionary) -> Dictionary:
	if s.teachers.is_empty(): return {}
	return s.teachers[clampi(int(s.get("head", 0)), 0, s.teachers.size() - 1)]

## 座位：第几排（0 是讲台边那排）、这一排里第几个
static func seat_row(s: Dictionary) -> int:
	return int(s.get("seat", 8)) / 6

static func rebel_word(s: Dictionary) -> String:
	return REBEL_WORDS[clampi(int(s.get("rebel", 0.0) / 20.0), 0, 3)]

## 同学的底子，跟着种子走，考试时上下浮动
static func mate_level(m: Dictionary, day: int) -> float:
	return m.get("ability",38.0 + float(posmod(m.k, 50))) + sin(float(posmod(m.k, 997) + day)) * 7.0

## 开学：九月初和二月二十日之后的头一个上学日
static func term_start(day: int) -> bool:
	if not school_day(day): return false
	var d := Time.get_date_dict_from_unix_time(day * 86400)
	return day == _first_school(d.year, 9, 1) or day == _first_school(d.year, 2, 20)

static func _first_school(year: int, month: int, dd: int) -> int:
	var day := int(Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":dd,"hour":12,"minute":0,"second":0}) / 86400)
	while not school_day(day): day += 1
	return day

## 中考出分那天
static func score_day(day: int, kind: String="中考") -> int:
	var d := Time.get_date_dict_from_unix_time(day * 86400)
	return int(Time.get_unix_time_from_datetime_dict({"year":d.year,"month":6 if kind=="高考" else 7,"day":25 if kind=="高考" else 10,"hour":12,"minute":0,"second":0}) / 86400)

## 今天考不考试：「期末」「中考」或 ""。期末在一月中和七月初，中考在六月底
static func exam_kind(s: Dictionary, day: int) -> String:
	if not s.alive or s.pending != "" or not school_day(day): return ""
	var st := stage(s, day)
	var a := age(s, day)
	var year: int = Time.get_date_dict_from_unix_time(day * 86400).year
	var zk: bool = (st == "初中" and a >= 14.5) or (st == "初三复读" and day - s.track_start > 180)
	if zk and day == _first_school(year, 6, 25): return "中考"
	var gk:bool=(st=="高中" and day-s.track_start>=int(2.5*365.25)) or (st=="高三复读" and day-s.track_start>180)
	if gk and day==_first_school(year,6,7):return "高考"
	if st not in ["小学","初中","初三复读","高中","高三复读","大学"]: return ""
	if day == _first_school(year, 1, 15): return "期末"
	if day == _first_school(year, 7, 5) and not zk and not gk: return "期末"
	return ""

## 有真教室的学段：亲历那天按上了几节课算
static func room_stage(st: String) -> bool:
	return st in ["小学","初中","初三复读","高中","高三复读"]

## 期末、中考要在考场里亲历的学段
static func exam_room(st: String) -> bool:
	return st in ["小学","初中","初三复读","高中","高三复读"]

## 一张卷子的分：底子看这一科的学业，答对的题加分，当天困不困、心情好不好也有影响
static func paper_score(s: Dictionary, sub: String, full: int, right: int, asked: int, state: float, rng: RandomNumberGenerator) -> int:
	var k: float = s.skills[sub] / 100.0 * 0.92 + 0.04 + (right * 2 - asked) * 0.025 + state + rng.randfn(0, 0.035)
	return clampi(roundi(full * k), 0, full)

## 精力、心情对考试的影响
static func state_bonus(needs: Array) -> float:
	if needs.size() != 6: return 0.0
	return ((needs[3] - 60.0) * 0.4 + (needs[5] - 60.0) * 0.3) / 750.0

## 判卷、排名。subs 里 -1 是缺考，-2 是作弊记零分
static func subjects(s:Dictionary, day:int) -> Array:
	if stage(s, day) == "小学" and age(s,day) < 8: return ["语文","数学","理科","文科"]
	return SUBJECTS

static func grade_exam(s: Dictionary, day: int, kind: String, subs: Dictionary) -> Dictionary:
	var full := 150 if kind in ["中考","高考"] else 100
	var total := 0
	for k in subjects(s,day): total += maxi(0, int(subs.get(k, -1)))
	var pct := total * 100.0 / (full * subjects(s,day).size())
	var rank := 1
	for m in s.mates:
		if mate_level(m, day) > pct: rank += 1
	var result := {"kind":kind, "day":day, "subs":subs, "total":total, "full":full, "rank":rank, "n":s.mates.size() + 1, "seen":false}
	result.words = exam_reaction(s, result)
	return result

## 家里看到成绩的反应
static func exam_reaction(s: Dictionary, r: Dictionary) -> String:
	var who := "妈妈" if at_home(s, 1) else ("爸爸" if at_home(s, 0) else "爷爷奶奶")
	var family := family_of(s)
	var top: bool = r.rank <= 3
	var low: bool = r.rank > r.n * 0.7
	if r.kind == "高考":
		if r.total>=600:return "%s看着总分，眼圈都红了"%who
		if r.total>=450:return "%s松了口气：可以考虑本科了"%who
		return "%s说：不论走哪条路，日子还是要自己过"%who
	if r.kind == "中考":
		if r.total >= 600: return "%s一把抱住你，眼圈都红了" % who
		if r.total >= 480: return "%s长出了一口气：上普高稳了" % who
		if r.total >= 420: return "%s皱着眉头算择校费" % who
		return "%s半天没说话，最后说：没事，路多着呢" % who
	if top: return "爸爸难得笑了一回，说别骄傲" if family == "体制内" else "%s高兴坏了，晚上加了两个菜" % who
	if low:
		match family:
			"体制内": return "爸爸把成绩单拍在桌上，一个月不许碰手机"
			"留守": return "爷爷奶奶看不懂成绩单，只问你吃饱了没"
			"老板": return "爸爸说大不了花钱上私立，你心里却不是滋味"
			"进城务工","个体户","下岗再就业": return "%s叹了口气：咱家就指望你了" % who
		return "%s看着成绩单，一晚上没给你好脸色" % who
	return "%s看了看成绩单，说下回再加把劲" % who

## 考完以后：记下成绩、按名次调座位；中考就等出分
static func after_exam(s: Dictionary, r: Dictionary, day: int, rng: RandomNumberGenerator) -> Array:
	s.result = r
	s.warn = 0
	var out := []
	if r.kind in ["中考","高考"]:
		s.score = r.total
		s.pending = r.kind
		s.zk_seen = false
		remember(s, day, "参加了"+r.kind)
		out.append([r.kind+"考完了。"+("六月二十五日" if r.kind=="高考" else "七月十日")+"出分，回家用电脑查分", true])
		return out
	s.term = r.total * 1.0 / subjects(s,day).size()
	var line := "期末考试，总分 %d，全班第 %d 名（共 %d 人）。%s" % [r.total, r.rank, r.n, r.words]
	out.append([line, true])
	if r.rank == 1: remember(s, day, "期末考了全班第一")
	elif r.rank == r.n: remember(s, day, "期末考了全班倒数第一")
	if stage(s, day) in ["初中","初三复读"]:
		s.seat = (1 + clampi(int((r.rank - 1) * 3.0 / r.n), 0, 2)) * 6 + rng.randi_range(0, 5)
		out.append(["班主任按名次调了座位，下学期你坐第 %d 排" % (seat_row(s) + 1), false])
	if r.words.contains("手机") or r.words.contains("脸色"): s.rebel = minf(100, s.get("rebel", 0.0) + 5)
	return out

## 每学期开学选班干部：看人缘、成绩、体育和班主任喜不喜欢你
static func elect(s: Dictionary, rng: RandomNumberGenerator, day: int) -> String:
	var head := head_teacher(s)
	var fond: int = head.get("f", 50)
	var best := "语文"
	for k in SUBJECTS:
		if s.skills[k] > s.skills[best]: best = k
	var post := ""
	if s.skills["社交"] >= 60 and fond >= 50 and rng.randf() < 0.6: post = "班长"
	elif avg_study(s) >= 70 and rng.randf() < 0.6: post = "学习委员"
	elif s.skills["运动"] >= 62 and rng.randf() < 0.6: post = "体育委员"
	elif s.skills[best] >= 66 and rng.randf() < 0.7: post = course_of(s, best, day, 0) + "课代表"
	var old: String = s.get("post", "")
	s.post = post
	if post == old: return ""
	if post == "": return "新学期改选班干部，这回没你" if old != "" else ""
	remember(s, day, "当上了%s" % post)
	return "新学期改选班干部，你当上了%s" % post

## 早上交作业：昨晚没写完的被点名
static func hand_in(s: Dictionary, day: int) -> Array:
	var hw: Array = s.get("hw", [])
	if hw.is_empty() or int(s.get("hw_day", day)) >= day: return []
	var missed := hw.duplicate()
	for c in missed:
		var t := teacher_of(s, c)
		if not t.is_empty(): t.f = clampi(t.f - 4, 0, 100)
	s.hw = []
	return missed

## 这节课老师留作业；初一到初三一天比一天多
static func assign_hw(s: Dictionary, course: String, day: int) -> bool:
	if int(s.get("hw_day", -1)) != day:
		s.hw = []
		s.hw_day = day
	var cap: int = 2 if stage(s, day) == "小学" else HOMEWORK[grade_index(s, day)]
	if course in s.hw or s.hw.size() >= cap: return false
	s.hw.append(course)
	return true

## 一科作业要写多久（分钟）
static func hw_minutes(s: Dictionary, course: String, day: float) -> int:
	var t := teacher_of(s, course)
	var strict: bool = TEACHER_TYPES[t.get("t", 1)] == "严厉"
	if stage(s, day) == "小学": return 20
	return 25 + grade_index(s, day) * 8 + (12 if strict else 0)

## 同学里最要好的异性
static func fond_mate(s: Dictionary) -> Dictionary:
	var pick := {}
	for m in s.mates:
		if m.s != s.sex and (pick.is_empty() or m.f > pick.f): pick = m
	return pick

static func dating(s: Dictionary) -> bool:
	return s.get("crush", {}).get("st", "") == "在一起"

## 早恋被班主任发现：叫家长，一半的人就此分开
static func caught_dating(s: Dictionary, day: int, rng: RandomNumberGenerator) -> String:
	var c: Dictionary = s.crush
	s.rebel = minf(100, s.get("rebel", 0.0) + 8)
	remember(s, day, "和%s早恋被班主任发现，叫了家长" % c.n)
	if rng.randf() < 0.5:
		c.st = "分手"
		c.d = day
		return "早恋被班主任发现，叫了家长。在家里和学校的压力下，你和%s分开了" % c.n
	return "早恋被班主任发现，叫了家长。你和%s没分开，只是更小心了" % c.n

## 被叫家长：班干部撤掉，调到讲台边那排
static func punish(s: Dictionary, day: int) -> String:
	var words := ""
	if s.get("post", "") != "":
		words += "，%s也被撤了" % s.post
		s.post = ""
	s.seat = int(s.get("seat", 8)) % 6
	s.rebel = minf(100, s.get("rebel", 0.0) + 6)
	return words + "，座位调到了讲台边"

## 初中的一天：班干部、早恋、叛逆期
static func _junior_day(s: Dictionary, day: int, rng: RandomNumberGenerator, lived: bool, school: bool) -> Array:
	var out := []
	var a := age(s, day)
	if school and term_start(day):
		var w := elect(s, rng, day)
		if w != "": out.append([w, false])
	var post: String = s.get("post", "")
	if school and post != "":
		s.skills["社交"] = minf(100, s.skills["社交"] + 0.015)
		if post == "班长": s.risks[5] = minf(100, s.risks[5] + 0.004)
	# 早恋：先是悄悄喜欢，再是传纸条、在一起，可能被发现，也可能自己散了
	var c: Dictionary = s.get("crush", {})
	if a >= 12.5 and not lived and (c.is_empty() or (c.st == "分手" and day - int(c.get("d", 0)) > 150)):
		var m := fond_mate(s)
		if not m.is_empty() and m.f >= 55 and rng.randf() < 0.0012 + s.skills["社交"] * 0.00002:
			s.crush = {"n":m.n, "st":"暗恋", "d":day}
			remember(s, day, "心里悄悄喜欢上了%s" % m.n)
			out.append(["你发现自己总是偷偷看%s" % m.n, false])
	elif not c.is_empty() and c.st == "暗恋" and not lived and rng.randf() < 0.0015:
		confess(s, day, 0.5)
		if dating(s): out.append(["你和%s在一起了" % c.n, true])
	elif dating(s):
		s.risks[5] = maxf(0, s.risks[5] - 0.02)
		if school and rng.randf() < 0.003: out.append([caught_dating(s, day, rng), true])
		elif rng.randf() < 0.0015:
			c.st = "分手"
			c.d = day
			remember(s, day, "和%s分手了" % c.n)
			out.append(["你和%s分手了，难过了好一阵" % c.n, false])
	# 叛逆期：快进时跟家里起冲突，偶尔翻墙逃课
	var r: float = s.get("rebel", 0.0)
	if not lived and r >= 45 and rng.randf() < (r - 35) * 0.0004:
		var fights := ["嫌爸妈管得多，吵了一架，摔上了房门","偷偷把头发剪成了爸妈看不惯的样子","整晚锁着门不出来，饭也没吃"]
		s.risks[5] = minf(100, s.risks[5] + 0.5)
		out.append([_pick(rng, fights), false])
	if not lived and school and r >= 60 and rng.randf() < 0.002:
		s.absent += 1
		out.append(["和同学翻墙出去上网，被班主任逮了回来", s.absent % 3 == 0])
	return out

## 表白：成不成看对方有多喜欢你
static func confess(s: Dictionary, day: int, luck: float) -> bool:
	var c: Dictionary = s.crush
	var m := {}
	for x in s.mates:
		if x.n == c.n: m = x
	var f: float = m.get("f", 50)
	if randf() < clampf((f - 40.0) / 60.0, 0.05, 0.95) * (0.6 + luck * 0.8):
		c.st = "在一起"
		c.d = day
		if not s.has("first_love"): s.first_love = c.n
		remember(s, day, "初恋：和%s在一起了" % c.n if s.first_love == c.n else "和%s在一起了" % c.n)
		return true
	if not m.is_empty(): m.f = clampi(m.f - 5, 0, 100)
	return false

## 叛逆：十二三岁起往上走，家里管得严、爸妈不在身边、被罚的多都会更逆反；长大了慢慢回落
static func _rebel_drift(s: Dictionary, a: float) -> void:
	var r: float = s.get("rebel", 0.0)
	if a >= 12 and a < 18:
		var up := 0.05 if a < 16 else 0.015
		if family_of(s) in ["体制内","老板"]: up += 0.02
		var away: Array = s.get("away", [false, false])
		if away[0] or away[1]: up += 0.015
		if s.plan["学习"] == 2: up += 0.01
		if dating(s): up += 0.01
		r += up - r * 0.0015
	elif r > 0:
		r -= r * 0.01
	if a >= 12 or s.has("rebel"): s.rebel = clampf(r, 0, 100)

## 中考、高考成绩，满分 750
static func exam(s: Dictionary, rng: RandomNumberGenerator) -> int:
	var luck := rng.randfn(0, 22)
	var shape := 0.0
	var needs: Array = s.get("_needs", [])
	if needs.size() == 6: shape = (needs[3] - 60) * 0.4 + (needs[5] - 60) * 0.3
	return clampi(int(avg_study(s) * 7.5 + luck + shape), 80, 740)

## 现在要做的决定和能选的路：[[文字, 代码, 能不能选]]
static func choices(s: Dictionary, day: float) -> Array:
	var a := age(s, day)
	match s.pending:
		"中考":
			return [["上普通高中（%s）" % SCHOOLS["高中"], "高中", s.score >= 480],
				["交择校费上高中  ¥20000", "择校", s.score >= 420 and s.wealth >= 1],
				["上中专学手艺（%s）" % SCHOOLS["中专"], "中专", true],
				["复读一年再考", "初三复读", not s.retake],
				["不上学了" + ("，去找工作" if a >= 16 else "（满 16 岁才能工作）"), "待业", true]]
		"高考":
			return [["上本科（%s）" % SCHOOLS["大学"], "大学", s.score >= 450],
				["上大专（%s）" % SCHOOLS["大专"], "大专", s.score >= 200],
				["复读一年再考", "高三复读", not s.retake],
				["去参军", "参军", a < 23],
				["直接工作", "工作", true]]
		"中专毕业":
			return [["去工作", "工作", true], ["考大专", "大专", s.skills["手艺"] >= 55 or avg_study(s) >= 55]]
		"大专毕业":
			return [["去工作", "工作", true], ["专升本", "大学", avg_study(s) >= 70]]
		"大学毕业":
			return [["去工作", "工作", true], ["考研（学业或实际考研模拟达标）", "研究生", avg_study(s) >= 75 or preload("res://脚本/人生升学账.gd").grad_ready(s)], ["考公务员", "公务员", avg_study(s) >= 68]]
		"毕业":
			return [["去工作", "工作", true]]
	return []

## 照选的路走。返回一句话
static func choose(s: Dictionary, code: String, day: int, rng: RandomNumberGenerator) -> String:
	var was: String = s.pending
	s.pending = ""
	if was == "中考" and code != "初三复读":
		s.erase("post")
		s.hw = []
	match code:
		"高中","择校","初三复读","高三复读","中专","大学","大专","研究生","参军":
			if code == "择校":
				code = "高中"
				s.wealth = maxi(0, s.wealth - 1)
			s.retake = code.ends_with("复读")
			if was == "中考" and code != "初三复读": s.edu = "初中"
			if was == "高考" and code != "高三复读": s.edu = "高中"
			if was == "中专毕业": s.edu = "中专"
			if was == "大专毕业": s.edu = "大专"
			if was == "大学毕业": s.edu = "本科"
			s.track = code
			s.track_start = day
			if not code.ends_with("复读") and code != "参军": new_class(s, rng, code=="高中",31 if code=="高中" else 17)
			var school := school_of(code)
			var words := ("去当兵了" if code == "参军" else ("留级复读，再拼一年" if code.ends_with("复读") else "进了" + school + "，" + grade(s, day + 1)))
			remember(s, day, words)
			return words
		"公务员":
			s.edu = "本科"
			s.track = "待业"
			s.track_start = day
			s.job = "";s.income = 0
			remember(s, day, "准备到政务服务中心寻找工作")
			return "先去政务服务中心，和工作人员谈实际招聘；也可以选择其他工作。"
		"待业":
			if was == "中考": s.edu = "初中"
			s.track = "待业"
			s.track_start = day
			remember(s, day, "不再上学了")
			return "不再上学了" + ("" if age(s, day) >= 16 else "，满 16 岁就能去打工")
		"工作":
			if was == "高考": s.edu = "高中"
			elif was == "中专毕业": s.edu = "中专"
			elif was == "大专毕业": s.edu = "大专"
			elif was == "大学毕业": s.edu = "本科"
			return find_job(s, day, rng)
	return ""

static func _hire(s: Dictionary, job: Array, day: int) -> void:
	s.track = "工作"
	s.track_start = day
	s.job = job[0]
	s.income = int(job[1])
	remember(s, day, "开始当%s，日薪 ¥%d" % [s.job, s.income])

## 按学历挑一份工作
static func find_job(s: Dictionary, day: int, _rng: RandomNumberGenerator) -> String:
	if s.track != "工作":
		s.track = "待业"
		s.track_start = day
		s.job = "";s.income = 0
	if age(s, day)<18: return "先完成当前学业，满18岁可去单位应聘"
	return "去有招工牌的单位找管事的谈，完成实际试工才会录用；工作地点由你决定。"

## 某项方针现在是什么
static func plan(s: Dictionary, key: String) -> String:
	return PLANS[key][s.plan[key]]

## 年龄放大隐患：同样的坏习惯，年轻时几乎没感觉
static func _age_gain(a: float) -> float:
	if a < 18: return 0.3
	if a < 35: return 0.6
	if a < 50: return 1.0
	if a < 65: return 1.6
	return 2.4

## 结算一天。lived 为 true 表示这天是亲手过的（课堂另算学业）。
## 返回这天发生的事：[文字, 是否要停下快进]
static func live_day(s: Dictionary, day: int, rng: RandomNumberGenerator, lived: bool) -> Array:
	var out := []
	if not s.alive: return out
	var a := age(s, day)
	var st := stage(s, day)
	var school := studying(st) and school_day(day)
	var p: Dictionary = s.plan
	var effort: float = [1.0, 0.6, 0.2][p["学习"]]
	# 学业：成绩是在同龄人里的位置，向努力程度对应的目标慢慢靠
	if school and st not in ["幼儿园"]:
		var in_class: bool = lived and (room_stage(st) or st in ["大学","研究生","大专","中专"])  # 有真教室的学段，亲历那天按上了几节课算
		var attended: bool = not in_class or s.class_today > 0
		if in_class:
			effort = clampf(s.class_today / (7.0 if st=="小学" else (8.0 if st in ["高中","高三复读"] else (2.0 if st in ["大学","研究生","大专","中专"] else 6.0))), 0.0, 1.0)
			if s.class_today == 0:
				s.absent += 1
				out.append(["今天一节课都没上，老师记了旷课", false])
				if s.absent % 3 == 0:
					out.append(["班主任给家里打了电话，爸妈很生气", true])
					remember(s, day, "旷课被班主任叫了家长")
		if attended:
			var mood := 1.0 if s.injury == "" else 0.7
			for k in SUBJECTS:
				var target: float = 32.0 + 62.0 * effort + (s.skills[k] - 45.0) * 0.15 - (5.0 if dating(s) else 0.0)
				var rate := 0.006 * mood * (0.0 if in_class else 1.0)
				s.skills[k] = clampf(s.skills[k] + (target - s.skills[k]) * rate, 0, 100)
		if not lived:
			for m in s.mates: m.f = clampi(m.f + (1 if rng.randf() < 0.04 + s.skills["社交"]*0.0006 else 0), 0, 100)
	elif school and st == "幼儿园" and not sick(s):
		s.skills["社交"] = minf(100, s.skills["社交"] + (0.05 if lived and s.class_today > 0 else 0.02))
		if not lived and children_day(day):
			remember(s, day, "六一儿童节，在幼儿园和小朋友一起上台表演了节目")
	# 初中的班级生活：班干部、早恋、叛逆期
	if st in ["初中","初三复读"] and not s.mates.is_empty(): out.append_array(_junior_day(s, day, rng, lived, school))
	_rebel_drift(s, a)
	# 期末、中考：亲历的那天按考场里的卷面算，快进就按学业估
	var kind := exam_kind(s, day)
	if kind != "":
		var r0: Dictionary = s.get("result", {})
		if r0.get("day", -1) != day:
			var subs := {}
			var live: bool = lived and exam_room(st)
			var paper: Dictionary = s.get("paper", {})
			for k in subjects(s,day):
				if live: subs[k] = int(paper.get("subs", {}).get(k, -1)) if paper.get("day", -1) == day else -1
				else: subs[k] = paper_score(s, k, 150 if kind in ["中考","高考"] else 100, 0, 0, state_bonus(s.get("_needs", [])), rng)
			r0 = grade_exam(s, day, kind, subs)
		var quiet: bool = not exam_room(st)
		for e in after_exam(s, r0, day, rng): out.append([e[0], e[1] and not quiet])
	if not lived and s.has("hw"): s.hw = []
	# 课余
	var r: Array = s.risks
	var g := _age_gain(a)
	match p["课余"]:
		0:
			if studying(st):
				for k in SUBJECTS: s.skills[k] = minf(100, s.skills[k] + 0.006)
		1:
			s.skills["运动"] = minf(100, s.skills["运动"] + 0.03)
			r[0] -= 0.02
			r[1] -= 0.03
			r[4] -= 0.03
			r[5] -= 0.02
		2:
			r[4] += 0.05 * g + (0.05 if a < 18 else 0.0)
			r[5] += 0.01
			s.skills["社交"] = minf(100, s.skills["社交"] + 0.01)
			if studying(st):
				for k in SUBJECTS: s.skills[k] = maxf(0, s.skills[k] - 0.005)
		3:
			s.skills["社交"] = minf(100, s.skills["社交"] + 0.025)
			r[5] -= 0.02
	# 每项习惯对七条隐患的影响
	var habit := {"作息":[[0,0,0,0,0,-0.01,-0.02],[0,0,0,0,0,0,0],[0.02*g,0,0,0,0,0.02*g,0.04*g+0.01]],
		"饮食":[[-0.02,-0.02,0,0,0,0,0],[0,0,0,0,0,0,0],[0.025*g,0.03*g,0.02*g,0,0,0,0]],
		"烟酒":[[0,0,0,0,0,0,0],[0.01*g,0,0.02*g,0.02*g,0,0,0],[0.03*g,0,0.035*g,0.04*g,0,0,0]]}
	for key in habit:
		if key == "烟酒" and a < 16: continue
		var row: Array = habit[key][p[key]]
		for i in 7: r[i] += row[i]
	if st == "工作":  # 上班的压力和久坐
		r[5] += 0.01 * g
		r[4] += 0.01 * g
	if a > 40:  # 身体慢慢变老
		for i in 7: r[i] += 0.003 * g
	for i in 7: r[i] = clampf(r[i] - r[i] * 0.0004, 0, 100)
	# 隐患越过阈值就会爆发，体质好的阈值高
	var line: float = 78.0 + (s.body - 70) * 0.3
	for i in 7:
		var key: String = RISKS[i]
		var tiers: Array = ILLS[key]
		if r[i] >= line and not tiers[0] in s.ills and rng.randf() < 0.004:
			s.ills.append(tiers[0])
			remember(s, day, "查出了%s" % tiers[0])
			out.append(["身体出了状况：查出%s。%s" % [tiers[0], "以后要长期注意" if key != "颈腰眼" else "配了一副眼镜"], true])
		elif r[i] >= line + 14 and tiers[0] in s.ills and not tiers[1] in s.ills and rng.randf() < 0.003:
			s.ills.append(tiers[1])
			var deadly: bool = tiers[1] in FATAL and a >= 38 and rng.randf() < clampf(0.12 + a * 0.004 - s.body * 0.001, 0.05, 0.6)
			if deadly:
				return _die(s, day, "%s发作，没能抢救过来" % tiers[1])
			remember(s, day, "%s发作，住院抢救后挺了过来" % tiers[1])
			s.heal = 30.0
			s.injury = tiers[1]
			out.append(["%s发作，住进了附属医院。抢救了过来，但身体大不如前" % tiers[1], true])
	# 小病
	if s.heal <= 0:
		var month: int = Time.get_date_dict_from_unix_time(day * 86400).month
		var cold: float = 0.003 + r[6] * 0.00008 + (0.003 if month in [11,12,1,2] else 0.0) + (0.002 if a < 6 or a > 70 else 0.0)
		if rng.randf() < cold:
			var ill: String = _pick(rng, ["感冒","发烧","肠胃炎","咳嗽"])
			s.injury = ill
			s.heal = rng.randf_range(3, 7)
			out.append(["得了%s，可到附属医院挂号" % ill, true])
	else:
		s.heal -= 1.0
		if s.heal <= 0:
			if s.injury != "": out.append(["%s好了" % s.injury, false])
			s.injury = ""
	# 意外：小概率的飞来横祸
	var chance := 0.00003 * (1.3 if p["作息"] == 2 or p["烟酒"] == 2 else 1.0)
	if a >= 3 and rng.randf() < chance:
		var month: int = Time.get_date_dict_from_unix_time(day * 86400).month
		var what: String = WINTER_ACCIDENT if month in [12,1,2] and rng.randf() < 0.4 else _pick(rng, ACCIDENTS)
		var roll := rng.randf()
		if roll < 0.02:
			return _die(s, day, what + "，再也没有醒来")
		elif roll < 0.10:
			s.injury = "重伤"
			s.heal = 120.0
			s.body = maxi(20, s.body - 12)
			remember(s, day, what + "，重伤，需要治疗")
			out.append([what + "。重伤，请到附属医院急诊外科", true])
		elif roll < 0.40:
			s.injury = "骨折"
			s.heal = 45.0
			remember(s, day, what + "，骨折了")
			out.append([what + "。骨折了，请到附属医院骨科", true])
		else:
			out.append([what + "。还好只是擦伤", false])
	# 留守的孩子上初中那年，爸妈回城里来了
	if family_of(s) == "留守" and a >= 12 and s.away[0]:
		s.away = [false, false]
		remember(s, day, "爸妈从外地回来了，一家人终于住在一起")
		out.append(["爸妈从外地回来了，以后一家人住在一起", true])
	# 家人老去
	for i in 2:
		if s.kin_alive[i] and rng.randf() < _hazard(s.kin[i] + a, 70):
			s.kin_alive[i] = false
			var who: String = ["爸爸","妈妈"][i]
			remember(s, day, "%s去世了，享年 %d 岁" % [who, int(s.kin[i] + a)])
			out.append(["%s走了。葬礼上，亲戚们都来了" % who, true])
	# 感情和生育不在快进时强制替玩家选。候选人会在实际广场出现，伴侣与家人由实体互动决定。
	if a>=22 and a<45 and s.partner=="" and FamilyLife.data(s,false).get("candidate","")=="" and rng.randf()<0.0006+s.skills["社交"]*.000012:
		var possible:=person_name(rng,s.sex=="男")
		FamilyLife.candidate(s,day,possible)
		out.append(["星华广场有个常来散步的人，想认识的话可以自己去看看。",true])
	var child:=FamilyLife.arrival(s,day)
	if not child.is_empty():out.append(["孩子%s出生了，回家可以亲自陪伴照顾。"%child.name,true])
	# 上班、升学、退休
	if st == "工作":
		if Career.data(s,false).is_empty(): s.skills["手艺"] = minf(100, s.skills["手艺"] + 0.01)
		if Career.data(s,false).is_empty() and Time.get_date_dict_from_unix_time(day * 86400).day == 1 and rng.randf() < 0.01 + s.skills["社交"]*0.0002:
			s.income = int(s.income * 1.12)
			out.append(["升职加薪，日薪涨到 ¥%d" % s.income, false])
		if a >= 60:
			s.track = "退休"
			s.track_start = day
			s.income = Career.pension(s)
			remember(s, day, "退休了")
			out.append(["你退休了，每天领退休金 ¥%d" % s.income, true])
	if st=="待业" and a>=60:
		s.track="退休";s.track_start=day;s.income=0
		remember(s,day,"进入晚年，仍然可以自由生活和寻找适合的活动")
		out.append(["进入晚年，没有正式工龄的退休收入，仍可在世界里活动。",true])
	if s.pending == "":
		var years: float = (day - s.track_start) / 365.25
		if st == "初中" and a >= 15.6: s.pending = "中考"  # 赶上中考那天的都在考场里考了，这里只兜底
		elif st == "初三复读" and years >= 1.3: s.pending = "中考"
		elif st in ["高中"] and years >= 3: s.pending = "高考"
		elif st == "高三复读" and years >= 1: s.pending = "高考"
		elif st == "中专" and years >= 3: s.pending = "中专毕业"
		elif st == "大专" and years >= 3: s.pending = "大专毕业"
		elif st == "大学" and years >= 4: s.pending = "大学毕业"
		elif st in ["研究生","参军"] and years >= TERMS[st]:
			if st == "研究生": s.edu = "硕士"
			s.pending = "毕业"
		if s.pending != "":
			if s.pending in ["中考","高考"]:
				s.score = exam(s, rng)
				remember(s, day, "%s考了 %d 分" % [s.pending, s.score])
				out.append(["%s出分了：%d 分。按 Tab 打开人生面板选择以后的路" % [s.pending, s.score], true])
			else:
				out.append(["毕业了。按 Tab 打开人生面板选择以后的路", true])
	# 第一天进新学校
	for pair in [[6.0,"小学"],[3.0,"幼儿园"],[12.0,"初中"]]:
		if a >= pair[0] and a - 1.0/365.25 < pair[0]:
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = s.seed + int(pair[0])
			new_class(s, rng2, pair[1] == "初中")
			if pair[1] == "初中":
				var w := elect(s, rng2, day)
				if w != "": out.append([w.replace("新学期改选班干部，", "开学选班干部，"), false])
			remember(s, day, "第一天去%s，背着新书包" % SCHOOLS[pair[1]])
			out.append(["你开始上%s了" % SCHOOLS[pair[1]], true])
	# 寿命
	if rng.randf() < _hazard(a, 60) * (1.0 + _sum(r) / 600.0) * (1.4 - s.body / 200.0) * (1.0 + s.ills.size() * 0.08):
		return _die(s, day, "安详地走了，家人守在床边" if a >= 70 else "突发急病离世")
	s.class_today = 0
	s.lived = false
	return out

static func _sum(list: Array) -> float:
	var t := 0.0
	for x in list: t += x
	return t

## 按年龄的死亡风险，每天。中位寿命约在 80 岁上下
static func _hazard(a: float, start: float) -> float:
	if a < start: return 0.0
	return 0.00775 * exp((a - 60.0) / 8.0) / 365.0

static func _die(s: Dictionary, day: int, cause: String) -> Array:
	s.alive = false
	s.cause = cause
	remember(s, day, cause)
	return [[cause, true]]

## 体检或自己察觉到的征兆
static func symptoms(s: Dictionary) -> Array:
	var out := []
	var line: float = 78.0 + (s.body - 70) * 0.3
	for i in 7:
		if s.risks[i] >= line - 18: out.append(SIGNS[RISKS[i]])
	return out

## 墓碑上那一句
static func epitaph(s: Dictionary, day: int) -> String:
	var a := int(age(s, day))
	var bits := []
	if s.job != "": bits.append("当过%s" % s.job)
	if s.married: bits.append("和%s相伴" % s.partner)
	if s.kids > 0: bits.append("有%d个孩子" % s.kids)
	if bits.is_empty(): bits.append("在月城走过了 %d 年" % a)
	return "%s（%s — %s），%s。" % [s.name, date_text(s.born), date_text(day), "，".join(bits)]

## 一生回顾里，小时候攥着不放的那样东西
static func keepsake(s: Dictionary, day: int) -> String:
	if not s.has("comfort"): return ""
	var a := age(s, day)
	var worn: String = {"布老虎":"一只耳朵补过两回", "摇铃":"摇起来只剩闷闷的一声", "皮球":"早就没气了，瘪成一块", "木勺":"勺边上全是小牙印", "积木":"漆掉光了，四个角磨得溜圆", "小鸭子":"颜色晒得发白，捏一下还会叫"}.get(s.comfort, "旧得看不出颜色了")
	if a < 6: return "%s一直搂在怀里，谁也没舍得拿走。" % s.comfort
	if a < 18: return "%s还摆在床头，%s。" % [s.comfort, worn]
	return "收拾屋子的人在抽屉最里头翻出一个%s，%s。" % [s.comfort, worn]


## 一生结束后可明确选择一个真实成年子女。子女的身份、出生日期和旧家庭住宅保留；
## 新的人生拥有自己的学历/职业与记录，不继承上一代职业计件。
static func inherit_child(old:Dictionary,index:int,day:int)->Dictionary:
	if old.alive or index<0:return {}
	var family:=FamilyLife.ensure(old,day)
	if index>=family.children.size():return {}
	var child:Dictionary=family.children[index]
	if day-child.born<int(18*365.25):return {}
	var s:=born(child.seed,child.born)
	s.name=child.name;s.sex=child.sex;s.born=child.born;s.last=day-1
	s.father=old.name if old.sex=="男" else (old.partner if old.partner!="" else "家人")
	s.mother=old.name if old.sex=="女" else (old.partner if old.partner!="" else "家人")
	s.fjob=old.job if old.sex=="男" and old.job!="" else "家人"
	s.mjob=old.job if old.sex=="女" and old.job!="" else "家人"
	var parent_age:=clampi(int(age(old,child.born)),18,60)
	s.kin=[parent_age,parent_age]
	s.kin_alive=[old.sex!="男" and old.partner!="",old.sex!="女" and old.partner!=""]
	s.away=[false,false];s.wealth=old.wealth;s.track="待业";s.track_start=day;s.edu="高中"
	s.memories=[]
	if old.get("home") is Dictionary and not old.home.is_empty():s.home=old.home.duplicate(true)
	s.skills["社交"]=clampf(float(s.skills["社交"])+float(child.bond)*.05,0,100)
	remember(s,day,"承接"+old.name+"的一生；回到熟悉的家，接下来走自己的路")
	FamilyLife.inherit_household(old,s,index,day)
	return s

static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	if s.has("time_flow") and not preload("res://脚本/人生时间.gd").valid(s.time_flow):return false
	if s.has("school_growth") and not preload("res://脚本/校园成长账.gd").valid(s.school_growth):return false
	if not preload("res://脚本/校园约定账.gd").valid(s):return false
	if s.has("early_play") and not preload("res://脚本/童年活动账.gd").valid(s.early_play):return false
	if s.has("travel_life") and not preload("res://脚本/人生旅行账.gd").valid(s.travel_life):return false
	if s.has("study_path") and not preload("res://脚本/人生升学账.gd").valid(s.study_path):return false
	if s.has("npc_parent_ids") and (not s.npc_parent_ids is Array or s.npc_parent_ids.size()!=2 or not s.npc_parent_ids.all(func(v):return v is String and v.length()<=140)):return false
	if s.has("career") and not Career.valid(s.career):return false
	if s.has("family_play") and (not s.get("kids") is int or not FamilyLife.valid(s.family_play,s.kids)):return false
	if s.has("study_work"):
		var sw:Variant=s.study_work
		if not sw is Dictionary or not sw.get("day") is int or sw.day< -1 or not sw.get("done") is Array or sw.done.size()>2:return false
		for k in sw.done:if k not in ["阅读","实训"] or sw.done.count(k)!=1:return false
		for k in ["read","practice"]:if not sw.get(k) is int or sw[k]<0 or sw[k]>1000000:return false
	var types := {"v":TYPE_INT,"seed":TYPE_INT,"name":TYPE_STRING,"sex":TYPE_STRING,"born":TYPE_INT,"last":TYPE_INT,
		"father":TYPE_STRING,"mother":TYPE_STRING,"fjob":TYPE_STRING,"mjob":TYPE_STRING,"wealth":TYPE_INT,"kin":TYPE_ARRAY,
		"kin_alive":TYPE_ARRAY,"body":TYPE_INT,"skills":TYPE_DICTIONARY,"risks":TYPE_ARRAY,"ills":TYPE_ARRAY,"injury":TYPE_STRING,
		"heal":TYPE_FLOAT,"track":TYPE_STRING,"track_start":TYPE_INT,"edu":TYPE_STRING,"pending":TYPE_STRING,"score":TYPE_INT,
		"retake":TYPE_BOOL,"term":TYPE_FLOAT,"plan":TYPE_DICTIONARY,"mates":TYPE_ARRAY,"teachers":TYPE_ARRAY,"warn":TYPE_INT,
		"absent":TYPE_INT,"class_today":TYPE_INT,"lived":TYPE_BOOL,"job":TYPE_STRING,"income":TYPE_INT,"partner":TYPE_STRING,
		"married":TYPE_BOOL,"kids":TYPE_INT,"memories":TYPE_ARRAY,"alive":TYPE_BOOL,"cause":TYPE_STRING,"events":TYPE_ARRAY}
	for k in types:
		if typeof(s.get(k)) != types[k]: return false
	if s.name.length() > 12 or s.wealth < 0 or s.wealth > 2 or s.body < 0 or s.body > 100: return false
	if s.risks.size() != 7 or s.kin.size() != 2 or s.kin_alive.size() != 2: return false
	# 家庭类型和不在身边的家人是后加的，老存档里可以没有
	if not s.get("迎新日",-1) is int or not s.get("迎新花",0) is int or s.get("迎新花",0) not in range(64): return false
	if not s.get("园内托管",false) is bool or not s.get("入园日期",0) is int or not s.get("接走日期",0) is int: return false
	if s.get("亲子同行","") not in ["","星河幼儿园","出生的家"]: return false
	if s.has("画册"):
		if not s.画册 is Array or var_to_bytes(s.画册).size()>530000: return false
		for page in s.画册:
			if not page is String: return false
	if s.has("pupil"):
		var p=s.pupil
		if not p is Dictionary or not p.get("money") is int or p.money<0 or not p.get("trust") is int or p.trust<0 or p.trust>100: return false
		if not p.get("purse",0) is int or p.get("purse",0)<0: return false
		if not p.get("savings",0) is int or p.get("savings",0)<0: return false
		if not p.get("week") is int or not p.get("spring") is int or not p.get("clubs") is Array or not p.get("records") is Array: return false
		if not p.get("items") is Dictionary or p.items.size()>32 or p.clubs.size()>6 or p.records.size()>24: return false
		for item in p.items:
			if not item is String or not p.items[item] is int or p.items[item]<=0: return false
	if s.has("primary"):
		var primary = s.primary
		if not primary is Dictionary or not primary.get("date") is int or not primary.get("edge") is int: return false
		if not primary.get("done") is Array or not primary.get("note") is String: return false
		if primary.done.size() > 128 or primary.note.length() > 120: return false
		for task in primary.done:
			if not task is String: return false
	if s.has("home") and not load("res://脚本/落户.gd").valid(s.home): return false
	if s.has("family") and not (s.family is String and FAMILIES.has(s.family)): return false
	var word = s.get("first_word", "妈妈")
	if not word is String or word.length() < 1 or word.length() > 4: return false
	if s.has("zhua") and not (s.zhua is String and s.zhua.length() in range(1, 9)): return false
	if s.has("comfort") and not (s.comfort is String and s.comfort in load("res://脚本/小物件.gd").PLAYTHINGS): return false
	if s.has("stood") and not s.stood is bool: return false
	var hugs = s.get("hugs", {})
	if not hugs is Dictionary or hugs.size() > 8: return false
	for k in hugs:
		if not k is String or not hugs[k] is float or not is_finite(hugs[k]) or hugs[k] < 0: return false
	for key in ["came_home", "first_shop"]:
		if s.has(key) and not s[key] is bool: return false
	for key in ["first_view", "first_steps", "first_out"]:
		if s.has(key) and s[key] not in ["爸爸","妈妈","爷爷","奶奶"]: return false
	var close = s.get("close", {})
	if not close is Dictionary: return false
	for k in close:
		if k not in ["爸爸","妈妈","爷爷","奶奶"] or not close[k] is float or not is_finite(close[k]) or close[k] < 0 or close[k] > 100: return false
	var finds = s.get("finds", [])
	if not finds is Array or finds.size() > 16 or not finds.all(func(k): return k is String and k.length() < 9): return false
	if not s.get("rolled", 0) is int or s.get("rolled", 0) < 0 or s.get("rolled", 0) > 9: return false
	# 学步期：墙上的画、会说的词、摞过多高
	var doodle = s.get("doodle", [])
	if not doodle is Array or doodle.size() > 200: return false
	for q in doodle:
		if not q is Array or q.size() != 3 or not q[0] is int or q[0] < 0 or q[0] > 3 or not q[1] is Vector3 or not q[1].is_finite(): return false
		if not q[2] is PackedVector3Array or q[2].is_empty() or q[2].size() > 80: return false
		for v in q[2]: if not v.is_finite(): return false
	if s.has("doodle_name") and not (s.doodle_name is String and s.doodle_name.length() in range(1, 9)): return false
	if s.has("doodle_age") and not (s.doodle_age is float and is_finite(s.doodle_age)): return false
	if not s.get("tower", 0) is int or s.get("tower", 0) < 0 or s.get("tower", 0) > 9: return false
	var words = s.get("words", {})
	if not words is Dictionary or words.size() > 40: return false
	for k in words:
		if not k is String or k.length() > 8 or not words[k] is int or words[k] < 0: return false
	# 对门、小伙伴、随身的那样东西、搬家也是后加的
	if not s.get("pal", 0) is int or s.get("pal", 0) < 0 or s.get("pal", 0) > 99: return false
	if s.get("toy_at", "家") not in ["家", "书包", "园", "箱", "怀"]: return false
	var boxes = s.get("boxes", {})
	if not boxes is Dictionary or boxes.get("st", "完") not in ["装", "拆", "完"]: return false
	for key in {"装":["in"], "拆":["left"]}.get(boxes.get("st", ""), []):
		if not boxes.get(key) is Array or boxes[key].size() > 4: return false
	if boxes.get("st", "") == "装" and not boxes["in"].all(func(k): return k is String and k.length() < 9): return false
	if boxes.get("st", "") == "拆" and not boxes.left.all(func(k): return k is int and k >= 0 and k < 4): return false
	# 洗澡、辅食
	var food = s.get("food", {})
	if not food is Dictionary or food.size() > 12: return false
	for k in food:
		if not k is String or k.length() > 6 or not food[k] is int or absi(food[k]) > 99: return false
	for key in ["food_love", "food_hate"]:
		if s.has(key) and not (s[key] is String and s[key].length() in range(1, 7)): return false
	if not s.get("spoon", 0) is int or s.get("spoon", 0) < 0 or s.get("spoon", 0) > 99: return false
	for key in ["pram", "pushed", "splash", "fled", "bathed", "self_fed", "flipped", "ate", "neighbour", "nap_toy", "cookie", "slippers", "hid", "two_words", "scrawled"]:
		if s.has(key) and not s[key] is bool: return false
	# 初中的班级生活也是后加的
	var extra := {"head":TYPE_INT,"seat":TYPE_INT,"post":TYPE_STRING,"rebel":TYPE_FLOAT,"hw":TYPE_ARRAY,"hw_day":TYPE_INT,
		"crush":TYPE_DICTIONARY,"first_love":TYPE_STRING,"paper":TYPE_DICTIONARY,"result":TYPE_DICTIONARY,"zk_seen":TYPE_BOOL}
	for k in extra:
		if s.has(k) and typeof(s[k]) != extra[k]: return false
	if int(s.get("head", 0)) < 0 or int(s.get("seat", 0)) < 0 or int(s.get("seat", 0)) > 47 or s.get("post", "").length() > 10: return false
	var rebel: float = s.get("rebel", 0.0)
	if not is_finite(rebel) or rebel < 0 or rebel > 100 or s.get("hw", []).size() > 12 or s.get("first_love", "").length() > 12: return false
	for c in s.get("hw", []):
		if not c is String: return false
	var crush: Dictionary = s.get("crush", {})
	if not crush.is_empty() and (not crush.get("n") is String or crush.get("st") not in ["暗恋","在一起","分手"]): return false
	for key in ["paper", "result"]:
		var subs = s.get(key, {}).get("subs", {})
		if not subs is Dictionary or subs.size() > 5: return false
		for k in subs:
			if not k is String or not subs[k] is int: return false
	if s.has("away"):
		if not s.away is Array or s.away.size() != 2 or not s.away[0] is bool or not s.away[1] is bool: return false
	for x in s.risks:
		if not x is float or not is_finite(x) or x < 0 or x > 100: return false
	for k in SKILLS:
		var x = s.skills.get(k)
		if not x is float or not is_finite(x) or x < 0 or x > 120: return false
	for k in PLANS:
		var x = s.plan.get(k)
		if not x is int or x < 0 or x >= PLANS[k].size(): return false
	if s.mates.size() > 49 or s.teachers.size() > 13 or s.memories.size() > 120 or s.ills.size() > 20 or s.events.size() > 40: return false
	for m in s.mates:
		if not m is Dictionary or not m.get("n") is String or not m.get("f") is int or not m.get("k") is int: return false
		if m.has("memory"):
			if not m.memory is Array or m.memory.size()>15 or not m.get("growth") is Array or not m.get("friends") is Array or m.friends.size()!=3: return false
			for id in m.friends:
				if not id is int or id<0 or id>=s.mates.size(): return false
	for t in s.teachers:
		if not t is Dictionary or not t.get("n") is String or not t.get("sub") is String or not t.get("t") is int: return false
	for m in s.memories:
		if not m is Array or m.size() != 2 or not m[0] is int or not m[1] is String: return false
	return s.edu in EDU and is_finite(s.heal) and is_finite(s.term)
