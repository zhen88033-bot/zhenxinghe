extends RefCounted
const Growth := preload("res://脚本/校园成长账.gd")
const Story := preload("res://脚本/人生档案.gd")
const Network := preload("res://脚本/路网.gd")
const Course := preload("res://脚本/小学课程.gd")
const END := 16.5
const CLUBS := ["编程","绘画","合唱","科技制作","书法","棋类"]
const THEMES := ["认识新朋友","阅读和作业习惯","试试兴趣社团","和朋友探索校园","班级竞赛与合作","成长与毕业留言"]
var life
var sites := preload("res://脚本/小学校园生活.gd").new()
var hint := ""
var reminder := 0.0
var timer := 0.0
var hand: Node3D
var sheet: Node3D
var clock := 0.0

func grade() -> int:
	return clampi(int(life.years())-5,1,6)

func roster() -> void:
	var s:Dictionary = life.s
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed+912
	while s.mates.size()<49:
		var girl := rng.randf()<.5
		s.mates.append({"n":Story.person_name(rng,girl),"s":"女" if girl else "男","k":rng.randi(),"f":30})
	var names := {s.name:true}
	for i in s.mates.size():
		var m:Dictionary = s.mates[i]
		rng.seed = m.k
		while names.has(m.n): m.n = Story.person_name(rng,m.s=="女")
		names[m.n] = true
		if m.has("memory"): continue
		m.background = Story.FAMILIES.keys()[rng.randi()%Story.FAMILIES.size()]
		m.trait_name = ["腼腆","热心","好胜","开朗"][rng.randi()%4]
		m.interest = CLUBS[rng.randi()%6]
		m.ability = rng.randi_range(35,85)
		m.familiar = 0
		m.trust = 20
		m.common = []
		m.rival = 0
		m.memory = []
		m.growth = []
		m.friends = [(i+1)%49,(i+48)%49,(i+rng.randi_range(2,47))%49]
		m.item = ["贴纸","卡牌","漂亮石头"][i%3]
	if s.teachers.size()!=Course.BANK.size():
		s.teachers.clear()
		for name in Course.BANK:
			var i:int = s.teachers.size()
			s.teachers.append({"n":Course.STAFF[i]+"老师","sub":Course.BASE.get(name,name),"k":name,"f":50,"s":"男" if i%3==1 else "女","t":posmod(i+s.seed,4),"tone":fmod(i*.382,.99)})
		s.head = 0
	if not s.has("pupil"):
		s.pupil = {"money":0,"trust":40,"items":{"卡牌":1,"铅笔":2},"clubs":[],"week":-1,"spring":-1,"records":[]}
	sites.setup(self)

func permitted(action:String) -> bool:
	var limit:int = {"独行":2,"管钱":2,"购物":3,"电子":4,"外出":4}[action]
	var bonus := int(life.s.pupil.trust>=65)-int(life.s.pupil.trust<30)
	if life.s.get("away",[]).count(true)==2 and action=="独行": bonus+=1
	if life.s.wealth==0 and action=="电子": limit+=1
	return grade()+bonus>=limit

func reward(action:String,amount:int=0) -> bool:
	var d:=today()
	if action in d.done or not Growth.once(life.s,life.day.date,"小学:"+action): return false
	if d.done.size()>=120: d.done.pop_front()
	d.done.append(action)
	var p:Dictionary=life.s.pupil
	p.money+=amount
	if action in ["写作业","整理书包","晚间整理","早餐聊天","晚餐聊天","归还失物"]:
		p.trust=mini(100,p.trust+2)
	return true

func bond(m:Dictionary,event:String) -> void:
	if not reward(str(m.k)+event): return
	m.familiar=mini(100,m.familiar+6)
	m.f=mini(100,m.f+(6 if grade()==1 else 3))
	m.trust=mini(100,m.trust+(6 if event in ["借文具","分享零食","做客"] else 2))
	if m.interest in life.s.pupil.clubs and m.interest not in m.common: m.common.append(m.interest)
	if grade()>=5: m.rival=clampi(100-int(absf(m.ability-Story.avg_study(life.s))*3),0,100)
	m.memory.append([life.day.date,event])
	if m.memory.size()>15: m.memory.pop_front()

func talk(m:Dictionary) -> void:
	bond(m,"认识" if m.familiar==0 else "聊天")
	var last:String=m.memory[-2][1] if m.memory.size()>1 else "初次见面"
	var detail:="上回一起"+last if last!="初次见面" else "初次见面"
	if not m.common.is_empty(): detail+=" · 都喜欢"+m.interest
	life.hud.say("%s · %s · %s家庭 · 喜欢%s，好友%s。%s\n亲密%d 信任%d 熟悉%d 竞争%d"%[m.n,m.trait_name,m.background,m.interest,life.s.mates[m.friends[0]].n,detail,m.f,m.trust,m.familiar,m.rival]+("" if life.hud.touch else "　1 交换 2 借还 3 分零食 4 结伴 5 做客 6 留言"),7)

func family(who:String) -> void:
	var p:Dictionary=life.s.pupil
	var cal:=Time.get_date_dict_from_unix_time(life.day.date*86400)
	var week:=floori((life.day.date+3)/7.0)
	var words:= "今天在学校交到新朋友了吗？" if grade()<6 else "长大时身体会有变化，有烦恼随时跟我聊。"
	if p.week<week:
		p.week=week
		var money:int=5+life.s.wealth*3
		p.money+=money
		words+=" 这周给你%d元。"%money
	if cal.month in [1,2] and not Story.school_day(life.day.date) and p.spring<cal.year and ((cal.month==1 and cal.day>=20) or cal.month==2):
		p.spring=cal.year
		p.money+=20
		words+=" 春节红包收好！"
	reward("早餐聊天" if life.day.hour<10 else ("晚餐聊天" if life.day.hour>=17 else "午间聊天"))
	life.hud.say(who+"："+words+"  零花钱 %s 元"%preload("res://脚本/生存.gd").yuan(p.money),5)

func today() -> Dictionary:
	var s: Dictionary = life.s
	if s.get("primary", {}).get("date", -1) != life.day.date:
		s.primary = {"date":life.day.date, "done":[], "edge":-1, "note":""}
		hint = ""
	return s.primary

func carer() -> String:
	return Story.carers(life.s).back()

func tick(dt: float) -> void:
	if life.stage()!="小学": return
	sites.tick(dt)
	if life.player.locked or life.hud._midway(): return
	reminder -= dt
	timer -= dt
	if timer > 0: return
	timer = 0.12
	sites.refresh()
	if not Story.school_day(life.day.date): return
	var d := today()
	var h: float = life.day.hour
	if h >= 6.5 and h < 8 and life.at_home() and "起床" not in d.done:
		if "铃响" not in d.done:
			d.done.append("铃响")
			ring()
			life.hud.say("叮铃铃！%s喊你起床了，床头按 E，书包在书桌旁" % carer(), 6)
		elif h >= 7.2 and "催" not in d.done:
			d.done.append("催")
			life.hud.say("%s：快穿衣服，早饭都要凉了！" % carer(), 5)
	if life.world.in_city and h < END and "过街" not in d.done and d.edge<0 and life.classroom.room.global_position.distance_to(life.player.global_position)<610:
		var flow=life.world.get_node("街上")
		d.edge=crossing(flow,gate_pos(flow))
	if d.edge>=0 and life.world.in_city and h<END: check_walk(d)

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
	var p:Dictionary=life.s.pupil
	var names:PackedStringArray=[]
	for i in 7: names.append(Course.course(grade(),life.day.date,i))
	if Story.exam_kind(life.s,life.day.date)!="":
		names.clear()
		for sub in Story.subjects(life.s,life.day.date): names.append(life.classroom.sub_label(sub))
		names[0]="期末考试 · "+names[0]
	var rights:PackedStringArray=[]
	for right in ["独行","管钱","购物","电子","外出"]:
		if permitted(right): rights.append(right)
	return [life.classroom.class_title()+" · "+THEMES[grade()-1]+"　"+life.day.clock(),
		" / ".join(names),"08:00 上课　09:30 操场做操　11:20 午休　14:40 户外　16:30 放学",
		"零花钱 %s 元　家人信任 %d　%s"%[preload("res://脚本/生存.gd").yuan(p.money),p.trust," ".join(rights)],
		"收藏："+"、".join(p.items.keys()),"班务："+Growth.role(life.s)+" · 存钱目标 %d/3"%Growth.data(life.s).savings_goal,"对准物件按 E，课间找同学聊天。校门西侧有小卖铺。"]

func menu() -> void:
	life.add("导航到本班教室","学导航")
	life.add("收起","收起")

func act(item:String) -> void:
	if item=="导航":
		life.close()
		life.classroom.guide()

func recess() -> String:
	if not Story.school_day(life.day.date): return ""
	var t:=floori(life.day.hour*60+.000001)
	if t>=390 and t<480: return "早读"
	if t>=570 and t<590: return "课间操"
	if t>=680 and t<840: return "午休"
	if t>=880 and t<900: return "户外"
	if t>=990: return "放学"
	return ""

func reading(c,code:int) -> bool:
	if recess()!="早读" or code not in [KEY_7,KEY_8,KEY_9]: return false
	var item:String={KEY_7:"背课文",KEY_8:"背单词",KEY_9:"补作业"}[code]
	if code==KEY_9 and life.s.get("hw",[]).is_empty():
		c._tell("没有欠交的作业。")
		return true
	var name:String = life.s.hw[0] if code==KEY_9 else ("英语" if code==KEY_8 else "语文")
	c.question = Course.question(name,grade(),life.day.date,today().done.size())
	c.question.me=true
	c.question.reading=item
	c._set_mode("记笔记" if code==KEY_9 else "课外书")
	return true

func clear_pose() -> void:
	if is_instance_valid(hand): hand.hide()
	if is_instance_valid(sheet): sheet.queue_free()
	hand=null
	sheet=null

func pose(c,dt:float) -> void:
	clock+=dt
	if not hand:
		hand=sites.hands
		sheet=Node3D.new()
		c.room.add_child(sheet)
		sheet.position=c.seats[c.my_seat]+Vector3(-.46,.79,0)
		sites.part(sheet,Vector3.ZERO,Vector3(.27,.012,.33),"fff4d8")
		sites.part(sheet,Vector3(.02,.075,.03),Vector3(.013,.14,.013),"e58a26").rotation.x=.35
		sites.caption(sheet,"",Vector3(0,.01,0),.002).rotation=Vector3(-PI/2,PI/2,0)
	hand.visible=c.hand_t>0 or c.mode in ["记笔记","画画","课外书"]
	if hand.visible:
		hand.reset_pose(true)
		hand.reach(1,Vector3(.21,1.62+sin(clock*6)*.03,-.32) if c.hand_t>0 else Vector3(.14+.06*sin(clock*4),1.35,-.49))
		hand.reach(0,Vector3(-.18,1.28,-.5))
	sheet.visible=c.mode in ["记笔记","画画","课外书"] and c.exam==""
	if sheet.visible:
		sheet.get_child(1).visible=c.mode!="课外书"
		sheet.get_child(1).position.z=.07*sin(clock*4)
		sheet.get_child(2).text={"画画":"☆  /\\  ☆","记笔记":c.course_of(c.period) if c.period>=0 else "练习","课外书":"小河弯弯\n穿过草原"}[c.mode]

func meal() -> void:
	life.player.life.change(1, 38)
	life.player.life.change(2, 24)

func gain(skill: String, amount: float) -> void:
	life.s.skills[skill] = minf(100, life.s.skills[skill]+amount)

# 坐标和街上.gd 一致。取学校附近有红绿灯的路口，斑马线的位置由 路口.gd 给出。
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
					if length>260: continue
					if end.distance_to(gate)>distance+60: continue
					var stripes: Dictionary = flow.cross.crosswalk(e)
					if stripes.is_empty(): continue
					var delta: Vector2 = gate-stripes.center
					if absf(delta.dot(stripes.across))<stripes.half+2: continue
					if delta.length()<distance:
						distance = delta.length()
						best = e
	return best

func gate_pos(flow) -> Vector2:
	var gate: Node3D = life.world.city.get_node(life.PRIMARY+"/校门口")
	var p: Vector3 = life.world.city.to_local(gate.global_position)
	return flow.streets.base + Vector2(p.x,p.z)

func check_walk(d: Dictionary) -> void:
	var flow = life.world.get_node("街上")
	var e: int = d.edge
	if not flow.streets.lights.has(e): return
	var stripes: Dictionary = flow.cross.crosswalk(e)
	var center: Vector2 = stripes.center
	var dir: Vector2 = stripes.arm.axis
	var across: Vector2 = stripes.across*signf((gate_pos(flow)-center).dot(stripes.across))
	var p: Vector3 = life.world.where()
	var delta := Vector2(p.x,p.z)-center
	var half: float = stripes.half
	if absf(delta.dot(dir))>5 or delta.length()>half+6: return
	var side := delta.dot(across)
	var clear: bool = flow.cross.walk_light(stripes.j,stripes.arm)[0] == 0
	for car in flow.cars+flow.riders:
		if not car.visible: continue
		var offset := Vector2(car.position.x,car.position.z)-center
		if absf(offset.dot(across)) < half+0.5 and absf(offset.dot(dir)) < car.half+1.8+car.speed*0.6:
			clear = false
			break
	var on_stripes := absf(delta.dot(dir)) <= 2.0
	if side >= half:
		if "过街" not in d.done: return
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

func monday() -> bool:
	return Time.get_date_dict_from_unix_time(life.day.date*86400).weekday==1
