extends Node3D
## 校园实体生涯工坊。高中与大学互斥，玩家走到实物前操作，任何活动可取消。
const Ledger:=preload("res://脚本/人生升学账.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Quiz:=preload("res://脚本/人生升学题库.gd")
const Career:=preload("res://脚本/人生职业账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Family:=preload("res://脚本/人生家庭账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const FONT:=preload("res://资源/字体.tres")
const BENCH:=Vector3(0,.84,-.36)
const PUT:=Vector3(3.8,.84,-.36)
const SUBJECTS:=Ledger.FIRST+Ledger.SECOND
const TINTS:=[Color("537e97"),Color("ab7366"),Color("568775"),Color("b99a69"),Color("797da3"),Color("698e91")]
const DATE_GOALS:=[Vector3(-4.85,0,2.35),Vector3(4.45,0,2.35)]
var life
var high:=false
var active:=false
var story_ref:Variant
var observed_day:=-1
var tick:=0.0
var carry:=Carry.new()
var specimen:MeshInstance3D
var paper_mesh:Mesh
var board:Label3D
var info:Label3D
var prompt_board:Label3D
var mentor:Actor
var spots:Array[StaticBody3D]=[]
var solids:Array[StaticBody3D]=[]
var course_cards:Array[MeshInstance3D]=[]
var parts:Array[MeshInstance3D]=[]
var part_labels:Array[Label3D]=[]
var answer_labels:Array[Label3D]=[]
var answer_spots:Array[StaticBody3D]=[]
var elective_spots:Array[StaticBody3D]=[]
var major_spots:Array[StaticBody3D]=[]
var project_spots:Array[StaticBody3D]=[]
var wish_spots:Array[StaticBody3D]=[]
var exam_spots:Array[StaticBody3D]=[]
var submit_spot:StaticBody3D
var bench_spot:StaticBody3D
var choice_spot:StaticBody3D
var dorm_spot:StaticBody3D
var bed_spot:StaticBody3D
var admit_spot:StaticBody3D
var placement_spots:Array[StaticBody3D]=[]
var mate_spot:StaticBody3D
var confess_spot:StaticBody3D
var choice:Array=[]
var major_choice:=""
var job:=""
var phase:=0 # 领实物 -> 实际操作/作答 -> 取回 -> 交验
var exam_kind:=""
var questions:Array=[]
var index:=0
var right:=0
var remaining:=0.0
var picked:=-1
var correct:=-1
var prepared_major:=""
var resting:=0.0
var mate_info:Dictionary={}
var mate_key:=""
var mate_actor:Actor
var mate_walk:=0.0
var walk_phase:=-1
var walk_labels:Array[Label3D]=[]
func setup(owner,senior:bool,parent:Node3D,at:Vector3)->void:
	life=owner;high=senior
	name="高中生涯辅导与住宿站" if high else "大学专业实践与生涯站"
	parent.add_child(self);position=at
	if high:rotation.y=PI
	_build()
	refresh()
func _label(words:String,at:Vector3,h:=.13,color:=Color("e9f3ef"))->Label3D:
	var l:=Label3D.new();l.font=FONT;l.font_size=48;l.pixel_size=h/48.0;l.outline_size=4;l.modulate=color;l.position=at;l.text=words;add_child(l);return l
func _hit(at:Vector3,size:Vector3,words:String,f:Callable)->StaticBody3D:
	var body:=Spot.make(self,at,size,words,f);spots.append(body);return body
func _body(at:Vector3,size:Vector3)->void:
	var b:=StaticBody3D.new();var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c);b.position=at;add_child(b);solids.append(b)
func _table(s:Shaper,x:float,width:float)->void:
	s.box(x-width/2,.72,-.93,x+width/2,.82,.19,Shaper.WOOD,Color("ac8867"))
	for i in [-1,1]:
		for z in [-.81,.07]:
			var a:float=x+i*(width/2-.13)
			s.box(a-.035,0,z-.04,a+.035,.72,z+.04,Shaper.INDUSTRIAL_STEEL,Color("62777c"))
	_body(Vector3(x,.4,-.37),Vector3(width,.8,1.12))
func _card_mesh(tint:Color,width:=.30)->Mesh:
	var s:=Shaper.quick()
	s.box(-width/2,0,-.135,width/2,.032,.135,Shaper.PAINT,tint)
	s.box(-width/2+.02,.033,-.10,width/2-.02,.035,.10,Shaper.PLAIN,Color("deded0"))
	return s.mesh()
func _model(mesh:Mesh,at:Vector3,tag:String)->MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=mesh;m.name=tag;m.position=at;add_child(m);return m
func _build()->void:
	var s:=Shaper.quick()
	for q in [[-3.65,3.8],[0.0,2.25],[3.65,3.85]]:_table(s,q[0],q[1])
	# 三个实体工作台后的告示牌，不封闭前方过道。高中独立遮雨棚与床位。
	for x in [-3.65,0.0,3.65]:
		s.box(x-1.5,1.35,-1.12,x+1.5,2.15,-1.04,Shaper.PAINT,Color("315765"))
		for side in [-1,1]:s.box(x+side*1.42-.04,0,-1.12,x+side*1.42+.04,2.15,-1.04,Shaper.INDUSTRIAL_STEEL,Color("60777a"))
	if high:
		s.box(-6.2,2.7,-2.9,6.2,2.84,1.65,Shaper.CORRUGATED,Color("50777f"))
		for x in [-6.0,6.0]:
			for z in [-2.7,1.45]:s.box(x-.065,0,z-.065,x+.065,2.7,z+.065,Shaper.INDUSTRIAL_STEEL,Color("65767b"))
		s.box(4.85,0,-3.0,6.1,2.5,-2.9,Shaper.WOOD,Color("9a988a"))
		s.box(4.78,0,-2.9,4.85,2.35,-1.03,Shaper.WOOD,Color("a9a69b"))
		_body(Vector3(4.815,1.18,-1.97),Vector3(.07,2.35,1.86))
		s.box(5.18,.75,-2.88,5.98,.81,-2.67,Shaper.WOOD,Color("ad9877"))
		s.box(5.15,.22,-2.68,6.05,.48,-.88,Shaper.WOOD,Color("b39a78"))
		s.box(5.19,.48,-2.63,6.01,.63,-.93,Shaper.CLOTH,Color("ced6dc"))
		s.box(5.22,.63,-2.56,5.98,.70,-2.19,Shaper.CLOTH,Color("f0ece0"))
		s.box(5.22,.64,-2.13,5.98,.70,-1.02,Shaper.CLOTH,Color("5d8192"))
		_body(Vector3(5.6,.34,-1.78),Vector3(.92,.68,1.8))
	add_child(s.build("实体学习台、生涯指导站"))
	board=_label("",Vector3(-3.65,1.79,-1.01),.115)
	prompt_board=_label("",Vector3(0,1.79,-1.01),.107)
	info=_label("",Vector3(3.65,1.77,-1.01),.100)
	mentor=Actor.new();mentor.grown("中学老师" if high else "大学老师",true,918221 if high else 918222,35,false);mentor.gear=false
	add_child(mentor);mentor.position=Vector3(3.65,0,-1.5);mentor.rotation.y=PI
	paper_mesh=_card_mesh(Color("e3ded0"),.40)
	specimen=_model(paper_mesh,BENCH,"实际卷纸或项目部件");specimen.hide()
	add_child(carry);carry.player=life.player;carry.build();carry.hold=Vector3(0,-.63,.68);carry.grip=.15
	bench_spot=_hit(Vector3(0,.78,.05),Vector3(.66,.25,.31),"实际操作台：放置/取回材料",_bench)
	# 大学三张卷纸在台后排，交验盘放到前沿，避免准星先击中较高的交验区。
	var submit_at:=PUT-Vector3(0,.06,-.14) if high else Vector3(3.75,.79,.055)
	submit_spot=_hit(submit_at,Vector3(.55,.23,.24),"向导师交验实物／核对真实兼职",_submit)
	_model(_card_mesh(Color("7e9e88"),.50),submit_at+Vector3.UP*.04,"导师交验盘")
	for i in 3:
		var x:float=-.77+i*.77
		_model(_card_mesh(Color("436c78"),.45),Vector3(x,.83,-.67),"可选择的实际答题片")
		answer_labels.append(_label("ABC"[i],Vector3(x,.94,-.46),.078))
		answer_spots.append(_hit(Vector3(x,.79,-.60),Vector3(.46,.24,.30),"选择答案 "+"ABC"[i],_answer.bind(i)))
	if high:
		for i in SUBJECTS.size():
			var at:=Vector3(-4.75+(i%3)*1.10,.83,-.65+(i/3)*.52)
			course_cards.append(_model(_card_mesh(TINTS[i],.55),at,SUBJECTS[i]+"课卡"))
			_label(SUBJECTS[i],at+Vector3(0,.10,.14),.095)
			elective_spots.append(_hit(at-Vector3.UP*.035,Vector3(.59,.23,.40),"选／取消 "+SUBJECTS[i],_toggle.bind(i)))
		choice_spot=_hit(Vector3(2.15,.79,-.20),Vector3(.51,.25,.32),"确认选科文件",_confirm)
		_model(_card_mesh(Color("669a78"),.48),Vector3(2.15,.82,-.20),"选科确认文件")
		exam_spots.append(_hit(Vector3(-.9,.79,.11),Vector3(.35,.25,.26),"领取高中模考卷",_start_exam.bind("模考")))
		_model(paper_mesh,Vector3(-.9,.83,.10),"高中试卷")
		for i in 3:
			var at:=Vector3(2.65+i*.64,.83,-.69)
			_model(_card_mesh(TINTS[i],.52),at,"志愿卡"+Ledger.PATHS[i])
			_label(["本科","大专","复读"][i],at+Vector3(0,.11,.14),.09)
			wish_spots.append(_hit(at-Vector3.UP*.03,Vector3(.54,.23,.34),"登记志愿 "+Ledger.PATHS[i],_wish.bind(i)))
		admit_spot=_hit(Vector3(4.72,.79,-.19),Vector3(.45,.24,.30),"高考出分后现场递交志愿",_admit)
		dorm_spot=_hit(Vector3(3.05,.78,-.20),Vector3(.46,.24,.30),"领取住宿床位钥匙",_checkin)
		_model(_card_mesh(Color("ba8c4d"),.22),Vector3(3.05,.83,-.17),"住宿钥匙牌")
		bed_spot=_hit(Vector3(5.61,.69,-1.78),Vector3(.90,.48,1.7),"到自己的宿舍床边休息",_rest)
		_label("住宿床位",Vector3(5.55,1.2,-2.77),.13)
	else:
		for i in Ledger.MAJORS.size():
			var at:=Vector3(-4.75+i*1.10,.83,-.69)
			course_cards.append(_model(_card_mesh(TINTS[i],.70),at,"专业文件"+Ledger.MAJORS[i]))
			_label(Ledger.MAJORS[i],at+Vector3(0,.10,.14),.090)
			major_spots.append(_hit(at-Vector3.UP*.035,Vector3(.74,.24,.38),"选择专业 "+Ledger.MAJORS[i],_major.bind(i)))
		choice_spot=_hit(Vector3(2.14,.79,-.18),Vector3(.47,.25,.31),"向导师确认大学专业",_confirm)
		_model(_card_mesh(Color("6c9c7f"),.46),Vector3(2.14,.83,-.18),"专业确认文件")
		for i in 3:
			var at:=Vector3(-4.75+i*1.1,.83,.01)
			parts.append(_model(null,at,"专业项目可借用实物"))
			part_labels.append(_label("项目材料",at+Vector3(0,.20,.12),.075))
			project_spots.append(_hit(at-Vector3.UP*.04,Vector3(.70,.30,.36),"借用项目材料",_project_pick.bind(i)))
		for i in 3:
			var at:=Vector3(2.65+i*.64,.83,-.69)
			_model(_card_mesh(TINTS[i],.54),at,"模拟证书/考研试卷")
			_label(["英语证","计算机证","考研"][i],at+Vector3(0,.10,.14),.085)
			exam_spots.append(_hit(at-Vector3.UP*.03,Vector3(.55,.23,.34),"领取"+(Ledger.CERTS[i] if i<2 else "考研模拟卷"),_start_exam.bind(Ledger.CERTS[i] if i<2 else "考研模拟")))
		for i in 3:
			var at:=Vector3(4.40+i*.45,.83,-.02)
			_model(_card_mesh(TINTS[i],.43),at,"真实职业委托卡")
			_label(["兼职","实习","撤回"][i],at+Vector3(0,.095,.13),.08)
			placement_spots.append(_hit(at-Vector3.UP*.03,Vector3(.44,.23,.24),["寻找真实兼职","寻找专业实习","取消未完成委托"][i],_refer.bind(i)))
		for i in 2:
			var goal:Vector3=DATE_GOALS[i]
			var l:=_label(["散步一站","散步二站"][i],goal+Vector3.UP*.12,.105,Color("e9dcaa"));l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.hide();walk_labels.append(l)
		confess_spot=_hit(Vector3(4.95,0,1.25),Vector3(.54,1.1,.54),"自愿向熟悉的同学表达心意",_confess)
		refresh_parts()
func _near(node:Node3D,dist:=2.9)->bool:
	return active and life.world.in_city and is_instance_valid(node) and life.player.global_position.distance_to(node.global_position)<dist and not life.player.locked and not life.player.flying and not life.player.riding
func _free()->bool:return job=="" and resting<=0 and not life.player.spare
func _tell(s:String)->void:life.hud.say(s,5)
func refresh()->void:
	var s:Dictionary=life.s
	var now:bool=life.active() and s.get("alive",false) and (Ledger.high(s,life.day.date) if high else Ledger.university(s,life.day.date))
	var changed:bool=not is_same(story_ref,s) or observed_day!=life.day.date
	if changed or active!=now:
		_reset()
		_cancel_walk()
		choice=Ledger.data(s,false).get("electives",[]).duplicate() if now else []
		major_choice=Ledger.data(s,false).get("major","") if now else ""
		story_ref=s;observed_day=life.day.date
	active=now;visible=active
	for n in solids:n.collision_layer=3 if active else 0
	for n in spots:n.collision_layer=2 if active else 0
	if not active:
		if is_instance_valid(mate_actor):mate_actor.hide()
		if is_instance_valid(mate_spot):mate_spot.collision_layer=0
		return
	_mark_choices()
	if not high:
		refresh_parts()
		_setup_mate()
	_labels()
func _mark_choices()->void:
	for i in course_cards.size():
		var on:bool=SUBJECTS[i] in choice if high else Ledger.MAJORS[i]==major_choice
		course_cards[i].position.y=.90 if on else .83
func _labels()->void:
	if not active:return
	var d:=Ledger.data(life.s,false)
	if job=="":
		if high:
			board.text="选科 1+2\n"+("、".join(choice) if not choice.is_empty() else "物理/历史选一，其他选二")
			prompt_board.text="完成原创模考卷\n最近成绩 %s"%str(d.get("mock_score","未考"))
			info.text="志愿："+d.get("wish","未登记")+"\n住宿："+("已登记" if d.get("dorm",false) else "未办理")
		else:
			board.text="大学专业与真实项目\n"+(major_choice if major_choice!="" else "从专业卡选择后确认")+"\n验收 "+str(d.get("projects",{}).get(major_choice,0))+" 件"
			if d.get("major","") in Ledger.MAJORS:
				var n:=posmod(life.day.date+int(life.s.seed),3)
				board.text+="\n"+str({"机械工程":"量规："+["20","24","28"][n]+"号件","计算机":"样例2,3→"+str([5,-1,6][n]),"工商管理":"找账款与票据不符"}[d.major])
			prompt_board.text="校内证书 / 考研模拟\n最近考研练习："+str(d.get("grad_score","未考"))
			info.text="实际职业委托\n"+str(d.get("placement",{}).get("site","尚未领取"))+"\n实习 %d / 兼职 %d"%[d.get("intern_count",0),d.get("part_count",0)]
	for i in answer_labels.size():
		if job!="exam" or phase!=1:
			answer_labels[i].text="ABC"[i]
			answer_labels[i].pixel_size=.078/48.0
	if job=="":prompt_board.pixel_size=.107/48.0
func _toggle(i:int)->void:
	if not _near(elective_spots[i]) or not _free():return
	var sub:String=SUBJECTS[i]
	if sub in choice:choice.erase(sub)
	elif sub in Ledger.FIRST:
		for k in Ledger.FIRST:choice.erase(k)
		choice.push_front(sub)
	elif choice.filter(func(k):return k in Ledger.SECOND).size()<2:choice.append(sub)
	else:_tell("第二选择只能两门，先取消一门")
	_mark_choices();_labels()
func _major(i:int)->void:
	if not _near(major_spots[i]) or not _free():return
	major_choice=Ledger.MAJORS[i];_mark_choices();_labels()
func _confirm()->void:
	if not _near(choice_spot) or not _free():return
	var ok:=Ledger.select_electives(life.s,life.day.date,choice) if high else Ledger.major(life.s,life.day.date,major_choice)
	_tell("已在实际辅导台确认" if ok else "选择不满足要求、已确认过，或进入专业项目后不能随意改变")
	if not high:refresh_parts()
	_labels()
func _wish(i:int)->void:
	if not _near(wish_spots[i]) or not _free():return
	Ledger.wish(life.s,life.day.date,Ledger.PATHS[i]);_labels()
func _admit()->void:
	if not _near(admit_spot) or not _free():return
	var code:String=Ledger.data(life.s,false).get("wish","")
	if not Ledger.can_admit(life.s,life.day.date,code):_tell("先参加正式高考并查分；所选志愿须满足游戏录取条件");return
	var msg:=Story.choose(life.s,code,life.day.date,life.rng)
	_tell(msg);life._after([],true);refresh()
func _checkin()->void:
	if _near(dorm_spot) and _free():
		_tell("已领取实际宿舍床位，可走到床边休息" if Ledger.dorm_checkin(life.s,life.day.date) else "已办理住宿")
		_labels()
func _rest()->void:
	if not _near(bed_spot) or not _free():return
	var d:=Ledger.data(life.s,false)
	if not d.get("dorm",false):_tell("先到指导台领取住宿钥匙");return
	if d.get("dorm_day",-1)>=life.day.date:_tell("今日已休息过");return
	resting=6.0;info.text="宿舍休息中 · 随时可离开"
func _start_exam(kind:String)->void:
	var i:=0 if high else Ledger.CERTS.find(kind) if kind in Ledger.CERTS else 2
	if not _near(exam_spots[i]) or not _free():return
	var d:=Ledger.data(life.s,false)
	if d.get("mock_day" if high else "grad_day" if kind=="考研模拟" else "cert_day",-1)>=life.day.date:
		_tell("今日已完成这类练习");return
	job="exam";exam_kind=kind;phase=0;index=0;right=0
	questions=Quiz.make(kind,d.get("electives",[]),d.get("major",""),life.day.date+int(life.s.seed))
	specimen.mesh=paper_mesh;specimen.show()
	_take()
	prompt_board.text="拿到试卷 · 走去中央操作台"
func _take()->void:
	carry.take(specimen,func():return "放回未交验的材料",_reset,_reset)
func _question()->void:
	if index>=questions.size():
		phase=2;prompt_board.text="卷子答完了\n取回原卷，走到导师交验"
		return
	var q:Dictionary=questions[index]
	prompt_board.text="%s %d/%d\n%s"%[q.sub,index+1,questions.size(),q.text]
	for i in 3:
		answer_labels[i].text=q.options[i]
		answer_labels[i].pixel_size=minf(.078,.65/maxi(1,answer_labels[i].text.length()))/48.0
	prompt_board.pixel_size=minf(.107,2.75/maxi(1,String(q.text).length()))/48.0
func _answer(i:int)->void:
	if job!="exam" or phase!=1 or not _near(answer_spots[i]):return
	if i==questions[index].answer:right+=1
	index+=1;_question()
func refresh_parts()->void:
	if parts.is_empty():return
	var major:String=Ledger.data(life.s,false).get("major","") if life.active() else ""
	if major==prepared_major and parts[0].mesh!=null:return
	prepared_major=major
	for i in 3:
		var s:=Shaper.quick()
		if major=="机械工程":
			var r:float=.10+i*.045
			s.tube(Vector3(0,0,0),Vector3(0,.19,0),r,r,20,Shaper.INDUSTRIAL_STEEL,Color("aebcc1"),true)
			part_labels[i].text=["20","24","28"][i]+"号模拟件"
		elif major=="计算机":
			s.box(-.25,0,-.12,.25,.05,.12,Shaper.PAINT,TINTS[i])
			for k in 4:s.box(-.18+k*.10,.05,-.07,-.13+k*.10,.08,.07,Shaper.METAL,Color("d9cf8a"))
			part_labels[i].text=["a+b","a-b","a*b"][i]
		else:
			s.box(-.22,0,-.13,.22,.04,.13,Shaper.PAINT,TINTS[i])
			for k in 3:s.box(-.17,.041,-.08+k*.08,.17,.043,-.068+k*.08,Shaper.PLAIN,Color("e7e7d0"))
			part_labels[i].text=["票账 80/80","票账 80/60","票账 60/60"][i]
		parts[i].mesh=s.mesh()
func _project_pick(i:int)->void:
	if not _near(project_spots[i]) or not _free():return
	var d:=Ledger.data(life.s,false)
	var major:String=d.get("major","")
	if major not in Ledger.MAJORS:_tell("先在导师台确认专业");return
	if d.get("project_day",-1)>=life.day.date:_tell("今日项目已经验收");return
	refresh_parts()
	correct=posmod(life.day.date+int(life.s.seed),3) if major!="工商管理" else 1
	job="project";phase=0;picked=i
	parts[i].hide();specimen.mesh=parts[i].mesh;specimen.show();_take()
	prompt_board.text={"机械工程":"虚拟量规要求 "+["20","24","28"][correct]+"号件\n将部件送检","计算机":"样例输入2,3 → "+str([5,-1,6][correct])+"\n送函数板测试","工商管理":"本次核对票据与账款不符的记录\n送原凭证核验"}[major]
func _bench()->void:
	if not _near(bench_spot) or job=="":return
	if phase==0 and carry.thing==specimen:
		carry.free_hands();specimen.position=BENCH;specimen.rotation=Vector3.ZERO
		if job=="exam":
			phase=1;remaining=100.0;_question()
		elif Ledger.project_check(prepared_major,picked,correct):
			phase=2;prompt_board.text="模拟量规／样例核对通过\n取回实际部件，向导师验收"
		else:
			_tell("核对不符，退回材料重新选择；没有交付或学业记录")
			_reset();_labels()
	elif phase==2 and not life.player.spare:
		phase=3;_take();prompt_board.text="拿着实际成果去导师台"
func _submit()->void:
	if not _near(submit_spot):return
	if job!="" and phase==3 and carry.thing==specimen:
		var ok:bool
		if job=="exam":ok=Ledger.exam(life.s,life.day.date,exam_kind,right,questions.size())
		else:ok=Ledger.project(life.s,life.day.date,prepared_major)
		if ok:_tell("实际提交完成 · "+("答对%d/%d"%[right,questions.size()] if job=="exam" else "专业项目已验收"))
		_reset();_labels();return
	if not high and job=="" and Ledger.verify_placement(life.s,life.day.date):
		_tell("已核验单位真实计件记录；未额外发钱");_labels()
	elif job=="":_tell("先实际完成学习或单位任务，再回来验收")
func _reset()->void:
	if carry.thing:carry.free_hands()
	if is_instance_valid(specimen):specimen.hide();specimen.position=BENCH;specimen.rotation=Vector3.ZERO
	for p in parts:p.show()
	job="";phase=0;resting=0;index=0;remaining=0;right=0;picked=-1
func _refer(i:int)->void:
	if not _near(placement_spots[i]) or not _free():return
	if i==2:
		if not Ledger.data(life.s,false).get("placement",{}).is_empty():
			Ledger.data(life.s).placement={};_labels()
		return
	if Story.age(life.s,life.day.date)<18:_tell("满18岁后再去实际岗位");return
	var d:=Ledger.data(life.s,false)
	if not d.get("placement",{}).is_empty():_map_site(d.placement.site);return
	var kind:="实习" if i==1 else "兼职"
	var major:String=d.get("major","")
	if i==1 and (major.is_empty() or d.get("projects",{}).get(major,0)<1):
		_tell("先真正验收一个专业项目，再申请实习");return
	var unit:Node3D
	var distance:=INF
	for u in life.world.city.units:
		var post=u.get_node_or_null("岗位")
		if not post or not post.has_method("info") or Career.qualification(life.s,post.job)!="":continue
		if String(u.name).length()>100:continue
		var trade:String=post.info().trade
		if i==1:
			var ok:=false
			match major:
				"机械工程":ok=trade.begins_with("C") or post.job=="汽修学徒"
				"计算机":ok=trade.begins_with("I") or post.job in ["手机维修学徒","装配工","网咖机务员"]
				"工商管理":ok=trade.begins_with("F") or trade.begins_with("L") or trade.begins_with("K")
			if not ok:continue
		var dist:float=u.global_position.distance_squared_to(global_position)
		if dist<distance:distance=dist;unit=u
	if not unit:_tell("附近暂无合适真实岗位，可自由去其他招工场所");return
	if Ledger.placement(life.s,life.day.date,kind,String(unit.name),unit.post.job):
		_map_site(String(unit.name));_labels()
func _map_site(title:String)->void:
	var atlas=life.hud.atlas
	if atlas.places.has(title):atlas.navigate(atlas.places[title],title)
	else:
		for u in life.world.city.units:
			if String(u.name)==title:atlas.navigate(atlas._city+atlas.flat(life.world.city.to_local(u.global_position)),title);break
	_tell("已标记真实岗位 "+title+"。到现场试工、工作并领原单位工资；完成后回校核验。")
func _setup_mate()->void:
	if high or Story.age(life.s,life.day.date)<18 or life.s.get("married",false):
		if is_instance_valid(mate_actor):mate_actor.hide()
		if is_instance_valid(mate_spot):mate_spot.collision_layer=0
		return
	var saved:String=Ledger.data(life.s,false).get("mate_key","")
	var current:Dictionary={}
	for m in life.s.mates:
		var key:="%s:学生:%s"%[Npc.class_key(life.s,Story.school_of(life.stage())),str(m.k)]
		if saved==key:current=m;break
	if current.is_empty():current=Story.fond_mate(life.s)
	if current.is_empty():return
	var key:="%s:学生:%s"%[Npc.class_key(life.s,Story.school_of(life.stage())),str(current.k)]
	if key!=mate_key:
		if is_instance_valid(mate_actor):mate_actor.queue_free()
		mate_info=current;mate_key=key
		mate_actor=Actor.new();mate_actor.classmate(current,"");mate_actor.gear=false;add_child(mate_actor)
		mate_actor.position=Vector3(4.6,0,1.9)
		mate_spot=Spot.make(mate_actor,Vector3.ZERO,Vector3(.62,1.66,.62),"和"+current.n+"聊聊并结伴散步",_walk_start)
		mate_actor.rotation.y=PI
	mate_info=current
	mate_actor.show()
	mate_spot.collision_layer=2
func _profile()->Dictionary:
	# 大学在读的真实同班身份；高中为已完成学历，不冒充已经取得本科证。
	return Npc.ensure(life.player.life,mate_key,{"name":mate_info.n,"sex":mate_info.s,"appearance_seed":int(mate_info.k),"born":mini(life.day.date-18*366,int(life.s.born)+posmod(hash(mate_info.k),180)-90),"education":"高中","job":"大学生","group":Story.school_of(life.stage()),"autonomy":true,"school_active":true},life.day.date)
func _walk_start()->void:
	if not is_instance_valid(mate_actor) or not _near(mate_spot) or not _free() or walk_phase>=0:return
	if Ledger.data(life.s,false).get("date_day",-1)>=life.day.date:_tell("今天已经一起散过步");return
	var prof:=_profile()
	if prof.is_empty() or not prof.get("alive",false):return
	Npc.encounter(life.player.life,prof,life.day.date,"卓越楼","聊学习和校园","同学")
	walk_phase=0;walk_labels[0].show();walk_labels[1].show()
	_tell(mate_info.n+"：一起散步吧。走到两处标记，等同学跟上；随时可离开。")
func _cancel_walk()->void:
	walk_phase=-1
	for l in walk_labels:l.hide()
func _walk(dt:float)->void:
	if walk_phase<0 or not is_instance_valid(mate_actor):return
	var p:=to_local(life.player.global_position)
	if not life.world.in_city or p.distance_to(mate_actor.position)>12 or life.player.riding:
		_cancel_walk();return
	var goal:=Vector3(p.x+.68,0,p.z+.55)
	var delta:=goal-mate_actor.position
	var moving:=delta.length()>.8
	if moving:mate_actor.position=mate_actor.position.move_toward(goal,dt*1.65);mate_walk+=dt*5.8
	mate_actor.pose(atan2(-delta.x,-delta.z),0,mate_walk,false,false,false,false,false,Vector3(0,0,-1.2) if moving else Vector3.ZERO)
	if Vector2(p.x-DATE_GOALS[walk_phase].x,p.z-DATE_GOALS[walk_phase].z).length()<1.1 and mate_actor.position.distance_to(DATE_GOALS[walk_phase])<2.0:
		walk_labels[walk_phase].hide();walk_phase+=1
		if walk_phase==2:
			if Ledger.together(life.s,life.day.date,mate_key):
				mate_info.f=mini(100,int(mate_info.get("f",50))+12)
				var prof:=_profile()
				Npc.encounter(life.player.life,prof,life.day.date,"卓越楼","实际结伴散步","同学","合作")
				_tell("和"+mate_info.n+"一起走完校园路线，关系记录已更新")
			_cancel_walk()
func _confess()->void:
	if not _near(confess_spot) or mate_info.is_empty() or not is_instance_valid(mate_actor) or mate_actor.global_position.distance_to(life.player.global_position)>4:return
	var d:=Ledger.data(life.s,false)
	if Story.age(life.s,life.day.date)<18 or d.get("dates",0)<3 or int(mate_info.get("f",0))<65 or d.get("confess_day",-1)>=life.day.date:
		_tell("先在不同日期实际相处，尊重彼此意愿");return
	if life.s.get("partner","")!="" or Story.dating(life.s):
		_tell("已有伴侣关系，不自动改变既有感情");return
	Ledger.data(life.s).confess_day=life.day.date
	life.s.crush={"n":mate_info.n,"st":"暗恋","d":life.day.date}
	if Story.confess(life.s,life.day.date,.65):
		var prof:=_profile()
		if not prof.is_empty():Npc.Book.relation_player(prof,Npc.player_id(life.player.life),"伴侣",life.day.date)
		life.s.partner=mate_info.n
		var f:=Family.ensure(life.s,life.day.date)
		f.candidate=mate_info.n
		f.partner_npc_id=mate_key
		# 沿用真实共同散步次数和同一同学的实际熟悉度，不生成另一位候选，也不自动结婚。
		f.meetings=int(d.dates)
		f.bond=clampi(int(mate_info.f),0,100)
		f.last=life.day.date
		_tell("对方也愿意，开始交往；毕业后仍是同一个人，彼此仍可自由选择")
	else:_tell("对方想再了解一下，尊重这次回答")
func _process(dt:float)->void:
	if not life or get_tree().paused:return
	tick-=dt
	if tick<=0:
		tick=.35
		if observed_day!=life.day.date or not is_same(story_ref,life.s) or active!=(life.active() and life.s.get("alive",false) and (Ledger.high(life.s,life.day.date) if high else Ledger.university(life.s,life.day.date))):refresh()
	if not active:return
	if job!="" and (not life.world.in_city or life.player.global_position.distance_to(global_position)>18 or life.player.riding or life.player.locked):
		_reset();_labels()
	if job=="exam" and phase==1:
		remaining-=dt
		if remaining<=0 or life.player.global_position.distance_to(bench_spot.global_position)>6:
			_reset();_labels();_tell("离开考台或超时，未交卷不计成绩")
	if resting>0:
		if not _near(bed_spot,2.5):resting=0;_labels()
		else:
			resting-=dt
			if resting<=0 and Ledger.rest(life.s,life.day.date):
				life.player.life.change(3,35);life.player.life.change(5,8)
				var hours:=7.0 if life.day.hour>=20 or life.day.hour<3 else 1.0
				life.day.advance_time(hours)
				_tell("实际在宿舍休息，恢复精力");_labels()
	if not high:_walk(dt)
