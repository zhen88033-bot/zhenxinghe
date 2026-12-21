extends RefCounted
## 人生模式的数据和规则：随机家庭、年龄阶段、隐患累积、意外、考试、分流、寿命。
## 只管数字，不碰场景。快进的「过日子」和亲历的每一天都用 live_day() 结算。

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
	"中专":"青城星河职业技术学校","大专":"星河职业学院","大学":"星河大学","研究生":"星河大学研究生院"}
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

## 认识的同学和老师，进初中、高中、大学时换一批
static func new_class(s: Dictionary, rng: RandomNumberGenerator) -> void:
	s.mates.clear()
	for i in 17:
		var girl := rng.randf() < 0.5
		s.mates.append({"n":person_name(rng, girl), "s":"女" if girl else "男", "f":rng.randi_range(25,55), "k":rng.randi()})
	s.teachers.clear()
	for sub in SUBJECTS:
		var girl := rng.randf() < 0.6
		s.teachers.append({"n":SURNAMES[rng.randi_range(0,SURNAMES.length()-1)] + ("老师"), "sub":sub, "t":rng.randi_range(0,3), "f":50, "s":"女" if girl else "男"})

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
			return [["去工作", "工作", true], ["考研", "研究生", avg_study(s) >= 75], ["考公务员", "公务员", avg_study(s) >= 68]]
		"毕业":
			return [["去工作", "工作", true]]
	return []

## 照选的路走。返回一句话
static func choose(s: Dictionary, code: String, day: int, rng: RandomNumberGenerator) -> String:
	var was: String = s.pending
	s.pending = ""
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
			if not code.ends_with("复读") and code != "参军": new_class(s, rng)
			var school := school_of(code)
			var words := ("去当兵了" if code == "参军" else ("留级复读，再拼一年" if code.ends_with("复读") else "进了" + school + "，" + grade(s, day + 1)))
			remember(s, day, words)
			return words
		"公务员":
			s.edu = "本科"
			_hire(s, ["公务员",240,"本科"], day)
			return "考上了公务员"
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
static func find_job(s: Dictionary, day: int, rng: RandomNumberGenerator) -> String:
	if age(s, day) < 16:
		s.track = "待业"
		return "还不满 16 岁，没有地方肯要你"
	var level := EDU.find(s.edu)
	var open := []
	for job in JOBS:
		if EDU.find(job[2]) <= level and not (job[0] == "外卖骑手" and age(s, day) < 18): open.append(job)
	open.sort_custom(func(x, y): return x[1] > y[1])
	var job: Array = open[mini(open.size()-1, rng.randi_range(0, 1))]
	_hire(s, job, day)
	return "找到工作：%s，日薪 ¥%d" % [s.job, s.income]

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
		var in_class: bool = lived and st in ["小学","初中"]  # 有真教室的学段，亲历那天按上了几节课算
		var attended: bool = not in_class or s.class_today > 0
		if in_class:
			effort = clampf(s.class_today / 6.0, 0.0, 1.0)
			if s.class_today == 0:
				s.absent += 1
				out.append(["今天一节课都没上，老师记了旷课", false])
				if s.absent % 3 == 0:
					out.append(["班主任给家里打了电话，爸妈很生气", true])
					remember(s, day, "旷课被班主任叫了家长")
		if attended:
			var mood := 1.0 if s.injury == "" else 0.7
			for k in SUBJECTS:
				var target: float = 32.0 + 62.0 * effort + (s.skills[k] - 45.0) * 0.15
				var rate := 0.006 * mood * (0.0 if in_class else 1.0)
				s.skills[k] = clampf(s.skills[k] + (target - s.skills[k]) * rate, 0, 100)
		if not lived:
			for m in s.mates: m.f = clampi(m.f + (1 if rng.randf() < 0.04 + s.skills["社交"]*0.0006 else 0), 0, 100)
	elif school and st == "幼儿园" and not sick(s):
		s.skills["社交"] = minf(100, s.skills["社交"] + (0.05 if lived and s.class_today > 0 else 0.02))
		if not lived and children_day(day):
			remember(s, day, "六一儿童节，在幼儿园和小朋友一起上台表演了节目")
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
	# 成年后的感情和家庭
	if a >= 22 and a < 45 and s.partner == "" and rng.randf() < 0.0006 + s.skills["社交"] * 0.000012:
		s.partner = person_name(rng, s.sex == "男")
		remember(s, day, "和%s在一起了" % s.partner)
		out.append(["你和%s在一起了" % s.partner, true])
	elif s.partner != "" and not s.married and rng.randf() < 0.0012:
		s.married = true
		remember(s, day, "和%s结婚了" % s.partner)
		out.append(["你和%s结婚了，婚礼办在中山路的饭店" % s.partner, true])
	elif s.married and a < 42 and s.kids < 3 and rng.randf() < (0.0008 if s.kids == 0 else 0.0003):
		s.kids += 1
		remember(s, day, "第%d个孩子出生了" % s.kids)
		out.append(["你的第%d个孩子在附属医院出生了" % s.kids, true])
	# 上班、升学、退休
	if st == "工作":
		s.skills["手艺"] = minf(100, s.skills["手艺"] + 0.01)
		if Time.get_date_dict_from_unix_time(day * 86400).day == 1 and rng.randf() < 0.01 + s.skills["社交"]*0.0002:
			s.income = int(s.income * 1.12)
			out.append(["升职加薪，日薪涨到 ¥%d" % s.income, false])
		if a >= 60:
			s.track = "退休"
			s.track_start = day
			s.income = int(s.income * 0.55)
			remember(s, day, "退休了")
			out.append(["你退休了，每天领退休金 ¥%d" % s.income, true])
	if s.pending == "":
		var years: float = (day - s.track_start) / 365.25
		if st == "初中" and a >= 15: s.pending = "中考"
		elif st == "初三复读" and years >= 1: s.pending = "中考"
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
		elif st in ["小学","初中","高中","大学"] and school:
			var md: int = Time.get_date_dict_from_unix_time(day * 86400).month * 100 + Time.get_date_dict_from_unix_time(day * 86400).day
			if md == 115 or md == 705:
				s.term = avg_study(s)
				s.warn = 0
				var rank := "名列前茅" if s.term >= 85 else ("中游" if s.term >= 60 else "倒数")
				out.append(["期末考试，平均 %d 分，在班里%s" % [int(s.term), rank], false])
				if s.term >= 90 and not (("在%s一直名列前茅" % school_of(st)) in str(s.memories)): remember(s, day, "在%s一直名列前茅" % school_of(st))
	# 第一天进新学校
	for pair in [[6.0,"小学"],[3.0,"幼儿园"],[12.0,"初中"]]:
		if a >= pair[0] and a - 1.0/365.25 < pair[0]:
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = s.seed + int(pair[0])
			new_class(s, rng2)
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
	if s.kids > 0: bits.append("养大了%d个孩子" % s.kids)
	if bits.is_empty(): bits.append("在青城走过了 %d 年" % a)
	return "%s（%s — %s），%s。" % [s.name, date_text(s.born), date_text(day), "，".join(bits)]

static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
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
	if s.has("primary"):
		var primary = s.primary
		if not primary is Dictionary or not primary.get("date") is int or not primary.get("edge") is int: return false
		if not primary.get("done") is Array or not primary.get("note") is String: return false
		if primary.done.size() > 32 or primary.note.length() > 120: return false
		for task in primary.done:
			if not task is String: return false
	if s.has("family") and not (s.family is String and FAMILIES.has(s.family)): return false
	for key in ["first_view", "first_word", "first_steps"]:
		if s.has(key) and s[key] not in ["爸爸","妈妈","爷爷","奶奶"]: return false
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
	if s.mates.size() > 40 or s.teachers.size() > 10 or s.memories.size() > 120 or s.ills.size() > 20 or s.events.size() > 40: return false
	for m in s.mates:
		if not m is Dictionary or not m.get("n") is String or not m.get("f") is int or not m.get("k") is int: return false
	for t in s.teachers:
		if not t is Dictionary or not t.get("n") is String or not t.get("sub") is String or not t.get("t") is int: return false
	for m in s.memories:
		if not m is Array or m.size() != 2 or not m[0] is int or not m[1] is String: return false
	return s.edu in EDU and is_finite(s.heal) and is_finite(s.term)
