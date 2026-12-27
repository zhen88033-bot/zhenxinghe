extends Node
## 公用事业园里能搭把手的四样：擦光伏板、上风机紧螺栓、挨家测温放气、查灶找漏。
## 不招工：跟田师傅、祝姐、郝工说句话就给派，干完当面给几块钱；半道走开就算了，别人接着弄。一样活一天一回。
## 活还是 活计.gd 那一套，这里替 岗位.gd 应声：say、boss_says、row、finished。
const Work := preload("res://脚本/水电活计.gd")
const F := 0.06
const AWAY := 85.0
const PAY := {"光伏":10,"风机":24,"测温":18,"查气":18}
const TITLES := ["老周","小贺","鲍奶奶","阿茹娜"]

var unit
var world: Travel
var player: Player
var hud
var piece
var who := ""
var kind := ""
var done := {}                 # 哪样活 -> 哪天干过
var count := 0
var _chats := 0
var _cloud := {}

func setup(owner_unit) -> void:
	unit = owner_unit
	world = unit.world
	player = unit.player
	hud = unit.hud
	name = "搭手"
	player.life.restored.connect(drop)

# ───────── 岗位.gd 的那几样 ─────────
func say(words: String, sec := 4.0) -> void: hud.say(words,sec)
func boss_says(words: String, sec := 4.5) -> void: say("%s：%s"%[who,words],sec)
func row(_keep := false) -> Dictionary: return {"count":count}
func finished(p) -> void:
	if p!=piece: return
	piece = null
	p.queue_free()
	done[kind] = world.day_night.date
	count += 1
	var pay := maxi(4,roundi(PAY[kind]*clampf(p.minutes,0.4,1)))
	player.life.data.cash += pay
	if player.life.data.enabled:
		player.life.change(3,-2)
		player.life.change(5,4)
	Foley.play(player,Foley.PAPER,-8)
	boss_says("%s　给，¥%d，买瓶水喝"%[{"光伏":"你看那电表，蹭蹭往上走","风机":"一圈一圈又转起来了，全园子都看得见","测温":"都暖和了，今晚能睡个踏实觉","查气":"查过一遍，心里就踏实了"}[kind],pay],6)

func drop() -> void:
	if not piece: return
	var p = piece
	piece = null
	p.drop()
	p.queue_free()

# ───────── 派活 ─────────
const CHAT := {
	"田师傅":["热电厂的热水顺着地底下两根粗管子过来，在我这儿换一道，再送进屋","暖气不热先放气，十回有八回是气堵了","十月十五开栓，四月十五停，差一天都有人打电话"],
	"祝姐":["燃气本来没味儿，那股臭鸡蛋味是故意加的，好叫你闻见","找漏千万别拿火燎，抹肥皂水","软管一年半就老了，别等它裂"],
	"郝工":["一圈下来够你家点一晚上灯","风大了反倒得停，怕把叶子扯了","板子上落层灰，电就少两成"]}

func _free(k: String) -> bool: return done.get(k,-1)!=world.day_night.date

func talk(title: String) -> void:
	if piece:
		if title==who: boss_says(piece.step(),5)
		else: say("%s：你先忙%s那头的"%[title,who],3)
		return
	var jobs: Array = {"田师傅":["测温"],"祝姐":["查气"],"郝工":["风机","光伏"]}[title].filter(_free)
	if title=="田师傅" and not unit.warm_season(): jobs = []
	if player.baby or not player.can_drive and title!="郝工" or jobs.is_empty() or not player.can_drive and jobs[0]=="风机":
		_chats += 1
		say("%s：%s"%[title,"十月十五才供暖，这会儿管子歇着呢" if title=="田师傅" and not unit.warm_season() else CHAT[title][_chats%3]],4.5)
		return
	var asks := {"测温":"几家打电话说屋里冷，我这走不开。你腿脚利索，替我挨家看看？","查气":"家属院今天该查灶了，四家我一个人跑不过来，搭把手？","风机":"塔筒上四颗螺栓松了，我刹住闸，你上去紧一紧？","光伏":"板子上全是土，抹布在桶里，帮我擦擦？"}
	var picks := []
	for k in jobs: picks.append({"测温":"行，我去看看","查气":"行，跟你查","风机":"我上去","光伏":"我擦板子"}[k])
	picks.append("今天算了")
	who = title
	hud.asks.ask(title,asks[jobs[0]]+("　要不就擦擦底下那两排板子" if jobs.size()>1 else ""),picks,func(i: int) -> void:
		if i<jobs.size(): begin(title,jobs[i]),func() -> bool: return unit.ready_ and unit.workers[title][0].global_position.distance_to(player.global_position)<5)

func begin(title: String, k: String) -> void:
	drop()
	who = title
	kind = k
	piece = {"测温":Warm,"查气":Gas,"风机":Mill,"光伏":Panels}[k].new()
	piece.unit = unit
	piece.kind = k
	piece.post = self
	add_child(piece)
	piece.begin()
	boss_says(piece.brief,6)

func dress() -> void:
	for h in unit.homes: h.warm = 1.0

func tick(dt: float) -> void:
	if not piece: return
	if not world.in_city or player.flying or piece.where().distance_to(player.global_position)>AWAY:
		say("%s：行，剩下的我来，你忙你的"%who,3)
		drop()
		return
	piece.tick(dt)

# ───────── 四样活 ─────────
## 擦光伏板：八块，按住擦，电表跟着涨
class Panels extends Work.Task:
	func where() -> Vector3: return unit.to_global(unit.ARRAY+Vector3(8,0,-2))
	func set_up() -> void:
		title = "擦光伏板"
		for q in unit.panels: _show(q,0.0)
		brief = "抹布在桶里，八块板子都擦亮。瞅着边上那块电表，擦一块涨一截"
	func _show(q: Array, v: float) -> void:
		q[2] = v
		q[1].albedo_color.a = 0.86*(1-v)+0.02
	func tidy() -> void: for q in unit.panels: _show(q,1.0)
	func left() -> int: return unit.panels.filter(func(q): return q[2]<1).size()
	func panel_words(i: int) -> String:
		var q: Array = unit.panels[i]
		return "擦亮了" if q[2]>=1 else "按住，擦板子（%d%%）"%roundi(q[2]*100)
	func step() -> String: return "还有 %d 块板子没擦"%left()
	func tick(dt: float) -> void:
		for q in unit.panels:
			if q[2]>=1 or not unit.holding(q[0]): continue
			unit.player._acting = 0.4
			_show(q,minf(1,q[2]+dt/1.2))
			Foley.play(q[0],Foley.CLOTH,-10)
			if q[2]>=1: unit._held = null
		if left()==0: finish()

## 上风机：爬二十六米，绕着平台把四颗螺栓紧到红线朝上，下来松闸
class Mill extends Work.Task:
	const TURN := 1.7
	var tight := [0.0,0.0,0.0,0.0]
	var _told := false
	func where() -> Vector3: return unit.to_global(unit.MILL+Vector3(0,12,0))
	func set_up() -> void:
		title = "紧螺栓"
		dice("塔")
		for i in 4:
			tight[i] = _rng.randf_range(0.0,0.35)
			_show(i)
		unit.braked = true
		brief = "闸刹住了，等叶子停稳。顺梯子上去，平台一圈四颗大螺栓，按住 E 紧到红线朝上，紧完下来找我"
	func _show(i: int) -> void: unit.bolts[i][1].rotation.z = (1-tight[i])*2.6
	func tidy() -> void:
		unit.climb.let_go()
		for i in 4:
			tight[i] = 1.0
			_show(i)
		unit.braked = false
	func left() -> int: return tight.filter(func(v): return v<1).size()
	func bolt_words(i: int) -> String: return "紧到位了" if tight[i]>=1 else "按住，紧螺栓（%d%%）"%roundi(tight[i]*100)
	func step() -> String: return "平台上还有 %d 颗没紧，绕着塔筒走一圈"%left() if left() else "紧完了，顺梯子下来找郝工"
	func tick(dt: float) -> void:
		for i in 4:
			if tight[i]>=1 or not unit.holding(unit.bolts[i][0]): continue
			unit.player._acting = 0.4
			tight[i] = minf(1,tight[i]+dt/TURN)
			_show(i)
			Foley.play(unit.bolts[i][0],Foley.WRENCH,-6,0.8)
			if tight[i]>=1:
				unit._held = null
				if left()==0: post.say("四颗都紧了。往远处瞅瞅，下去叫郝工松闸",4)
		if left()==0 and not unit.climb.on and unit.to_local(unit.player.global_position).y<2: finish()

## 测温：四家温度计挨个看。有气的拧开放气阀，出了水再关；窗户敞着的关上。最后回换热站调供水
class Warm extends Work.Task:
	var stage := "查"              # 查、调
	var cold := -1                 # 哪家暖气片有气
	var open_ := -1                # 哪家窗户敞着
	var seen := [false,false,false,false]
	var _flat := 0.0
	func where() -> Vector3: return unit.to_global(unit.ROW+Vector3(9,0,2))
	func set_up() -> void:
		title = "挨家测温"
		dice("暖")
		cold = _rng.randi_range(0,3)
		open_ = (cold+_rng.randi_range(1,3))%4
		for i in 4:
			var h = unit.homes[i]
			h.air = i==cold
			h.warm = 0.12 if i==cold else 0.72
			h.window = i==open_
			h.temp = 15.0 if i in [cold,open_] else 19.0
			h.tap.put(0.0)
		unit.main_.put(0.24)
		brief = "四家挨个进去看温度计。片子不热、咕噜咕噜响的，拧开放气阀放气，见水就关；看看谁家窗户敞着"
	func tidy() -> void:
		for h in unit.homes:
			h.air = false
			h.warm = 1.0
			h.window = false
			h.tap.put(0.0)
		unit.main_.put(0.5)
	func read(i: int) -> void:
		if stage!="查" or seen[i]: return
		var h = unit.homes[i]
		var name_: String = TITLES[i]
		if h.air:
			post.say("%s：片子上头冰凉，里头还咕噜响，你给看看？　（放气阀在暖气片西头）"%name_,4.5)
			return
		if h.window:
			post.say("%s：哎呀，窗户忘关了，我说怎么老觉着冷"%name_,3.5)
			return
		if h.tap.open>0.02:
			post.say("放气阀还滴着水呢，先关上",2.5)
			return
		seen[i] = true
		Foley.play(unit.player,Foley.PENCIL,-10)
		post.say("记上了：%s家 %.0f 度"%[name_,h.temp],2.5)
		if seen.all(func(v): return v):
			stage = "调"
			post.say("四家都看过了，都还差两三度。回换热站，把供水总阀开大点，温度表到绿格",5)
	func step() -> String:
		if stage=="调": return "换热站里那只红手轮，按住开大，供水温度到绿格停手"
		var names := []
		for i in 4: if not seen[i]: names.append(TITLES[i])
		return "还没记上的：%s。墙上的温度计在门边"%"、".join(names)
	func tick(dt: float) -> void:
		if stage=="查":
			var h = unit.homes[cold]
			if h.air and h.warm>=0.64:
				h.air = false
				post.say("噗噗几声，出水了，关上放气阀",3)
			return
		if unit.supply.good() and not unit.holding(unit.main_.spot): _flat += dt
		else: _flat = 0
		for h in unit.homes: h.warm = move_toward(h.warm,1.0 if unit.supply.good() else 0.72,dt*0.2)
		if _flat>1.2: finish()

## 查灶：挑两家，三处接头抹肥皂水。冒泡的关灶前阀、换软管（拧紧），再抹一遍
class Gas extends Work.Task:
	var homes := []
	var stage := {}                # 哪家 -> 查、关、换、复、好
	func where() -> Vector3: return unit.to_global(unit.ROW+Vector3(15,0,-2))
	func set_up() -> void:
		title = "查灶"
		dice("气")
		var a := _rng.randi_range(0,3)
		homes = [a,(a+_rng.randi_range(1,3))%4]
		for i in 4:
			var h = unit.homes[i]
			h.leak = -1
			h.foam = [0.0,0.0,0.0]
			h.gas.put(1.0)
		unit.homes[homes[1]].leak = _rng.randi_range(0,2)
		if int(post.row().count)%2: homes.reverse()
		for i in homes: stage[i] = "查"
		brief = "%s家、%s家，灶台后头那根黄管子，三个接头都按住抹上肥皂水。哪处鼓泡就是哪处漏，关灶前阀再拧紧"%[TITLES[homes[0]],TITLES[homes[1]]]
	func tidy() -> void:
		for h in unit.homes:
			h.leak = -1
			h.foam = [0.0,0.0,0.0]
			h.gas.put(1.0)
			for q in h.bubbles: for b in q[1]: b.hide()
	func joint_words(i: int, k: int) -> String:
		if not homes.has(i): return "这家今天不查"
		var h = unit.homes[i]
		match stage[i]:
			"查","复": return "按住，抹肥皂水" if h.foam[k]<1 else ("鼓泡了，漏气！" if h.leak==k else "没鼓泡，严实的")
			"关": return "漏的就是这儿。先关灶前阀" if h.leak==k else "这处严实"
			"换": return "按住，换垫圈拧紧（%d%%）"%roundi(h.foam[k]*100) if h.leak==k else "这处严实"
		return "查过了，严实"
	func step() -> String:
		for i in homes:
			match stage[i]:
				"查": return "%s家灶台后头，三个接头都抹上肥皂水"%TITLES[i]
				"关": return "%s家漏气，先把黄色的灶前阀关死"%TITLES[i]
				"换": return "阀关了，把漏的那个接头换垫圈拧紧"
				"复": return "开了阀再抹一遍，看还鼓不鼓泡"
		return "行了"
	func tick(dt: float) -> void:
		for i in homes:
			var h = unit.homes[i]
			for k in 3:
				var q: Array = h.bubbles[k]
				if unit.holding(q[0]):
					unit.player._acting = 0.4
					if stage[i] in ["查","复"] and h.foam[k]<1:
						h.foam[k] = minf(1,h.foam[k]+dt/0.8)
						Foley.play(q[0],Foley.SPRAY,-14)
					elif stage[i]=="换" and h.leak==k:
						h.foam[k] = minf(1,h.foam[k]+dt/1.8)
						Foley.play(q[0],Foley.WRENCH,-8)
						if h.foam[k]>=1:
							h.leak = -1
							h.foam = [0.0,0.0,0.0]
							stage[i] = "复"
							unit._held = null
							post.say("拧紧了。把灶前阀打开，再抹一遍看看",3.5)
				var on: bool = stage[i]!="换" and h.foam[k]>=1 and h.gas.open>0.3
				for n in 6:
					q[1][n].visible = on and (h.leak==k or n<1)
					if q[1][n].visible: q[1][n].scale = Vector3.ONE*(0.5+(1.7*fposmod(Time.get_ticks_msec()*0.0009+n*0.31,1.0) if h.leak==k else 0.0))
			match stage[i]:
				"查","复":
					if h.gas.open>0.3 and h.leak>=0 and h.foam[h.leak]>=1:
						stage[i] = "关"
						post.say("%s：哟，冒泡了！怪不得老闻着味儿"%TITLES[i],3.5)
					elif h.foam.all(func(v): return v>=1) and h.gas.open>0.9:
						stage[i] = "好"
						post.say("%s家三处都严实"%TITLES[i],2.5)
						if homes.all(func(n): return stage[n]=="好"):
							finish()
							return
				"关":
					if h.gas.open<=0:
						stage[i] = "换"
						h.foam = [0.0,0.0,0.0]
						if not h.window: post.say("阀关死了。顺手开窗散散味，再换垫圈",3)
