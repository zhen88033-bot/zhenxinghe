extends Control
## 人生模式：投胎、长大、过日子、做决定、一生回顾。Tab 打开人生面板。
## 数据放在 生存.gd 的 data.story 里，随 F5 存档。规则在 人生档案.gd。
const Home := preload("res://脚本/人生住宅.gd")
const Story := preload("res://脚本/人生档案.gd")
const Flow := preload("res://脚本/人生时间.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Career := preload("res://脚本/人生职业账.gd")
const Progress := preload("res://脚本/代表职业账.gd")
const FamilyLife := preload("res://脚本/人生家庭账.gd")
const Place := preload("res://脚本/落户.gd")
const Survival := preload("res://脚本/生存.gd")
const Household := preload("res://脚本/家人.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Classroom := preload("res://脚本/人生课堂.gd")
const Kindergarten := preload("res://脚本/人生幼儿园.gd")
## 小学、幼儿园在场景里的节点名
const PRIMARY := "星河小学"
const GARDEN := "星河幼儿园"
const FONT := preload("res://资源/字体.tres")
const Saves := preload("res://脚本/存档.gd")
const Look := preload("res://脚本/界面样式.gd")
const First := preload("res://脚本/第一次.gd")
const Cover := preload("res://脚本/加载幕.gd")
const WEEK := "日一二三四五六"
const CRAWL := 7.0 / 12   ## 几岁开始会爬
const WEALTH := ["紧巴巴","普通","宽裕"]


var hud: CanvasLayer
var world: Travel
var player: Player
var day: DayNight
var rng := RandomNumberGenerator.new()
var buttons: Array[Button] = []
var actions := []
var page := ""
var report: Array[String] = []
var _growth_age := -1.0
var _pending_tip := ""
var _last_fast: Array[String] = []
var _preview: Dictionary = {}
var opened := false
var classrooms: Array[Node3D] = []  # 初中、小学
var hospital := preload("res://脚本/附属医院.gd").new()
var kinder: Node3D
var reunion_world:=preload("res://脚本/NPC重逢.gd").new()
var promise:=preload("res://脚本/校园约定现场.gd").new()
var family_world:=preload("res://脚本/人生家庭场景.gd").new()
var study_hub:=preload("res://脚本/人生大学实训.gd").new()
var home_scenes := preload("res://脚本/人生家中.gd").new()  # 写作业、查分、爸妈数落
## 正在用的那间教室；都没开就给初中那间
var classroom: Node3D:
	get:
		for c in classrooms:
			if c.enabled: return c
		return classrooms[0]
var family: Array = []  # [爸爸, 妈妈, 爷爷, 奶奶] 的 Actor，不在身边的藏着
var household: Household  # 他们各自过日子
var _base := {}
var _origin := Vector2.ZERO
var _sign_t := 0.0
var _busy := false
var schoolday := preload("res://脚本/人生小学.gd").new()
var commute := preload("res://脚本/上学路.gd").new()  # 上学放学：步行、通学公交、爸妈开车
var shuttle := preload("res://脚本/厂车.gd").new()  # 爸妈是工厂工人的，坐厂车上下班，能跟着去
## 你这会儿坐着的那趟车，没坐就是上学那趟
var bus: Node:
	get: return shuttle if shuttle.aboard else commute
var keep := preload("res://脚本/随身.gd").new()  # 小时候攥着不放的那样东西，搬家的纸箱
var _bold := Look.bold()
var _top := 440.0  # 按钮从面板里多高的地方开始，跟着这一页最多几行字走
var _height := 800.0

var s: Dictionary:
	get: return player.life.data.get("story", {})

func active() -> bool:
	return player.life.data.has("story")

func now() -> float:
	return day.date + day.hour / 24.0

func years() -> float:
	if not active(): return Actor.EXPLORER_AGE
	return Story.age(s, now())

func stage() -> String:
	if not active(): return "成年"
	return Story.stage(s, now())

func setup(ui: CanvasLayer) -> void:
	hud = ui
	world = ui.travel
	player = ui.player
	day = ui.day_night
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	schoolday.life = self
	_base = {"cam":player._cam_y}  # 步速、起跳以设置为准：人生里是默认值，自由探索用玩家自己的
	rng.randomize()
	theme = Look.THEME
	for i in 16:
		var b := Look.enamel(Button.new())
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(352, 50)
		b.clip_text = true
		add_child(b)
		buttons.append(b)
		b.pressed.connect(press.bind(i))
	resized.connect(_layout)
	_layout()
	for spec in [["星河中学",false,false],[PRIMARY,true,false],["星河高级中学",false,true]]:
		var room := Classroom.new()
		world.city.get_node(spec[0]).add_child(room)
		room.setup(self, spec[1], spec[2])
		classrooms.append(room)
	promise.setup(self)
	kinder = Kindergarten.new()
	world.city.get_node(GARDEN).add_child(kinder)
	kinder.setup(self)
	home_scenes.setup(self)
	family_world.setup(self)
	reunion_world.setup(self)
	study_hub.setup(self)
	add_child(commute)
	commute.setup(self)
	add_child(shuttle)
	shuttle.setup(self)
	add_child(keep)
	keep.setup(self)
	world.city.add_child(hospital)
	hospital.setup(self)
	preload("res://脚本/教护岗位.gd").install.call_deferred(self)
	player.life.restored.connect(_restored)
	if get_tree().has_meta("explorer_sex"):
		player.life.data.explorer_sex = get_tree().get_meta("explorer_sex")
		get_tree().remove_meta("explorer_sex")
	if Saves.fresh_life:
		Saves.fresh_life = false
		Cover.holding = Cover.up()  # 投胎、去产房都在加载幕后面办完，掀开就是产房
		_begin.call_deferred()
	else:
		_restored.call_deferred()

# ---------------------------------------------------------------- 投胎

func _begin() -> void:
	for i in 30: await get_tree().physics_frame
	start_life(randi())

## 新的一生：随机家庭，在附属医院出生，被抱回城里的家
func start_life(seed: int) -> void:
	hud.settings.start_clock(true)
	var data: Dictionary = Survival.INITIAL.duplicate(true)
	data.story = Story.born(seed, day.date)
	data.story.last = day.date - 1
	data.cash = 0
	data.food = 0
	data.water = 0
	player.life.data = data
	player.life.npc_generation+=1
	report.clear()
	page = ""
	if opened: close()
	_restored()
	household.nurse.trip.born()
	var caption := "%s　%s　附属医院产房　·　%s出生了" % [Story.date_text(day.date),day.clock().split(" ")[-1],s.name]
	await world.go(true,hospital.birth,caption)
	hud.say("%s　·　%s　按住空格哭出声，会有人来抱你" % [s.name,Story.family_words(s)],8)
	hud._help(12)

## 回到家落在哪儿：还不会爬的躺在摇篮里，会爬的在地毯上，大了从门口进来
func landing() -> Marker3D:
	var room := world.birth_home
	if player.lying: return room.crib
	return room.rug if player.crawling else room.entry

func _go_home(words: String) -> void:
	if world._busy: return   # 幕还没掀完
	if household and is_instance_valid(household): household.nurse.reset(false)   # 正抱着出门的，先收了
	await world.go(true,landing(),words)
	if player.baby: hud._help(10)
	home_scenes.refresh()

func _residence(on: bool) -> void:
	# 落在哪栋楼哪一户只抽一次，记进档案；从前的老存档在这里补抽
	var moved: bool = on and s.get("home", {}).is_empty()
	# 城区重新规划以后，老存档里那栋楼可能拆了，重新落一户
	var gone: bool = on and not moved and world.city.box_at(Vector2(s.home.x, s.home.z)).is_empty() and (world.birth_home == null or world.birth_home.info.get("home", {}) != s.home)
	var lost := Vector2(s.home.x, s.home.z) if gone else Vector2.INF
	if moved or gone:
		s.home = Place.pick(world.city, s)
		s.erase("doodle")   # 画在从前那面墙上的，留在那儿了
	var info := Home.describe(s, world.city) if on else {}
	var old := world.birth_home
	if old and old.info == info:
		old.restore_controls(s)
		return
	if old:
		if home_scenes.get_parent() == old: old.remove_child(home_scenes)
		family.clear()
		household = null
		old.close()
		world.city.remove_child(old)
		old.queue_free()
		world.birth_home = null
		hud.atlas.places.erase("出生的家")
		if hud.atlas.destination == "出生的家": hud.atlas.clear()
	if not on: return
	var room := Home.new()
	room.build(info, world.city)
	room.clock_day = world.day_night
	room.restore_controls(s)
	world.city.add_child(room)
	world.birth_home = room
	room.set_meta("building_shell","住宅楼/挡")
	room.set_meta("rehousing",_rehouse)
	var door := world.city.to_local(room.outside.global_position)
	hud.atlas.places["出生的家"] = hud.atlas._city + Vector2(door.x,door.z)
	# 老存档里人站在从前那间小屋里，那屋子已经没有了，挪到新家
	var here := world.city.to_local(player.global_position)
	if world.in_city and (lost.distance_to(Vector2(here.x, here.z)) < 40 or moved and Place.OLD.any(func(q): return q.distance_to(Vector2(here.x, here.z)) < 9)): _home_after_move.call_deferred()

# 旧家仍占着原地块时先挑新家，避免再次抽中原址。车辆和玩家留在现场。
func _rehouse() -> void:
	var next := Place.pick(world.city,s,1)
	_residence(false)
	s.home = next
	_restored()
	player.notice.emit("原住宅已拆除，新家已标在地图上")

func _home_after_move() -> void:
	if world.birth_home and not player.locked: player.global_position = landing().global_position

## 读档、投胎、过完日子后，按年龄重新摆好身体、家人和学校
func _restored() -> void:
	_growth_age = -1.0
	_pending_tip = ""
	_last_fast.clear()
	var on := active()
	family_world.reset()
	reunion_world.reset()
	study_hub._reset()
	promise.restore()
	if on and (s.married or s.kids>0):FamilyLife.ensure(s,day.date)
	_residence(on)
	if hud.settings.life_lock != on: hud.settings.set_life_lock(on)
	player.can_fly = not on
	world.quick = not on
	if not on:
		player.can_drive = true
		_reset_body()
		for f in family: f.hide()
		_refresh_rooms()
		return
	if s.memories.is_empty(): return
	_apply_age()
	_place_family()
	household.refresh()
	_refresh_rooms()
	if not s.alive: _show_review.call_deferred()

func _refresh_rooms() -> void:
	commute.reset()
	shuttle.reset()
	if not active() or stage()!="小学" or not s.alive: schoolday.sites.clear()
	for c in classrooms: c.refresh()
	kinder.refresh()
	home_scenes.refresh()
	study_hub.refresh()

func _reset_body() -> void:
	player.set_baby(0,false)
	player.lying = false
	player.can_open = true
	player.set_body(1.75)
	player._cam_y = _base.cam
	player.walk_speed = hud.settings.eff.walk
	player.run_speed = hud.settings.eff.run
	player.jump_speed = hud.settings.eff.jump
	player._avatar.scale = Vector3.ONE
	player._avatar.explorer_look(player.life.data.get("explorer_sex", "男"))

## 身高、视线、步速随年龄变；婴儿只能爬，老人走得慢，伤病跑不动
func _apply_age() -> void:
	var a := years()
	var h := Story.height(s, now())
	var k := h / 1.7
	player._cam_y = _base.cam * k
	var base: Dictionary = hud.settings.eff  # 人生里锁成默认值
	player.walk_speed = base.walk * clampf(0.45 + 0.6 * k, 0.5, 1.0)
	player.run_speed = base.run * clampf(k, 0.5, 1.0)
	player.jump_speed = base.jump * clampf(k, 0.4, 1.0)
	if a < 1.2 and not s.has("first_steps"):  # 爬
		player._cam_y = 0.32
		player.walk_speed = 0.55
		player.run_speed = 0.8
		player.jump_speed = 0.0
	elif a < 3:   # 摇摇晃晃，走不快；空格留着出声
		player.walk_speed = lerpf(.85, 1.5, clampf((a - 1) / 2, 0, 1))
		player.run_speed = lerpf(1.25, 2.5, clampf((a - 1) / 2, 0, 1))
		player.jump_speed = 0.0
	elif a > 70:
		player.walk_speed *= 0.75
		player.run_speed = player.walk_speed * 1.15
		player.jump_speed *= 0.5
	if s.injury in ["骨折","重伤"] or s.injury in Story.FATAL:
		player.walk_speed *= 0.6
		player.run_speed = player.walk_speed
		player.jump_speed = 0.0
	player._avatar.scale = Vector3.ONE * k
	if a >= 3: player._avatar.player_look(s,a,stage())
	player.set_baby(h if a < 3 else 0.0, a < 1.2 and not s.has("first_steps"))
	player.lying = player.crawling and a < CRAWL
	player.can_open = a >= 3
	player.set_body(.24 if player.crawling else (h if a < 3 else 1.75))
	if player.crawling: player.step_height = .18   # 趴得低，坎还是一样过
	if player.lying: player._cam_y = .18
	player.can_drive = a >= 18 and s.alive
	if not player.locked: player.cam.position.y = player._cam_y

# ---------------------------------------------------------------- 家人

func _place_family() -> void:
	var room := world.birth_home
	dress_family()
	Npc.family(player.life,s,day.date,Household.Plan.members(s,day.date))
	if household == null or not is_instance_valid(household) or household.home != room:
		household = Household.new()
		room.add_child(household)
		household.setup(self, room, family)
	else: household.recheck()

## 职业、家境、性子各家不同；年纪大了重做一回，头发慢慢白。爷爷奶奶要来带你时才做
func dress_family() -> void:
	var here := Household.Plan.members(s, day.date)
	for i in 4:
		var look := Looks.of(s, i, years()) if i < 2 or i in here else {}
		if i < family.size() and (look.is_empty() or family[i].look == look): continue
		var p := Actor.new()
		p.look = look
		p.gear = false
		world.birth_home.add_child(p)
		if look: p.scale = Vector3.ONE * look.height
		Spot.make(p, Vector3.ZERO, Vector3(0.6, 1.8, 0.6), "", _talk.bind(i))
		if i < family.size():
			household.swap(i, p)
			family[i].queue_free()
			family[i] = p
		else: family.append(p)

## 和爸妈说话：按年龄、成绩、身体说不同的话
func _talk(i: int) -> void:
	var who: String = ["爸爸","妈妈","爷爷","奶奶"][i]
	var parents:=Npc.family(player.life,s,day.date,Household.Plan.members(s,day.date))
	var pf:Dictionary=parents.get(i,{})
	if not pf.is_empty():Npc.encounter(player.life,pf,day.date,"家里","与家人相处","子女" if i<2 else "孙辈")
	var a := years()
	var st := stage()
	var line := ""
	if a < 3:
		household.nurse.ask(i)
		return
	household.attend(i)
	if i<2 and a>=3 and household.doing(i)!="睡觉":FamilyLife.care_parent(s,i,day.date)
	# 拿成绩给爸妈看：期末成绩单、刚查到的中考分
	var result: Dictionary = s.get("result", {})
	if result.get("kind", "") == "期末" and not result.get("seen", true) and day.date - int(result.day) <= 20:
		result.seen = true
		var good: bool = result.rank <= 3
		var bad: bool = result.rank > result.n * 0.7 and not result.words.contains("吃饱")
		home_scenes.gesture("欢呼" if good else ("数落" if bad else "拍肩"), i)
		hud.say("你把成绩单递给%s：总分 %d，全班第 %d 名。%s" % [who, result.total, result.rank, result.words], 5)
		return
	if result.get("kind", "") in ["中考","高考"] and s.get("zk_seen", false) and not result.get("told", false):
		result.told = true
		home_scenes.gesture("欢呼" if result.total >= (450 if result.kind=="高考" else 480) else ("拍肩" if i == 1 else "叹气"), i)
		hud.say("「%s %d 分。」%s" % [result.kind,result.total, result.words], 5)
		return
	if st=="小学":
		schoolday.family(who)
		return
	# 叛逆期：说不了两句就数落起来，顶嘴顶急了摔门
	var r: float = s.get("rebel", 0.0)
	if a >= 12 and a < 18 and r >= 40 and s.injury == "" and s.pending == "":
		var c: Dictionary = s.get("crush", {})
		var nag := "%s：头发留这么长像什么样子？" % who
		if not s.get("hw", []).is_empty(): nag = "%s：一回来就抱着手机，作业写完了吗？" % who
		elif Story.dating(s): nag = "%s：听说你跟%s走得挺近？现在是想这个的时候吗？" % [who, c.n]
		elif s.term > 0 and s.term < 65: nag = "%s：这次又考成这样，你自己说怎么办？" % who
		var slam := r >= 60 and rng.randf() < 0.5
		home_scenes.gesture("摔门" if slam else "数落", i)
		if slam:
			s.rebel = minf(100, r + 1.5)
			player.life.change(5, -6)
			hud.say("%s　你：「要你管！」扭头冲回卧室，砰地摔上了门%s" % [nag,"。冷静后可以去书桌的计划纸，完成实际安排再谈。" if st in ["初中","初三复读"] else ""], 5)
		else:
			s.rebel = maxf(0, r - 3)
			player.life.change(5, 1)
			hud.say("%s　你嘟囔了一句「知道了」，心里其实软了一点%s" % [nag,"。也可以把学习、课余计划写到书桌的纸上再商量。" if st in ["初中","初三复读"] else ""], 5)
		return
	# 平常说话，一半时候说的是他自己手上的事
	var own := household.line(i)
	var asleep := household.doing(i) == "睡觉"
	if own and (asleep or s.injury == "" and s.pending == "" and rng.randf() < 0.6):
		player.life.change(5, 1 if asleep else 3)
		hud.say(own, 4)
		return
	if s.injury != "": line = "%s：好好歇着，%s快点好起来" % [who, s.injury]
	elif s.pending != "": line = "%s：这条路你自己想清楚，我们都支持你" % who
	elif Story.studying(st):
		if s.absent >= 3 and i == 0: line = "爸爸：老师又打电话来了，你是不是又逃课了？"
		elif s.term >= 85: line = "%s：这次又考得不错，周末带你去望山路吃烤串" % who
		elif s.term > 0 and s.term < 60: line = "%s：成绩再这样下去可不行，作业写完了吗？" % who
		else: line = "%s：在学校跟同学处得怎么样？" % who
	elif st == "工作": line = "%s：上班累不累？有空常回家吃饭" % who
	elif st == "待业": line = "%s：总闲着也不是办法，出去找点事做吧" % who
	else: line = "%s：天冷了，多穿点" % who
	player.life.change(5, 3)
	hud.say(line, 4)

# ---------------------------------------------------------------- 每天

# 给生日、节日和突发事件让出提示时间。自由行动中跨过月龄也能收到提示。
func _growth_tick() -> void:
	if _busy or world._busy: return
	var age := years()
	if age >= 3:
		if _growth_age >= 0 and _growth_age < 3:
			_apply_age()
			if is_instance_valid(household): household.nurse.hands.lay()
		_pending_tip = ""
		_growth_age = age
		return
	var entry := Flow.lesson(age)
	if _growth_age < entry[0] or age < _growth_age:
		if _growth_age >= 0 and age > _growth_age:
			_apply_age()
			# 自由行动跨过门槛时只补新物件，保留手里和地上的玩具。
			if is_instance_valid(household):
				var nurse = household.nurse
				for seat in nurse.seats:
					if _growth_age < seat.young and age >= seat.young: seat.lay()
				if _growth_age < 1.2 and age >= 1.2:
					nurse.toddle.lay()
				elif _growth_age < Flow.Toddler.SCRIBBLE and age >= Flow.Toddler.SCRIBBLE:
					nurse.toddle._new_crayon()
		_pending_tip = Flow.tip(age)
	_growth_age = age
	if _pending_tip and hud._msg_t <= 0 and not player.locked:
		hud.say(_pending_tip, 8)
		_pending_tip = ""

func _process(dt: float) -> void:
	if not active() or get_tree().paused or not s.alive or world.dream.state != Dream.AWAKE: return
	_growth_tick()
	promise.tick()
	# 过了零点就结算前一天。最近这一天算亲手过的
	var today := day.date
	if s.last < today - 1:
		var events := []
		while s.last < today - 1:
			s.last += 1
			events.append_array(_settle(s.last, s.last == today - 1))
			if not s.alive: break
		_after(events, false)
	schoolday.tick(dt)
	_sign_t -= dt
	if _sign_t <= 0:
		_sign_t = 50.0
		var signs := Story.symptoms(s)
		if not signs.is_empty() and rng.randf() < 0.3: hud.say("最近%s" % signs[rng.randi_range(0, signs.size()-1)], 4)

## 结算一天，再算上零花钱、工资和家里给的饭
func _settle(d: int, lived: bool) -> Array:
	var st := Story.stage(s, d)
	var previous: String = s.injury
	var out := Story.live_day(s, d, rng, lived)
	var life: Dictionary = player.life.data
	if previous != s.injury: life.erase("visit")
	var a := Story.age(s, d)
	if st == "退休": life.cash += int(s.income * 0.3)
	elif st == "工作":
		if not Career.data(s,false).is_empty(): life.cash += Career.simulated(player.life,d,lived,st)
	elif Time.get_date_dict_from_unix_time(d * 86400).weekday == 0 and a >= 6:
		life.cash += [5, 15, 30][s.wealth] + int(a)
	if a < 18 and s.alive:  # 家里管饭
		life.food = maxi(life.food, 1)
		life.water = maxi(life.water, 2)
	var texts := []
	for e in out: texts.append(e)
	return texts

func _after(events: Array, quiet: bool) -> void:
	_apply_age()
	_place_family()
	if not s.alive:
		_show_review()
		return
	var important := ""
	for e in events:
		if e[1]: important = e[0]
	if not quiet:
		if important: hud.say(important, 6)
		elif not events.is_empty(): hud.say(events[-1][0], 4)
	_refresh_rooms()

## 中考出分：快进到七月十日，回家在电脑上查
func check_score() -> void:
	close()
	var r: Dictionary = s.get("result", {})
	var out_day := Story.score_day(int(r.get("day", day.date)),String(r.get("kind","中考")))
	var events := []
	if day.date < out_day:
		s.last = maxi(s.last, day.date - 1)
		while s.last < out_day - 1:
			s.last += 1
			events.append_array(_settle(s.last, false))
			if not s.alive: break
		day.date = out_day
		day.preview = -1
		day.hour = 10.0
	if s.alive and not at_home(): await _go_home("%s　·　%s出分了，卧室书桌上的电脑能查分" % [Story.date_text(day.date),r.get("kind","考试")])
	_after(events, true)

# ---------------------------------------------------------------- 过日子

func _next_event() -> Dictionary:
	var start := day.date
	return Flow.next_event(s, start, promise.upcoming(), keep.halt(s, start, start + 367))

## 明确时间推进不能自动吞掉手上实物或仍由玩家承接的实体工单。
func _time_busy()->bool:
	if player.riding or player.flying or player.locked or world._busy or is_instance_valid(player.spare):return true
	for u in world.city.units+world.outside:
		if not is_instance_valid(u):continue
		var job_=u.get("post")
		if is_instance_valid(job_) and (job_.duty or job_.trying or is_instance_valid(job_.piece)):return true
	return false

## asleep 是小时候夜里睡着了：醒来直接在家里，不翻开面板
func pass_days(asleep := false) -> void:
	if _busy or s.pending != "" or not s.alive: return
	var fast := not asleep and Flow.mode(s) == Flow.FAST
	if not asleep and _time_busy():
		close()
		hud.say("先放下手里的物件、结束工作或停好车，再过日子。", 4)
		return
	if not asleep and promise.waiting_today():
		close()
		hud.say("今天和" + promise.current().name + "约好交接实训手册，快进已暂停。", 5)
		return
	if not fast:
		if not Flow.free_sleep_available(day.hour):
			close()
			hud.say("现在可以自由行动，晚上再休息。", 4)
			return
		if day.hour < 6.0:
			await sleep(6.5 - day.hour)
			return
	var today_exam := Story.exam_kind(s, day.date)
	if today_exam != "" and day.hour < 16.5:
		close()
		hud.say("今天有" + today_exam + "，快进已暂停。", 5)
		return
	_busy = true
	report.clear()
	var start := day.date
	var target := _next_event() if fast else {"day":start + 1, "title":""}
	var stop: int = target.day
	var d := maxi(start, int(s.last) + 1)
	var events := []
	while d < stop:
		# 每天复核一次，途中学籍改变也不能越过新出现的考试。
		var exam := Story.exam_kind(s, d)
		if d > start and exam != "":
			target = {"day":d, "title":exam}
			break
		var lived := d == start and (not fast or not Flow.simulate_first(s, d, exam != ""))
		var out := _settle(d, lived)
		if fast and not lived: s.time_flow.last_schedule = d
		s.last = d
		d += 1
		for e in out:
			events.append(e)
			report.append("%s　%s" % [Story.date_text(d - 1).substr(5), e[0]])
		if not s.alive or s.pending != "" or out.any(func(e): return e[1]): break
	day.date = d
	player.life.sync_npcs(d)
	day.preview = -1
	var growth := Flow.growth(s, d)
	First.fill(s, day.date, rng)
	day.hour = 9.0 if day.date == Story.birthday(s) else 6.5 if stage() == "小学" and Story.school_day(d) else Flow.MORNING
	var life: Dictionary = player.life.data
	var hp := 100.0 if s.injury == "" else (55.0 if s.heal > 20 else 80.0)
	life.needs = [hp, 82.0, 80.0, 90.0, 85.0, clampf(75.0 - s.risks[5] * 0.3, 20, 90)]
	var arrival: String = target.title if d == target.day else ""
	if not fast: arrival = growth
	if fast:
		var summary := "过了 %d 天　·　%s" % [d - start, Story.date_text(d)]
		if arrival != "": summary += "　" + arrival
		_last_fast.assign([summary])
		if arrival and years() < 3: _last_fast.append(Flow.tip(years()))
		_last_fast.append_array(report.slice(_last_fast.size() - 11))
	close()
	var moving: String = keep.morning(start) if s.alive else ""
	if moving:
		_residence(true)
		_apply_age()
		_place_family()
	if s.alive and household and is_instance_valid(household): household.nurse.hands.lay()   # 长大了，家里摆的东西跟着换
	if s.alive and asleep:
		await _go_home("%s　·　%s" % [Story.date_text(day.date), arrival if arrival else First.woke(years())])
	elif s.alive:
		await _go_home("%s　·　%s" % [Story.date_text(day.date), moving if moving else arrival if arrival else Story.grade(s, now()) if Story.grade(s, now()) else stage()])
	_busy = false
	_growth_age = years()
	_pending_tip = ""
	if s.alive and years() < 3 and (growth or Flow.tip(Story.age(s, start)) != Flow.tip(years())):
		_pending_tip = Flow.tip(years())
	_after(events, false)
	if s.alive and fast and events.is_empty(): hud.say(_last_fast[0], 5)

# ---------------------------------------------------------------- 出门

func at_home() -> bool:
	return world.in_city and world.birth_home != null and world.birth_home.contains(player.global_position)

func go_school() -> void:
	var st := stage()
	if st in study_hub.STAGES:
		close()
		study_hub.guide()
		return
	if st in ["高中","高三复读"]:
		close()
		classroom.guide()
		hud.say("已标记实际高中教室，自己走或乘现有车辆去校内二楼，随时可以离开。"+(" 今天"+Story.exam_kind(s,day.date) if Story.exam_kind(s,day.date)!="" else ""),6)
		return
	var gate: Node3D
	match st:
		"幼儿园": gate = world.city.get_node(GARDEN + "/园门口")
		"小学": gate = world.city.get_node(PRIMARY + "/校门口")
		"初中","初三复读": gate = world.city.get_node("星河中学/校门口")
		"高中","高三复读": gate = world.city.get_node("星河高级中学/校门口")
		"大学","研究生": gate = world.city.get_node("星河大学南校区/北门")
	var parent := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var ride := "爸爸开车送你到了" if years() < 12 or s.wealth == 2 else ("坐公交到了" if years() < 18 else "骑车到了")
	if st == "幼儿园": ride = "%s牵着你走到了" % parent
	elif st == "小学": ride = commute.ride_text()
	close()
	day.advance_time(0.12 if st == "小学" else 0.5)
	if gate == null:
		# 还没盖出来的学校：在学校过完这一天
		day.hour = 16.5
		s.class_today = 6
		await _go_home("%s放学回家了" % Story.school_of(st))
		hud.say("在%s上了一天学，%s" % [Story.school_of(st), _school_line()], 5)
		return
	var hint := ""
	var exam_today := Story.exam_kind(s, day.date)
	if st.begins_with("初"): hint = "8:00 上课，进教学楼找教室"
	elif st == "小学": hint = "8:00 上课，去%s" % classroom.class_title()
	elif st == "幼儿园": hint = "老师在门口接你，去%s" % kinder.class_name_text()
	if exam_today != "" and Story.exam_room(st): hint = "今天%s，8:00 开考，进%s坐好" % [exam_today, classroom.class_title()]
	await world.go(true, gate, "%s%s　%s" % [ride, Story.school_of(st), hint])
	if st.begins_with("初") or st == "小学": classroom.guide()
	elif st == "幼儿园": kinder.guide()

func _school_line() -> String:
	var lines := ["课间和同桌聊了会儿天","体育课跑了八百米","午饭吃的是食堂的烩菜","老师表扬了你的作业","下课铃一响大家都冲出了教室"]
	return lines[rng.randi_range(0, lines.size()-1)]

## 只导航到可应聘实体单位。玩家必须自己到招工牌、试工、换工服和结算，不能面板凭空领薪。
func _guide_job() -> void:
	if years()<18:
		hud.say("满18岁以后才可以参加这里的正式工作",5);return
	var best:Node3D
	var best_d:=INF
	for u in world.city.units:
		var post=u.get_node_or_null("岗位")
		if post==null or not post.has_method("hiring") or not post.hiring():continue
		if Career.qualification(s,post.job)!="":continue
		var d:float=u.global_position.distance_squared_to(player.global_position)
		if d<best_d:best_d=d;best=u
	if best:
		var atlas=hud.atlas
		atlas.navigate(atlas._city+atlas.flat(world.city.to_local(best.global_position)),String(best.name))
		hud.say("已标记%s。到现场找管事的、完成真实试工；不喜欢也可以去其他单位。"%best.name,6)
	else:hud.say("到街上的招工牌、商铺、工厂或岗位找管事的谈；只有实际试工才会记入人生档案。",6)

func go_home() -> void:
	close()
	day.advance_time(0.6)
	await _go_home("回到家了")

## 小时候睡一觉：躺回摇篮，半夜大人起来喂过
func sleep(hours := 8.0) -> void:
	close()
	hud.daily.sleeping = true
	day.advance_time(hours)
	hud.daily.sleeping = false
	var n: Array = player.life.data.needs
	for i in [1,2,4]: n[i] = maxf(n[i], 65.0)
	n[3] = maxf(n[3], 85.0)
	await _go_home("一觉醒来，%s" % ("天亮了" if day.hour >= 6 and day.hour < 18 else "天还黑着"))

## 幼儿园的小朋友生病了：家长给老师打电话请假，在家歇着
func ask_leave() -> void:
	close()
	kinder.leave_day = day.date
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var first: bool = not s.memories.any(func(m): return "请了假" in m[1])
	if first: Story.remember(s, day.date, "%s了，%s给幼儿园请了假，在家喝了好几天稀粥" % [s.injury, who])
	player.life.change(3, 10)
	hud.say("%s给%s打电话请了假。今天不去幼儿园，在家盖着被子歇着" % [who, kinder.teacher_name()], 5)

## 幼儿园放学：家长接回家
func go_home_with(words: String) -> void:
	close()
	day.advance_time(0.4)
	await _go_home(words)

func check_up() -> void:
	player.life.data.cash -= 80
	var lines := []
	for i in 7:
		var r: float = s.risks[i]
		lines.append("%s %s" % [Story.RISKS[i], "正常" if r < 40 else ("偏高" if r < 65 else "很高，需要注意")])
	report = ["附属医院体检报告"]
	report.append_array(lines)
	if not s.ills.is_empty(): report.append("在治的病：" + "、".join(s.ills))
	report.append("医生：%s" % ("各项都还行，保持住" if Story.symptoms(s).is_empty() else "得改改习惯了，不然迟早出事"))
	page = "报告"
	refresh()

# ---------------------------------------------------------------- 面板

func handle(e: InputEvent) -> bool:
	if not active() or not (e is InputEventKey) or not e.pressed or e.echo: return false
	if page == "回顾" and opened: return true
	if opened:
		if e.physical_keycode in [KEY_TAB, KEY_ESCAPE]: close()
		return true
	if home_scenes.busy != "":
		return home_scenes.key(e.physical_keycode)
	if classroom.seated:
		return classroom.key(e.physical_keycode)
	if commute.key(e.physical_keycode) or shuttle.key(e.physical_keycode): return true
	if stage()=="小学" and schoolday.sites.key(e.physical_keycode): return true
	if e.physical_keycode == KEY_TAB and not get_tree().paused and not hud._midway():
		open()
		return true
	if years() < 3 and e.physical_keycode in [KEY_O, KEY_I, KEY_F2, KEY_1, KEY_2] and not get_tree().paused:
		hud.say("你还太小，要什么就哭一声" if player.crawling else "你还太小，得大人带着")
		return true
	if e.physical_keycode == KEY_Y and years() < 12:
		hud.say("你还小，没有自己的手机")
		return true
	return false

func open() -> void:
	if not active(): return
	opened = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()

func close() -> void:
	if not opened: return
	opened = false
	if page != "回顾": page = ""
	hide()
	hud._pause(false)

var _paper_scale := 1.0

func _layout() -> void:
	var area: Rect2 = hud.settings.safe_rect(size) if hud and hud.touch else Rect2(Vector2.ZERO,size)
	if hud and hud.touch:
		_paper_scale = minf(1.18,(area.size.y-40)/maxf(1,_height))
	_origin = (area.get_center()/_paper_scale - Vector2(780, _height)*0.5).round()
	for i in buttons.size():
		buttons[i].size.x = 352
		buttons[i].scale = Vector2.ONE*_paper_scale
		buttons[i].position = (_origin + Vector2(36 + (i % 2) * 356, _top + floori(i / 2.0) * 58))*_paper_scale

func add(label: String, code: String, ok := true) -> void:
	if actions.size() >= buttons.size(): return
	var b := buttons[actions.size()]
	b.text = label
	b.visible = true
	b.disabled = not ok
	actions.append(code)

func press(i: int) -> void:
	if i >= actions.size(): return
	run(actions[i])

## 按钮背后的事，测试也直接调用
func run(code: String) -> void:
	if kinder.enabled and kinder.holding and code in ["回家","过日子","时间快进","医院","上学"]:
		close()
		hud.say("放学后到园门口和家长一起走",3)
		return
	if page == "上学日" and code.begins_with("学"):
		schoolday.act(code.substr(1))
		return
	match code:
		"过日子": await pass_days()
		"时间自由":
			Flow.choose(s, Flow.FREE)
			close()
		"时间快进":
			if s.pending != "": return
			Flow.choose(s, Flow.FAST)
			await pass_days()
		"查分": check_score()
		"上学": go_school()
		"请假": ask_leave()
		"回家": go_home()
		"医院":
			close()
			await world.go(true,hospital.entry,"附属医院 · 左侧挂号，右侧取药，体检请到 04 室")
		"找工作":
			close()
			_guide_job()
		"家庭见面":
			close()
			family_world.guide()
		"上学日","方针","记事","路口","时间模式","上次快进","成长档案","":
			page = code
			refresh()
		"收起": close()
		"投胎":
			hide()
			opened = false
			get_tree().paused = false
			start_life(randi())
		"封面":
			get_tree().paused = false
			get_tree().change_scene_to_file("res://场景/封面.tscn")
		_:
			if code.begins_with("继承"):
				_continue_child(int(code.substr(2)))
			elif code.begins_with("方"):
				var key := code.substr(1)
				s.plan[key] = (s.plan[key] + 1) % Story.PLANS[key].size()
				refresh()
			elif code.begins_with("选"):
				var words := Story.choose(s, code.substr(1), day.date, rng)
				report = [words]
				page = "报告"
				_after([], true)
				refresh()


## 继承是玩家选择，不自动进入下一代。保留世界行业/供应链及住房，个人职位、证件和票务重新开始。
func _continue_child(index:int)->void:
	var next:=Story.inherit_child(s,index,day.date)
	if next.is_empty():return
	var old:Dictionary=s
	Flow.choose(next, Flow.mode(old))
	_last_fast.clear()
	# 保留同一世界中的人物身份和关系；继承为子女不是把上代的个人印象、职级复制给新玩家。
	var former:=Npc.player_id(player.life)
	var old_meta:Dictionary={"name":old.name,"born":old.born,"job":old.job if old.job!="" else "未确认","education":old.edu if old.edu!="无" else "未知","home":Npc.profile_home(old),"savings":int(player.life.data.get("purse",player.life.data.cash))+int(player.life.data.bank)+FamilyLife.estate(old),"alive":false}
	var deceased:=Npc.Book.person(Npc.book(player.life),former,old_meta,day.date) if Npc.get_(player.life,former).is_empty() else Npc.get_(player.life,former)
	if not deceased.is_empty():
		deceased.alive=false;deceased.last_day=day.date;deceased.savings=mini(Npc.Book.MAX_BALANCE,int(old_meta.savings))
		Npc.Book.observe(deceased,old_meta,day.date)
	var mate:=Npc.family_member(player.life,old,day.date,"partner")
	var child_id:=Npc.person_id(next.seed,next.born)
	if not deceased.is_empty() and not Npc.get_(player.life,child_id).is_empty():Npc.link(player.life,former,child_id,"子女",day.date)
	if not deceased.is_empty() and not mate.is_empty() and old.married:Npc.link(player.life,former,mate.id,"伴侣",day.date)
	next.npc_parent_ids=[former,mate.get("id","")] if old.sex=="男" else [mate.get("id",""),former]
	var share:=maxi(1,int(old.kids))
	var d:Dictionary=player.life.data.duplicate(true)
	d.story=next;d.cash=maxi(0,(int(d.get("purse",d.get("cash",0)))+FamilyLife.estate(old))/share);d.bank=maxi(0,int(d.get("bank",0))/share)
	d.erase("purse");d.erase("career_development");d.needs=Survival.INITIAL.needs.duplicate()
	d.food=2;d.water=3;d.medicine=0;d.city=Survival.INITIAL.city.duplicate(true)
	for key in ["phone","visit","station","firehouse","drops"]:d.erase(key)
	var trade:Dictionary=d.get_or_add("trade",{})
	for key in ["railway","airport"]:trade.erase(key)
	# 实际店铺与存货仍属家庭资产；新一代需重新亲自销售、盘点和核账才能积累店员证据。
	for retail_row in trade.get("retail",{}).values():
		for key in ["personal_sales","last_personal_day","career_audit_day","career_multi_marked"]:retail_row.erase(key)
	for row in trade.get("work",{}).values():
		# 工地等公共建设状态保留，只清上一代雇佣、工资与个人计件。
		for key in ["tries","count","owed","base","done"]:row[key]=0
		for key in ["tried","last","day","called"]:row[key]=-1
		row.on=false
		row.erase("qualification")
		row.erase("teacher_school")
		if row.has("hired"):row.hired=false
		if row.has("contract"):row.contract=0
	page="";opened=false;hide();get_tree().paused=false
	player.locked=false
	player.life.restore({"life":d})
	await _go_home("你现在是"+next.name+"，在同一座城开始自己的成年生活。")
	hud.say("家里的住宅和分得的家产还在；工作和选择，现在由你自己决定。",6)

func refresh() -> void:
	actions.clear()
	for b in buttons: b.hide()
	var a := years()
	var st := stage()
	var adult := a >= 16
	match page:
		"成长档案":
			add("返回","")
		"时间模式":
			_preview = _next_event() if s.pending == "" else {}
			add("自由行动", "时间自由")
			add("快进过日子  ·  跳到下一件大事", "时间快进", not _preview.is_empty())
			if not _last_fast.is_empty(): add("上次快进记录", "上次快进")
			add("返回", "")
		"上次快进":
			add("返回", "时间模式")
			add("继续自由行动", "时间自由")
		"上学日":
			schoolday.menu()
		"方针":
			for key in Story.PLANS:
				if key == "烟酒" and not adult: continue
				add("%s  ·  %s" % [key, Story.plan(s, key)], "方" + key)
			add("返回", "")
		"记事":
			add("返回", "")
		"路口":
			for c in Story.choices(s, now()):
				add(c[0], "选" + c[1], c[2])
			add("再想想", "")
		"回顾":
			var f:=FamilyLife.ensure(s,day.date)
			for i in f.children.size():
				var child:Dictionary=f.children[i]
				if day.date-child.born>=int(18*365.25):add("继续作为子女 "+child.name,"继承"+str(i))
			add("重新投胎", "投胎")
			add("回到封面", "封面")
		_:
			if s.pending in ["中考","高考"] and not s.get("zk_seen", true): add("等到出分  ·  "+("6 月 25 日" if s.pending=="高考" else "7 月 10 日") if not home_scenes.score_ready() else "回家用电脑查分", "查分", not home_scenes.score_ready() or not at_home())
			elif s.pending != "": add("做决定：%s" % s.pending, "路口")
			var exam_today := Story.exam_kind(s, day.date) if day.hour < 16.5 else ""
			add("时间模式 · " + Flow.mode(s), "时间模式")
			if exam_today != "": add("今天%s，先去考场" % exam_today, "过日子", false)
			elif Flow.mode(s) == Flow.FAST: add("快进到下个重大事件", "过日子", s.pending == "")
			else: add("休息到早晨", "过日子", s.pending == "" and Flow.free_sleep_available(day.hour))
			var school := Story.studying(st) and Story.school_day(day.date) and day.hour >= 5.5 and day.hour < 11.5
			if st == "幼儿园" and Story.sick(s) and Story.school_day(day.date):
				if kinder.leave_day == day.date: add("今天请了假  ·  在家养病", "请假", false)
				else: add("%s了  ·  给幼儿园请假" % s.injury, "请假", day.hour < 16.5 and not kinder.inside())
			elif st == "小学":
				add("上学日  ·  "+("放学后" if day.hour >= schoolday.END else "星河小学"), "上学日", Story.school_day(day.date) and day.hour >= 5.5)
			elif st in study_hub.STAGES:
				add("去卓越楼实际学习 / 实训","上学")
			elif Story.studying(st):
				add("出门上学  ·  " + Story.school_of(st), "上学", school and not classroom.inside() and not kinder.inside())
			if not at_home(): add("家人接回家" if a < 1.2 else "回家", "回家")
			add("日常方针", "方针", a >= 3)
			add("人生记事", "记事")
			add("成长档案 · 亲身经历","成长档案")
			if st in ["待业","工作"]: add("寻找实际工作地点", "找工作", a>=18)
			if a>=22 and not s.married and a<45:add("去广场认识 / 见面","家庭见面")
			var visit: Dictionary = player.life.data.get("visit",{})
			var dest := "看病 / 体检" if visit.is_empty() else "继续 · " + hospital.Care.next(visit)
			add("附属医院  " + dest, "医院")
			add("收起" if hud.settings.mobile() else "收起  Tab", "收起")
	_top = 184 + (maxi(_lines().size(), 4) - 1) * 29 + 26
	if page == "上学日": _top = 514
	_height = _top + ceili(actions.size() / 2.0) * 58 + 28
	_layout()
	queue_redraw()

func _line(x: float, y: float, words: String, fs := 19, color := Look.INK, font: Font = FONT) -> void:
	draw_string(font, _origin + Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, 720, fs, color)

func _draw() -> void:
	if not opened: return
	draw_rect(Rect2(Vector2.ZERO, size), Look.SHADE)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_paper_scale)
	draw_style_box(Look.kang(day.quarter()), Rect2(_origin, Vector2(780, _height)))
	Look.tag(self, _origin + Vector2(390, 0), "一 生" if page == "回顾" else "人 生", _bold)
	var a := years()
	var st := stage()
	var date := Time.get_date_dict_from_unix_time(day.date * 86400)
	_line(36, 50, "%s  星期%s  %s" % [Story.date_text(day.date), WEEK[date.weekday], "上学日" if Story.school_day(day.date) else "休息"], 18, Look.MUTED)
	_line(600, 50, "¥ " + Survival.yuan(player.life.data.cash), 26, Look.INK, _bold)
	var title := "%s　%d 岁%s" % [s.name, int(a), (" %d 个月" % int(fmod(a, 1.0) * 12)) if a < 6 else ""]
	_line(36, 100, title, 32, Look.INK, _bold)
	var where := Story.school_of(st)
	var grade := Story.grade(s, now())
	_line(36, 134, "%s　%s%s" % [st, where, ("　" + grade) if grade else "", ], 20, Look.BLUE)
	draw_line(_origin + Vector2(36, 150), _origin + Vector2(744, 150), Look.WORN, 1.5)
	var lines := _lines()
	for i in lines.size():
		var epitaph := page == "回顾" and i == 1
		_line(36, 184 + i * 29, hud.touch.words(lines[i]) if hud.touch else lines[i], 21 if epitaph else 18, Look.RED if epitaph else Look.INK, _bold if epitaph else FONT)

## 面板正文，每页几行字；refresh 按行数摆按钮，_draw 照着画。
func _lines() -> Array[String]:
	var lines: Array[String] = []
	var a := years()
	var st := stage()
	match page:
		"成长档案":
			lines=["这些记录来自你亲手做过的活动，不随快进虚构经历。"]
			var early:Dictionary=s.get("early_play",{})
			if not early.is_empty():
				lines.append("童年兴趣："+("、".join(early.get("interests",[])) if not early.get("interests",[]).is_empty() else "还在探索"))
				lines.append("学会的词："+("、".join(early.get("words",[])) if not early.get("words",[]).is_empty() else "还没有学习记录"))
			var school:Dictionary=s.get("school_growth",{})
			if not school.is_empty():
				var counts:Dictionary=school.get("counts",{})
				lines.append("校园成长：实际班务 %d 次 · 好友互助 %d 次"%[counts.get("小学班务",0),counts.get("初中好友互助",0)])
				lines.append("社团与游戏 %d 次 · 储蓄目标 ¥%d"%[counts.get("小学游戏",0)+counts.get("初中社团·科学",0)+counts.get("初中社团·球类",0),[0,5,15,30][int(school.get("savings_goal",0))]])
			var study:Dictionary=s.get("study_path",{})
			if not study.is_empty():
				lines.append("高中选科："+("、".join(study.get("electives",[])) if not study.get("electives",[]).is_empty() else "尚未选定"))
				lines.append("志愿："+String(study.get("wish","未填"))+" · 专业："+String(study.get("major","未选")))
				lines.append("模考 %d 分 · 职业证书考核 %d 分 · 考研模拟 %d 分"%[study.get("mock_score",0),study.get("cert_score",0),study.get("grad_score",0)])
				lines.append("实际实习 %d 次 · 实际兼职 %d 次"%[study.get("intern_count",0),study.get("part_count",0)])
				if not study.get("certs",[]).is_empty():lines.append("已取得："+ "、".join(study.certs))
			var adult:Dictionary=s.get("family_play",{}).get("adult",{})
			if not adult.is_empty():
				lines.append("家庭准备金 ¥%d · 实际照护 %d 次"%[adult.get("reserve",0),int(adult.get("care_count",[0,0])[0])+int(adult.get("care_count",[0,0])[1])])
				lines.append("实际家庭同行 %d 次 · 孙辈 %d 人"%[adult.get("outing_count",0),adult.get("grandchildren",[]).size()])
			var trips:Dictionary=s.get("travel_life",{})
			if not trips.is_empty():lines.append("实际旅行 %d 次（退休后 %d 次） · %s"%[trips.total,trips.retired,"、".join(trips.places.keys())])
			for role in player.life.data.get("career_development",{}):lines.append(role+" · "+Progress.rank_name(player.life,role))
			if lines.size()==1:lines.append("还没有这些成长活动的记录。你可以继续自由探索。")
			return lines
		"时间模式":
			lines = ["当前  ·  " + Flow.mode(s)]
			if _preview.is_empty():
				lines.append("等你处理完「%s」，就能继续快进。" % s.pending)
			else:
				lines.append("下一件大事　%s　%s（%d 天后）" % [Story.date_text(_preview.day), _preview.title, _preview.day - day.date])
			if a < 3:
				lines.append("现在可以玩　" + Flow.tip(a))
				if not _preview.is_empty():
					var next_age := Story.age(s, _preview.day + Flow.MORNING / 24.0)
					if next_age < 3 and Flow.tip(next_age) != Flow.tip(a):
						lines.append("到时试试　" + Flow.tip(next_age))
			lines.append("自由行动时，时间照常流逝。晚上可以休息到天亮。")
			lines.append("快进会按日常方针逐日结算，遇到突发大事提前停下。")
			lines.append("到达当天早晨后，由你亲自去赴约、考试或参加活动。")
			return lines
		"上次快进":
			return _last_fast
		"上学日":
			return schoolday.lines()
		"报告":
			lines = report.slice(-11)
		"记事":
			for m in s.memories.slice(-12): lines.append("%s　%s" % [Story.date_text(m[0]), m[1]])
		"方针":
			lines = ["日常方针决定快进时怎么过日子，也决定身体里攒下什么。",
				"学习：认真、中等还是贪玩，决定成绩往哪儿走。",
				"课余：写作业、打球、上网还是出去玩。",
				"作息、饮食、烟酒：坏习惯不会马上出事，",
				"但会悄悄攒成隐患，到一定程度就会爆发成病。",
				"点按钮切换。"]
		"路口":
			lines = ["%s　%s" % [s.pending, ("%d 分（满分 750）" % s.score) if s.pending in ["中考","高考"] else ""],
				"普高线 480 分；本科线 450 分，大专线 200 分。" if s.pending in ["中考","高考"] else "毕业了，接下来去哪儿？",
				"选一条路，没有对错。"]
			var r: Dictionary = s.get("result", {})
			if s.pending in ["中考","高考"] and r.get("kind","")==s.pending:
				var subs := []
				for k in Story.SUBJECTS: subs.append("%s %d" % [k, maxi(0, int(r.subs.get(k, 0)))])
				lines.insert(1, "  ".join(subs) + "　全班第 %d 名" % r.rank)
		"回顾":
			lines = ["", Story.epitaph(s, s.last + 1), Story.keepsake(s, s.last + 1)]
			for m in s.memories.slice(-10): lines.append("%s　%s" % [Story.date_text(m[0]).substr(0, 5), m[1]])
		_:
			var gone := []
			for i in 2: gone.append("已故" if not s.kin_alive[i] else ("" if Story.at_home(s, i) else "不在身边"))
			var f := "爸爸%s（%s）%s　妈妈%s（%s）%s" % [s.father, s.fjob, gone[0], s.mother, s.mjob, gone[1]]
			lines.append(f + "　%s　家里%s" % [Story.family_of(s), WEALTH[s.wealth]])
			var info := world.birth_home.plan
			lines.append("%s　%d ㎡" % [info.address,info.area])
			lines.append("家庭月收入约 ¥%d　爸爸%s，妈妈%s" % [info.pay,Home.TRAITS[info.traits[0]],Home.TRAITS[info.traits[1]]])
			var health := "身体　" + ("没什么毛病" if s.injury == "" and s.ills.is_empty() else "、".join(([s.injury] if s.injury else []) + s.ills))
			lines.append(health)
			if a < 3: lines.append("现在可以玩　" + Flow.tip(a))
			if a >= 6:
				var sub := []
				for k in Story.SUBJECTS: sub.append("%s %d" % [k, s.skills[k]])
				lines.append("学业　" + "  ".join(sub))
			lines.append("运动 %d　社交 %d　手艺 %d　学历 %s" % [s.skills["运动"], s.skills["社交"], s.skills["手艺"], s.edu])
			if s.job: lines.append(("退休金" if st=="退休" else "工作估算日薪")+"　%s　¥%d"%[s.job,s.income])
			var career_line:=Career.line(s)
			if career_line!="":lines.append(career_line)
			if s.partner: lines.append("%s　%s%s" % ["伴侣" if s.married else "认识的人", s.partner, ("　孩子 %d 个" % s.kids) if s.kids else ""])
			var family_record:=FamilyLife.data(s,false)
			if not family_record.is_empty() and a>=22 and (s.partner!="" or s.kids>0 or st=="退休"):
				var children_words:="、".join(family_record.children.map(func(x):return "%s%d岁"%[x.name,maxi(0,int((day.date-x.born)/365.25))]))
				lines.append(("相伴 %d · "%family_record.bond if s.partner!="" else "")+(children_words if children_words!="" else "退休散步%d天"%family_record.walk_days if st=="退休" else "真实见面%d次"%family_record.meetings))
			if Story.studying(st) and not s.mates.is_empty():
				var best: Dictionary = s.mates[0]
				for m in s.mates:
					if m.f > best.f: best = m
				lines.append("最要好的同学　%s　旷课 %d 次" % [best.n, s.absent])
			# 初中：班主任、座位、班干部、叛逆、作业、喜欢的人、上回期末
			if st in ["初中","初三复读"] and not s.teachers.is_empty():
				var h := Story.head_teacher(s)
				var post: String = s.get("post", "")
				lines.append("班主任 %s（教%s，%s）　座位 第 %d 排　%s" % [h.n, h.get("k", h.sub), Story.TEACHER_TYPES[h.get("t", 1)], Story.seat_row(s) + 1, ("当" + post) if post else "没当班干部"])
				var hw: Array = s.get("hw", [])
				var c: Dictionary = s.get("crush", {})
				var love := "" if c.is_empty() else "　%s %s" % [{"暗恋":"偷偷喜欢","在一起":"在一起了：","分手":"和这个人分开了："}[c.st], c.n]
				lines.append("性子　%s　今晚作业 %s%s" % [Story.rebel_word(s), ("%d 科" % hw.size()) if not hw.is_empty() else "没有", love])
				var r: Dictionary = s.get("result", {})
				if r.get("kind", "") == "期末": lines.append("上次期末　总分 %d　全班第 %d 名（共 %d 人）" % [r.total, r.rank, r.n])
			var signs := Story.symptoms(s)
			if not signs.is_empty(): lines.append("最近　" + signs[0])
			if s.pending: lines.append("等你决定：%s" % s.pending)
	return lines

# ---------------------------------------------------------------- 一生回顾

func _show_review() -> void:
	if opened and page == "回顾": return
	classroom.stand_up()
	page = "回顾"
	opened = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()

## 手机里哪些功能这个年纪能用
func allows(app: String) -> bool:
	if not active(): return true
	var a := years()
	match app:
		"求职","职业生涯": return a >= 16
		"出车": return a >= 18
		"住房与车辆","装修": return a >= 18
		"学业": return false
	return true

func _exit_tree() -> void:
	# 自由探索没有出生住宅，独立创建的书桌不会随住宅一起释放。
	if is_instance_valid(home_scenes) and not home_scenes.get_parent():
		home_scenes.free()
