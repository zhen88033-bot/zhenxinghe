extends RefCounted
## 家里人这一天怎么过：按职业、性子、你多大、今天星期几排出钟点。只算不演，走路和动作在 家人.gd。
## who：0 爸爸，1 妈妈，2 爷爷，3 奶奶。同一个人同一天算出来的总是一样，读档、快进都对得上。
const Story := preload("res://脚本/人生档案.gd")
const OUT := ["上班","买菜","下楼遛弯","晨练","应酬"]   ## 人不在屋里的事

## 0 到 1，跟着人、日子和用处定死
static func dice(st: Dictionary, date: int, who: int, salt: String) -> float:
	return float(hash([int(st.seed), date, who, salt]) % 1000) / 1000.0

static func weekday(date: int) -> int:
	return Time.get_date_dict_from_unix_time(date * 86400).weekday

## 今天谁在过日子：爸妈都不在身边（或都走了）、你还没成年，就是爷爷奶奶
static func members(st: Dictionary, date: int) -> Array[int]:
	var r: Array[int] = []
	for i in 2:
		if Story.at_home(st, i): r.append(i)
	if r.is_empty() and Story.age(st, date) < 18: r.assign([2, 3])
	return r

static func retired(st: Dictionary, who: int, date: int) -> bool:
	return who >= 2 or st.kin[who] + Story.age(st, date) >= [60, 55][who]

## 这份工作今天几点出门、几点到家。不上班给空的 Vector2；夜班到家的钟点大于 24
static func job_hours(st: Dictionary, who: int, date: int) -> Vector2:
	if st.has("hours") and st.hours.has(who): return st.hours[who]   # 楼里的邻居：户籍.gd 排好了上下班
	if who >= 2 or retired(st, who, date): return Vector2.ZERO
	var job: String = [st.fjob, st.mjob][who]
	var day := weekday(date)
	var work_day := day >= 1 and day <= 5
	var turn := posmod(date + int(st.seed) + who * 2, 60)
	var has := func(words: Array) -> bool: return words.any(func(w): return job.contains(w))
	var t := Vector2.ZERO
	if job == "在家照顾你" or job.contains("在外地"): return t
	if has.call(["早点"]): t = Vector2(4.6, 11.0) if turn % 7 else t
	elif has.call(["饭馆", "饭店"]): t = Vector2(9.6, 21.4) if turn % 7 else t
	elif has.call(["羊肉", "小卖部", "摊贩"]): t = Vector2(6.4, 18.6) if turn % 7 else t
	elif has.call(["公交", "出租"]): t = [Vector2(5.4, 14.2), Vector2(5.4, 14.2), Vector2(13.2, 22.4), Vector2(13.2, 22.4), Vector2.ZERO][turn % 5]
	elif has.call(["货车", "跑运输", "搬家"]): t = Vector2(6.6, 18.8) if turn % 6 else t
	elif has.call(["外卖"]): t = Vector2(10.0, 21.3) if turn % 7 else t
	elif has.call(["快递"]): t = Vector2(5.2, 14.4) if turn % 7 else t
	elif has.call(["保安", "护士", "护工"]): t = [Vector2(7.4, 17.8), Vector2(19.3, 32.2), Vector2.ZERO][turn % 3]
	elif has.call(["警察"]): t = Vector2(7.8, 18.2) if work_day else (Vector2(19.0, 32.4) if turn % 4 == 0 else t)
	elif has.call(["保洁", "家政", "钟点工"]): t = Vector2(6.8, 15.2) if turn % 7 else t
	elif has.call(["工厂工人", "建筑", "装修"]): t = Vector2(7.0, 18.0) if day != 0 else t
	elif has.call(["老师"]): t = Vector2(7.4, 17.4) if Story.school_day(date) else t
	elif has.call(["店", "超市", "导购", "收银", "美容", "车行"]): t = Vector2(8.8, 19.4) if turn % 6 else t
	elif work_day: t = Vector2(8.0, 20.4 if job == "程序员" else 18.0)
	if t == Vector2.ZERO: return t
	t.x += dice(st, date, who, "出门") * 0.2 - 0.1
	t.y += dice(st, date, who, "到家") * 0.4 - 0.2
	if t.y < 19.5 and t.y > 16 and dice(st, date, who, "加班") < 0.15: t.y += 1.6   # 加班，晚回来
	return t

## 当天谁留着看你。小时候身边总有个大人
static func minder(st: Dictionary, date: int) -> int:
	var here := members(st, date)
	if here.is_empty(): return -1
	for i in here:
		if i < 2 and [st.fjob, st.mjob][i] == "在家照顾你": return i
	if Story.age(st, date) >= 1 and Story.age(st, date) < 3: return here[posmod(date, here.size())]  # 倒着班带你
	return here.back()

## 出门和到家：在本来的班上，按你多大、有没有生病让一让
static func shift(st: Dictionary, who: int, date: int, stay := false) -> Vector2:
	var t := job_hours(st, who, date)
	var a := Story.age(st, date)
	if t == Vector2.ZERO or a >= 10: return t
	if who == minder(st, date):
		if a < 3 or stay or not Story.school_day(date): return Vector2.ZERO
		return Vector2(8.2, 15.3)   # 送完你再走，赶在放学前回来
	# 另一个人也不上夜班，免得夜里只剩你
	if t.y > 24: return Vector2.ZERO
	return t

## 这一天的安排：[[几点起, 做什么], …]，从 0 点排到 24 点
static func plan(st: Dictionary, who: int, date: int, stay := false) -> Array:
	var here := members(st, date)
	if who not in here: return [[0.0, "上班"]]
	var a := Story.age(st, date)
	var old := retired(st, who, date)
	var work := shift(st, who, date, stay)
	var before := shift(st, who, date - 1, false)
	var tail: float = before.y - 24.0 if before.y > 24 else 0.0
	var minding: bool = who == minder(st, date) and a < 3
	var off := work == Vector2.ZERO
	var hobby: String = ["浇花", "打电话", "看书", "扫地"][_trait(st, who)]
	var j := dice(st, date, who, "早晚") * 0.4 - 0.2
	var pupil := Story.stage(st, date) == "小学" and Story.school_day(date)
	var wake := (5.6 if old else (6.3 if not off or a >= 3 and a < 18 and Story.school_day(date) else 7.0)) + j
	if pupil and who == minder(st, date): wake = 5.9
	if not off: wake = minf(wake, work.x - 0.8)
	var early := wake < 5.3
	var bed := (21.6 if old or early else 22.7) + j
	var cook := func(meal: String, at: float) -> bool: return _cook(st, date, meal, at, stay) == who
	var p := [[0.0, "睡觉"], [wake, "洗漱"]]
	if early: p.append([wake + 0.3, "收拾东西"])
	else:
		p.append([wake + 0.3, "做饭" if cook.call("早饭", 6.6) else (hobby if not old else "晨练")])
		if pupil and who == minder(st, date): p.append_array([[6.5, "叫你起床"], [6.8, "做饭"]])
		var eat := maxf(7.1, wake + 0.6)
		p.append([eat, "吃饭"])
		p.append([eat + 0.4, "洗碗" if cook.call("早饭", 6.6) else "收拾东西"])
	p.append([8.1, "扫地" if cook.call("早饭", 6.6) else hobby])
	if minding: p.append([8.6, "陪你"])
	elif cook.call("午饭", 11.3): p.append([9.3, "买菜"])
	else: p.append([9.0, "看电视" if not old else "下楼遛弯"])
	p.append([10.4, "陪你" if minding else hobby])
	p.append([11.3, "做饭" if cook.call("午饭", 11.3) else "看手机"])
	p.append([12.0, "吃饭"])
	p.append([12.5, "洗碗" if cook.call("午饭", 11.3) else "看电视"])
	p.append([13.0, "陪你" if minding else "睡觉"])
	p.append([14.2 + j, "陪你" if minding else hobby])
	p.append([15.4, "看电视" if not minding else "扫地"])
	if not minding: p.append([16.2, "下楼遛弯" if old or _trait(st, who) == 1 else "收拾东西"])
	p.append([17.0, "陪你" if minding else hobby])
	# 晚饭等能做饭的人回来才开火
	var supper := supper_at(st, date, stay)
	p.append([supper - 0.75, "做饭" if cook.call("晚饭", 17.7) else "看手机"])
	p.append([supper, "吃饭"])
	p.append([supper + 0.5, "洗碗" if cook.call("晚饭", 17.7) else "看电视"])
	p.append([supper + 0.85, "陪你" if minding else "看电视"])
	p.append([20.4, hobby])
	p.append([21.1, "看电视"])
	p.append([bed - 0.35, "洗漱"])
	p.append([bed, "睡觉"])
	p.sort_custom(func(x, y): return x[0] < y[0])
	# 你还小：留着看你的人只趁你上学的工夫出去买菜，别的时候不把你一个人撂在家
	if a < 10 and who == minder(st, date):
		var free := a >= 3 and Story.school_day(date) and not stay
		for i in p.size():
			var until: float = p[i + 1][0] if i + 1 < p.size() else 24.0
			if p[i][1] in OUT and not (free and p[i][0] >= 8.2 and until <= 15.3): p[i][1] = "扫地" if p[i][1] == "买菜" else "收拾东西"
	# 夜班回来补觉
	if tail > 0: p = _cut(p, 0.0, tail, "上班", [[tail, "洗漱"], [tail + 0.3, "睡觉"], [maxf(14.0, tail + 5.5), hobby]])
	if not off:
		var after := []
		if work.y > supper + 0.3 and work.y < 24: after = [[work.y, "吃饭"], [work.y + 0.5, "洗漱" if work.y > 21 else "看电视"]]
		p = _cut(p, work.x, work.y, "上班", after)
		if bed < work.y + 0.9 and work.y < 24:   # 收工太晚，睡得也晚
			p = p.filter(func(q): return q[0] <= work.y + 0.5 or q[1] != "睡觉" and q[1] != "洗漱")
			p.append([work.y + 1.0, "睡觉"])
	# 老板爸爸隔三差五晚上有应酬；你还小的时候留着看你的人不去
	if who == 0 and Story.family_of(st) == "老板" and not old and dice(st, date, 0, "应酬") < 0.35 and (a >= 10 or who != minder(st, date)):
		p = _cut(p, maxf(18.2, work.y + 0.05), 22.6, "应酬", [[22.6, "洗漱"], [23.0, "睡觉"]])
	return p

static func _trait(st: Dictionary, who: int) -> int:
	return load("res://脚本/落户.gd").traits_of(st)[who % 2]

## 把 a 到 b 挖出来换成一件事，回来以后先做 after，再接上原来的安排
static func _cut(p: Array, a: float, b: float, what: String, after: Array) -> Array:
	var resume: String = act_at(p, b)
	var end: float = b if after.is_empty() else after[-1][0]
	var r := p.filter(func(q): return q[0] < a)
	r.append([a, what])
	if b >= 24: return r
	if after.is_empty(): r.append([b, resume])
	else: r.append_array(after)
	r.append_array(p.filter(func(q): return q[0] > end))
	return r

static func act_at(p: Array, hour: float) -> String:
	var r: String = p[0][1]
	for q in p:
		if q[0] > hour: break
		r = q[1]
	return r

static func _free(st: Dictionary, who: int, date: int, hour: float, stay: bool) -> bool:
	var t := shift(st, who, date, stay)
	var y := shift(st, who, date - 1, false)
	return not (t != Vector2.ZERO and hour >= t.x - 0.6 and hour < t.y) and not (y.y > 24 and hour < y.y - 24 + 5.5)

## 这顿谁做：在家的人轮着来
static func _cook(st: Dictionary, date: int, meal: String, at: float, stay: bool) -> int:
	var able := members(st, date).filter(func(i): return _free(st, i, date, supper_at(st, date, stay) - 0.7 if meal == "晚饭" else at, stay))
	return -1 if able.is_empty() else able[hash([int(st.seed), date, meal]) % able.size()]

static func supper_at(st: Dictionary, date: int, stay := false) -> float:
	var first := 99.0
	for i in members(st, date):
		var t := shift(st, i, date, stay)
		first = minf(first, 17.7 if t == Vector2.ZERO or t.x > 19 or t.y < 17.7 else t.y + 0.1)
	return clampf(first, 17.7, 20.0) + 0.8
