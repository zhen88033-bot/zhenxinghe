extends RefCounted
## 只存当天做过的事。时刻、课次、同学和车流都从世界读取。
const Story := preload("res://脚本/人生档案.gd")
const Network := preload("res://脚本/路网.gd")
const END := Story.PERIODS[-1] + Story.PERIOD_HOURS
const AFTER := ["写作业","去同学家","小区玩","偷偷去网吧"]
var life
var showpiece := preload("res://脚本/小学演出.gd").new()
var hint := ""
var reminder := 0.0
var timer := 0.0

func today() -> Dictionary:
	var s: Dictionary = life.s
	if s.get("primary", {}).get("date", -1) != life.day.date:
		s.primary = {"date":life.day.date, "done":[], "edge":-1, "note":""}
		hint = ""
	return s.primary

func carer() -> String:
	return life.childhood.carers().back()

func tick(dt: float) -> void:
	if life.stage() != "小学" or life.player.locked or life.hud._midway(): return
	reminder -= dt
	timer -= dt
	if timer > 0: return
	timer = 0.12
	if not Story.school_day(life.day.date): return
	var d := today()
	var h: float = life.day.hour
	if h >= 6.5 and h < 8 and life.at_home() and "起床" not in d.done:
		if "铃响" not in d.done:
			d.done.append("铃响")
			ring()
			showpiece.play("闹钟")
			life.hud.say("叮铃铃！%s喊你起床了，按 Tab 打开上学日" % carer(), 6)
		elif h >= 7.2 and "催" not in d.done:
			d.done.append("催")
			life.hud.say("%s：快穿衣服，早饭都要凉了！" % carer(), 5)
	if d.edge >= 0 and life.world.in_city and h < END: check_walk(d)

func ring() -> void:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(44100)
	for i in 22050:
		var t := i / 22050.0
		var beat := fmod(t, 0.25)
		if beat < 0.14:
			data.encode_s16(i*2, int(4100 * sin(TAU*880*t) * sin(PI*beat/0.14)))
	sound.data = data
	var bell := AudioStreamPlayer.new()
	bell.bus = "Actions"
	life.add_child(bell)
	bell.stream = sound
	bell.finished.connect(bell.queue_free)
	bell.play()

func lines() -> Array[String]:
	var d := today()
	var h: float = life.day.hour
	var activity := "早读　" + ("周一升旗　" if monday() else "") + "08:00 上课　09:40 课间操"
	var msg := ""
	if h >= END:
		msg = "放学啦！今天上了 %d 节课，%s。" % [life.s.class_today,"作业已完成" if "写作业" in d.done else "别忘了作业"]
	elif d.edge >= 0 and not life.at_home(): msg = "走斑马线，留意行人提示和来车。过街后跟导航去教室。"
	elif life.classroom.near(): msg = "到座位按 E 坐下，空格参加活动或上完这节课。"
	elif "起床" not in d.done: msg = "叮铃铃！%s：快起来，校服放在床头了！" % carer()
	elif "穿衣" not in d.done: msg = "%s：扣好扣子，别忘了红领巾。" % carer()
	elif "早饭" not in d.done: msg = "%s：快吃，牛奶还热着呢，八点就上课啦！" % carer()
	else: msg = "书包背好。自己走到学校，还是让%s送？" % carer()
	return [life.day.clock() + "　·　" + life.classroom.class_title(), activity,
		"11:30 午饭　14:00 下午课　15:40 放学", msg, d.note]

func menu() -> void:
	var d := today()
	var h: float = life.day.hour
	var preview := "放学" if h >= END else "步行"
	if life.at_home() and h < 11.5:
		preview = "闹钟"
		for action in ["赖床","起床","穿衣","早饭"]:
			if action in d.done: preview = action
	showpiece.play(preview,true)
	if h >= END:
		for item in AFTER:
			var title: String = "回家写作业" if item == "写作业" else item
			if item == "去同学家": title = "去%s家玩" % life.s.mates[0].n
			life.add(title + ("　✓" if item in d.done else ""), "学"+item, item not in d.done and h < 22)
	elif life.classroom.near() and d.edge < 0:
		life.add("跟导航去教室", "学导航")
		life.add("进班坐好", "学入座", life.classroom.inside())
	elif d.edge >= 0 and not life.at_home():
		life.add("继续步行", "收起")
	elif h < 11.5:
		if not life.at_home(): life.add("回家准备", "回家")
		elif "起床" not in d.done:
			life.add("关闹钟起床", "学起床")
			life.add("再睡十分钟", "学赖床", "赖床" not in d.done)
		elif "穿衣" not in d.done: life.add("穿校服，系红领巾", "学穿衣")
		elif "早饭" not in d.done: life.add("吃鸡蛋，喝牛奶", "学早饭")
		else:
			life.add("步行　·　自己过路口", "学步行")
			life.add("让%s送到校门" % carer(), "学送")
	else: life.add("跟导航去教室", "学导航")
	life.add("返回", "")
	life.add("收起", "收起")

func act(item: String) -> void:
	var d := today()
	if item in d.done: return
	match item:
		"导航":
			life.close()
			life.classroom.guide()
			return
		"入座":
			life.close()
			if life.classroom.inside(): life.classroom.sit()
			return
		"送":
			d.edge = -1
			showpiece.play("电动车" if life.s.wealth == 0 else "送")
			await life.go_school()
			return
		"步行":
			await walk(d)
			return
		"赖床":
			life.day.advance_time(1.0/6)
			d.note = "%s又敲了敲门：这回真得起来了！" % carer()
		"起床":
			life.day.advance_time(2.0/60)
			d.note = "揉揉眼睛，掀开被子。"
		"穿衣":
			life.day.advance_time(5.0/60)
			d.note = "校服穿好了，红领巾也系正了。"
		"早饭":
			life.day.advance_time(0.15)
			meal()
			d.note = "吃饱了，把作业本装进书包。"
		_:
			if item not in AFTER or life.day.hour < END or life.day.hour >= 22: return
			d.done.append(item)
			await after_school(item, d)
			return
	d.done.append(item)
	life.refresh()

func meal() -> void:
	life.player.life.change(1, 38)
	life.player.life.change(2, 24)

func gain(skill: String, amount: float) -> void:
	life.s.skills[skill] = minf(100, life.s.skills[skill]+amount)

func after_school(item: String, d: Dictionary) -> void:
	life.close()
	match item:
		"写作业":
			if not life.at_home(): await life.go_home()
			life.day.advance_time(0.75)
			gain("数学",0.18)
			gain("语文",0.12)
			d.note = "订正了两道错题，收好明天要交的作业。"
		"去同学家":
			var friend: Dictionary = life.s.mates[0]
			life.day.advance_time(1.0)
			friend.f = mini(100,friend.f+5)
			gain("社交",0.2)
			d.note = "在%s家拼完一艘积木船，约好明天一起走。" % friend.n
		"小区玩":
			var home = life.world.birth_home
			var outside := Marker3D.new()
			home.add_child(outside)
			outside.position = Vector3(0,.15,home.plan.d+1.8)
			await life.world.go(true,outside,"回到"+home.plan.address)
			outside.queue_free()
			life.day.advance_time(0.65)
			gain("运动",0.25)
			life.player.life.change(5,8)
			d.note = "在小区追着球跑了好几圈，踢进了一个球！"
		"偷偷去网吧":
			life.day.advance_time(0.5)
			life.player.life.change(5,-5)
			d.note = "偷偷溜去网吧，刚到门口就被网管拦下了。"
	Story.remember(life.s,d.date,d.note)
	showpiece.play(item)
	life.hud.say(d.note+"　Tab 还可以安排放学时间",5)

func monday() -> bool:
	return Time.get_date_dict_from_unix_time(life.day.date*86400).weekday == 1

func recess() -> String:
	if not Story.school_day(life.day.date): return ""
	var h: float = life.day.hour
	var done: Array = today().done
	if h >= 5.5 and h < 8:
		if h < 7.75 and "早读" not in done: return "早读"
		if monday() and "升旗" not in done: return "升旗"
	if h >= Story.PERIODS[1]+Story.PERIOD_HOURS and h < Story.PERIODS[2] and "课间操" not in done: return "课间操"
	if h >= 11.5 and h < 14 and "午饭" not in done: return "午饭"
	if h >= END: return "放学"
	return ""

func participate(room) -> bool:
	var item := recess()
	if item == "": return false
	if item == "放学":
		room.stand_up()
		life.page = "上学日"
		life.open()
		return true
	today().done.append(item)
	showpiece.play(item)
	match item:
		"早读":
			life.day.advance_time(7.75-life.day.hour)
			gain("语文",0.1)
			room._tell("早读声响起来了，你和同桌一起背完了《静夜思》。")
		"升旗":
			life.day.advance_time(7.97-life.day.hour if life.day.hour < 7.97 else 0)
			life.player.life.change(5,3)
			room._tell("周一升旗，跟着全班在操场立正，向国旗敬礼。")
		"课间操":
			life.day.advance_time(minf(0.12,Story.PERIODS[2]-life.day.hour))
			gain("运动",0.15)
			room._tell("一二三四，伸展、踢腿！跟着广播做完了课间操。")
		"午饭":
			life.day.advance_time(minf(0.5,14-life.day.hour))
			meal()
			room._tell("打了满满一勺土豆炖牛肉，和同桌一起吃午饭。")
	return true

# 坐标和街上.gd 一致。取学校附近有倒计时信号灯的平面路口，斑马线中心距路口 11 米。
func crossing(flow, gate: Vector2) -> int:
	var tile := Vector2i((gate/Network.TILE).floor())
	var best := -1
	var distance := 500.0
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in flow.net.tiles.get(tile+Vector2i(x,z),[]):
				if (flow.kinds[i]&7) not in [2,3,4] or flow.net.widths[i]<5.5: continue
				var levels: Vector2 = flow.levels[i]
				if maxf(levels.x,levels.y)>0.15: continue
				for e: int in [2*i,2*i+1]:
					if not flow._allowed(e,false): continue
					var end: Vector2 = flow._start(e^1)
					var length: float = flow._start(e).distance_to(end)
					if length<30 or length>260 or not flow.streets._junction(flow.net.edges[e^1]): continue
					var delta: Vector2 = gate-(end-flow._direction(e)*11)
					if absf(delta.dot(flow._direction(e).orthogonal()))<flow.net.widths[i]/2+2: continue
					if delta.length()<distance:
						distance = delta.length()
						best = e
	return best

func gate_pos(flow) -> Vector2:
	var gate: Node3D = life.world.city.get_node(life.PRIMARY+"/校门口")
	var p: Vector3 = life.world.city.to_local(gate.global_position)
	return flow.streets.base + Vector2(p.x,p.z)

func walk(d: Dictionary) -> void:
	var flow = life.world.get_node("街上")
	var gate := gate_pos(flow)
	var e := crossing(flow,gate)
	if e < 0:
		life.close()
		life.classroom.guide()
		return
	var dir: Vector2 = flow._direction(e)
	var center: Vector2 = flow._start(e^1)-dir*11
	var across := dir.orthogonal()*signf((gate-center).dot(dir.orthogonal()))
	var start: Vector2 = center-across*(flow.net.widths[e>>1]*0.5+1.6)-flow.streets.base
	var marker := Marker3D.new()
	life.world.city.add_child(marker)
	marker.position = Vector3(start.x,0.35,start.y)
	marker.rotation.y = atan2(-across.x,-across.y)
	life.close()
	showpiece.play("步行")
	life.day.advance_time(0.22)
	await life.world.go(true,marker,"走到了学校附近的路口，留意行人信号")
	marker.queue_free()
	d.edge = e
	hint = ""

func check_walk(d: Dictionary) -> void:
	var flow = life.world.get_node("街上")
	var e: int = d.edge
	if not flow.streets.lights.has(e): return
	var dir: Vector2 = flow._direction(e)
	var center: Vector2 = flow._start(e^1)-dir*11
	var across := dir.orthogonal()*signf((gate_pos(flow)-center).dot(dir.orthogonal()))
	var p: Vector3 = life.world.where()
	var delta := Vector2(p.x,p.z)-center
	var half: float = flow.net.widths[e>>1]*0.5
	var side := delta.dot(across)
	var phase: int = flow.streets.phase(flow.streets.lights[e].axis)
	var clear := phase >= 26 and phase < 43
	for car in flow.cars:
		if not car.visible: continue
		var offset := Vector2(car.position.x,car.position.z)-center
		if absf(offset.dot(across)) < half+0.5 and absf(offset.dot(dir)) < car.half+1.8+car.speed*0.6:
			clear = false
			break
	var on_stripes := absf(delta.dot(dir)) <= 1.8
	if side >= half:
		d.edge = -1
		if "过街" in d.done and "冒险" not in d.done:
			d.note = "看灯走斑马线，安全过街！"
			life.player.life.change(5,3)
		else:
			d.note = "刚才太危险了，下次等行人绿灯走斑马线。"
			life.player.life.change(5,-5)
		life.classroom.guide()
		life.hud.say(d.note+"　跟导航去教室",5)
		return
	var msg := "行人绿灯　左右看清再走" if clear else "行人红灯　等车停稳"
	if not on_stripes: msg = "沿人行道回到斑马线"
	if side > -half:
		if "过街" not in d.done:
			d.done.append("过街")
			if not clear: d.done.append("冒险")
		if not on_stripes and "冒险" not in d.done: d.done.append("冒险")
		msg = "注意来车，尽快走到对面人行道"
	if msg != hint or reminder <= 0:
		reminder = 4
		hint = msg
		life.hud.say(msg,5)
