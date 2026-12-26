extends RefCounted
## 剧场助理的三样活，一场戏正好轮一遍：搬景、检票、拉幕追光。场面都在 剧场.gd。
const Piece := preload("res://脚本/活计.gd")

## 搬景：照景图把三件布景从后台搬到台上的号位
class Scenery extends Piece:
	var unit
	var trial := false
	var titles: Array = []
	var _was := {}
	func begin() -> void:
		title = "搬景"
		titles = unit.show_now()[1]
		if unit.sets.is_empty() or unit.sets[0].title!=titles[0] or not trial: unit.bring(titles)
		minutes = 0.6 if trial else 1.15
		unit.tapes(true)
		unit.opened = 0.0
		if trial:   # 试工只搬头一件，另外两件人家摆好了
			for i in [1,2]:
				unit.sets[i].mark = i
				unit.sets[i].transform = Transform3D(Basis.IDENTITY,unit.MARKS[i])
				unit.sets[i].collision_layer = 0
			brief = "后台靠里墙那件「%s」，搬到台上贴着 1 的黄胶带那儿。过道尽头上了台阶就是后台，小心脚下"%titles[0]
		else: brief = "今天演《%s》。后台三件景搬上台，几号位放什么看墙上那张景图"%unit.show_now()[0]
	func clear() -> void:
		unit.tapes(false)
		if unit.tool.thing: unit.tool.free_hands()
		unit.dress()
		for p in unit.sets: p.collision_layer = 0
	func where() -> Vector3: return unit.to_global(Vector3(3,1.2,-9))
	func step() -> String:
		for i in 3: if unit.sets[i].mark!=i: return "「%s」放到 %d 号位，黄胶带上写着号"%[titles[i],i+1]
		return "行了"
	func tick(_dt: float) -> void:
		if unit.tool.thing: return
		for i in 3:
			var p = unit.sets[i]
			if _was.get(i,-1)==p.mark: continue
			_was[i] = p.mark
			if p.mark>=0 and p.mark!=i: post.boss_says("那是 %d 号位，「%s」该放 %d 号位"%[p.mark+1,p.title,i+1],5)
		if range(3).all(func(i): return unit.sets[i].mark==i): finish()

## 检票：站在检票口，看日子和戏名，对的撕票放进去，不对的请去换
class Tickets extends Piece:
	const MANY := 6
	var unit
	var seen := 0
	var wrongs := 0
	var _sent := 0
	var _t := 0.5
	var _bad: Array = []
	func begin() -> void:
		title = "检票"
		minutes = 1.1
		brief = "该进场了，你去前厅检票口。日子对、戏名对，才撕票放人，旁边告示上写着今天放哪场"
		unit.clear_house()
		var n: int = unit.world.day_night.date+post.row().count
		_bad = [1+posmod(n,3),4+posmod(n,2)]
	func clear() -> void:
		for g in unit.audience: if g.state in ["来","排"]: unit._show_out(g)
	func where() -> Vector3: return unit.to_global(Vector3(-6,0.3,10))
	func step() -> String: return "前厅检票口，对准排头那位按 E 看票。今天是%s《%s》"%[unit.day_words(),unit.show_now()[0]]
	func judged(g, let_in: bool) -> void:
		seen += 1
		if let_in!=g.good: wrongs += 1
	func tick(dt: float) -> void:
		_t -= dt
		if _sent<MANY and _t<=0 and unit.Guests.ready():
			_t = 2.6
			unit.guest(post.row().count*2+_sent,0 if not _sent in _bad else 1+_bad.find(_sent))
			_sent += 1
		if seen>=MANY: finish()

## 开演：拉开大幕，把住追光灯跟着人走，唱完合上大幕
class Show extends Piece:
	const NEED := 22.0         # 灯圈里待够几秒
	const LONGEST := 75.0
	var unit
	var stage := 0             # 0 开幕 1 追光 2 闭幕
	var light := 0.0
	var _dark := 0.0
	var _said := 0.0
	func begin() -> void:
		title = "开演"
		minutes = 1.3
		brief = "观众坐好了。台口右边侧幕后头那根绳，按住 E 把大幕拉开，再去观众厅后头打追光"
		unit.opened = 0.0
		unit.dress()
		for p in unit.sets: p.collision_layer = 0
	func want_open() -> bool: return stage==0
	func clear() -> void:
		unit.sing(false)
		unit.drop_lamp()
		unit.opened = 0.0
		unit.empty_house()
	func where() -> Vector3: return unit.to_global(Vector3(0,1,0))
	func step() -> String:
		return ["台口右边侧幕后头那根绳，按住 E 把大幕拉开","观众厅最后头那台追光灯，把住了，跟着唱歌的走",
			"唱完了，回侧幕那根绳，按住 E 把大幕合上"][stage]
	func tick(dt: float) -> void:
		match stage:
			0:
				if unit.opened>=0.99:
					stage = 1
					unit.sing(true)
					post.boss_says("好，灯暗了，人上台了。快去后头打追光",5)
			1:
				_said -= dt
				_dark += dt
				if unit.lit(): light += dt
				elif unit.beam and _said<=0 and _dark>6:
					_said = 9.0
					post.boss_says("灯跟上，人在%s"%("你左手边" if unit.singer.at.x<unit.aim.x else "你右手边"),3)
				if light>=NEED or _dark>LONGEST:
					stage = 2
					unit.sing(false)
					unit.applause()
					if light>=NEED: post.boss_says("稳！台下都在鼓掌。回去把大幕合上",5)
					else: post.boss_says("这场黑灯瞎火的……先把大幕合上吧",5)
					if light<NEED: minutes = 0.7
					unit.drop_lamp()
			2:
				if unit.opened<=0.01: finish()
