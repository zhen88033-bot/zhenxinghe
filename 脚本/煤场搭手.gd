extends Node3D
## 煤场里顺手能帮的两样，不用应聘：跟小苗拿锤子敲车轮验车，跟老段换手开推土机推煤。
## 哪样都能半路撂下；一趟煤车帮一回，推煤一天一回，记在 大宗货.gd 那页账上。
const Bulk := preload("res://脚本/大宗货.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const Dozer := preload("res://脚本/推土机.gd")
const Tipper := preload("res://脚本/自卸车.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Sound := preload("res://脚本/东院生气.gd")
const Fire := preload("res://脚本/火场.gd")
const FIRST := 4                           # 从第几节敲起，前头几节在抓斗底下
const LANES := [-26.0,-22.0]               # 散煤摊成的几溜
const ROWS := [-42.0,-39.0,-36.0]
const LUMP := 1.6
const HOT := Vector3(-37,0,-17.4)          # 捂着火的那堆
const COOL := Vector3(-26,0,-8)            # 凉煤的黄框
const COOL_HALF := 3.6
const GROUND := Vector3(-30,0.12,-11.5)    # 老段下了车站哪儿

var unit                   # 煤场.gd
# 验车
var hammer := Carry.new()
var checking := false
var _checking_trip := -1
var wheels := []           # [互动点, 坏的, 敲过, 画了叉, 叉的网格]
var _tool: Node3D
var _swing := 0.0
var _good: AudioStreamWAV
var _dull: AudioStreamWAV
# 推煤
var pushing := false       # 这会儿归你开
var dozer
var lumps := []            # {at, tons, hot, node}
var piled := 0.0           # 推上垛几吨
var cooled := false
var scolded := false
var _idle := 0.0
var _over := false
var _toe: MeshInstance3D
var _hinted := {}

func setup(owner_) -> void:
	unit = owner_
	name = "搭手"
	add_child(hammer)
	hammer.player = unit.player
	hammer.build()
	_tool = Node3D.new()
	var s := Shaper.quick()   # 检车锤：长木把，小铁头
	s.tube(Vector3(0,0,0.3),Vector3(0,0,-0.55),0.016,0.013,8,Shaper.WOOD,Color("a87a4c"),true)
	s.tube(Vector3(0,-0.09,-0.53),Vector3(0,0.09,-0.53),0.024,0.017,10,Shaper.METAL,Color("6f757a"),true)
	_tool.add_child(s.build("检车锤"))
	_tool.hide()
	add_child(_tool)
	_good = _strike([1180.0,2870.0,4650.0],2.6,1.5)
	_dull = _strike([210.0,335.0],17.0,0.4)
	s = Shaper.quick()
	for q in [[-1,-1,1,-0.94],[-1,0.94,1,1],[-1,-1,-0.94,1],[0.94,-1,1,1]]:
		s.box(COOL.x+q[0]*COOL_HALF,0.12,COOL.z+q[1]*COOL_HALF,COOL.x+q[2]*COOL_HALF,0.128,COOL.z+q[3]*COOL_HALF,Shaper.PLAIN,Color("e8b21f"))
	add_child(s.build("凉煤框"))
	unit._word("冒烟的煤推到这儿凉着",COOL+Vector3(0,0.14,COOL_HALF-0.7),0.42,unit.WHITE,0,self).rotation.x = -PI/2
	_toe = MeshInstance3D.new()
	_toe.mesh = Tipper.mound(Vector2(5,5.5),1.0,unit.BLACK,77,16)
	_toe.position = Vector3(-11,0.12,-24)
	_toe.hide()
	add_child(_toe)
	unit.player.life.restored.connect(drop_all)

static func _strike(tones: Array, fade: float, long: float) -> AudioStreamWAV:
	var r := PackedFloat32Array()
	for i in int(22050*long):
		var t := i/22050.0
		var v := 0.0
		for k in tones.size(): v += sin(TAU*tones[k]*t)*exp(-t*fade*(1+k*0.7))/(k+1.4)
		r.append(clampf(v*0.6,-1,1))
	return Sound._pack(r,22050)

func _bulk() -> Dictionary: return Bulk.now(unit.player.life,unit.world.day_night)
func _pay(sum: int) -> void: unit.player.life.data.cash += sum
func _near(title: String, reach := 7.0) -> bool:
	return unit.people[title].actor.visible and unit.people[title].actor.global_position.distance_to(unit.player.global_position)<reach

## 跟人搭话先问这儿：有活要说就在这儿说了，返回真
func talk(title: String) -> bool:
	if title=="小苗":
		if checking:
			_report()
			return true
		return _offer_check()
	if title=="老段":
		if pushing:
			unit.hud.say("老段："+step(),5)
			return true
		return _offer_push()
	return false

func _grown() -> bool: return unit.player.can_drive and not unit.player.baby

# ───────── 验车 ─────────
## 哪一趟车
func trip() -> int:
	var day = unit.world.day_night
	return day.date*24+floori(day.hour-unit.train.done*unit.train.STAY+0.5)

func _offer_check() -> bool:
	if unit.train.phase!="卸" or unit.train.done>0.45 or _bulk().tapped==trip(): return false
	if not _grown(): return false
	unit.hud.asks.ask("小苗","车皮一多我敲不过来，后头四节帮我听听？一个轮子敲一下，声音发闷的有裂纹，画个叉。",["行，锤子给我","不了，我看看就行"],func(i: int) -> void:
		if i==0: start_check()
		else: unit.hud.say("小苗：那你站远点，别靠铁轨",3),_near.bind("小苗"))
	return true

func start_check() -> void:
	if checking: return
	if is_instance_valid(unit.player.spare):
		unit.hud.say("先把手里的东西放下")
		return
	checking = true
	_checking_trip = trip()
	var rng := RandomNumberGenerator.new()
	rng.seed = _checking_trip
	var a := rng.randi()%8
	var bad := [a,(a+2+rng.randi()%5)%8]
	for k in 8:
		var car: Node3D = unit.train.cars[FIRST+k/2+1]
		var side := signf(car.to_local(unit.to_global(Vector3(0,0,0))).x)
		var z := (4.2 if k%2 else -4.2)+0.9
		var q := []
		var s := Spot.make(car,Vector3(side*1.68,unit.train.SKY,z),Vector3(0.36,0.95,1.1),"",Callable())
		var x := Shaper.quick()   # 粉笔叉
		for d: float in [-0.8,0.8]:
			x.push(Transform3D(Basis(Vector3.RIGHT,d),Vector3.ZERO))
			x.box(-0.004,-0.13,-0.014,0.004,0.13,0.014,Shaper.PLAIN,Color("f4f2e8"))
			x.pop()
		var cross := x.build("粉笔叉")
		cross.position = Vector3(side*0.8,unit.train.SKY+0.3,z+0.2)
		cross.hide()
		car.add_child(cross)
		q.assign([s,k in bad,false,false,cross])
		if q[1]:   # 凑近了看得见一道裂纹
			x = Shaper.quick()
			for j in 5: x.box(side*0.79-0.004,j*0.05,-0.012+0.024*(j%2),side*0.79+0.004,0.06+j*0.05,0.002+0.024*(j%2),Shaper.PLAIN,Color("17181a"))
			var crack := x.build("裂纹")
			crack.position = Vector3(0,unit.train.SKY+0.03,z-0.1)
			car.add_child(crack)
			q.append(crack)
		s.words = func() -> String: return "敲一下听听" if not q[2] else "擦掉粉笔叉" if q[3] else "听着发闷就画个叉"
		s.action = _wheel.bind(q)
		wheels.append(q)
	_tool.show()
	hammer.hold = Vector3(0.24,-0.42,0.55)
	hammer.grip = 0.05
	hammer.lift = 0.0
	hammer.take(_tool,func() -> String: return "放下锤子，不验了",func() -> void:
		drop_check("小苗接过锤子：没事，剩下的我来"),drop_check.bind(""),1.0)
	unit.hud.say("小苗：靠咱们这边，从第 %d 节往后，一节俩轮子。敲完了回来跟我说"%(FIRST+1),6)

func _wheel(q: Array) -> void:
	if q[2]:
		q[3] = not q[3]
		q[4].visible = q[3]
		Foley.play(q[0],Foley.PENCIL)
		return
	q[2] = true
	_swing = 1.0
	var p := AudioStreamPlayer3D.new()
	p.stream = _dull if q[1] else _good
	p.unit_size = 6
	p.max_distance = 60
	q[0].add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	var left := wheels.filter(func(w): return not w[2]).size()
	unit.hud.say(("噗——　声音发闷" if q[1] else "当——　声音清亮")+("，还有 %d 个轮子"%left if left else "，敲完了，回去跟小苗说一声"),3)

func _report() -> void:
	var left := wheels.filter(func(w): return not w[2]).size()
	if left>0:
		unit.hud.say("小苗：还有 %d 个轮子没敲呢。声儿清亮的不用管，发闷的画叉"%left,4)
		return
	var missed := wheels.filter(func(w): return w[1] and not w[3]).size()
	var extra := wheels.filter(func(w): return w[3] and not w[1]).size()
	_bulk().tapped = _checking_trip
	if missed+extra==0: unit.mine_crew.record_player(1)
	var sum := 15 if missed+extra==0 else 6
	_pay(sum)
	drop_check("")
	if missed+extra==0: unit.hud.say("小苗：两个，一个不差！这两节甩下来换轮子。拿着，¥%d，买水喝"%sum,5)
	elif missed>0: unit.hud.say("小苗重敲了一遍：这儿还有个闷的，你听漏了，跑起来要出事的。没关系，¥%d 你拿着"%sum,5)
	else: unit.hud.say("小苗重敲了一遍：画叉的有好的，你听岔了，多查一遍总比漏了强。¥%d 你拿着"%sum,5)

func drop_check(words: String) -> void:
	if not checking: return
	checking = false
	for q in wheels: for n in [q[0],q[4]]+q.slice(5): n.queue_free()
	wheels.clear()
	hammer.free_hands()
	_tool.hide()
	if words!="": unit.hud.say(words,4)

# ───────── 推煤 ─────────
func _offer_push() -> bool:
	if not _grown() or _bulk().pushed==unit.world.day_night.date: return false
	unit.hud.asks.ask("老段","你也想试试？西边摊着两溜散煤，还有一堆捂着火冒烟的。换你推，我下来喝口水。",["行，让我来","不了，你忙"],func(i: int) -> void:
		if i==0: start_push()
		else: unit.hud.say("老段：那你往边上站站，这车没后视镜",3),_near.bind("老段"))
	return true

func step() -> String:
	if _over: return "行了，停那儿就行，下来吧"
	if unit.player.riding!=dozer: return "上去吧。C 落铲，Q 抬铲，落到底再往前拱"
	var left := lumps.filter(func(l): return not l.hot).reduce(func(s,l): return s+l.tons,0.0) as float
	if left>1.2: return "对着西边那两溜散煤，落铲往东推，推到大垛脚下再抬铲"
	return "冒烟的那堆别往垛里掺，推到黄框里凉着"

func start_push() -> void:
	if pushing: return
	pushing = true
	_over = false
	piled = 0.0
	cooled = false
	scolded = false
	_idle = 0.0
	_hinted = {}
	dozer = Dozer.new()
	dozer._build()
	unit.add_child(dozer)
	dozer.park(Transform3D(Basis.IDENTITY,Vector3(-45.6,0.12,LANES[1])))
	dozer.moved = _moved
	unit.swap_dozer(true)
	for z: float in LANES: for x: float in ROWS: _lump(Vector3(x,0.12,z),LUMP,false)
	_lump(HOT+Vector3.UP*0.12,2.2,true)
	unit.people["老段"].at = GROUND
	unit.hud.say("老段：车在西墙根。C 落铲，Q 抬铲，煤推到大垛脚下；冒烟的那堆推进黄框",7)

func _lump(at: Vector3, tons: float, hot: bool) -> void:
	for l in lumps:   # 挨着的并成一堆
		if l.hot==hot and l.at.distance_to(at)<1.6 and (not hot or at_cool(l.at)==at_cool(at)):
			l.tons += tons
			_size(l)
			return
	var mi := MeshInstance3D.new()
	mi.mesh = Tipper.mound(Vector2(1.5,1.75),0.9,unit.BLACK,lumps.size()+90,12)
	mi.position = at
	add_child(mi)
	if hot:
		var smoke := Fire.puff(Color(0.8,0.8,0.8,0.5),16,2.6,0.9,0.9)
		smoke.mesh.material.billboard_keep_scale = true
		smoke.position.y = 0.6
		mi.add_child(smoke)
		smoke.emitting = true
	var l := {at=at,tons=tons,hot=hot,node=mi}
	lumps.append(l)
	_size(l)

func _size(l: Dictionary) -> void:
	l.node.visible = l.tons>0.1
	l.node.scale = Vector3.ONE*lerpf(0.45,1.25,clampf(l.tons/4.0,0,1))

func at_pile(q: Vector3) -> bool: return (Vector2(q.x-unit.PILE.x,q.z-unit.PILE.z)/unit.PILE_HALF).length()<1.17
func at_cool(q: Vector3) -> bool: return maxf(absf(q.x-COOL.x),absf(q.z-COOL.z))<COOL_HALF+0.6

func _hint(key: String, words: String) -> void:
	if _hinted.has(key): return
	_hinted[key] = true
	unit.hud.say(words,4)

## 每开一步叫一次：铲贴地往前走就拱上，抬起来就撂下
func _moved(_gas: float, dt: float) -> void:
	if _over: return
	var q: Vector3 = unit.to_local(dozer.front_at())
	if dozer.low():
		if dozer.speed>0.05:
			for l in lumps:
				if l.tons<=0 or l.hot!=dozer.boulder and dozer.load_t>0: continue
				if l.hot and at_cool(l.at): continue
				var d: Vector3 = dozer.to_local(l.node.global_position)
				if absf(d.z)>2.3 or absf(d.x-3.0)>1.5: continue
				var take: float = minf(minf(l.tons,dt*4.5),dozer.HEAVY-dozer.load_t)
				if take<=0: continue
				dozer.boulder = l.hot   # 借装载机这个记号：铲前头的是冒烟的那堆
				l.tons -= take
				dozer.load_t += take
				_size(l)
		if dozer.load_t>1 and not dozer.boulder and at_pile(q): _hint("到","到垛脚下了，按 Q 抬铲，煤就留在这儿")
		return
	if dozer.load_t<=0: return
	var tons: float = dozer.load_t
	var hot: bool = dozer.boulder
	dozer.load_t = 0
	dozer.boulder = false
	Foley.play(dozer,Foley.DIG)
	if hot and at_cool(q):
		_lump(Vector3(q.x,0.12,q.z),tons,true)
		cooled = not lumps.any(func(l): return l.hot and l.tons>0.1 and not at_cool(l.at))
		unit.hud.say("老段：对，摊开凉透了再用" if cooled else "老段：还有冒烟的煤没进黄框，再推一趟",3)
	elif at_pile(q):
		if hot:
			scolded = true
			_lump(HOT+Vector3.UP*0.12,tons,true)
			unit.hud.say("老段：哎！冒烟的不能进垛，一垛都得捂着！　他拿铁锹给你铲了出来，扬回了原处",5)
			return
		piled += tons
		_toe.show()
		_toe.scale = Vector3.ONE*lerpf(0.4,1.0,clampf(piled/9.6,0,1))
		unit.hud.say("推上垛 %.1f 吨"%piled,2.5)
	else: _lump(Vector3(q.x,0.12,q.z),tons,hot)

func _done() -> bool:
	var left := 0.0
	for l in lumps: if not l.hot: left += l.tons
	return left+(0.0 if dozer.boulder else dozer.load_t)<1.2 and cooled

func _finish() -> void:
	_over = true
	_bulk().pushed = unit.world.day_night.date
	var sum := 14 if scolded else 20
	_pay(sum)
	unit.hud.say("老段：有点样子！车停那儿就行，下来吧。¥%d，拿去买包烟，不抽就买水"%sum,6)

## 老段接着开，散煤也归他收拾
func end_push(words := "") -> void:
	if not pushing: return
	pushing = false
	if dozer.rider: dozer.release()
	dozer.queue_free()
	dozer = null
	for l in lumps: l.node.queue_free()
	lumps.clear()
	unit.swap_dozer(false)
	if words!="": unit.hud.say(words,4)

func drop_all() -> void:
	drop_check("")
	end_push()
	_toe.hide()

func tick(dt: float) -> void:
	if checking:
		if unit.train.phase!="卸" or trip()!=_checking_trip: drop_check("小苗：车要走了，快退开！　她把锤子接了回去")
		elif not _near("小苗",75): drop_check("锤子叫小苗要回去了")
	_swing = maxf(0,_swing-dt*3.2)
	if checking: hammer.hold = Vector3(0.24,-0.42+0.12*sin(_swing*PI),0.55+0.28*sin(_swing*PI))
	if not pushing: return
	if not _over and _done(): _finish()
	if unit.player.riding==dozer: _idle = 0.0
	else:
		_idle += dt
		var far: float = dozer.global_position.distance_to(unit.player.global_position)
		if _over and _idle>1.5 and far>3.0: end_push()
		elif not _over and (_idle>90 or far>70): end_push("老段：不推了？那我接着干")
