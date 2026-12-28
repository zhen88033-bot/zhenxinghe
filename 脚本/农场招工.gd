extends Node3D
## 农场里招人的一家：大棚、奶牛牧场各一家。红纸、面谈、试工、工服、领现钱都走 岗位.gd 那一套，手机「求职」里也列得出来。
## 跟城里的单位不同的只有一条：农场的活不用等人派，自己看着哪样该干就干，干完一件由 农场.gd 的 owe 报到这儿记钱。
const Carry := preload("res://脚本/搬货.gd")
const TRIAL := 60.0          ## 试工时走出这么远算不干了

class Shift extends "res://脚本/岗位.gd":
	var _slow := 0.0

	func info() -> Dictionary: return Table.JOBS[job]

	## 有这套招工以前就在农场干过的，接着算老人儿
	func adopt() -> void:
		var before: int = unit.farm.book().done.get(unit.boss,0)
		if before<=0 or player.life.data.get("trade",{}).get("work",{}).has(unit.name): return
		var r := row(true)
		r.on = true
		r.count = before

	func meet() -> void:
		adopt()
		if trying: boss_says(unit.area.hint())
		else: super()

	func locker() -> void:
		adopt()
		if not duty and player.spare and not unit.farm.empty(): return say("先把手里的东西放下")
		super()

	func _try() -> void:
		trying = true
		boss_says(unit.TRY,7)

	func _on_shift(r: Dictionary) -> void:
		_talk("今天干了%d件，工钱记了 ¥%d。"%[r.done,r.owed],["现在该干啥？","结账，今天先到这儿","没事"],func(i: int) -> void:
			if i==0: boss_says(unit.area.hint())
			elif i==1:
				leave()
				_settle(r))

	## 干完一件。grade 是这件比平常的活难多少
	func earned(what: String, minutes: float, grade: float) -> int:
		var r := row(true)
		var pay: int = maxi(1,Table.pay(job,minutes*grade,r.count))
		r.owed = mini(r.owed+pay,1000000)
		r.count = mini(r.count+1,1000000)
		Career.task(player.life,String(unit.name),job,today(),pay,info().base,info().full)
		if player.life.data.enabled:
			player.life.change(3,-2)
			player.life.change(4,-3)
		if trying:
			trying = false
			r.on = true
			r.tries = 0
			r.last = today()
			boss_says("行，手脚还算利索，留下吧。这件算你 ¥%d。工装在钩子上，换上就算上岗"%pay,6)
			changed.emit()
			return pay
		r.done += 1
		say("%s　¥%d 记上了，找%s领"%[what,pay,unit.boss])
		return pay

	func gone() -> void:
		if duty: leave("走远了，工装托人捎回去了")
		trying = false

	## 过了几个钟头，底薪慢慢攒
	func passed(hours: float) -> void:
		if not duty: return
		_hours += hours
		_accrue(0.0)

	func _physics_process(dt: float) -> void:
		if not world: return
		_slow -= dt
		if _slow<=0:
			_slow = 0.5
			remind()
		var far: float = unit.global_position.distance_to(player.global_position) if unit.is_inside_tree() else INF
		var h: float = world.day_night.hour
		if duty:
			if world.in_city or player.flying or far>unit.farm.NEAR: leave("走远了，工装托人捎回去了")
			elif h>=info().to+0.5 or h<info().from-1.0: leave("收工了，工装挂回去了　工钱找%s领"%unit.boss)
		elif trying and (world.in_city or far>TRIAL):
			trying = false
			var r := row(true)
			if r.tried!=today(): r.tries = 0
			r.tried = today()
			r.tries += 1
			say("试工没干完就走了，%s摇了摇头"%unit.boss)

var farm                     # 农场.gd
var area                     # 大棚.gd 或 奶牛牧场.gd
var post := Shift.new()
var boss := ""
var trade := ""
var radio := "远远的，"
var ASK := []
var PITCH := ""
var TRY := ""
var NO_TRIAL := ""
var _paper: Node3D

func setup(owner_area, title: String, job: String, who: String, words: Dictionary) -> void:
	area = owner_area
	farm = area.farm
	name = title
	boss = who
	ASK = words.ask
	PITCH = words.pitch
	TRY = words.trial
	area.add_child(self)
	add_child(post)
	post.link(self,job,farm.world,farm.hud)
	post.changed.connect(show_paper)
	farm.world.outside.append(self)

## 招工的红纸，贴在 at，朝 yaw
func paper(at: Vector3, yaw: float, title: String, rows: String) -> void:
	_paper = Node3D.new()
	area.add_child(_paper)
	var s := Shaper.quick()
	s.quad(Vector3(-0.5,-0.42,0),Vector3(0.5,-0.42,0),Vector3(0.5,0.42,0),Vector3(-0.5,0.42,0),Vector3.BACK,Shaper.PLAIN,Color("e8412f"))
	_paper.add_child(s.build("红纸"))
	_paper.position = at
	_paper.rotation.y = yaw
	Carry.text(_paper,title,Vector3(0,0.24,0.006),0.17,Color("ffe9a8"),0,60)
	Carry.text(_paper,rows,Vector3(0,-0.1,0.006),0.075,Color("ffe9a8"),0,24)
	show_paper()

func words() -> String:
	var owed: int = post.row().owed
	return "领工钱 ¥%d"%owed if owed>0 and not post.duty else "跟%s说话"%boss

func show_paper() -> void: if _paper: _paper.visible = post.hiring()

func person(): return area.boss
func boss_near() -> bool:
	var q = person()
	return q!=null and q.present() and area.to_global(q.at).distance_to(player_at())<5.0
func player_at() -> Vector3: return farm.player.global_position
func boss_in() -> bool: return person()!=null and person().present()
func hand_over(_sum: int) -> void:
	if person(): person().paying = 2.4
	Foley.play(farm.player,Foley.COIN,-9.0)
func trial(): return null
func next_piece(): return null
func geared(on: bool) -> void:
	if on: farm.duty = String(area.name)
	elif farm.duty==String(area.name): farm.duty = ""
