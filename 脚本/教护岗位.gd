extends "res://脚本/单位.gd"
## P2/Q1 样板：复用星河小学真实教室、附属医院体检室。
## 专业岗先做有老师/医护监督的助理，不冒充独立执业。用同一份岗位账。
const Work := preload("res://脚本/教护活计.gd")
const Art := preload("res://脚本/教护陈设.gd")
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
var feedback_running := false
var feedback_kind := -1
var _pose_t := 0.0
var pieces := {}
var objects := {}
var locker_spot: StaticBody3D
var _check := 0.0
var _active_room := false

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
	_changed()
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
	_done(s,"护理墙边收纳与照明")
	sheet = _word("",Vector3(2.735,1.95,-6.15),.11,Color("30555c"),-PI/2)
	_word("体检记录",Vector3(-2.748,1.755,-4.72),.075,Color("38665f"),PI/2)
	record_summary=_word("未开始",Vector3(-2.72,1.53,-4.72),.058,Color("315452"),PI/2)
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
	Art.pressure(s)
	t=_done(s,"电子血压计与袖带")
	t.position=at+Vector3(.04,.825,.04)
	objects["血压计"]=t
	_spot("血压计",t.position+Vector3(0,-.03,0),Vector3(.32,.23,.26),"读取血压",2)
	lcd=_word("",Vector3(0,.132,-.016),.032,Color("234339"),0,t)
	lcd.rotation.x=-PI/2
	facts.append(lcd)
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
	spot.words = func() -> String: return words if post.piece else "（先向%s领活）"%boss

func _use(code: int) -> void:
	if not post.piece: return post.say("先找%s领活"%boss)
	post.piece.use(code)

func _enable(on: bool) -> void:
	_active_room = on
	visible = on
	locker_spot.collision_layer = 2 if on else 0
	chief.actor.get_meta("spot").collision_layer=2 if on else 0
	for s in pieces.values(): s.collision_layer = 2 if on else 0
	if care:
		patient.visible = on and post.piece!=null

func geared(_on: bool) -> void: pass
func trial(): return _new_work(0) if boss_in() else null
func next_piece(): return _new_work(post.row().done) if boss_in() else null

func _new_work(sequence: int):
	var w := Work.new()
	w.configure(care,posmod(post.today()+sequence,6))
	return w

func start_piece(w) -> void:
	if care:
		patient.show()
		facts[0].text = "— °C"
		facts[1].text = "— / —"
		_record_values()
	else:
		if board: board.text = "课前准备"
		for i in 3:
			facts[i].text = str(w.answers[i])
			pupils[i].sit(PI/2,0,1 if i==w.wrong else -1)
	sheet.text = w.step()

func restore_piece() -> void:
	_held=null
	clear_feedback()
	if board: board.text=board_original
	for f in facts: f.text=""
	for a in pupils+classmates: a.sit(PI/2)
	if care:
		patient.hide()
		record_summary.text="未开始"
	if sheet: sheet.text="找%s试工 · 更衣后上岗"%boss

func show_result(w,code: int) -> void:
	if care:
		if code==1: facts[0].text="%0.1f °C"%w.temperature
		if code==2: facts[1].text="%d / %d"%[w.pressure.x,w.pressure.y]
		_record_values()
	else:
		if code==1 and board: board.text=w.lesson[0]+"\n"+w.lesson[1]+" "+w.lesson[2]
		if code>=2:
			facts[code-2].text=str(w.lesson[2])+" ✓"
			pupils[code-2].sit(PI/2)

# 设备本身保留小型真实 LCD，墙上记录夹同时显示可站着阅读的副本。
func _record_values() -> void:
	if record_summary: record_summary.text="温度 "+facts[0].text+"\n压力 "+facts[1].text

## 只更新手边实体和演员姿态，不改物理目标位置、不接管玩家镜头。
func progress_feedback(w,code: int,f: float) -> void:
	feedback_running=true
	feedback_kind=code
	if care:
		if code==0:
			water_fx.show()
			water_fx.scale.y=.85+.12*sin(f*TAU*3)
		elif code==1:
			facts[0].text="···" if f<.5 else "— °C"
		elif code==2:
			facts[1].text="·· / ··"
		elif code==3:
			pen_fx.show()
			pen_fx.position=Vector3(-2.715,1.2+f*.12,-4.64)
			pen_fx.rotation=Vector3(0,.5,-PI/2)
	else:
		if code==1:
			chalk_fx.show()
			chalk_fx.position=Vector3(-R+.27,1.80+.15*sin(f*TAU),MID+.74-f*1.5)
			if board: board.text=String(w.lesson[0]).substr(0,maxi(1,ceili(String(w.lesson[0]).length()*f)))
		elif code==0 or code>=2:
			var obj:Node3D=objects["备课册" if code==0 else "作业%d"%(code-2)]
			pen_fx.show()
			pen_fx.position=obj.position+Vector3(-.07+.13*f,.058,.055-.08*f)
			pen_fx.rotation=Vector3(.42,PI/2,0)

func stop_feedback(_w,code: int,interrupted: bool) -> void:
	clear_feedback()
	if interrupted:
		if care and code==1: facts[0].text="— °C"
		elif care and code==2: facts[1].text="— / —"
		elif not care and code==1 and board: board.text="课前准备"

func clear_feedback() -> void:
	feedback_running=false
	feedback_kind=-1
	for m in [chalk_fx,pen_fx,water_fx]:
		if is_instance_valid(m): m.hide()

func _pose_people(dt: float) -> void:
	_pose_t+=dt
	if _pose_t<.10: return
	_pose_t=0.0
	var t:=Time.get_ticks_msec()*.001
	var piece=post.piece
	for i in pupils.size()+classmates.size():
		var a:Node3D=pupils[i] if i<pupils.size() else classmates[i-pupils.size()]
		if not a.visible: continue
		var raise:=1 if piece and i<pupils.size() and i==piece.wrong and piece.index==2 else -1
		var lean:=.035+.055*maxf(0,sin(t*.9+i*1.7))
		a.sit(PI/2,lean,raise)
		if raise<0 and sin(t*1.7+i*2.1)>.4: a.reach(1,Vector3(.15,.97,-.46+.025*sin(t*4+i)))
	if care and patient.visible:
		patient.sit(-PI/2,.025+.015*sin(t*1.8))
		if feedback_running and feedback_kind in [1,2]: patient.reach(0,Vector3(-.20,.96,-.38))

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
	if not on: return
	_tick_chief(dt)
	if not boss_in() and post.trying and post.piece: post._abandon()
	for a in pupils+classmates: a.visible=boss_in()
	if care: patient.visible=post.piece!=null
	if task_light: task_light.visible=boss_in() and _active_room
	_pose_people(dt)
