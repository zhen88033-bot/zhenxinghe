extends "res://脚本/单位.gd"
## P2/Q1 样板：复用星河小学真实教室、附属医院体检室。
## 专业岗先做有老师/医护监督的助理，不冒充独立执业。用同一份岗位账。
const Progress := preload("res://脚本/代表职业账.gd")
const TeacherBook := preload("res://脚本/教师教务账.gd")
const Work := preload("res://脚本/教护活计.gd")
const Art := preload("res://脚本/教护陈设.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const NO_TRIAL := "现在还没开班，改天再来"
const PITCH := "按件结账，工作可以随时放下。只帮忙，不独自处理专业事务。"
const ASK := ["来做助理的？愿意到现场学吗？","好，先熟悉一下。","没关系，我在旁边带着你。","今天先试一件，做完找我。"]
const SCHOOL := "星河小学教学助理"
const HOSPITAL := "附属医院护理助理"
const R := 5.0
const MID := -5.35
var care := false
var entrance: Node3D
var clinic: Node3D
var board: Label3D
var board_original := ""
var sheet: Label3D
var facts: Array[Label3D] = []
var record_summary: Label3D
var pupils: Array[Node3D] = []
var patient: Node3D
var classmates: Array[Node3D] = []
var chalk_fx: MeshInstance3D
var pen_fx: MeshInstance3D
var water_fx: MeshInstance3D
var task_light: OmniLight3D
var cards: Array[MeshInstance3D] = []
var card_labels: Array[Label3D] = []
var card_marks: Array[Label3D] = []
var card_home: Array[Transform3D] = []
var selected_card := -1
var card_carry: Node3D
var page_fx: MeshInstance3D
var stroke_fx: MeshInstance3D
var cuff_roll: MeshInstance3D
var cuff_fx: MeshInstance3D
var cuff_tubes: Array[MeshInstance3D] = []
var meter_led: MeshInstance3D
var pressure_amount := 0.0
var feedback_running := false
var feedback_kind := -1
var _pose_t := 0.0
var pieces := {}
var objects := {}
var locker_spot: StaticBody3D
var _check := 0.0
var _active_room := false
var daily_handoff: Node3D
var teacher_desk: Node3D

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手头的试工"
		return super()
	func locker() -> void:
		if trying: return say("先完成试工")
		if not duty and not unit.boss_in(): return say("现在还没到班")
		super()

static func install(life: Control) -> void:
	var city: City = life.world.city
	var school := city.get_node("星河小学")
	var block := school.get_node_or_null("教学楼")
	# 选一年级最东头的现有教室，不占人生模式在西头的玩家班级。
	var room: Node3D
	for n in block.get_children() if block else []:
		if n is MeshInstance3D and absf(n.position.z+3.3)<.01 and absf(n.position.y)<.1:
			if room==null or n.position.x>room.position.x: room=n
	if room:
		var p = load("res://脚本/教护岗位.gd").new()
		p.name = SCHOOL
		p.entrance = school.get_node("校门口")
		room.add_child(p)
		for label in room.get_children():
			if label is Label3D and label.text.begins_with("静夜思"): p.board=label
		p._install(life)
	var h = load("res://脚本/教护岗位.gd").new()
	h.care = true
	h.name = HOSPITAL
	h.entrance = life.hospital.entry
	life.hospital.hall.add_child(h)
	h.position = Vector3(-3,.08,0) # 原诊室家什以医院坐标摆；3号体检室中心 x=-3
	h._install(life)

func _install(life: Control) -> void:
	post.free()
	post = Shift.new()
	var role := "护理助理" if care else "教学助理"
	boss = "秦护士长" if care else "周老师"
	shift = Vector2(8,18) if care else Vector2(7.5,17.5)
	radio = "同事转话，"
	# 登记的是常设岗位，工资、试工、换装、离岗统一由岗位.gd 管理。
	link_post(role,life.world,life.hud)
	world.city.units.append(self)
	clinic=life.hospital if care else null
	hide()   # 真正走近再生成演员、器具，不增加全城加载压力。

func _build() -> void:
	if care: _clinic()
	else: _classroom()
	card_carry=Carry.new()
	add_child(card_carry)
	card_carry.player=player
	card_carry.build()
	card_carry.hold=Vector3(0,-.50,.52)
	card_carry.grip=.09
	card_carry.lift=.015
	_changed()
	daily_handoff=preload("res://脚本/教护日常.gd").new()
	daily_handoff.setup(self)
	if not care:
		teacher_desk=preload("res://脚本/教师职业现场.gd").new()
		teacher_desk.setup(self)
	if clinic: clinic._inner(self) # 医院专用照明层

# 城市未靠近时工作站尚未搭建，基类预先创建的零钱网格仍未进树。
func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		if is_instance_valid(_cash) and not _cash.get_parent(): _cash.free()
		if is_instance_valid(post) and not post.get_parent(): post.free()

func door() -> Vector2:
	if world and entrance:
		var p := world.city.to_local(entrance.global_position)
		return Vector2(p.x,p.z)
	return Vector2.ZERO

func _changed() -> void:
	super()
	if sheet and not post.piece: sheet.text = "找%s试工 · 更衣后上岗"%boss

func _furnish() -> void:
	# 课室/诊室里的一只小工服柜和一张坐凳。不占原有门洞或学生课桌。
	var s := Shaper.quick()
	var x := 2.54 if care else 4.6
	var z := -8.92 if care else -1.95
	Art.locker(s,Vector3(x,0,z),care)
	_done(s,"助理工服柜")
	_word("工服",Vector3(x-.22,1.43,z),.11,Color.WHITE,-PI/2)
	locker_spot=Spot.make(self,Vector3(x-.25,0,z),Vector3(.26,1.58,.61),"",post.locker)
	locker_spot.words=post.locker_words
	var a := Vector3(1.47,0,-8.94) if care else Vector3(-4.18,0,-8.84)
	s=Shaper.quick()
	Art.stool(s,a,care)
	_done(s,"值班坐凳")
	_chief(_person(true,"护理助理" if care else "教学助理",41,20261227),a,PI)
	var sign_at := Vector3(-1.72,1.6,-.86) if care else Vector3(-.5,1.6,.16)
	_red_paper(Transform3D(Basis.from_scale(Vector3(.74,.74,.74)),sign_at),"招"+post.job,"每天底薪45另计件\n试工找%s"%boss)
	# 牌挂在壁上，室内朝 +Z 看得到。
	_word(boss, a+Vector3(0,1.53,0),.12,Color("d4b962"))

func _classroom() -> void:
	_furnish()
	if board: board_original = board.text
	var s:=Shaper.quick()
	Art.classroom(s)
	Art.panel(s,Vector3(-R+.16,2.60,MID),PI/2,3.50,.16,Color("436b58"))
	_done(s,"讲台与课程表细节")
	sheet = _word("",Vector3(-R+.207,2.60,MID),.105,WHITE,PI/2)
	_word("一周课程",Vector3(1.55,2.11,-.165),.085,Color("3d685e"),PI)
	for i in 5:
		_word(["一","二","三","四","五"][i],Vector3(1.55+.287-i*.144,2.06,-.164),.041,Color("455752"),PI)
	# 备课册放在现成讲台上，板书直接写在原黑板上。
	_sheet_prop("备课册",Vector3(-R+1.32,1.06,MID+.35),Color("59789b"),"备课/登记",0)
	_spot("黑板",Vector3(-R+.22,1.05,MID),Vector3(.28,1.35,2.6),"写板书",1)
	for i in 3:
		var z := MID+(i-1)*2.02
		pupils.append(_pupil(i,Vector3(-R+3.06,-.16,z+.34)))
		var at:=Vector3(-R+2.55,.784,z-.27)
		var key := "作业%d"%i
		_sheet_prop(key,at,Color("e3c891"),"批改作业",2+i)
		var mark := _word("",at+Vector3(.03,.043,.065),.071,Color("a53537"),PI/2)
		mark.rotation.x=-PI/2
		facts.append(mark)
	# 后面两排零散学生，复用小学人物网格。中央前排过道仍留给教学互动。
	for i in 4:
		var r:=1+i/2
		var column: int=[0,3,1,4][i]
		var z:=MID+(column-2)*2.02
		classmates.append(_pupil(10+i,Vector3(-R+3.06+r*1.3,-.16,z-.34)))
	var desks:Array[Vector3]=[]
	for pupil in pupils+classmates: desks.append(Vector3(pupil.position.x-.51,0,pupil.position.z))
	s=Shaper.quick()
	Art.school_life(s,desks)
	_done(s,"墙上几何教具与课桌下书包")
	Art.paper_surface(self,Vector3(-4.785,2.05,-9.37),Vector2(.663,.985),Vector3(0,0,-PI/2),false)
	_word("认识几何图形",Vector3(-4.763,2.34,-9.37),.082,Color("425f58"),PI/2)
	_word("□　△　○",Vector3(-4.74,1.84,-9.37),.056,Color("425f58"),PI/2)
	for i in 3:
		_make_card(i,Vector3(-3.95+i*.27,1.056,-4.49))
	s=Shaper.quick()
	Art.page(s)
	page_fx=_done(s,"翻动的教材纸页")
	page_fx.hide()
	s=Shaper.quick()
	Art.correction_stroke(s)
	stroke_fx=_done(s,"纸面订正笔划")
	stroke_fx.hide()
	s=Shaper.quick()
	Art.chalk(s)
	chalk_fx=_done(s,"板书粉笔")
	chalk_fx.hide()
	s=Shaper.quick()
	Art.pen(s,Color("a3504c"))
	pen_fx=_done(s,"批改红笔")
	pen_fx.hide()
	task_light=_work_lamp(Vector3(-3.61,1.42,-6.30),2.0,.34,Color("ffe4af"))

func _pupil(i: int,at: Vector3) -> Node3D:
	var a := Actor.new()
	a.gear=false
	a.classmate({k=401+i*52,s="女" if i%2==0 else "男"})
	add_child(a)
	a.scale=Vector3.ONE*(.73+.012*(i%5))
	a.position=at
	a.sit(PI/2)
	return a

func _clinic() -> void:
	_furnish()
	var s:=Shaper.quick()
	Art.clinic(s)
	Art.hygiene_corner(s)
	_done(s,"护理墙边收纳与照明")
	Art.paper_surface(self,Vector3(2.757,2.11,-2.04),Vector2(.365,.855),Vector3(0,0,PI/2),false)
	sheet = _word("",Vector3(2.735,1.95,-6.15),.11,Color("30555c"),-PI/2)
	_word("体检记录",Vector3(-2.748,1.755,-4.72),.075,Color("38665f"),PI/2)
	record_summary=_word("未开始",Vector3(-2.72,1.53,-4.72),.058,Color("315452"),PI/2)
	_word("体检协助 · 记录核对",Vector3(2.745,2.15,-2.04),.080,Color("315452"),-PI/2)
	_word("比对仪表与记录卡",Vector3(2.744,2.00,-2.04),.058,Color("52665e"),-PI/2)
	for i in 3: _make_card(i,Vector3(2.713,1.28,-6.07+(i-1)*.49))
	# 复用体检室已有水盆和候诊椅，在椅旁放可操作的器材托盘。
	_spot("水盆",Vector3(-2.62,.78,-2),Vector3(.42,.38,.60),"清洁双手",0)
	var at := Vector3(-1.92,0,-3.5)
	patient=_person(false,"中学老师",38,606)
	patient.position = at+Vector3(-.66,.46-.83*patient.scale.y,0)
	patient.sit(-PI/2)
	# 推车两层、刹车轮、弯管脚和钢质边框，保持前一版托盘的主要占地。
	s=Shaper.quick()
	Art.trolley(s,at)
	_done(s,"护理器械台")
	s=Shaper.quick()
	Art.thermometer(s)
	var t := _done(s,"电子体温计")
	t.position = at+Vector3(-.11,.825,-.13)
	objects["体温计"]=t
	_spot("体温计",t.position+Vector3(0,-.03,0),Vector3(.18,.22,.25),"读取体温",1)
	var lcd:=_word("",Vector3(0,.048,-.009),.018,Color("234339"),0,t)
	lcd.rotation=Vector3(-PI/2,PI/2,0)
	facts.append(lcd)
	s=Shaper.quick()
	Art.signal_dot(s,Color("7cd9ac"))
	meter_led=_done(s,"体温计采集状态灯")
	meter_led.position=t.position+Vector3(.02,.048,-.075)
	meter_led.hide()
	s=Shaper.quick()
	Art.pressure(s)
	t=_done(s,"电子血压计与袖带")
	t.position=at+Vector3(.04,.825,.04)
	objects["血压计"]=t
	_spot("血压计",t.position+Vector3(0,-.03,0),Vector3(.32,.23,.26),"读取血压",2)
	lcd=_word("",Vector3(0,.132,-.016),.032,Color("234339"),0,t)
	lcd.rotation.x=-PI/2
	facts.append(lcd)
	s=Shaper.quick()
	Art.rolled_cuff(s)
	cuff_roll=_done(s,"收纳袖带")
	cuff_roll.position=t.position
	s=Shaper.quick()
	Art.arm_cuff(s)
	cuff_fx=_done(s,"游戏患者袖带")
	cuff_fx.hide()
	s=Shaper.quick()
	Art.hose(s)
	var hose_mesh:=s.mesh()
	for i in 3:
		var tube:=MeshInstance3D.new()
		tube.name="袖带软管%d"%i
		tube.mesh=hose_mesh
		add_child(tube)
		tube.hide()
		cuff_tubes.append(tube)
	_sheet_prop("体检记录",Vector3(-2.77,1.15,-4.72),Color("91a6a9"),"核对记录交给护士长",3)
	objects["体检记录"].rotation.z=-PI/2
	s=Shaper.quick()
	Art.stream(s)
	water_fx=_done(s,"清洁时的水流")
	water_fx.position=Vector3(-2.68,.98,-1.82)
	water_fx.hide()
	s=Shaper.quick()
	Art.pen(s,Color("426a76"))
	pen_fx=_done(s,"登记笔")
	pen_fx.hide()
	task_light=_work_lamp(Vector3(-2.52,2.36,-3.45),2.7,.42,Color("e8fff3"))

## 可拿取/核对的实体答案卡或记录卡，碰撞点固定；卡片模型独立动画。
func _make_card(i: int,at: Vector3) -> void:
	var s:=Shaper.quick()
	Art.answer_card(s,care)
	var card:=_done(s,("读数记录卡" if care else "课堂答案卡")+str(i+1))
	card.position=at
	if care: card.basis=Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)
	cards.append(card)
	card_home.append(card.transform)
	Art.paper_surface(card,Vector3(0,.018,0),Vector2(.302,.222) if care else Vector2(.182,.152),Vector3.ZERO,true)
	var label:=_word("",Vector3(0,.020,0),.041 if care else .055,Color("3b534b"),0,card)
	label.rotation.x=-PI/2
	if not care: label.rotation.y=PI/2
	card_labels.append(label)
	var mark:=_word("✓",Vector3(.123 if care else .071,.021,-.073 if care else -.053),.047,Color("287d54"),0,card)
	mark.rotation.x=-PI/2
	mark.hide()
	card_marks.append(mark)
	if care: _spot("核对记录卡%d"%i,at+Vector3(-.028,-.12,0),Vector3(.24,.24,.36),"核对这张记录卡",4+i)
	else: _spot("课堂答案卡%d"%i,at,Vector3(.235,.22,.20),"选这张答案卡",5+i)

func _work_lamp(at: Vector3,reach: float,power: float,c: Color) -> OmniLight3D:
	var l:=_lamp(at,reach,power)
	l.light_color=c
	l.light_specular=.25
	l.shadow_enabled=false
	l.distance_fade_begin=17
	l.distance_fade_length=6
	if care: l.light_cull_mask=1<<13
	return l

func _sheet_prop(key: String,at: Vector3,tint: Color,words: String,code: int) -> void:
	var s:=Shaper.quick()
	Art.notebook(s,tint,key)
	objects[key]=_done(s,key)
	objects[key].position=at
	_spot(key,at,Vector3(.39,.24,.48),words,code)

func _spot(key: String,at: Vector3,size: Vector3,words: String,code: int) -> void:
	var spot := Spot.make(self,at,size,words,_use.bind(code))
	pieces[code]=spot
	spot.set_meta("mid",Vector3.UP*size.y/2)
	spot.words = func() -> String:
		if not post.piece: return "（先向%s领活）"%boss
		if code>=post.piece.card_base() and code<post.piece.card_base()+3:
			return words+" · "+post.piece.options[code-post.piece.card_base()].replace("\n","  ")
		return words

func _use(code: int) -> void:
	if not post.piece: return post.say("先找%s领活"%boss)
	post.piece.use(code)

func _enable(on: bool) -> void:
	_active_room = on
	visible = on
	locker_spot.collision_layer = 2 if on else 0
	chief.actor.get_meta("spot").collision_layer=2 if on else 0
	for s in pieces.values(): s.collision_layer = 2 if on and not (not care and post.piece and post.piece.get("special")==true) else 0
	if selected_card>=0 and has_card(): pieces[(4 if care else 5)+selected_card].collision_layer=0
	if care:
		patient.visible = on and post.piece!=null

func geared(_on: bool) -> void: pass
func trial(): return _new_work(0) if boss_in() else null
func next_piece():
	if not boss_in():return null
	if not care and teacher_desk:
		var management=teacher_desk.choose_work()
		if management:return management
	return _new_work(post.row().done)

func _new_work(sequence: int):
	var w := Work.new()
	w.configure(care,posmod(post.today()+sequence,6))
	return w

func start_piece(w) -> void:
	if daily_handoff: daily_handoff.suspend()
	selected_card=-1
	for i in cards.size():
		card_labels[i].text=w.options[i]
		card_marks[i].hide()
		cards[i].transform=card_home[i]
	if care:
		patient.show()
		facts[0].text="— °C"
		facts[1].text="— / —"
		_record_values(w)
	else:
		if board: board.text="课前准备"
		for i in 3:
			facts[i].text=""
			pupils[i].sit(PI/2)
	sheet.text=w.step()

func restore_piece() -> void:
	_held=null
	_return_card(false)
	clear_feedback()
	selected_card=-1
	for i in cards.size():
		card_labels[i].text=""
		card_marks[i].hide()
		cards[i].transform=card_home[i]
	if board: board.text=board_original
	for f in facts: f.text=""
	for a in pupils+classmates: a.sit(PI/2)
	if care:
		patient.hide()
		record_summary.text="未开始"
	if sheet: sheet.text="找%s试工 · 更衣后上岗"%boss

func show_result(w,code: int) -> void:
	if w.choosing_card():
		selected_card=code-w.card_base()
		card_marks[selected_card].show()
		_take_card()
		if care: _record_values(w)
		elif board: board.text=w.lesson[0]+"\n"+w.lesson[1]+" "+w.lesson[2]
		return
	if care:
		if code==1: facts[0].text="%0.1f °C"%w.temperature
		if code==2: facts[1].text="%d / %d"%[w.pressure.x,w.pressure.y]
		_record_values(w)
	else:
		if code==0 and w.index==0 and board:
			board.text="教案 · "+str(w.lesson[0])+"\n目标："+str(w.lesson[1])+"；组织学生各自作答"
		if code==1:
			if board: board.text=w.lesson[0]+"\n"+w.lesson[1]
			# 正式授课结束：三位实际学生给出本题的练习本答案。
			for i in 3:
				facts[i].text=str(w.answers[i])
				pupils[i].sit(PI/2,.03,1)
				pupils[i].reach(1,Vector3(.18,1.08,-.38))
			w.lecture_response=true
		if code>=2 and code<=4:
			if w.index==2:
				facts[code-2].text=str(w.answers[code-2])+" !"
			elif w.index==4:
				facts[code-2].text=str(w.lesson[2])+" ✓"
				pupils[code-2].sit(PI/2)

## 复用世界现有持物系统。卡片拿离实际卡架、走回学生桌或记录夹；不会改动自由走动和工资。
func has_card() -> bool:
	return is_instance_valid(card_carry) and is_instance_valid(card_carry.thing) and player.spare==card_carry

func _take_card() -> void:
	if selected_card<0 or not is_instance_valid(card_carry): return
	pieces[(4 if care else 5)+selected_card].collision_layer=0
	card_carry.take(cards[selected_card],func(): return "手中已核对的卡片 · E退回卡架重选",func(): _return_card(true),func(): _return_card(true),player.stride)

func _return_card(retry: bool) -> void:
	if selected_card<0: return
	var i:=selected_card
	selected_card=-1
	if is_instance_valid(card_carry) and is_instance_valid(card_carry.thing):
		if player.spare==card_carry:
			var speed:float=player.stride
			card_carry.free_hands()
			player.stride=speed # 小纸卡不改变其他场景已有的步速倍率。
		else: card_carry.thing=null  # 不碰其他系统可能持有的物件。
	cards[i].transform=card_home[i]
	card_marks[i].hide()
	pieces[(4 if care else 5)+i].collision_layer=2 if _active_room else 0
	if not retry or not post.piece: return
	# 空处 E 或搭车/飞行提前放手时只退回本份任务的选卡阶段，无工资或惩罚。
	var w=post.piece
	w.index=4 if care else 3
	w.code=-1
	w.elapsed=0.0
	_held=null
	clear_feedback()
	if care: _record_values(w)
	elif board:
		board.text=w.lesson[0]+"\n"+w.lesson[1]
		facts[w.wrong].text=str(w.answers[w.wrong])+" !"
	sheet.text=w.step()
	post.say("卡片退回架上了，可以重新核对")

# 设备本身保留真实比例的小型 LCD，墙上记录夹同步显示可站着核对的副本。
func _record_values(w) -> void:
	if record_summary:
		var state: String="已选一致" if selected_card>=0 else "待核对卡片" if w.index>=3 else "虚拟读数"
		record_summary.text="温度 "+facts[0].text+"\n压力 "+facts[1].text+"\n"+state

## 只更新手边实体和演员姿态，不改物理目标位置、不接管玩家镜头。
func progress_feedback(w,code: int,f: float) -> void:
	feedback_running=true
	feedback_kind=code
	if w.choosing_card():
		var i:int=code-w.card_base()
		# 抽动的是玩家目光下的卡片本身，固定互动体仍在原位。
		var offset:=Vector3.LEFT if care else Vector3.UP
		cards[i].transform=card_home[i].translated(offset*.026*sin(f*PI))
		return
	if care:
		if code==0:
			water_fx.show()
			water_fx.scale.y=.85+.12*sin(f*TAU*3)
		elif code==1:
			meter_led.show()
			meter_led.scale=Vector3.ONE*(.80+.20*absf(sin(f*TAU*3)))
			var reading: String="···" if f<.5 else "— °C"
			if facts[0].text!=reading: facts[0].text=reading
		elif code==2:
			if facts[1].text!="·· / ··": facts[1].text="·· / ··"
			pressure_amount=f
			_cuff_pose(f)
		elif code==3:
			pen_fx.show()
			pen_fx.position=Vector3(-2.715,1.2+f*.12,-4.64)
			pen_fx.rotation=Vector3(0,.5,-PI/2)
	else:
		if code==1:
			chalk_fx.show()
			# 老师指引：学生逐个举手、在实际课桌练习册落下答案，而非预先伪造作业。
			for i in 3:
				var threshold:=.38+float(i)*.18
				if f>=threshold:
					pupils[i].sit(PI/2,.035,1)
					facts[i].text=str(w.answers[i])
				else:
					pupils[i].sit(PI/2,.03)
					facts[i].text="待作答"
			chalk_fx.position=Vector3(-R+.27,1.80+.15*sin(f*TAU),MID+.74-f*1.5)
			if board:
				var words: String=String(w.lesson[0]).substr(0,maxi(1,ceili(String(w.lesson[0]).length()*f)))
				if board.text!=words: board.text=words
		elif code==0 or code>=2:
			var obj:Node3D=objects["备课册" if code==0 else "作业%d"%(code-2)]
			pen_fx.show()
			pen_fx.position=obj.position+Vector3(-.07+.13*f,.058,.055-.08*f)
			pen_fx.rotation=Vector3(.42,PI/2,0)
			if code==0 and w.index==0 and f<.45:
				page_fx.show()
				page_fx.position=obj.position+Vector3(0,.039,0)
				page_fx.rotation.z=sin(f/.45*PI)*1.35
			elif page_fx: page_fx.hide()
			if w.index==4 and code>=2:
				stroke_fx.show()
				stroke_fx.position=obj.position+Vector3(-.079,.034,.039)
				stroke_fx.scale=Vector3(maxf(.05,f),1,maxf(.05,f))

# 袖带与三段软管都是真实网格。使用角色现成上臂骨架，不用医疗步骤动画锁玩家。
func _cuff_pose(f: float) -> void:
	if not care or not is_instance_valid(patient) or patient.arms.is_empty(): return
	cuff_roll.hide()
	cuff_fx.show()
	var arm:MeshInstance3D=patient.arms[0]
	var size:float=patient.scale.y
	var pulse:=1.0+.022*sin(f*TAU*2.0)
	var axis:=arm.global_basis.orthonormalized().scaled_local(Vector3(size*pulse,size,size*pulse))
	cuff_fx.global_transform=Transform3D(axis,arm.global_position)
	var from:Vector3=objects["血压计"].to_global(Vector3(.13,.045,.060))
	var to:Vector3=cuff_fx.to_global(Vector3(.094,.028,0))
	var points: Array[Vector3]=[from,from.lerp(to,.30)-Vector3.UP*.055,from.lerp(to,.68)-Vector3.UP*.083,to]
	for i in cuff_tubes.size():
		var tube:MeshInstance3D=cuff_tubes[i]
		var d:=points[i+1]-points[i]
		if d.length()<.001: continue
		tube.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,d.normalized())).scaled_local(Vector3(1,d.length(),1)),(points[i+1]+points[i])*.5)
		tube.show()

func stop_feedback(_w,code: int,interrupted: bool) -> void:
	clear_feedback()
	if interrupted:
		if care and code==1: facts[0].text="— °C"
		elif care and code==2: facts[1].text="— / —"
		elif not care and code==1:
			if board:board.text="课前准备"
			for i in 3:
				facts[i].text=""
				pupils[i].sit(PI/2)
			_w.lecture_response=false

func clear_feedback() -> void:
	feedback_running=false
	feedback_kind=-1
	pressure_amount=0.0
	for m in [chalk_fx,pen_fx,water_fx,page_fx,stroke_fx,cuff_fx,meter_led]+cuff_tubes:
		if is_instance_valid(m): m.hide()
	if is_instance_valid(cuff_roll): cuff_roll.show()
	for i in cards.size():
		if selected_card==i and has_card(): continue
		cards[i].transform=card_home[i]

func count_teacher_lesson(w)->void:
	# 经典六步真正登记完成后才记录成长；日常NPC自动课或中途退出不调用。
	if care or not w.lecture_response or w.index!=w.step_count()-1 or not post.piece==w:return
	var day:int=post.today()
	if TeacherBook.record(post.row(true),"lesson",day,str(w.lesson[0]).substr(0,80)):
		var token:=String(name)+":class-session"
		for event in ["备课","授课","批改"]:Progress.mark(player.life,"教师",event,day,token)
	if teacher_desk:teacher_desk.refresh()

func _pose_people(dt: float,here: Vector3) -> void:
	_pose_t+=dt
	# 同一工作角近距离更细，隔壁走廊和远处不频繁重算人物骨架。
	var interval:=.10 if here.length()<10.0 else .28
	if _pose_t<interval: return
	_pose_t=0.0
	var t:=Time.get_ticks_msec()*.001
	var piece=post.piece
	var helper:=-1
	if not care and not piece and teacher_desk:
		var classes:=TeacherBook.data(post.row())
		if classes.attendance_day==post.today():helper=int(classes.helper)
	for i in pupils.size()+classmates.size():
		var a:Node3D=pupils[i] if i<pupils.size() else classmates[i-pupils.size()]
		if not a.visible: continue
		var raise:=1 if piece and i<pupils.size() and i==piece.wrong and piece.index in [2,4] else -1
		if not care and piece and piece.get("special")==true and teacher_desk and teacher_desk.current=="班级管理" and i in teacher_desk._checked:raise=1
		elif not care and piece and piece.get("special")!=true and piece.index==1 and feedback_running and i<pupils.size() and piece.elapsed>float(i)*.4+.35:raise=1
		if not piece and daily_handoff and daily_handoff.should_raise(i): raise=1
		elif not care and not piece and i==helper:raise=1
		var lean:=.035+.055*maxf(0,sin(t*.9+i*1.7))
		a.sit(PI/2,lean,raise)
		if not piece and daily_handoff and daily_handoff.should_receive(i): a.reach(1,Vector3(.15,.97,-.46))
		elif raise<0 and sin(t*1.7+i*2.1)>.4: a.reach(1,Vector3(.15,.97,-.46+.025*sin(t*4+i)))
	if care and patient.visible:
		patient.sit(-PI/2,.025+.015*sin(t*1.8))
		if feedback_running and feedback_kind in [1,2]: patient.reach(0,Vector3(-.20,.96,-.38))
		if feedback_running and feedback_kind==2: _cuff_pose(pressure_amount)

func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var on := world.in_city and absf(here.y)<3.3 and here.length()<20.0
	if care: on = on and get_parent().is_visible_in_tree()
	if on and not locker_spot: _build()
	if on!=_active_room: _enable(on)
	# 离开这间教室/诊室后可以到别处探索；正在试工或上班的件数、欠薪照旧留在账本。
	if not world.in_city or here.length()>23.0 or absf(here.y)>4.5:
		if post.duty: post.leave("你走远了，工服交回值班老师，工钱还在账上")
		elif post.trying and post.piece: post._abandon()
	_check -= dt
	if _check<=0:
		_check = 1.0
		post.remind()
	if daily_handoff: daily_handoff.update(dt,on)
	if teacher_desk:teacher_desk.update(dt)
	if not on: return
	if selected_card>=0 and not has_card(): _return_card(true)
	_tick_chief(dt)
	if not boss_in() and post.trying and post.piece: post._abandon()
	for a in pupils+classmates: a.visible=boss_in()
	if care: patient.visible=post.piece!=null
	if task_light:
		task_light.visible=boss_in() and _active_room
		# 日间/傍晚略有层次差异，医院仍使用专有照明层，没有新增实时阴影。
		var hour:float=world.day_night.hour
		var dim:=1.0-smoothstep(7.5,10.0,hour)*(1.0-smoothstep(15.0,17.5,hour))
		var goal:=lerpf(.25,.40,dim) if not care else lerpf(.35,.48,dim)
		task_light.light_energy=lerpf(task_light.light_energy,goal,clampf(dt*2.0,0,1))
	_pose_people(dt,here)
