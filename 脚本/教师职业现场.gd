extends Node3D
## 只扩展P2同一间真实小学教室；现有学生与主管是实际工作对象，不新增一套假学校。
const Prog:=preload("res://脚本/代表职业账.gd")
const Book:=preload("res://脚本/教师教务账.gd")
const Work:=preload("res://脚本/教师管理活计.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Art:=preload("res://脚本/教护陈设.gd")
var unit
var player:Player
var stations:Dictionary={}
var labels:Dictionary={}
var texts:Dictionary={}
var documents:Dictionary={}
var stage:=0
var held:Node3D
var current:=""
var target:=""
var elapsed:=0.0
var _pressed:=false
var _checked:Array[int]=[]
var _reviewed:Array[String]=[]
var _choice:=-1
var _helper:=-1
var _day:=-1
var _label_refresh:=0.0

func setup(owner)->void:
	unit=owner;player=unit.player
	name="教师教务实物台"
	unit.add_child(self)
	# 贴在西侧墙面，不挤占原黑板、课桌、门洞。不增加行走碰撞。
	add_station("领教务册",Vector3(-4.68,.98,-2.98),"教师教务资料",Color("577c9f"))
	add_station("班级名册",Vector3(-4.68,.98,-3.56),"点名册",Color("9d8754"))
	add_station("教研样例",Vector3(-4.68,.98,-7.16),"同课教研样例",Color("6c927c"))
	add_station("教研方案甲",Vector3(-4.68,.98,-7.74),"方案甲",Color("d0b68b"))
	add_station("教研方案乙",Vector3(-4.68,.98,-8.30),"方案乙",Color("b1c7b4"))
	# 主管坐凳前的实际归档处及评定章。
	add_station("主管归档",Vector3(-3.77,.80,-8.25),"主管归档册",Color("b48251"))
	add_station("职业评定",Vector3(-3.77,.80,-9.40),"主管职业评定",Color("527851"))
	# 复用现有学生的座位和课桌，不增加新的演员或重叠学生。
	for i in 7:
		var student:Node3D=(unit.pupils+unit.classmates)[i]
		var at:=Vector3(student.position.x-.51,.805,student.position.z-.36)
		add_station("点名%d"%i,at,"到桌点名 %d"%(i+1),Color("8b9f9b"),true)
	# 主任必须分别查实际保存的课堂、班务、教研结果，校长随后选择薄弱方向。
	add_station("课堂档案",Vector3(-4.68,.98,-4.16),"课堂记录",Color("9a8059"))
	add_station("点名档案",Vector3(-4.68,.98,-4.72),"班务记录",Color("72958d"))
	add_station("教研档案",Vector3(-4.68,.98,-5.90),"教研记录",Color("8c7ba6"))
	for i in 3:add_station("调度%d"%i,Vector3(-3.58,.78+i*.19,-9.07),["课堂","班务","教研"][i]+"优先",Color("8b9879"),true)
	refresh()

func add_station(key:String,at:Vector3,title:String,tint:Color,small:=false)->void:
	var node:=Node3D.new();node.position=at;node.name=key;add_child(node)
	var s:=Shaper.quick()
	if not small:Art.notebook(s,tint,title)
	else:
		s.box(-.105,0,-.08,.105,.035,.08,Shaper.PLAIN,tint)
		s.box(-.09,.036,-.066,.09,.040,.066,Shaper.PLAIN,Color("ede6d5"))
	var book:=s.build("纸册与实体记录");node.add_child(book)
	if not small and at.x< -4.5:book.rotation.z=PI/2
	var tag:Label3D=unit._word(title,Vector3(.06,.13,0) if at.x< -4.5 else Vector3(0,.065,.02),.056 if not small else .040,Color("3d4f4c"),PI/2 if at.x< -4.5 else 0,node)
	if at.x>=-4.5:tag.rotation.x=-PI/2
	var click:=Spot.make(node,Vector3.ZERO,Vector3(.27,.20,.30) if small else Vector3(.28,.24,.40),title,use.bind(key))
	click.name="互动"
	click.collision_layer=0
	stations[key]=click;labels[key]=tag;texts[key]=title;documents[key]=book

func row(keep:=false)->Dictionary:return Book.data(unit.post.row(keep),keep)
func rank()->int:return int(Prog.row(player.life,"教师").rank)
func choose_work()->Node:
	var d:=row()
	var day:int=unit.post.today()
	if rank()>=1:
		var duties:Array=[["班级管理","attendance"],["教研","research"]]
		# 校长已实际归档的调度影响次日第一份正式任务，而非只加职位名字。
		if rank()>=3 and d.principal_day<day:
			if d.priority=="课堂" and d.lesson_day<day:return null
			if d.priority=="教研":duties.reverse()
		for q in duties:
			if d[q[1]+"_day"]<day:
				var w:=Work.new();w.configure(q[0]);return w
		if rank()>=2 and Book.ready(d) and d.review_day<day:
			var w:=Work.new();w.configure("教务验收");return w
		if rank()>=3 and d.review_n>0 and d.principal_day<day:
			var w:=Work.new();w.configure("校务调度");return w
	return null

func real_day()->bool:
	return unit.boss_in() and unit._active_room and unit.world.in_city and unit.post.today()>=0

func near(key:String,distance:=2.7)->bool:
	return stations.has(key) and player.global_position.distance_to(stations[key].global_position)<distance

func current_piece(w)->bool:
	return unit.post.piece==w and unit.post.duty and not unit.post.trying and real_day() and unit.post.today()==_day

func begin(w)->void:
	cancel()
	if unit.daily_handoff:unit.daily_handoff.suspend()
	unit.restore_piece()
	current=w.kind;stage=0;_day=unit.post.today()
	_checked.clear();_reviewed.clear();_choice=-1;_helper=-1
	for spot in unit.pieces.values():spot.collision_layer=0
	refresh()
	unit.sheet.text=step_words()

func step_words()->String:
	if current=="":return "等候教务派单"
	if stage==0:return "去实体资料柜领取本份教务册"
	if stage==3:return "把已核实的结果交给在场主管"
	match current:
		"班级管理":return "给一名已到场学生安排值日责任" if stage==2 else "到真实学生桌前点名，核对在场人数 %d/7"%_checked.size()
		"教研":return "对照课堂样例，再比较甲乙两份教学方案" if _reviewed.is_empty() else "选择具体引导学生理解的方案"
		"教务验收","校务调度":return "查阅真实课堂、点名、教研记录 %d/3"%_reviewed.size() if _reviewed.size()<3 else "选择当前薄弱项目的校务调度"
	return "继续"

func allowed(key:String)->bool:
	if not real_day():return false
	if key=="职业评定":return current=="" and unit.post.row().on and unit.post.piece==null
	if current=="" or not unit.post.piece or not unit.post.duty:return false
	if stage==0:return key=="领教务册"
	if stage==3:return key=="主管归档"
	match current:
		"班级管理":return key.begins_with("点名") and key!="点名档案" and (int(key.substr(2)) in _checked if stage==2 else int(key.substr(2)) not in _checked)
		"教研":return key=="教研样例" if _reviewed.is_empty() else key in ["教研方案甲","教研方案乙"]
		"教务验收":return key in ["课堂档案","点名档案","教研档案"] and key not in _reviewed
		"校务调度":
			return key in ["课堂档案","点名档案","教研档案"] and key not in _reviewed if _reviewed.size()<3 else key.begins_with("调度")
	return false

func refresh()->void:
	if not is_instance_valid(player):return
	var d:=row()
	labels["领教务册"].text=Prog.rank_name(player.life,"教师")+" · 教务册"
	labels["班级名册"].text="班级名册 · 已点 %d 人 · %s"%[d.attendance.size(),"待安排值日" if d.helper<0 else "值日学生%d"%(d.helper+1)]
	labels["课堂档案"].text="课堂完成 %d 日"%d.lesson_n
	labels["点名档案"].text="班务完成 %d 日"%d.attendance_n
	labels["教研档案"].text="教研完成 %d 日"%d.research_n
	labels["主管归档"].text="教务验收 %d · 校务 %d"%[d.review_n,d.principal_n]+("\n次日优先："+d.priority if d.priority!="" else "")
	labels["职业评定"].text="评定 · "+Prog.rank_name(player.life,"教师")
	labels["教研样例"].text="课堂样例："+d.lesson_topic.substr(0,30)
	var even:=posmod(_day,2)==0
	labels["教研方案甲"].text="实物演示后学生回答" if even else "只给结论不让学生尝试"
	labels["教研方案乙"].text="只给结论不让学生尝试" if even else "实物演示后学生回答"
	for i in 7:labels["点名%d"%i].text=("负责值日" if _helper==i else "选为值日" if stage==2 else "已核到") if i in _checked else "学生%d  · 到桌核对"%(i+1)
	for key in stations:
		stations[key].collision_layer=2 if allowed(key) else 0
		documents[key].visible=not (key.begins_with("点名") and key!="点名档案" and current!="班级管理") and not (key.begins_with("调度") and current!="校务调度")
		labels[key].visible=documents[key].visible

func update(dt:float)->void:
	_label_refresh-=dt
	if _label_refresh<=0:
		_label_refresh=.35;refresh()

func use(key:String)->void:
	if not allowed(key) or not near(key):return
	if key=="职业评定":
		assess();return
	var w=unit.post.piece
	if not current_piece(w) or (stage>0 and not is_instance_valid(held)):return
	if stage==0 and is_instance_valid(player.spare):return
	if current=="教研" and key in ["教研方案甲","教研方案乙"]:
		var good:="教研方案甲" if posmod(_day,2)==0 else "教研方案乙"
		if key!=good:
			unit.post.say("这份方案没有学生实际练习环节，不能通过教研");return
	if current=="校务调度" and key.begins_with("调度"):
		if int(key.substr(2))!=Book.PRIORITIES.find(Book.priority(row())):
			unit.post.say("查看三份已归档记录，优先实际较弱的项目");return
	target=key;elapsed=0;_pressed=true
	unit._held=stations[key]

func tick(w,dt:float)->void:
	if not current_piece(w):
		if current!="" and unit.post.piece==w:unit.post._abandon()
		elif current!="":cancel()
		return
	if stage>0 and (not is_instance_valid(held) or is_instance_valid(player.spare)):
		unit.post._abandon();return
	if not _pressed:return
	if not near(target) or not unit.holding(stations[target]):
		_pressed=false;elapsed=0;unit._held=null;unit.sheet.text=step_words();return
	elapsed+=dt
	var duration:=1.4 if target.begins_with("点名") else 2.0
	unit.sheet.text=step_words()+" · %d%%"%mini(100,int(elapsed/duration*100))
	if held:held.rotation.z=sin(elapsed*8)*.09
	if elapsed<duration:return
	_pressed=false;elapsed=0;unit._held=null
	complete_step(w,target)
	target=""
	refresh()

func complete_step(w,key:String)->void:
	if stage==0:
		held=Node3D.new();held.name="在手教务记录册";player.cam.add_child(held);held.position=Vector3(.20,-.36,-.49)
		var s:=Shaper.quick();Art.notebook(s,Color("56809d"),"教务记录");held.add_child(s.build("教务记录册"))
		stage=1
	elif stage==3:
		if not is_instance_valid(unit.chief.actor) or not unit.chief.actor.visible or not near("主管归档"):return
		if not valid_result():return
		var tag:String={"班级管理":"attendance","教研":"research","教务验收":"review","校务调度":"principal"}[current]
		var detail:Variant=null
		if current=="班级管理":detail={"present":_checked.duplicate(),"helper":_helper}
		elif current=="教研":detail=row().lesson_topic
		elif current=="校务调度":detail=Book.PRIORITIES[_choice]
		if not Book.record(unit.post.row(true),tag,_day,detail):
			unit.post.say("今日该实际记录已归档，不能重复计件");return
		Prog.mark(player.life,"教师","班级管理" if tag=="attendance" else "教研" if tag=="research" else "教务验收",_day,String(unit.name)+":"+tag)
		unit.chief.actor.reach(1,Vector3(.23,1.07,-.39))
		w.proof=true;w.finish();return
	else:
		match current:
			"班级管理":
				var i:=int(key.substr(2))
				var pupils:Array=unit.pupils+unit.classmates
				if i>=pupils.size() or not pupils[i].visible:return
				if stage==2:
					if i not in _checked:return
					_helper=i
					pupils[i].sit(PI/2,.04,1)
					pupils[i].reach(1,Vector3(.23,1.15,-.37))
					stage=3
				else:
					if i in _checked:return
					_checked.append(i)
					pupils[i].sit(PI/2,.04,1)
					if _checked.size()==7:stage=2
			"教研":
				if key=="教研样例":
					if row().lesson_n<=0:return
					_reviewed.append(key)
				else:
					_choice=0 if key=="教研方案甲" else 1
					stage=3
			"教务验收","校务调度":
				if key.begins_with("调度"):
					_choice=int(key.substr(2));stage=3
				else:
					var k:String={"课堂档案":"lesson_n","点名档案":"attendance_n","教研档案":"research_n"}[key]
					if row()[k]<=0:return
					_reviewed.append(key)
					if _reviewed.size()==3 and current=="教务验收":stage=3
	unit.sheet.text=step_words()

func valid_result()->bool:
	match current:
		"班级管理":return _checked.size()==7 and _helper in _checked
		"教研":return _reviewed.size()==1 and _choice==(0 if posmod(_day,2)==0 else 1)
		"教务验收":return _reviewed.size()==3 and Book.ready(row())
		"校务调度":return _reviewed.size()==3 and _choice>=0 and Book.PRIORITIES[_choice]==Book.priority(row())
	return false

func assess()->void:
	if not real_day() or not near("职业评定") or not unit.post.row().on or unit.post.piece!=null or not is_instance_valid(unit.chief.actor) or not unit.chief.actor.visible:return
	var d:=row()
	var level:=rank()
	var actual:bool=d.lesson_n>=3 if level==0 else d.attendance_n>=3 and d.research_n>=2 if level==1 else d.review_n>=3 and d.research_n>=4 if level==2 else false
	if actual and Prog.eligible(player.life,"教师") and Prog.advance(player.life,"教师",unit.post.today(),true):
		unit.chief.actor.reach(1,Vector3(.21,1.10,-.36))
		unit.post.say("主管核实实际工作后确认晋升："+Prog.rank_name(player.life,"教师"))
	else:unit.post.say(Prog.status(player.life,"教师"))
	refresh()

func cancel()->void:
	if is_instance_valid(held):held.queue_free()
	held=null;current="";stage=0;_pressed=false;elapsed=0;target="";_day=-1
	_checked.clear();_reviewed.clear();_choice=-1;_helper=-1
	if unit:
		unit._held=null
		if unit.sheet:unit.sheet.text="找主管 · 教师业务"
		for spot in unit.pieces.values():spot.collision_layer=2 if unit._active_room else 0
		refresh()
