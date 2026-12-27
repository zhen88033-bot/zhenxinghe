extends "res://脚本/单位.gd"
## P2/Q1 样板：复用星河小学真实教室、附属医院体检室。
## 专业岗先做有老师/医护监督的助理，不冒充独立执业。用同一份岗位账。
const Work := preload("res://脚本/教护活计.gd")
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
var pupils: Array[Node3D] = []
var patient: Node3D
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
	var c := Color("5e847c") if care else Color("a68f70")
	var x := 2.54 if care else 4.6
	var z := -8.92 if care else -1.95
	s.solid_box(x-.19,0,z-.32,x+.19,1.58,z+.32,Shaper.PAINT,c)
	for y: float in [.04,.8]:
		s.box(x-.205,y,z-.30,x-.19,y+.72,z+.30,Shaper.METAL,c.lightened(.15))
		s.box(x-.23,y+.34,z-.06,x-.205,y+.39,z+.06,Shaper.CHROME,STEEL)
	_done(s,"助理工服柜")
	_word("工服",Vector3(x-.22,1.43,z),.11,Color.WHITE,-PI/2)
	locker_spot=Spot.make(self,Vector3(x-.25,0,z),Vector3(.26,1.58,.61),"",post.locker)
	locker_spot.words=post.locker_words
	var a := Vector3(1.47,0,-8.94) if care else Vector3(-4.18,0,-8.84)
	s=Shaper.quick()
	s.at(a.x,0,a.z)
	s.solid_box(-.24,.39,-.24,.24,.44,.24,Shaper.WOOD,Color("ba9b76"))
	for xx: float in [-.2,.2]: for zz: float in [-.2,.2]:
		s.box(xx-.023,0,zz-.023,xx+.023,.4,zz+.023,Shaper.METAL,STEEL)
	s.pop()
	_done(s,"值班坐凳")
	_chief(_person(true,"护理助理" if care else "教学助理",41,20261227),a,PI)
	var sign_at := Vector3(-1.72,1.6,-.86) if care else Vector3(-.5,1.6,.16)
	_red_paper(Transform3D(Basis.from_scale(Vector3(.74,.74,.74)),sign_at),"招"+post.job,"每天底薪45另计件\n试工找%s"%boss)
	# 牌挂在壁上，室内朝 +Z 看得到。
	_word(boss, a+Vector3(0,1.53,0),.12,Color("d4b962"))

func _classroom() -> void:
	_furnish()
	if board: board_original = board.text
	sheet = _word("",Vector3(-R+.26,2.52,MID),.13,WHITE,PI/2)
	# 备课册放在现成讲台上，板书直接写在原黑板上。
	_sheet_prop("备课册",Vector3(-R+1.32,1.06,MID+.35),Color("59789b"),"备课/登记",0)
	_spot("黑板",Vector3(-R+.22,1.05,MID),Vector3(.28,1.35,2.6),"写板书",1)
	for i in 3:
		var z := MID+(i-1)*2.02
		var a := Actor.new()
		a.gear = false
		a.classmate({k=401+i*52,s="女" if i%2==0 else "男"})
		add_child(a)
		a.scale = Vector3.ONE*.76
		a.position=Vector3(-R+3.06,-.16,z+.34)
		a.sit(PI/2)
		pupils.append(a)
		var at:=Vector3(-R+2.55,.784,z-.27)
		var key := "作业%d"%i
		_sheet_prop(key,at,Color("e3c891"),"批改作业",2+i)
		var mark := _word("",at+Vector3(.02,.055,.07),.10,Color("a53537"),PI/2)
		mark.rotation.x=-PI/2
		facts.append(mark)

func _clinic() -> void:
	_furnish()
	sheet = _word("",Vector3(1.78,1.90,-6.00),.12,Color("30555c"),-PI/2)
	# 复用体检室已有水盆和候诊椅，在椅旁放可操作的器材托盘。
	_spot("水盆",Vector3(-2.62,.78,-2),Vector3(.42,.38,.60),"清洁双手",0)
	var at := Vector3(-1.92,0,-3.5)
	patient=_person(false,"中学老师",38,606)
	patient.position = at+Vector3(-.66,.46-.83*patient.scale.y,0)
	patient.sit(-PI/2)
	# 占的是原陪诊椅正前方的空位，保留原诊室收费和检查互动。
	var s := Shaper.quick()
	s.at(at.x,0,at.z)
	s.solid_box(-.24,.78,-.24,.24,.82,.24,Shaper.GLOSS,Color("ebeee9"))
	for k: float in [-.18,.18]: for j: float in [-.18,.18]:
		s.box(k-.012,0,j-.012,k+.012,.78,j+.012,Shaper.CHROME,STEEL)
	s.pop()
	_done(s,"护理器械台")
	# 体温计、袖带、记录本都能在现有空间走过去操作；没有药物或独立处置。
	s = Shaper.quick()
	s.box(-.03,0,-.12,.03,.034,.12,Shaper.GLOSS,Color("e5eaeb"))
	s.box(-.023,.034,-.045,.023,.038,.05,Shaper.PLAIN,Color("384e4a"))
	var t := _done(s,"电子体温计")
	t.position = at+Vector3(-.11,.825,-.13)
	objects["体温计"]=t
	_spot("体温计",t.position+Vector3(0,-.03,0),Vector3(.18,.22,.25),"读取体温",1)
	s = Shaper.quick()
	s.box(-.12,0,-.09,.12,.13,.09,Shaper.GLOSS,Color("e2e7e3"))
	s.box(-.09,.13,-.065,.09,.134,.025,Shaper.PLAIN,Color("314b45"))
	s.tube(Vector3(.08,.07,.09),Vector3(.24,.02,.14),.014,.014,8,Shaper.PLAIN,DARK)
	s.tube(Vector3(.21,.065,.13),Vector3(.33,.065,.13),.055,.055,14,Shaper.CLOTH,Color("536c8c"),false)
	t = _done(s,"电子血压计与袖带")
	t.position = at+Vector3(.04,.825,.04)
	objects["血压计"]=t
	_spot("血压计",t.position+Vector3(0,-.03,0),Vector3(.32,.23,.26),"读取血压",2)
	_sheet_prop("体检记录",Vector3(-2.77,1.15,-4.72),Color("91a6a9"),"核对记录交给护士长",3)
	objects["体检记录"].rotation.z=-PI/2
	facts.append(_word("",at+Vector3(-.10,.98,-.06),.095,Color("233f47")))
	facts.append(_word("",at+Vector3(.10,1.13,.10),.10,Color("233f47")))

func _sheet_prop(key: String,at: Vector3,tint: Color,words: String,code: int) -> void:
	var s := Shaper.quick()
	s.box(-.115,0,-.15,.115,.025,.15,Shaper.PLAIN,tint)
	s.box(-.097,.025,-.13,.098,.029,.13,Shaper.PLAIN,Color("f7f5e9"))
	for i in 4: s.box(-.075,.029,-.08+.045*i,.074,.030,-.078+.045*i,Shaper.PLAIN,Color("97a5a4"))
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
	else:
		if board: board.text = "课前准备"
		for i in 3:
			facts[i].text = str(w.answers[i])
			pupils[i].sit(PI/2,0,1 if i==w.wrong else -1)
		sheet.text=w.step()
	sheet.text = w.step()

func restore_piece() -> void:
	_held=null
	if board: board.text=board_original
	for f in facts: f.text=""
	for a in pupils: a.sit(PI/2)
	if care: patient.hide()
	if sheet: sheet.text="找%s试工 · 更衣后上岗"%boss

func show_result(w,code: int) -> void:
	if care:
		if code==1: facts[0].text="%0.1f °C"%w.temperature
		if code==2: facts[1].text="%d / %d"%[w.pressure.x,w.pressure.y]
	else:
		if code==1 and board: board.text=w.lesson[0]+"\n"+w.lesson[1]+" "+w.lesson[2]
		if code>=2:
			facts[code-2].text=str(w.lesson[2])+" ✓"
			pupils[code-2].sit(PI/2)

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
	for a in pupils: a.visible=boss_in()
	if care: patient.visible=post.piece!=null
