extends RefCounted
## 在现有小学教室、初中教室/校园及真实住宅内可自由操作的新增成长活动。
const Book:=preload("res://脚本/校园成长账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Story:=preload("res://脚本/人生档案.gd")
var c
var life
var classroom_root:Node3D
var campus_root:Node3D
var home_root:Node3D
var nodes:Dictionary={}
var labels:Dictionary={}
var active:=""
var phase:=0
var held:Node3D
var elapsed:=0.0
var start_day:=-1
var peer:Dictionary={}
var peer_actor:Node3D
var peer_target:=Vector3.ZERO
var peer_pos:=Vector3.ZERO
var peer_clock:=0.0
var _slow:=0.0
var primary:=false
var selected_day:=-1
var instruments:Dictionary={}
var _answers:Dictionary={}
var _correct:={}
var _sequence:=0
var _ball:Node3D
var _ball_from:=Vector3.ZERO
var _ball_to:=Vector3.ZERO
var _ball_t:=0.0

func box(parent:Node3D,p:Vector3,size:Vector3,tint:Color)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	var shape:=BoxMesh.new();shape.size=size
	var mat:=StandardMaterial3D.new();mat.albedo_color=tint
	shape.material=mat;m.mesh=shape;m.position=p
	parent.add_child(m)
	return m

func word(p:Node3D,at:Vector3,text:String,scale_:float=.005)->Label3D:
	var l:=Label3D.new()
	l.font=preload("res://资源/字体.tres")
	l.font_size=28;l.pixel_size=scale_;l.text=text;l.position=at
	l.outline_size=4;l.visibility_range_end=20
	p.add_child(l)
	return l

func prop(parent:Node3D,name_:String,pos:Vector3,tint:Color,title:String)->Node3D:
	var n:=Node3D.new();n.name=name_;n.position=pos;parent.add_child(n)
	box(n,Vector3(0,.38,0),Vector3(.88,.76,.52),Color("896c52"))
	box(n,Vector3(0,.79,0),Vector3(1.04,.09,.67),Color("d7c49b"))
	box(n,Vector3(0,.85,0),Vector3(.47,.045,.32),tint)
	box(n,Vector3(0,1.16,-.28),Vector3(.98,.48,.06),Color("42636b"))
	labels[name_]=word(n,Vector3(0,1.16,-.239),title)
	var spot:=Spot.make(n,Vector3(0,.80,0),Vector3(.95,.45,.63),title,use.bind(name_))
	spot.name="互动"
	nodes[name_]=n
	return n

func setup(owner)->void:
	c=owner;life=c.life;primary=c.small
	if not is_instance_valid(classroom_root):
		classroom_root=Node3D.new();classroom_root.name="校园成长实体"
		c.room.add_child(classroom_root)
		if primary:
			# 教室 -X 为讲台，过道端放窄柜，不挡已有课桌通道。
			prop(classroom_root,"领取班务",Vector3(-c.half+.66,0,c.mid+3.7),Color("8f4138"),"班级备品 · 领书")
			prop(classroom_root,"归还班书",Vector3(-c.half+.66,0,c.mid-3.7),Color("426878"),"讲台图书 · 归齐")
		else:
			prop(classroom_root,"错题领取",Vector3(-c.half+.58,0,c.mid+3.9),Color("754a39"),"中考错题夹 · 领取")
			prop(classroom_root,"数学订正",Vector3(-c.half+.58,0,c.mid-2.7),Color("c2c7c2"),"数学 · 核对运算")
			prop(classroom_root,"英语订正",Vector3(-c.half+.58,0,c.mid-3.8),Color("8fbdcf"),"英语 · 核对词句")
			prop(classroom_root,"理科订正",Vector3(-c.half+.58,0,c.mid+2.7),Color("dba251"),"理科 · 核对原理")
			# 每科有三张实体答案牌；读题后需走近并选择正确卡片。
			build_cards("数学订正",["x=3","x=5","x=7"],0)
			build_cards("英语订正",["went","goes","going"],0)
			build_cards("理科订正",["反射","折射","吸收"],1)
	if not primary:
		if not is_instance_valid(campus_root):
			campus_root=Node3D.new();campus_root.name="初中社团活动角"
			c.get_parent().add_child(campus_root)
			# 中学南楼后门与博学楼前之间真实空地，靠东侧不堵中央通道。
			campus_root.position=Vector3(12,.08,-20.4)
			prop(campus_root,"社团领取",Vector3(0,0,0),Color("487a96"),"社团活动架")
			prop(campus_root,"科学活动",Vector3(0,0,-3.5),Color("a58d4c"),"科学社 · 组装模型")
			prop(campus_root,"球队活动",Vector3(4.3,0,-3.5),Color("ca7546"),"球类社 · 合作练习")
			prop(campus_root,"同学互助",Vector3(4.3,0,0),Color("859f91"),"课间好友 · 分工合作")
			build_cards("科学活动",["底座","支架","模型"],-1)
			var desk:Node3D=nodes["科学活动"]
			var model:=Node3D.new();desk.add_child(model);model.position=Vector3(.0,.85,-.10)
			instruments["科学底座"]=box(model,Vector3(-.36,.03,.02),Vector3(.18,.055,.18),Color("b47a42"))
			instruments["科学支架"]=box(model,Vector3(.30,.13,.02),Vector3(.06,.26,.06),Color("628b8a"))
			instruments["科学模型"]=box(model,Vector3(.36,.30,.04),Vector3(.18,.10,.16),Color("d8954d"))
			# 摆在台上的部件经点击才移至装配位，成为实际完整模型。
			build_cards("球队活动",["左传","直传","右传"],-2)
			var target:=Node3D.new();nodes["球队活动"].add_child(target);target.position=Vector3(0,.9,-1.65)
			box(target,Vector3.ZERO,Vector3(.72,.65,.06),Color("73a68d"))
			word(target,Vector3(0,0,.05),"目标圈",.006)
			instruments["球队目标"]=target
			# 两个实体书页：玩家先完成一页，再在伙伴回应后交换。
			build_cards("同学互助",["我先讲","同桌补充","交换记录"],-1)
		var home=life.world.birth_home
		if is_instance_valid(home) and (not is_instance_valid(home_root) or home_root.get_parent()!=home):
			if is_instance_valid(home_root):home_root.queue_free()
			home_root=Node3D.new();home_root.name="青春期家庭协商桌";home.add_child(home_root)
			var desk:Vector3=home.desk.position
			# 不摆新的大柜；沿原学习桌面新增两个纸本实体。
			home_root.position=desk+Vector3(.19,.70,.06)
			for i in 2:
				var n:=Node3D.new();home_root.add_child(n);n.position=Vector3(-.17+i*.34,0,0)
				var key:String=["谈家庭意见","提交折中计划"][i]
				n.name=key;nodes[key]=n
				box(n,Vector3(0,.035,0),Vector3(.29,.056,.22),Color("e6dfc3") if i==0 else Color("96c1b5"))
				labels[key]=word(n,Vector3(0,.11,0),key,.0028)
				Spot.make(n,Vector3(0,.04,0),Vector3(.30,.24,.23),key,use.bind(key)).name="互动"

func clear()->void:
	cancel()
	remove_peer()
	for n in [classroom_root,campus_root,home_root]:
		if is_instance_valid(n):n.queue_free()
	classroom_root=null;campus_root=null;home_root=null
	nodes.clear();labels.clear();instruments.clear();_answers.clear();_correct.clear()
	peer={};selected_day=-1


func build_cards(site:String,texts:Array,answer:int)->void:
	var n:Node3D=nodes[site]
	var cards:Array=[]
	for i in texts.size():
		var part:=Node3D.new();part.position=Vector3((i-1)*.34,.87,.24);n.add_child(part)
		var tile:=box(part,Vector3.ZERO,Vector3(.29,.045,.18),Color("e6dfbe"))
		var tag:=word(part,Vector3(0,.047,.018),texts[i],.0029)
		tag.rotation.x=-PI/2
		var click:=Spot.make(part,Vector3(0,.025,0),Vector3(.29,.13,.18),texts[i],card.bind(site,i))
		click.collision_layer=0
		part.hide();cards.append([part,click,tile])
	_answers[site]=cards;_correct[site]=answer

func show_cards(site:String,on:bool)->void:
	for entry in _answers.get(site,[]):
		entry[0].visible=on;entry[1].collision_layer=2 if on else 0
	if nodes.has(site):nodes[site].get_node("互动").collision_layer=0 if on else 2

func card(site:String,index:int)->void:
	if phase!=2 or _target!=site or not can_use(site):return
	var right:int=_correct[site]
	if site=="球队活动":
		if is_instance_valid(_ball):return
		# 真实可见传球沿抛物线，观察目标朝向选直传。
		_ball=Node3D.new()
		var m:=MeshInstance3D.new();var shape:=SphereMesh.new();shape.radius=.10;shape.height=.20
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("d48432");shape.material=mat;m.mesh=shape;_ball.add_child(m)
		campus_root.add_child(_ball)
		_ball_from=nodes[site].global_position+Vector3(0,.98,.32)
		_ball_to=instruments["球队目标"].global_position+nodes[site].global_basis.x*(float(index-1)*.92)
		_ball.global_position=_ball_from;_ball_t=0
		return
	if right==-1:
		if index!=_sequence:
			_sequence=0
			if site=="科学活动":reset_science()
			for entry in _answers[site]:entry[2].material_override=null
			life.hud.say("顺序不对，再从第一步做起。");return
		if site=="同学互助" and index==1 and elapsed<1.5:
			life.hud.say("等同学补充完再交换。");return
		_sequence+=1
		_answers[site][index][2].material_override=_green()
		if site=="科学活动":
			var part:Node3D=instruments[["科学底座","科学支架","科学模型"][index]]
			part.position=[Vector3(0,.025,0),Vector3(0,.16,0),Vector3(0,.31,0)][index]
		if _sequence>=3:finish()
		elif site=="同学互助":life.hud.say("下一步：听同学补充，再交换记录。")
		else:life.hud.say("已装好这一件，继续按顺序安装。")
	elif index!=right:
		life.hud.say("订正未通过，重新核对题目和答案。")
	else:
		_answers[site][index][2].material_override=_green()
		finish()

func reset_science()->void:
	if not instruments.has("科学底座"):return
	for i in 3:
		instruments[["科学底座","科学支架","科学模型"][i]].position=[Vector3(-.36,.03,.02),Vector3(.30,.13,.02),Vector3(.36,.30,.04)][i]

func _green()->StandardMaterial3D:
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("75ad78");return mat

func near(n:Node3D,dist:float=2.4)->bool:
	return is_instance_valid(n) and n.global_position.distance_to(life.player.global_position)<dist

func can_use(name_:String)->bool:
	if life.player.locked or not life.active() or not life.s.alive or not nodes.has(name_):return false
	if not near(nodes[name_],2.55):return false
	if name_ in ["谈家庭意见","提交折中计划"]:return not primary and life.at_home()
	if not life.world.in_city:return false
	if not Story.school_day(life.day.date):return false
	# 玩家随时走开；只能在课间/课后参与班级与社团服务。
	return c.period<0 and c.exam=="" and life.day.hour>=7 and life.day.hour<19

func use(name_:String)->void:
	if not can_use(name_):
		life.hud.say("现在不在可参与的时段或地点，课间、放学后或回家再来。")
		return
	match name_:
		"领取班务":
			if not primary:return
			start("小学班务","班书",nodes[name_])
		"归还班书":
			if active!="小学班务":return
			work_at(name_)
		"错题领取":
			start("初中备考","错题夹",nodes[name_])
		"数学订正","英语订正","理科订正":
			if active!="初中备考":return
			work_at(name_)
		"社团领取":
			start("初中社团","社团器材",nodes[name_])
		"科学活动","球队活动":
			if active!="初中社团":return
			work_at(name_)
		"同学互助":
			if peer.is_empty() or selected_day!=life.day.date:
				life.hud.say("先在本班课间和一位同学约好，再来这里碰面。");return
			if not is_instance_valid(peer_actor) or not near(peer_actor,3.3):
				life.hud.say("等同学走过来。");return
			start("初中好友互助","共用练习本",nodes[name_])
			work_at(name_)
		"谈家庭意见":
			# 父母意见来自当天的作业/成绩/青春期状态，而非随机罚玩家。
			var b:=Book.data(life.s,true)
			if b.get("plan",{}).get("date",-1)==life.day.date or (b.day==life.day.date and "成长:初中家庭协商" in b.done):
				life.hud.say("今天的商量已经记好，去实际完成再回来。")
				return
			b.plan={"date":life.day.date,"study":study_count(),"club":club_count()}
			var detail:="先安排订正一科错题，再去完成自己想做的社团" if life.s.get("rebel",0.0)>=40 or not life.s.get("hw",[]).is_empty() else "和家人商量今天学习与个人时间的安排"
			life.hud.say(("家人：" if present_family()>=0 else "留在书桌上的计划：")+detail+"。完成学习和社团，再带计划回来说。",6)
			labels["提交折中计划"].text="等候学习+社团成果"
		"提交折中计划":
			var d:=Book.data(life.s,true)
			var parent_index:=present_family()
			if parent_index<0:
				life.hud.say("家人还不在家，把计划留好，等他们回来再当面商量。");return
			var plan:Dictionary=d.get("plan",{})
			if plan.get("date",-1)!=life.day.date:
				life.hud.say("先和家人商量意见。");return
			if d.day!=life.day.date or study_count()<=plan.study or club_count()<=plan.club:
				life.hud.say("约好的学习和社团还没做完，不必现在答应。");return
			if Book.record(life.s,life.day.date,"初中家庭协商"):
				d.plan={}
				life.s.rebel=maxf(0,life.s.get("rebel",0.0)-4)
				life.player.life.change(5,4)
				life.home_scenes.gesture("拍肩",parent_index)
				Story.remember(life.s,life.day.date,"和家人达成学习与社团的折中计划")
				labels[name_].text="协商达成"
				life.hud.say("家人：你按约定安排了学习和兴趣，我们愿意给你多一些自主时间。",6)

func present_family()->int:
	for i in life.family.size():
		var a:Node3D=life.family[i]
		if is_instance_valid(a) and a.visible and a.global_position.distance_to(life.player.global_position)<12 and life.household.doing(i)!="睡觉":return i
	return -1

func study_count()->int:
	return Book.count(life.s,"初中备考·数学")+Book.count(life.s,"初中备考·英语")+Book.count(life.s,"初中备考·理科")

func club_count()->int:
	return Book.count(life.s,"初中社团·科学")+Book.count(life.s,"初中社团·球类")

func start(which:String,thing:String,n:Node3D)->void:
	if active!="":cancel()
	if is_instance_valid(life.player.spare):
		life.hud.say("请先放下手里的物品。");return
	active=which;phase=1;start_day=life.day.date;elapsed=0
	held=Node3D.new();held.name=thing
	life.player.cam.add_child(held);held.position=Vector3(.28,-.38,-.56)
	box(held,Vector3.ZERO,Vector3(.24,.05,.30),Color("ba804d"))
	box(held,Vector3(0,.032,0),Vector3(.21,.014,.26),Color("f1e5c9"))
	life.hud.say("拿好"+thing+"，走到对应活动点按 E。")

func work_at(name_:String)->void:
	if phase!=1 and phase!=2:return
	phase=2;elapsed=0
	labels[name_].text="实际操作中…"
	# 通过停留、实体步骤与实际伙伴在场完成，不用弹窗锁定。
	if active=="小学班务":peer_target=nodes[name_].global_position
	else:peer_target=nodes[name_].global_position
	_target=name_
	_sequence=0
	if _answers.has(name_):
		show_cards(name_,true)
		if name_=="科学活动":reset_science()
		for entry in _answers[name_]:entry[2].material_override=null
		var clue:String={"数学订正":"方程 2x+1=7，求 x。","英语订正":"Yesterday I ___ to school.","理科订正":"斜插入水中的筷子看起来弯了，是什么现象？","科学活动":"先底座、再支架、最后模型。","球队活动":"把球传进正前方目标圈，选正确方向。","同学互助":"先讲自己的思路，等同学补充，最后交换笔记。"}[name_]
		labels[name_].text=clue
		life.hud.say(clue,6)

var _target:=""
func finish()->void:
	var key:=active
	var skill:=""
	if active=="小学班务":
		skill="社交"
	elif active=="初中备考":
		var sub:String=_target.substr(0,2)
		key="初中备考·"+sub;skill=sub
	elif active=="初中社团":
		key="初中社团·"+("科学" if _target=="科学活动" else "球类")
		skill="手艺" if _target=="科学活动" else "运动"
	elif active=="初中好友互助":
		skill="社交"
	if Book.record(life.s,life.day.date,key):
		life.s.skills[skill]=minf(100,life.s.skills[skill]+(.35 if active=="初中备考" else .2))
		if active=="初中好友互助" and not peer.is_empty():
			peer.f=mini(100,peer.f+4)
			Story.remember(life.s,life.day.date,"和"+peer.n+"完成同学互助")
			var pf:=preload("res://脚本/NPC人生接入.gd").mate(life.player.life,life.s,peer,String(c.get_parent().name),life.day.date)
			if not pf.is_empty():
				var school:=String(c.get_parent().name)
				# 与原存档可靠的该日校园互助编号一致，按任务原始日期固定。
				var task:="%d:合作:%s"%[start_day,school]
				preload("res://脚本/NPC人生接入.gd").encounter(life.player.life,pf,life.day.date,school,"真实同学互助","同学","合作",task)
		if active=="小学班务":life.hud.say("班书已经归齐 · "+Book.role(life.s))
		else:life.hud.say("完成："+key+" · 累计%d次"%Book.count(life.s,key))
	else:life.hud.say("今天这项已经完成，可以练习，但不重复增长。")
	cancel()

func cancel()->void:
	if _answers.has(_target):
		show_cards(_target,false)
		if _target=="科学活动" and _sequence<3:reset_science()
	if is_instance_valid(_ball):_ball.queue_free()
	_ball=null
	_sequence=0
	if is_instance_valid(held):held.queue_free()
	held=null;active="";phase=0;elapsed=0;_target="";start_day=-1

func chat(info:Dictionary)->void:
	if primary or c.period>=0 or selected_day==life.day.date:return
	peer=info;selected_day=life.day.date
	life.hud.say(info.n+"：课间来南楼后的社团活动角一起做互助练习吧！",5)

func remove_peer()->void:
	if is_instance_valid(peer_actor):peer_actor.queue_free()
	peer_actor=null

func tick(dt:float)->void:
	if not is_instance_valid(classroom_root):return
	_slow-=dt
	if _slow<=0:
		_slow=.25
		if not primary and not peer.is_empty() and selected_day==life.day.date and c.period<0 and life.world.in_city and near(nodes.get("同学互助"),22):
			if not is_instance_valid(peer_actor):
				peer_actor=Actor.new();peer_actor.classmate(peer,"初中")
				campus_root.add_child(peer_actor)
				peer_actor.scale=Vector3.ONE*.91
				peer_actor.position=Vector3(0,0,1.4)
			if peer_actor:
				var target:Vector3=campus_root.to_local(nodes["同学互助"].global_position)+Vector3(.7,0,.9)
				var delta:Vector3=target-peer_actor.position
				peer_actor.position=peer_actor.position.move_toward(target,.35)
				peer_clock+=.25
				peer_actor.pose(atan2(-delta.x,-delta.z),0,peer_clock*4,false,false,false,false,false,Vector3(0,0,-minf(delta.length(),1.4)))
		else:remove_peer()
		for name_ in labels:
			if name_=="领取班务":labels[name_].text="领书 · "+Book.role(life.s)
	if active=="":return
	if life.player.locked or is_instance_valid(life.player.spare) or not life.world.in_city or life.day.date!=start_day or c.period>=0:
		cancel();return
	if phase==1:
		var origin:Node3D=classroom_root if active in ["小学班务","初中备考"] else campus_root
		if not near(origin,22):cancel()
		return
	if phase==2:
		if not near(nodes[_target],2.8):cancel();return
		if active=="初中好友互助" and (not is_instance_valid(peer_actor) or not near(peer_actor,3.3)):cancel();return
		elapsed+=dt
		if held:held.rotation.z=sin(elapsed*8)*.12
		if is_instance_valid(_ball):
			_ball_t=minf(1,_ball_t+dt*1.4)
			_ball.global_position=_ball_from.lerp(_ball_to,_ball_t)+Vector3.UP*sin(PI*_ball_t)*.35
			if _ball_t>=1:
				var good:=_ball.global_position.distance_to(instruments["球队目标"].global_position)<.35
				_ball.queue_free();_ball=null
				if good:finish()
				else:life.hud.say("没进目标，调整传球方向。")
			return
		if _answers.has(_target):
			if _target=="同学互助" and _sequence==1 and is_instance_valid(peer_actor):peer_actor.reach(1,Vector3(.22,1.15,-.39))
			return
		labels[_target].text="整理班书 %d%%"%mini(100,int(elapsed/4.0*100))
		if elapsed>=4.0:finish()
