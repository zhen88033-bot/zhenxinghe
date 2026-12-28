extends Node
## 上班的一整套，各行业共用：看见红纸 → 跟管事的谈 → 试一件 → 换工服上岗 → 一件件干活 → 随时能走 → 领现钱。
## 单位（unit）自己管房子、人和活，要给出：
##   boss_near() 人在管事的跟前没有　boss_in() 管事的在不在　boss 叫什么
##   trial() 试工那件活　next_piece() 下一件活　geared(on) 换上、脱下工服时要做的事
## 活见 活计.gd，岗位的数在 行业表.gd，存档在 行业账.gd。
const Table := preload("res://脚本/行业表.gd")
const Book := preload("res://脚本/行业账.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Career := preload("res://脚本/人生职业账.gd")
const Qualification := preload("res://脚本/岗位资历.gd")
const Piece := preload("res://脚本/活计.gd")
const AWAY := 70.0         # 离干活的地方这么远算走开了
const QUIT_DAYS := 3       # 几天没来，工服收走

signal changed             # 录用、上下班、领钱了，红纸和柜子要跟着变

var unit: Node3D
var job := ""
var world: Travel
var player: Player
var hud
var duty := false
var piece: Piece
var patience := 45.0       # 走开多久，那件活由同事接手
var trying := false        # 正在试工
var _next := 0.0           # 再过几秒派下一件
var _gone := 0.0
var _hours := 0.0          # 今天上了几个钟头，只用来算底薪
var _assessment := 0       # 本件实体活是否由主管派为考核，离岗 / 读档不记成绩

func link(owner_unit: Node3D, title: String, travel: Travel, owner_hud) -> void:
	unit = owner_unit
	job = title
	world = travel
	player = travel.player
	hud = owner_hud
	name = "岗位"
	player.life.restored.connect(reset)

func info() -> Dictionary: return Table.JOBS[job]
## 要往里记就传 true
func row(keep := false) -> Dictionary: return Book.row(player.life,unit.name,keep)
static func clock(h: float) -> String: return "%d:%02d"%[floori(h),roundi(fposmod(h,1.0)*60)]
func today() -> int: return world.day_night.date
func say(words: String, sec := 4.0) -> void: hud.say(words,sec)
func boss_says(words: String, sec := 4.5) -> void:
	say("%s%s：%s"%[unit.radio,unit.boss,words] if duty and not unit.boss_near() else unit.boss+"："+words,sec)

## 门口贴不贴红纸：没录用你就还缺着人
func hiring() -> bool: return not row().on

# ───────── 谈 ─────────
func _talk(words: String, answers: Array, act: Callable) -> void:
	hud.asks.ask(unit.boss,words,answers,act,unit.boss_near)

## 对准管事的按 E
func meet() -> void:
	if unit.boss_near() and unit.boss_in():
		var pf:=Npc.boss(player.life,String(unit.name),unit.boss,job,today())
		if not pf.is_empty():Npc.encounter(player.life,pf,today(),String(unit.name),"当面谈工作","雇员" if row().on else "")
	var r := row(true)
	if duty: _on_shift(r)
	elif trying and piece: boss_says(piece.step())
	elif r.on and r.last>=0 and today()-r.last>QUIT_DAYS:
		_talk("好几天没见你人影，柜子都腾给别人了。还想不想干？",["想，这就上工","算了"],func(i: int) -> void:
			if i==0:
				r.last = today()
				boss_says("成，衣服给你挂回柜子里了，换上就算上岗")
			else:
				r.on = false
				boss_says("行，欠你的我给你结清")
				_settle(r)
			changed.emit())
	elif r.owed>0:
		_settle(r)
	elif r.on:
		if _career_supported() and (Qualification.eligible(r) or Qualification.ready(r)): _qualification_talk(r)
		else: boss_says("衣服在屋里柜子，换上就算上岗。想啥时候走跟我说一声就行"+(_qualification_line(r) if _career_supported() else ""))
	else: _interview(r)

func _interview(r: Dictionary) -> void:
	var why := _refuse()
	if why!="":
		boss_says(why)
		return
	if r.tries>=2 and r.tried==today():
		boss_says("今天先算了，明天缓过劲再来试")
		return
	_talk(unit.ASK[0],["干过","没干过，能学","我就问问"],func(i: int) -> void:
		if i==2:
			boss_says(unit.PITCH)
			return
		_talk((unit.ASK[1] if i==0 else unit.ASK[2])+unit.ASK[3],["行，我试试","今天不方便"],func(k: int) -> void:
			if k==0: _try()
			else: boss_says("不急，红纸贴着呢，想来随时来")))

func _refuse() -> String:
	if player.baby or not player.can_drive: return "你还小，等满%d岁再来"%info().age
	if not row().on:
		var why:=Career.qualification(player.life.data.get("story",{}),job)
		if why!="":return why
	var other: Node3D = world.city.at_work()
	if other and other!=unit: return "你身上还穿着%s的工服呢，先回去换下来"%other.name
	if world.city.station.cases.duty: return "你身上还穿着警服呢，先回派出所换下来"
	if world.city.firehouse.duty: return "你身上还穿着战斗服呢，先回消防站换下来"
	return ""

func _try() -> void:
	var p: Piece = unit.trial()
	if p==null:
		boss_says(unit.NO_TRIAL)
		return
	trying = true
	_start(p)

func _career_supported() -> bool: return Qualification.supports(info().get("trade", ""))

func _qualification_line(r: Dictionary) -> String:
	return "\n"+Qualification.status(r)

func _qualification_talk(r: Dictionary) -> void:
	if not _career_supported() or not unit.boss_near() or not unit.boss_in(): return
	if Qualification.ready(r):
		_talk(Qualification.status(r)+" 我核一下你交的实际工单，确认这次评定？",["当面交接考核", "先不评"],func(i: int) -> void:
			if i==0 and unit.boss_near() and Qualification.certify(row(true)):
				boss_says("核对完了，今后是%s。实际完成的工单按新职级计件。"%Qualification.name_for(row()),6)
				changed.emit())
	elif Qualification.eligible(r):
		_talk(Qualification.status(r)+" 想尝试下一级考核吗？下份新派的真实工单会作为考核，不完成不能升级。",["申请考核", "以后再说"],func(i: int) -> void:
			if i==0 and unit.boss_near() and Qualification.request(row(true)):
				boss_says("先把考核工单亲手做完，再回来找我核对。",5)
				changed.emit())

func _on_shift(r: Dictionary) -> void:
	var words := "今天干了%d件，工钱记了 ¥%d。"%[r.done,r.owed]
	if r.done>=info().full: words += "够一天的量了，想接着干也行。"
	var advancement := _career_supported() and (Qualification.eligible(r) or Qualification.ready(r))
	if _career_supported(): words+=_qualification_line(r)
	_talk(words,["现在该干啥？","结账，今天先到这儿","岗位考核" if advancement else "没事"],func(i: int) -> void:
		if i==0: boss_says(piece.step() if piece else "歇口气，马上给你派")
		elif i==1:
			leave()
			_settle(r)
		elif i==2 and advancement: _qualification_talk(row(true)))

func _settle(r: Dictionary) -> void:
	if r.owed<=0: return
	var sum: int = r.owed
	r.owed = 0
	# 单位若维护真实营业账，只在玩家实际领取一次时记实际薪金；NPC 日工资和收入不动。
	if unit.has_method("worker_paid"): unit.worker_paid(sum)
	player.life.data.cash += sum
	Career.paid(player.life,String(unit.name),today(),sum)
	if player.life.data.enabled: player.life.change(5,6)
	unit.hand_over(sum)
	boss_says("拿好，¥%d，你点点"%sum,5)
	changed.emit()

# ───────── 上岗、下班 ─────────
## 更衣柜
func locker_words() -> String:
	if duty: return "脱下工服，下班"
	return "换上工服，上岗" if row().on else "柜子上贴着别人的名字"

func locker() -> void:
	if row().get("contract",0)>0:
		say("先交付自己承包的装修工程")
		return
	if duty:
		leave()
		return
	var r := row(true)
	if not r.on:
		say("得先跟%s谈好了才能领工服"%unit.boss)
		return
	if today()-r.last>QUIT_DAYS and r.last>=0:
		say("柜子空了，工服叫人收走了。去找%s说一声"%unit.boss)
		return
	var why := _refuse()
	if why!="":
		say(why)
		return
	var h: float = world.day_night.hour
	if h<info().from-0.5 or h>=info().to:
		say("%s 开工，%s 收工，这会儿没活"%[clock(info().from),clock(info().to)])
		return
	duty = true
	if r.day!=today():
		r.day = today()
		r.base = 0
		r.done = 0
	r.last = today()
	_hours = Table.BASE_HOURS*r.base/info().base
	_next = 2.5
	player._avatar.uniform(info().uniform)
	unit.geared(true)
	say("工服穿好了，上岗了　活一件一件来，%s会跟你说"%unit.boss)
	changed.emit()

## 下班。没干完的归同事，干完的钱还在账上
func leave(words := "") -> void:
	if not duty: return
	duty = false
	player._avatar.uniform("")
	if piece: _put_down()
	unit.geared(false)
	var r := row(true)
	if words=="": words = "工服挂好了，下班"+("　还有 ¥%d 没领，找%s结"%[r.owed,unit.boss] if r.owed>0 else "")
	say(words)
	changed.emit()

## 读档：手里的活作罢，工服脱下，账上的照存档
func reset() -> void:
	trying = false
	if piece: _put_down()
	if duty:
		duty = false
		player._avatar.uniform("")
	unit.geared(false)
	_next = 0
	if hud.asks.visible: hud.asks.close()
	changed.emit()

# ───────── 活 ─────────
func _start(p: Piece) -> void:
	if piece: _put_down()
	piece = p
	_assessment = Qualification.next_assessment(row()) if duty and not trying and _career_supported() else 0
	piece.post = self
	_gone = 0
	add_child(p)
	p.begin()
	boss_says(("岗位考核单 · " if _assessment>0 else "")+p.brief,6)

func _put_down() -> void:
	var p := piece
	piece = null
	_assessment = 0
	p.drop()
	p.queue_free()

## 活干完了，活计.gd 叫
func finished(p: Piece) -> void:
	if p!=piece: return
	piece = null
	p.queue_free()
	var r := row(true)
	var pay: int = Table.pay(job,p.minutes,r.count)
	if _career_supported():
		pay = roundi(pay*Qualification.multiplier(r))
		Qualification.completed(r,today(),_assessment)
	_assessment = 0
	if unit.has_method("wage_factor"): pay = roundi(pay*unit.wage_factor())
	r.owed = mini(r.owed+pay,1000000)
	r.count = mini(r.count+1,1000000)
	Career.task(player.life,String(unit.name),job,today(),pay,info().base,info().full)
	var pf:=Npc.boss(player.life,String(unit.name),unit.boss,job,today())
	if not pf.is_empty():Npc.encounter(player.life,pf,today(),String(unit.name),"实际交付工单："+p.title,"雇员","合作")
	if player.life.data.enabled:
		player.life.change(3,-3)
		player.life.change(4,-5)
	if trying:
		trying = false
		r.on = true
		r.tries = 0
		r.last = today()
		boss_says("行，手脚还算利索，留下吧。这件算你 ¥%d。衣服在屋里柜子，换上就算上岗"%pay,6)
		changed.emit()
		return
	# 念完研修班的，头三件每件多二十，一班多六十
	if info().get("bonus",false) and player.life.data.city.exam==2 and r.done<3:
		pay += Table.BONUS
		r.owed += Table.BONUS
	r.done += 1
	_next = 4.0
	boss_says("%s行了，¥%d 记上了"%[p.title,pay]+("。够一天的量了，回来结账，想接着干也行" if r.done==info().full else "")+("。考核实物单已齐，回来找我交接" if _career_supported() and Qualification.ready(r) else ""))

func _physics_process(dt: float) -> void:
	if not world: return
	if duty:
		if not world.in_city or player.flying: leave("走远了，工服托同事捎回去了")
		elif world.day_night.hour>=info().to+1.0 or world.day_night.hour<info().from-1.0: leave("不早了，%s喊收工，工服挂好了　工钱明天来领也行"%unit.boss)
		else: _accrue(dt)
	if piece:
		piece.spent += dt
		var at := piece.where()
		if at.distance_to(player.global_position)>AWAY or not world.in_city:
			if _gone==0: boss_says("%s还没弄完呢，你上哪儿去？"%piece.title)
			_gone += dt
			if _gone>patience: _abandon()
			return
		_gone = 0
		piece.tick(dt)
	elif duty and _next>0:
		_next -= dt
		if _next<=0:
			var p: Piece = unit.next_piece()
			if p: _start(p)
			else: _next = 5.0

func _abandon() -> void:
	_put_down()
	if trying:
		trying = false
		var r := row(true)
		if r.tried!=today(): r.tries = 0
		r.tried = today()
		r.tries += 1
		say("试工没干完就走了，%s摇了摇头"%unit.boss)
		return
	_next = 25.0
	boss_says("那件我叫别人弄了，回来再给你派")

# 底薪按上了多久慢慢攒，站着不动也有，不过就这么多
func _accrue(dt: float) -> void:
	var day := world.day_night
	_hours += dt*24.0/(day.day_minutes*60.0)
	var r := row(true)
	if r.day!=today():
		r.day = today()
		r.base = 0
		r.done = 0
		_hours = 0
	var due := floori(info().base*minf(1,_hours/Table.BASE_HOURS))
	if due>r.base:
		r.owed += due-r.base
		r.base = due

## 头一天没来，早上打个电话问问。单位每隔一会儿叫一次
func remind() -> void:
	var r := row()
	var h: float = world.day_night.hour
	if duty or not r.on or r.last<0 or today()!=r.last+1 or r.called==today() or h<9 or h>10: return
	row(true).called = today()
	say("手机响了，是%s：今天还来不来？不来也吭一声"%unit.boss,5)
