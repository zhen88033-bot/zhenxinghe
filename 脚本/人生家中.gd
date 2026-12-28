extends Node3D
## 人生模式里家里的书桌，摆在出生的家（人生住宅.gd）的卧室窗前，有自己屋的摆在自己屋：上学的年纪才有。全都由玩家自己走过去、按键做：
## - 桌上摞着今晚的作业本。坐下来翻开一本，本子上是一道题，按 1–3 落笔，笔尖把答案写上去，
##   写完的本子摞到右边，时间跟着过去。随时按 E 起身，剩下的明早交不上就被点名。
## - 中考出分那天，桌上的笔记本电脑亮着查分页。坐下按空格一科一科查，查完自己去找爸妈说。
## - 叛逆的年纪，和爸妈说话会被数落，手指头一点一点；顶嘴顶急了，家门砰地摔上。
## - 期末考完拿成绩单给爸妈看：考好了举起手来，考砸了数落你。
const Story := preload("res://脚本/人生档案.gd")
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const DESK_Y := 0.72
const CHAIR := Vector3(0, 0.02, 0.62)  # 书桌南边的凳子，坐下面朝北

var life: Control  # 人生.gd
var books: Array[MeshInstance3D] = []   # 待写的作业本
var done_books: Array[MeshInstance3D] = []
var page: Label3D                        # 摊开本子上的字
var pad: MeshInstance3D
var pen: MeshInstance3D
const Desktop := preload("res://脚本/电脑桌面.gd")
var display: MeshInstance3D
var laptop: Node3D
var screen: Label3D
var desk_spot: StaticBody3D
var laptop_spot: StaticBody3D
var stove_spot: StaticBody3D   # 家里的灶台：菜市场买的菜在这儿做
var busy := ""             # 「作业」「查分」：玩家坐在桌前
var question := {}         # 本子上这道题
var _course := ""
var _written := ""         # 已经写上去的答案
var _write_t := -1.0       # 笔在写；-1 是等你落笔
var _shown := 0            # 查分查到第几科
var _gesture := ""         # 爸妈正在做的动作
var _gesture_t := 0.0
var _gesture_who := -1

func setup(owner_life: Control) -> void:
	life = owner_life
	name = "人生书桌"
	var wood := _mat(Color("a8794f"))
	_box(Vector3(0.92, 0.04, 0.46), wood, Vector3(0, DESK_Y - 0.02, 0))
	for x in [-0.42, 0.42]:
		for z in [-0.19, 0.19]: _box(Vector3(0.04, DESK_Y - 0.04, 0.04), wood, Vector3(x, (DESK_Y - 0.04) / 2, z))
	_box(Vector3(0.34, 0.03, 0.3), wood, Vector3(0, 0.44, 0.62))  # 凳子
	for x in [-0.14, 0.14]:
		for z in [0.5, 0.74]: _box(Vector3(0.03, 0.43, 0.03), wood, Vector3(x, 0.215, z))
	var paper := _mat(Color("f3efe2"))
	pad = _box(Vector3(0.36, 0.008, 0.3), paper, Vector3(0, DESK_Y + 0.004, 0.06))
	page = Label3D.new()
	page.font = FONT
	page.font_size = 24
	page.pixel_size = 0.0012
	page.modulate = Color("23324f")
	page.outline_size = 0
	page.width = 270
	page.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	page.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	page.rotation = Vector3(-PI / 2, 0, 0)  # 平躺在桌上，字头朝北，坐在南边看正着
	page.position = Vector3(0, DESK_Y + 0.01, 0.06)
	add_child(page)
	pen = _box(Vector3(0.008, 0.008, 0.14), _mat(Color("1d2d55")), Vector3(0.1, DESK_Y + 0.02, 0.1))
	pen.rotation.y = -0.6
	var covers := [Color("3d6fb0"), Color("c0453b"), Color("3f8a55"), Color("d0a03a"), Color("7a4f9a")]
	for i in 5:
		books.append(_box(Vector3(0.18, 0.014, 0.25), _mat(covers[i]), Vector3(-0.33, DESK_Y + 0.007 + i * 0.015, 0.02)))
		done_books.append(_box(Vector3(0.18, 0.014, 0.25), _mat(covers[i].darkened(0.15)), Vector3(0.33, DESK_Y + 0.007 + i * 0.015, 0.02)))
	desk_spot = Spot.make(self, Vector3(-.32,.32,.06), Vector3(.26,.5,.34), "坐下写作业", _sit_homework)
	laptop = Node3D.new()
	add_child(laptop)
	laptop.position = Vector3(0, DESK_Y, -0.08)
	var shell := _mat(Color("778494"))
	var dark := _mat(Color("202936"))
	_box(Vector3(.36,.014,.22),shell,Vector3(0,.007,0),laptop)
	var lid := _box(Vector3(.36,.219,.01),dark,Vector3(0,.121,-.125),laptop)
	lid.rotation.x = -.18
	display = Desktop.surface(lid,Vector3(0,0,.0056),.344)
	_box(Vector3(.313,.003,.107),dark,Vector3(0,.015,-.031),laptop)
	var cap := _mat(Color("2d394b"))
	for row in 5:
		for col in 14:
			if row == 4 and col in range(4,10): continue
			_box(Vector3(.019,.004,.017),cap,Vector3((col-6.5)*.022,.018,row*.021-.073),laptop)
			var glyph := Label3D.new()
			glyph.text = ["~1234567890-+="," QWERTYUIOP[] "," ASDFGHJKL;   ","  ZXCVBNM,./  ","              "][row][col]
			if glyph.text == " ":
				glyph.free()
				continue
			glyph.font = FONT
			glyph.font_size = 32
			glyph.outline_size = 0
			glyph.pixel_size = .00029
			glyph.rotation.x = -PI/2
			glyph.position = Vector3((col-6.5)*.022,.0203,row*.021-.073)
			laptop.add_child(glyph)
	_box(Vector3(.128,.004,.017),cap,Vector3(0,.018,.011),laptop)
	_box(Vector3(.113,.001,.061),_mat(Color("8596a8")),Vector3(0,.0146,.063),laptop)
	_box(Vector3(.009,.002,.003),_mat(Color("58ebdc"),true),Vector3(.161,.015,-.072),laptop)
	_box(Vector3(.005,.005,.001),cap,Vector3(0,.102,.0054),lid)
	screen = Label3D.new()
	screen.font = FONT
	screen.font_size = 32
	screen.pixel_size = .0006
	screen.outline_size = 0
	screen.position = Vector3(0,0,.0057)
	lid.add_child(screen)
	laptop_spot = Spot.make(laptop,Vector3(0,0,-.04),Vector3(.36,.25,.21),"使用电脑",_use_pc)
	stove_spot = Spot.make(self, Vector3.ZERO, Vector3(0.75, 0.55, 0.8), "", _cook)
	stove_spot.words = _stove_words
	hide()

func _groceries() -> Dictionary: return life.player.life.data.get("pantry", {})

func _stove_words() -> String:
	if _groceries().is_empty(): return "灶台"
	if life.years() < 10: return "把买来的菜放到灶台上"
	var dish: Array = life.player.life.dish()
	return "做%s  ·  用买来的%s" % [dish[0], "、".join(dish[1])] if dish else "灶台  ·  光有水果，做不成菜"

## 十岁以下够不着锅，菜交给家里人；再大些自己开火
func _cook() -> void:
	var food := _groceries()
	if food.is_empty(): return life.hud.say("家里没什么菜了，去菜市场买点回来做", 3)
	var body = life.player.life
	if life.years() < 10:
		var names := "、".join(food.keys().slice(0, 3))
		Foley.play(life.player, Foley.BAG)
		food.clear()
		body.change(5, 8)
		return life.hud.say("你踮着脚把%s放到灶台上，家里人说回头就做给你吃" % names, 4)
	if body.dish().is_empty(): return life.hud.say("光有水果，做不成菜", 3)
	life.hud.daily.actions.cook_here()

func _mat(c: Color, lit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if lit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.6
	return m

func _box(size: Vector3, mat: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	mi.mesh = m
	parent.add_child(mi)
	mi.position = at
	return mi

func s() -> Dictionary:
	return life.s

## 跟着出生的家走：书桌摆在窗前。家换了就搬过去
func _attach() -> bool:
	var home: Node3D = life.world.birth_home
	if home == null or not life.active():
		if get_parent(): get_parent().remove_child(self)
		return false
	if get_parent() != home:
		if get_parent(): get_parent().remove_child(self)
		home.add_child(self)
	position = home.desk.position
	home.grow(life.years())
	return true

## 按存档摆：今晚几科作业就摞几本；该查分了电脑就亮着
func refresh() -> void:
	var on: bool = _attach() and s().alive and Story.age(s(), life.now()) >= 6
	visible = on
	var hearth: bool = get_parent() != null and s().alive and life.years() >= 3 and get_parent().spots.has("灶台")
	stove_spot.collision_layer = 0 if hearth and life.years()>=10 else (2 if hearth else 0)
	if hearth: stove_spot.position = transform.affine_inverse() * (get_parent().spots["灶台"].look + Vector3(0, -0.1, 0))
	var hw: Array = s().get("hw", []) if on else []
	if busy != "作业":
		for i in books.size():
			books[i].visible = i < hw.size()
			done_books[i].visible = false
		page.text = ""
		pad.visible = false
		pen.visible = false
	desk_spot.collision_layer = 2 if on and not hw.is_empty() and busy == "" else 0
	desk_spot.label = "坐下写作业（还剩 %d 科）" % hw.size()
	var ready: bool = on and score_ready()
	laptop.visible = on and busy != "作业"
	laptop_spot.label = "电脑 · 查%s成绩" % s().pending if ready else "电脑 · 开机"
	screen.visible = busy == ""
	laptop_spot.collision_layer = 2 if on and busy == "" else 0
	if ready and busy == "": screen.text = "%s成绩查询\n\n准考证号  %08d\n\n坐下来查" % [s().pending,posmod(s().seed, 100000000)]
	elif busy == "": screen.text = ""

## 中考考完、到了出分那天、还没看过
func score_ready() -> bool:
	return s().pending in ["中考","高考"] and not s().get("zk_seen", true) and life.day.date >= Story.score_day(int(s().get("result", {}).get("day", life.day.date)),String(s().pending))

# ---------------------------------------------------------------- 坐到桌前、起身

func _sit(kind: String) -> void:
	busy = kind
	var p: Player = life.player
	p.locked = true
	p.global_position = to_global(CHAIR)
	var k: float = Story.height(s(), life.now()) / 1.7
	p.cam.position = Vector3(0, 0.46 + 0.72 * k, 0)
	var dir := global_basis * Vector3.FORWARD
	p.look_to(atan2(-dir.x, -dir.z), -0.85 if kind == "作业" else -0.3)
	desk_spot.collision_layer = 0
	laptop_spot.collision_layer = 0

func stand() -> void:
	if is_instance_valid(life.hud.computer) and life.hud.computer.desk == self:
		life.hud.computer.close()
		return
	if busy == "": return
	busy = ""
	question = {}
	var p: Player = life.player
	p.locked = false
	p.cam.position.y = p._cam_y
	p.global_position = to_global(CHAIR + Vector3(0, 0, 0.45))
	refresh()

func key(code: int) -> bool:
	if busy == "": return false
	if code == KEY_E:
		if busy == "作业" and not s().get("hw", []).is_empty(): life.hud.say("先歇会儿，剩下的待会儿再写", 3)
		stand()
	elif busy == "作业" and code in [KEY_1, KEY_2, KEY_3]: _write(code - KEY_1)
	elif busy == "查分" and code in [KEY_SPACE, KEY_1]: _reveal()
	return true

# ---------------------------------------------------------------- 写作业

func _sit_homework() -> void:
	if s().get("hw", []).is_empty() or busy != "": return
	_sit("作业")
	laptop.hide()
	pad.visible = true
	pen.visible = true
	_open_book()

## 翻开最上面那本：一道这门课的题
func _open_book() -> void:
	var hw: Array = s().hw
	if hw.is_empty():
		life.hud.say("作业都写完了，伸了个懒腰", 3)
		stand()
		return
	_course = hw[0]
	Foley.play(pad, Foley.PAPER)
	books[hw.size() - 1].visible = false
	if life.stage() == "小学":
		question = preload("res://脚本/小学课程.gd").question(_course,life.schoolday.grade(),life.day.date,1)
	else: question = life.classroom._make_question(Story.skill_of(s(), _course))
	_written = ""
	_write_t = -1.0
	_show_page()
	var opts := ""
	for i in question.options.size(): opts += "%d %s　" % [i + 1, question.options[i]]
	life.hud.say("%s作业：%s　%s　·　E 起身" % [_course, question.text, opts], 6)

func _show_page() -> void:
	var opts := ""
	for i in question.options.size(): opts += "\n（%d）%s" % [i + 1, question.options[i]]
	page.text = "%s作业　%s\n%s%s\n答：%s" % [_course, Story.date_text(life.day.date).substr(5), question.text, opts, _written]

## 落笔：答案一个字一个字写上去
func _write(i: int) -> void:
	if question.is_empty() or _write_t >= 0: return
	question.pick = i
	Foley.play(pad, Foley.PENCIL, -12.0)
	_write_t = 0.0

func _process(dt: float) -> void:
	if not life.active(): return
	if busy == "作业" and _write_t >= 0 and not get_tree().paused:
		_write_t += dt
		var words: String = question.options[question.pick]
		var n := mini(int(_write_t / 0.12), words.length())
		if n != _written.length():
			_written = words.substr(0, n)
			_show_page()
		pen.position = Vector3(-0.08 + n * 0.025, DESK_Y + 0.02, 0.13 + sin(_write_t * 30.0) * 0.004)
		if _write_t >= words.length() * 0.12 + 0.4: _close_book()
	if _gesture != "": _gesture_tick(dt)

## 这一科写完：学业看对错涨，时间过去，本子摞到右边
func _close_book() -> void:
	var st := s()
	var right: bool = question.pick == question.answer
	var minutes := Story.hw_minutes(st, _course, life.now())
	var energy: float = life.player.life.data.needs[3]
	var sub := Story.skill_of(st, _course)
	st.skills[sub] = minf(100, st.skills[sub] + (0.4 if right else 0.15) * clampf(0.4 + energy / 120.0, 0.3, 1.0))
	life.player.life.change(3, -5)
	life.player.life.change(5, -2)
	life.day.advance_time(minutes / 60.0)
	var done := done_books[books.size() - st.hw.size()]
	st.hw.remove_at(0)
	if life.stage() == "小学" and st.hw.is_empty(): life.schoolday.reward("写作业",2)
	done.visible = true
	var y := done.position.y
	done.position.y = DESK_Y + 0.25
	create_tween().tween_property(done, "position:y", y, 0.25)
	var late: bool = life.day.hour >= 23.0 or life.day.hour < 4.0
	if late:
		st.risks[4] = minf(100, st.risks[4] + 0.4)
		st.risks[5] = minf(100, st.risks[5] + 0.3)
	life.hud.say("%s写完了，用了 %d 分钟%s" % [_course, minutes, "。写到了半夜，眼睛酸得睁不开" if late else ""], 3)
	_open_book()

# ---------------------------------------------------------------- 查中考成绩

func _use_pc() -> void:
	if busy != "": return
	if score_ready(): return _sit_score()
	_sit("电脑")
	screen.hide()
	Desktop.new().mount(display,life.hud,stand,self)
	Foley.play(laptop,Foley.KEYS)

func _sit_score() -> void:
	if busy != "" or not score_ready(): return
	_sit("查分")
	_shown = 0
	_draw_screen()
	screen.hide()
	var pc := Desktop.new()
	pc.app = "查分"
	pc.boot = 0
	pc.mount(display,life.hud,stand,self)

## 空格：再查一科，最后出总分
func _reveal() -> void:
	if _shown > Story.SUBJECTS.size(): return
	_shown += 1
	_draw_screen()
	if _shown > Story.SUBJECTS.size():
		s().zk_seen = true
		var r: Dictionary = s().result
		life.hud.say("总分 %d。%s　·　%s，再按 Tab 做决定" % [r.total,"本科线 450，大专线 200" if r.kind=="高考" else "普高线 480", "去跟爸妈说一声" if not life.household.at_home_names().is_empty() else "等家里人回来跟他们说一声"], 6)

func _draw_screen() -> void:
	var r: Dictionary = s().get("result", {})
	var text := "%s　%s成绩\n" % [s().name,r.get("kind","考试")]
	for i in Story.SUBJECTS.size():
		var sub: String = Story.SUBJECTS[i]
		var v: int = int(r.get("subs", {}).get(sub, -1))
		var word := ("%d" % v) if v >= 0 else ("缺考" if v == -1 else "作弊 0")
		text += "\n%s　%s" % [sub.rpad(2, "　"), word if i < _shown else "···"]
	if _shown > Story.SUBJECTS.size(): text += "\n\n总分　%d / 750" % r.get("total", 0)
	screen.text = text

# ---------------------------------------------------------------- 爸妈的动作

## 爸妈转过来对着你，做一个动作：欢呼举手、叹气扶额、拍肩、数落时手指一点一点、气得摔门
func gesture(what: String, who: int) -> void:
	var f: Node3D = life.family[who]
	if not f.visible: return
	life.household.stand_up(who)
	var to: Vector3 = f.get_parent().to_local(life.player.global_position) - f.position
	f.pose(atan2(-to.x, -to.z), 0, 0, false, false)
	_gesture = what
	_gesture_t = 0.0
	_gesture_who = who

func _gesture_tick(dt: float) -> void:
	_gesture_t += dt
	var f: Node3D = life.family[_gesture_who]
	match _gesture:
		"欢呼":
			var up := 1.75 + sin(_gesture_t * 9.0) * 0.08
			f.reach(0, Vector3(-0.35, up, -0.1))
			f.reach(1, Vector3(0.35, up, -0.1))
		"叹气":
			f.bend(0.18)
			f.reach(0, Vector3(-0.1, 1.45, -0.25))
		"拍肩":
			f.reach(1, Vector3(0.25, 1.05 + absf(sin(_gesture_t * 5.0)) * 0.08, -0.5))
		"数落", "摔门":
			f.reach(1, Vector3(0.22, 1.35 + sin(_gesture_t * 14.0) * 0.06, -0.55))
			f.reach(0, Vector3(-0.3, 0.95, -0.05))
	if _gesture_t >= 2.6:
		if _gesture == "摔门": _slam()
		_gesture = ""

func _slam() -> void:
	var home: Node3D = life.world.birth_home
	var door := home.find_child("家门", true, false) as Door if home else null
	if door == null: return
	if not door.is_open: door.toggle()
	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(door) and door.is_open: door.toggle()
