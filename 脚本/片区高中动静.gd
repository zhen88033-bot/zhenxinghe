extends "res://脚本/初中动静.gd"
## 各片高中会动的、能玩的。初中那一套（升旗、灯、打铃、跑步打球）之外：
## 食堂到点开饭，窗口打一份、端着找座、一口一口吃，吃完把盘子送回收台；
## 高一（4）班有老师上课，能坐下听，也能走上讲台选黑板上那道题的答案；晚上同学在教室里自习。
## 钟楼的表和高考倒计时牌照着世界里的日子走。什么时候都能起身走人，端着的盘子可以随手放桌上。
const Seats := preload("res://脚本/食堂座.gd")
const Actor := preload("res://脚本/旅人.gd")
const MEALS := [[6.5,8.0,"早饭"],[11.4,13.2,"午饭"],[17.2,19.0,"晚饭"]]
const PRICE := 8
const BITES := 5
const ROOM := Vector3(-8.5,0.095,-47.3)   ## 高一（4）班，原点在走廊墙中点
const MID := -5.35
const EXAM := [6,7]                       ## 高考是六月七号
## [科目, 板书, 题, 对的, 错的, 错的]
const BANK := [
	["语文","《劝学》 · 荀子","青，取之于蓝，下一句是？","而青于蓝","而胜于水","而寒于水"],
	["数学","等差数列 · 首项 3，公差 4","第 10 项是多少？","39","43","40"],
	["英语","虚拟语气 · 与现在事实相反","If I ___ you, I would go.","were","am","will be"],
	["物理","牛顿第二定律 · F = ma","2 kg 的物体受合力 10 N，加速度是？","5 m/s²","20 m/s²","8 m/s²"],
	["化学","物质的量 · n = m / M","36 g 水是多少摩尔？","2 mol","18 mol","0.5 mol"],
	["生物","细胞器各管一摊","有氧呼吸主要在哪里进行？","线粒体","核糖体","高尔基体"],
	["历史","秦 · 天下归一","秦统一后推行的地方制度是？","郡县制","分封制","行省制"],
	["地理","地球公转 · 黄赤交角","北半球夏至日，太阳直射哪里？","北回归线","赤道","南回归线"],
	["数学","导数 · 切线的斜率","y = x³ 在 x = 2 处的导数是？","12","8","6"],
	["语文","《赤壁赋》 · 苏轼","寄蜉蝣于天地，下一句是？","渺沧海之一粟","哀吾生之须臾","羡长江之无穷"],
	["物理","自由落体 · g 取 10 m/s²","从静止落下 3 秒，速度多大？","30 m/s","45 m/s","15 m/s"],
	["政治","价值规律","商品的价值量由什么决定？","社会必要劳动时间","个别劳动时间","供求关系"]]
var seats := Seats.new()
var hall: Transform3D
var cooks := []
var diners := []         ## 吃饭的同学 {node, seat}
var mates := []          ## 高一（4）班的同学
var teacher: Actor
var tray := {}           ## 你那一份：{node, food, spot, held, left}
var question := {}
var _asked := 0
var _hands := []
var _dishes := []        # 食堂的座位：[坐的地方, 脸朝哪]
var _desks := []
var _board: Label3D
var _choices := []
var _answers := []
var _lesson := false

func setup(owner_school: Node3D, in_city: City, given: Dictionary) -> void:
	super(owner_school,in_city,given)
	hall = spec.hall
	seats.name = "座位"
	seats.city = city
	add_child(seats)
	_clock_hands()
	_canteen()
	_classroom()

# ───────── 钟楼 ─────────
func _clock_hands() -> void:
	for i in 4:
		var face := Node3D.new()
		add_child(face)
		face.position = spec.tower
		face.rotation.y = i*PI/2
		for j in 2:
			var s := Shaper.new()
			s.box(-0.08,-0.2,3.17+j*0.05,0.08,1.1+j*0.55,3.2+j*0.05,Shaper.PLAIN,Color("23292d"))
			var hand := s.build("时针" if j==0 else "分针")
			face.add_child(hand)
			_hands.append(hand)

func _process(dt: float) -> void:
	super(dt)
	if not city or not city.travel or not city.travel.in_city: return
	var hour: float = city.travel.day_night.hour
	for i in _hands.size(): _hands[i].rotation.z = -TAU*hour/(12 if i%2==0 else 1)
	for i in cooks.size():
		var wave := sin(_clock*2.1+i*1.7)
		var q: Dictionary = cooks[i]
		q.limbs[2].rotation.x = 0.95+0.28*wave
		q.limbs[2].get_child(0).rotation.x = 0.75-0.3*wave
		q.limbs[0].rotation.x = 0.7
		q.limbs[0].get_child(0).rotation.x = 0.9
	for i in diners.size():   # 一低头扒一口
		var beat := fposmod(_clock*0.45+i*0.37,1.0)
		var a: Actor = diners[i].node
		a.reach(1,Vector3(0.12,1.0+0.33*sin(beat*PI)**2,-0.38))
	if teacher:
		teacher.pose(-PI/2+0.3*sin(_clock*0.4),0,0,false,false)
		teacher.reach(1,Vector3(0.28+0.06*sin(_clock*1.7),1.3+0.08*sin(_clock*2.3),-0.4))
	if tray and tray.held: _carry()

# ───────── 食堂 ─────────
static func meal(hour: float) -> String:
	for q in MEALS: if hour>=q[0] and hour<q[1]: return q[2]
	return ""

func _canteen() -> void:
	for i in 5:
		var spot := Spot.make(self,hall*Vector3(-14.2+i*7.1,0.75,-18.45),Vector3(0.7,1.1,5.0),"",_serve.bind(i))
		spot.words = _window_words.bind(i)
	for x in school.TABLES:
		for z in school.ROWS:
			for a in [-0.6,0.6]:
				for side in [-1,1]:
					var at: Vector3 = hall*Vector3(x+a,0.51,z+side*0.72)
					var face: Vector3 = hall.basis*Vector3(0,0,-side)
					seats.place(at,face,-face*0.62,"坐下")
					_dishes.append([at,face])
	var back := Spot.make(self,hall*Vector3(17.2,0.7,-4.2),Vector3(2.8,0.9,1.2),"",_return)
	back.words = func() -> String: return "把餐盘放回收台" if tray and tray.held else "餐盘回收台"

func _window_words(i: int) -> String:
	if tray and tray.held: return "手里已经端着一份了"
	var now := meal(city.travel.day_night.hour)
	if now=="": return "%s窗口　还没到饭点" % school.DISHES[i]
	return "打一份%s%s" % [school.DISHES[i],"　¥%d" % PRICE if _pays() else ""]

func _pays() -> bool: return city.travel.player.life!=null and city.travel.player.life.data.enabled

func _serve(i: int) -> void:
	var player := city.travel.player
	if player.held or player.riding or player.flying or player.baby: return
	if tray and tray.held: return
	if meal(city.travel.day_night.hour)=="":
		city.travel.notice.emit("还没开饭。早 6:30、午 11:24、晚 17:12")
		return
	if _pays():
		if player.life.data.cash<PRICE:
			city.travel.notice.emit("现金不足，一份饭 ¥%d" % PRICE)
			return
		player.life.data.cash -= PRICE
	_drop()
	tray = {held = true, left = BITES, dish = school.DISHES[i], food = [], node = Node3D.new()}
	tray.node.name = "餐盘"
	add_child(tray.node)
	var plate := Shaper.new()
	plate.box(-0.21,0,-0.15,0.21,0.012,0.15,Shaper.SATIN_STEEL,Color("b9c0c4"))
	for q in [[-0.21,-0.15,0.21,-0.14],[-0.21,0.14,0.21,0.15],[-0.21,-0.14,-0.2,0.14],[0.2,-0.14,0.21,0.14],[-0.01,-0.14,0.01,0.14]]: plate.box(q[0],0.012,q[1],q[2],0.03,q[3],Shaper.SATIN_STEEL,Color("a7afb2"))
	for z in [0.115,0.128]: plate.tube(Vector3(0.03,0.036,z),Vector3(0.2,0.036,z),0.003,0.003,5,Shaper.WOOD,Color("a87a4a"))
	tray.node.add_child(plate.build("盘"))
	var tones: Array = [Color("9c4f30"),Color("c79a48"),Color("6d8a3f"),Color("d0a860"),Color("a8623a")]
	for q in [[Vector3(-0.105,0.014,0.0),Vector3(0.08,0.045,0.1),Color("e8e6dc")],[Vector3(0.1,0.014,-0.075),Vector3(0.08,0.035,0.05),tones[i]],[Vector3(0.1,0.014,0.045),Vector3(0.08,0.03,0.045),Color("6d8a3f")]]:
		var s := Shaper.new()
		s.ell(Vector3.ZERO,q[1],12,6,Shaper.PLAIN,q[2])
		var heap := s.build("菜")
		heap.position = q[0]
		tray.node.add_child(heap)
		tray.food.append(heap)
	tray.spot = Spot.make(tray.node,Vector3(0,-0.04,0),Vector3(0.46,0.16,0.36),"",_bite)
	tray.spot.words = _tray_words
	tray.spot.collision_layer = 0
	_carry()
	city.travel.notice.emit("打好了，端着找个座坐下吃")

func _carry() -> void:
	var player := city.travel.player
	var node: Node3D = tray.node
	if player.riding or player.flying or to_local(player.global_position).distance_to(hall.origin)>160:
		_drop()
		return
	if seats.seated():
		for q in _dishes:
			if q[0]!=seats._seat: continue
			node.transform = Transform3D(Basis(Vector3.UP,atan2(-q[1].x,-q[1].z)),q[0]+q[1]*0.52+Vector3.UP*0.31)   # 搁到面前桌上
			tray.held = false
			tray.spot.collision_layer = 2
			return
	var eye := player.cam.global_transform
	var ahead := -eye.basis.z
	var yaw := atan2(-ahead.x,-ahead.z)
	var from := player.eye()
	node.global_transform = Transform3D(Basis(Vector3.UP,yaw),from+Basis(Vector3.UP,yaw)*Vector3(0,-0.42,-0.5))

func _tray_words() -> String:
	if not seats.seated(): return "端起餐盘"
	return "吃一口%s" % tray.dish if tray.left>0 else "吃完了，端起空盘"

func _bite() -> void:
	if not tray or tray.held: return
	if not seats.seated() or tray.left<=0:
		if seats.seated(): seats.stand()
		tray.held = true
		tray.spot.collision_layer = 0
		return
	tray.left -= 1
	for heap in tray.food:
		heap.scale = Vector3.ONE*maxf(0.01,sqrt(float(tray.left)/BITES))
		heap.visible = tray.left>0
	if _pays(): city.travel.player.life.change(1,7)
	if tray.left==0: city.travel.notice.emit("吃饱了。盘子可以送到门边的回收台")

func _return() -> void:
	if not tray or not tray.held: return
	var clean: bool = tray.left==0
	_drop()
	city.travel.notice.emit("阿姨：光盘，好样的！" if clean else "阿姨：剩这么多，下回少打点")

func _drop() -> void:
	if tray: tray.node.queue_free()
	tray = {}

# ───────── 教室 ─────────
func _classroom() -> void:
	for row in 6:
		for col in 3:
			for side in [-1,1]: _desks.append([ROOM+Vector3(-2.44+row*1.3,0.47,MID+(col-1)*2.65+side*0.34),side])
	for i in [2,3,8,15]: seats.place(_desks[i][0],Vector3.LEFT,Vector3(0,0,_desks[i][1]*0.67),"坐下听课")
	for room in school.get_node("教学楼").get_children():
		if room.position.distance_to(Vector3(ROOM.x,0,-3.3))>0.1: continue
		for l in room.get_children(): if l is Label3D and l.text.begins_with("劝学"): _board = l
	for i in 3:
		var at := ROOM+Vector3(-5.5+0.2,1.18,MID+(1-i)*1.6)
		school._label(self,at,"",0.18,PI/2)
		_choices.append(get_child(-1))
		var spot := Spot.make(self,at-Vector3.UP*0.25,Vector3(0.24,0.5,1.4),"",_answer.bind(i))
		spot.words = func() -> String: return "选「%s」" % question.options[i] if question else ""
		spot.collision_layer = 0
		_answers.append(spot)

func _ask() -> void:
	var day := city.travel.day_night
	var q: Array = BANK[posmod(int(day.date)*5+maxi(_period(day.hour),0)+_asked,BANK.size())]
	_asked += 1
	var first := (_asked*7+int(day.date))%3   # 对的那个放第几
	var options := [q[4],q[5]]
	options.insert(first,q[3])
	question = {subject = q[0], text = q[2], options = options, answer = first}
	if _board:
		_board.text = "%s　%s\n%s" % [q[0],q[1],q[2]]
		_board.position.y = 1.95
	for i in 3: _choices[i].text = "%s. %s" % ["ABC"[i],options[i]]

func _answer(i: int) -> void:
	if not question: return
	if i==question.answer:
		city.travel.notice.emit("%s老师：对！%s" % [question.subject,["思路很清楚。","步骤也写全了。","回座位吧，下一位。"][_asked%3]])
		_ask()
	else: city.travel.notice.emit("%s老师：再想想，回头看看板书。" % question.subject)

static func _period(hour: float) -> int:
	for i in Story.PERIODS.size(): if hour>=Story.PERIODS[i] and hour<Story.PERIODS[i]+Story.PERIOD_HOURS: return i
	return -1

func _teach(on: bool) -> void:
	if on==_lesson: return
	_lesson = on
	for spot in _answers: spot.collision_layer = 2 if on else 0
	if on:
		teacher = Actor.new()
		teacher.gear = false
		teacher.coat = Color("4f6277")
		teacher.grown("中学老师",hash(school.title)%2==0,hash(school.title)%97,41)
		add_child(teacher)
		teacher.position = ROOM+Vector3(-4.6,0,MID+2.2)
		Spot.make(teacher,Vector3.ZERO,Vector3(0.7,1.8,0.7),"请老师换一道题",_ask)
		_ask()
		return
	teacher.queue_free()
	teacher = null
	question = {}
	for l in _choices: l.text = ""
	if _board:
		_board.text = "劝学　〔战国〕荀子\n不积跬步，无以至千里；\n不积小流，无以成江海。"
		_board.position.y = 1.72

# ───────── 隔一会儿看一次 ─────────
func _slow(day: DayNight, you: Vector3) -> void:
	super(day,you)
	var hour := day.hour
	if spec.has("countdown") and you.distance_to(spec.countdown.position)<80: spec.countdown.text = "距离高考\n还有 %d 天" % days_left(day.date)
	for q in _windows:   # 进了楼就收起走廊那层光
		if not q[0].visible or not String(q[0].name).begins_with("夜廊"): continue
		var p: Vector3 = q[0].transform.affine_inverse()*you
		var half: float = q[0].get_aabb().size.x/2+3
		if absf(p.x)<half and p.z<3.5 and p.z>-17: q[0].hide()
	if not city.travel.in_city: return
	var near_hall := you.distance_to(hall*Vector3(0,0,-12))<45
	var open := meal(hour)!="" and near_hall
	_cook(open)
	_eaters(open and Story.school_day(day.date))
	var near_class := you.distance_to(ROOM+Vector3(0,0,MID))<34
	var study: bool = Story.school_day(day.date) and (_period(hour)>=0 or hour>19.2 and hour<21.5)
	_teach(near_class and Story.school_day(day.date) and _period(hour)>=0)
	_class(near_class and study)
	for q in _rooms_lit:   # 食堂开饭时白天也亮着
		if q[0].get_parent()!=school or not q[0].has_meta("hall"): continue
		q[0].visible = open or q[0].visible and hour<19.5
		q[0].light_energy = maxf(q[0].light_energy,q[1]*0.45*day.lamp_scale) if open else q[0].light_energy

## 离下一个六月七号还有几天
static func days_left(date: int) -> int:
	var year: int = Time.get_date_dict_from_unix_time(date*86400).year
	for y in [year,year+1]:
		var exam := int(Time.get_unix_time_from_datetime_dict({year = y, month = EXAM[0], day = EXAM[1], hour = 0, minute = 0, second = 0})/86400)
		if exam>=date: return exam-date
	return 0

func _cook(on: bool) -> void:
	if not on:
		for q in cooks: q.node.queue_free()
		cooks.clear()
	elif cooks.size()<3:
		var i := cooks.size()
		var n := Node3D.new()
		add_child(n)
		n.position = hall*Vector3(-14.2+i*14.2,0.04,-19.95)
		n.rotation.y = hall.basis.get_euler().y+PI   # 脸朝窗外
		cooks.append({node = n, limbs = Models.pedestrian(n,Models.walker(Color("e4e6e2"),i%2==1,"店员",Models.DARK,i+40),60)})

## 一回只来一个人，免得卡
func _eaters(on: bool) -> void:
	if not on: _clear(diners)
	elif diners.size()<6:
		var i := diners.size()
		var q: Array = _dishes[[26,27,33,36,41,46][i]]
		if seats.seated() and seats._seat.distance_to(q[0])<0.1: return
		_sit(diners,i,q[0],q[1])

func _class(on: bool) -> void:
	if not on: _clear(mates)
	elif mates.size()<8:
		var i := mates.size()
		_sit(mates,i+9,_desks[[0,5,6,11,13,16,21,28][i]][0],Vector3.LEFT)

func _clear(list: Array) -> void:
	for q in list:
		q.node.queue_free()
		if q.spot: q.spot.collision_layer = 2
	list.clear()

func _sit(list: Array, k: int, at: Vector3, face: Vector3) -> void:
	var a := Actor.new()
	a.gear = false
	a.classmate({k = hash(school.title)%1000+k*13, s = "女" if k%2 else "男"},"高中")
	add_child(a)
	a.scale = Vector3.ONE*(0.95+0.012*(k%4))
	a.position = at-Vector3.UP*0.83*a.scale.y
	a.sit(atan2(-face.x,-face.z),0.15)
	for g: Node in a.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 45
	var taken: Node3D = null
	for spot in seats.get_children(): if spot is StaticBody3D and spot.position.distance_to(at-Vector3.UP*0.42)<0.05: taken = spot
	if taken: taken.collision_layer = 0   # 有人坐了
	list.append({node = a, spot = taken})

func _dismiss() -> void:
	super()
	_cook(false)
	_clear(diners)
	_clear(mates)
	_teach(false)

func _exit_tree() -> void:
	if seats.seated(): seats.stand()
